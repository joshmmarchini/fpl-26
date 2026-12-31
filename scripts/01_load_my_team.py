"""
Extract & load my FPL team's picks from the public FPL API into DuckDB raw tables.

No login needed. For each gameweek it calls
    https://fantasy.premierleague.com/api/entry/<entry>/event/<gw>/picks/
and writes:
  - raw.fpl_api_entry_picks       one row per pick (15 per gameweek)
  - raw.fpl_api_entry_gameweeks   one row per gameweek (entry_history + active_chip)
  - raw.fpl_api_entry_auto_subs   one row per automatic substitution

Every source column is loaded as VARCHAR; typing happens in dbt.
Added metadata columns: _season, _entry_id, _gameweek, _source_url, _loaded_at.

All API calls finish before the database is touched, so a network failure loads nothing.
Re-runnable: rows for the requested season/entry/gameweeks are deleted and reloaded.

Usage:  python scripts/01_load_my_team.py [--entry 3420930] [--gameweeks 1-16]
                                          [--season 2026-2027] [--db path/to.duckdb]
"""
import argparse
import json
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

import duckdb
import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_SEASON = "2026-2027"
DEFAULT_DB = ROOT / "fpl_dev.duckdb"
DEFAULT_ENTRY = 3420930
SCHEMA = "raw"
API = "https://fantasy.premierleague.com/api"
HEADERS = {"User-Agent": "Mozilla/5.0 (compatible; fpl-data-loader)"}
PAUSE_SECONDS = 1.0
RETRIES = 3
# Columns used only if a table must be created while the API returned no rows for it.
EMPTY_TABLE_COLUMNS = {
    "fpl_api_entry_picks": ["element", "position", "multiplier", "is_captain",
                            "is_vice_captain", "element_type"],
    "fpl_api_entry_gameweeks": ["event", "points", "total_points", "rank", "overall_rank",
                                "bank", "value", "event_transfers", "event_transfers_cost",
                                "points_on_bench", "active_chip"],
    "fpl_api_entry_auto_subs": ["entry", "element_in", "element_out", "event"],
}


def get_json(url):
    for attempt in range(1, RETRIES + 1):
        try:
            req = urllib.request.Request(url, headers=HEADERS)
            with urllib.request.urlopen(req, timeout=20) as resp:
                return json.load(resp)
        except urllib.error.HTTPError as e:
            if e.code in (429, 500, 502, 503, 504) and attempt < RETRIES:
                time.sleep(5 * attempt)
                continue
            raise SystemExit(f"HTTP {e.code} from {url}")
        except urllib.error.URLError as e:
            if attempt < RETRIES:
                time.sleep(5 * attempt)
                continue
            raise SystemExit(f"Could not reach {url}: {e.reason}")


def parse_gameweeks(text):
    """'16' -> [16]; '1-16' -> [1..16]; '3,5,7' -> [3,5,7]."""
    gws = set()
    for part in text.split(","):
        part = part.strip()
        if "-" in part:
            lo, hi = (int(x) for x in part.split("-", 1))
            gws.update(range(lo, hi + 1))
        elif part:
            gws.add(int(part))
    if not gws or min(gws) < 1 or max(gws) > 38:
        raise argparse.ArgumentTypeError(f"invalid gameweeks: {text!r}")
    return sorted(gws)


def as_text(value):
    """VARCHAR convention: None stays NULL, booleans become 'True'/'False' like the CSVs."""
    if value is None:
        return None
    if isinstance(value, (dict, list)):
        return json.dumps(value)
    return str(value)


def fetch(entry, gameweeks):
    picks, gameweeks_rows, auto_subs = [], [], []
    for i, gw in enumerate(gameweeks):
        if i:
            time.sleep(PAUSE_SECONDS)
        url = f"{API}/entry/{entry}/event/{gw}/picks/"
        data = get_json(url)
        meta = {"_gameweek": gw, "_source_url": url}
        for p in data.get("picks", []):
            picks.append({**{k: as_text(v) for k, v in p.items()}, **meta})
        history = {k: as_text(v) for k, v in (data.get("entry_history") or {}).items()}
        history["active_chip"] = as_text(data.get("active_chip"))
        gameweeks_rows.append({**history, **meta})
        for s in data.get("automatic_subs", []):
            auto_subs.append({**{k: as_text(v) for k, v in s.items()}, **meta})
        print(f"  GW{gw:<3} {len(data.get('picks', []))} picks, "
              f"{len(data.get('automatic_subs', []))} auto subs, "
              f"{data.get('entry_history', {}).get('points')} pts")
    return {
        "fpl_api_entry_picks": picks,
        "fpl_api_entry_gameweeks": gameweeks_rows,
        "fpl_api_entry_auto_subs": auto_subs,
    }


