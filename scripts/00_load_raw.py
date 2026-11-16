"""
Extract & load FPL-Core-Insights CSVs into DuckDB as raw tables (the E and L of ELT).

For a season folder in FPL-Core-Insights/data/<season>:
  - By Gameweek/GW*/<file>.csv  -> raw.gw_<file>      (one table per file type, all GWs stacked)
  - <file>.csv in season root   -> raw.season_<file>

Every column is loaded as VARCHAR; typing/cleaning/joining happens in dbt.
Added metadata columns: _season, _gameweek (gw tables only), _source_file, _loaded_at.

Before writing anything, the header of every GW copy of a file is compared with GW1's;
any mismatch or missing file aborts the run.

Re-runnable: each run deletes that season's rows and reloads them.

Usage:  python scripts/00_load_raw.py [--season 2026-2027] [--db path/to.duckdb]
"""
import argparse
import csv
import re
import sys
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_SEASON = "2026-2027"
DEFAULT_DB = ROOT / "fpl_dev.duckdb"
SCHEMA = "raw"


def gw_number(path):
    return int(re.search(r"\d+", path.name).group())


def read_header(path):
    with open(path, newline="", encoding="utf-8-sig") as f:
        return next(csv.reader(f), [])


def check_gw_schemas(gw_paths):
    """Return {file_stem: header} if all GWs agree; otherwise print problems and exit."""
    file_types = sorted({p.stem for gw in gw_paths for p in gw.glob("*.csv")})
    problems = []
    headers = {}
    for ft in file_types:
        reference = None
        for gw in gw_paths:
            path = gw / f"{ft}.csv"
            if not path.exists():
                problems.append(f"{gw.name}: missing {ft}.csv")
                continue
            header = read_header(path)
            if reference is None:
                reference, ref_gw = header, gw.name
                continue
            if header != reference:
                added = [c for c in header if c not in reference]
                removed = [c for c in reference if c not in header]
                detail = f"added={added} removed={removed}" if added or removed else "column order differs"
                problems.append(f"{gw.name}/{ft}.csv differs from {ref_gw}: {detail}")
        headers[ft] = reference

    if problems:
        print("Schema check FAILED - nothing loaded:")
        for p in problems:
            print(f"  - {p}")
        sys.exit(1)
    print(f"Schema check passed: {len(file_types)} file types consistent across {len(gw_paths)} gameweeks")
    return headers


def load_table(con, table, glob_path, season, with_gameweek):
    gw_expr = (
        "CAST(regexp_extract(filename, 'GW(\\d+)', 1) AS INTEGER) AS _gameweek,"
        if with_gameweek
        else ""
    )
    select_sql = f"""
        SELECT * EXCLUDE (filename),
               CAST(? AS VARCHAR) AS _season,
               {gw_expr}
               filename AS _source_file,
               current_timestamp AS _loaded_at
        FROM read_csv(?, all_varchar = true, header = true,
                      union_by_name = true, filename = true)
    """
    fq = f"{SCHEMA}.{table}"
    con.execute(f"CREATE TABLE IF NOT EXISTS {fq} AS {select_sql} LIMIT 0", [season, glob_path])
    con.execute(f"DELETE FROM {fq} WHERE _season = ?", [season])
    con.execute(f"INSERT INTO {fq} BY NAME {select_sql}", [season, glob_path])
    return con.execute(f"SELECT count(*) FROM {fq} WHERE _season = ?", [season]).fetchone()[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--season", default=DEFAULT_SEASON)
    parser.add_argument("--db", type=Path, default=DEFAULT_DB)
    parser.add_argument("--source-root", type=Path, default=ROOT / "FPL-Core-Insights" / "data",
                        help="folder containing season folders")
    args = parser.parse_args()

    season_dir = args.source_root / args.season
    gw_dir = season_dir / "By Gameweek"
    gw_paths = sorted(
        (p for p in gw_dir.iterdir() if p.is_dir() and re.fullmatch(r"GW\d+", p.name)),
        key=gw_number,
    )
    if not gw_paths:
        sys.exit(f"No GW folders found in {gw_dir}")

    headers = check_gw_schemas(gw_paths)
    season_files = sorted(season_dir.glob("*.csv"))

    con = duckdb.connect(str(args.db))
    try:
        con.execute("BEGIN")
        con.execute(f"CREATE SCHEMA IF NOT EXISTS {SCHEMA}")
        counts = {}
        for ft in headers:
            glob_path = (gw_dir / "GW*" / f"{ft}.csv").as_posix()
            counts[f"gw_{ft}"] = load_table(con, f"gw_{ft}", glob_path, args.season, True)
        for path in season_files:
            counts[f"season_{path.stem}"] = load_table(
                con, f"season_{path.stem}", path.as_posix(), args.season, False
            )
        con.execute("COMMIT")
    except Exception:
        con.execute("ROLLBACK")
        raise

    print(f"\nLoaded season {args.season} into {args.db} (schema '{SCHEMA}'):")
    for table, n in counts.items():
        print(f"  {table:<28} {n:>8,} rows")

    print("\nRows per gameweek (gw_playermatchstats):")
    if "gw_playermatchstats" in counts:
        for gw, n in con.execute(
            f"SELECT _gameweek, count(*) FROM {SCHEMA}.gw_playermatchstats "
            "WHERE _season = ? GROUP BY 1 ORDER BY 1", [args.season]
        ).fetchall():
            print(f"  GW{gw:<3} {n:>6,}")
    con.close()


if __name__ == "__main__":
    main()