def run(con, sql, params=None):
    """Execute and drain the result, so DuckDB allows the next statement / register()."""
    return con.execute(sql, params or []).fetchall()


def load_table(con, table, rows, season, entry, gameweeks):
    fq = f"{SCHEMA}.{table}"
    gw_list = ", ".join(str(int(g)) for g in gameweeks)
    exists = run(con,
        "SELECT count(*) FROM information_schema.tables WHERE table_schema = ? AND table_name = ?",
        [SCHEMA, table],
    )[0][0]
    if exists:
        run(con,
            f"DELETE FROM {fq} WHERE _season = ? AND _entry_id = ? AND _gameweek IN ({gw_list})",
            [season, str(entry)],
        )
    if not rows:
        if not exists:  # keep the table present for dbt even when the API returned nothing
            cols = ", ".join(f'"{c}" VARCHAR' for c in EMPTY_TABLE_COLUMNS[table])
            run(con,
                f"CREATE TABLE {fq} ({cols}, _season VARCHAR, _entry_id VARCHAR, "
                "_gameweek INTEGER, _source_url VARCHAR, _loaded_at TIMESTAMP WITH TIME ZONE)"
            )
        return 0

    df = pd.DataFrame(rows).astype("string")
    df["_gameweek"] = df["_gameweek"].astype(int)
    con.register("incoming", df)
    select_sql = """
        SELECT * EXCLUDE (_gameweek, _source_url),
               CAST(? AS VARCHAR)  AS _season,
               CAST(? AS VARCHAR)  AS _entry_id,
               CAST(_gameweek AS INTEGER) AS _gameweek,
               _source_url,
               current_timestamp   AS _loaded_at
        FROM incoming
    """
    params = [season, str(entry)]
    run(con, f"CREATE TABLE IF NOT EXISTS {fq} AS {select_sql} LIMIT 0", params)
    # Add any column the API has started returning since the table was created.
    existing = {r[0] for r in run(con, f"DESCRIBE {fq}")}
    for col in df.columns:
        if col not in existing:
            run(con, f'ALTER TABLE {fq} ADD COLUMN "{col}" VARCHAR')
    run(con, f"INSERT INTO {fq} BY NAME {select_sql}", params)
    con.unregister("incoming")
    return len(df)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--entry", type=int, default=DEFAULT_ENTRY, help="FPL team ID")
    parser.add_argument("--season", default=DEFAULT_SEASON)
    parser.add_argument("--db", type=Path, default=DEFAULT_DB)
    parser.add_argument("--gameweeks", type=parse_gameweeks,
                        help="e.g. 16, 1-16 or 3,5,7 (default: every gameweek played so far)")
    args = parser.parse_args()

    entry_info = get_json(f"{API}/entry/{args.entry}/")
    current, started = entry_info.get("current_event"), entry_info.get("started_event") or 1
    if not current:
        sys.exit(f"Entry {args.entry} has no gameweeks played yet")
    gameweeks = args.gameweeks or list(range(started, current + 1))
    too_new = [g for g in gameweeks if g > current or g < started]
    if too_new:
        sys.exit(f"Gameweeks {too_new} are outside {started}-{current} for entry {args.entry}")

    print(f"Fetching picks for '{entry_info.get('name')}' (entry {args.entry}), "
          f"GW{gameweeks[0]}-GW{gameweeks[-1]} ({len(gameweeks)} gameweeks):")
    tables = fetch(args.entry, gameweeks)

    con = duckdb.connect(str(args.db))
    try:
        run(con, "BEGIN")
        run(con, f"CREATE SCHEMA IF NOT EXISTS {SCHEMA}")
        counts = {t: load_table(con, t, rows, args.season, args.entry, gameweeks)
                  for t, rows in tables.items()}
        run(con, "COMMIT")
    except Exception:
        run(con, "ROLLBACK")
        raise

    print(f"\nLoaded entry {args.entry}, season {args.season} into {args.db} (schema '{SCHEMA}'):")
    for table, n in counts.items():
        total = con.execute(
            f"SELECT count(*) FROM {SCHEMA}.{table} WHERE _season = ? AND _entry_id = ?",
            [args.season, str(args.entry)],
        ).fetchone()[0]
        print(f"  {table:<28} {n:>5,} rows loaded  ({total:,} total for this entry)")
    con.close()


if __name__ == "__main__":
    main()
