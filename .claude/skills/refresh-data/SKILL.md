---
name: refresh-data
description: Refresh all FPL data in this repo end to end - fetch the latest FPL-Core-Insights data, load the raw DuckDB tables, load my FPL team from the public API, run the fpl_dbt project, and report on the build and the state of the data. Use when the user says "refresh the data", "refresh all data", "update the data", "get the latest data" or "reload everything". Not for questions about existing data or for building a single dbt model.
---

# Refresh all FPL data

Run the steps in order from the repo root in Bash, and stop if one fails. Use the `.venv`
executables, because other Python and dbt installs exist on this machine.

If the user names a season, pass `--season <season>` to both load scripts. If they name
a team, pass `--entry <id>` to `01_load_my_team.py`. Otherwise use the scripts' defaults.

## 1. Fetch the FPL-Core-Insights data

```bash
bash scripts/0_fetch_data.sh
```

## 2. Load the raw data

```bash
.venv/Scripts/python.exe scripts/00_load_raw.py
```

## 3. Load my team

```bash
.venv/Scripts/python.exe scripts/01_load_my_team.py
```

## 4. Run the dbt project

```bash
.venv/Scripts/dbt.exe --no-use-colors build --project-dir fpl_dbt
```

## 5. Check the state of the data

Run this even if step 4 failed, so the report shows what is in the database. After a failed
build, some models may still hold data from the previous run.

```bash
.venv/Scripts/python.exe - <<'PY'
import duckdb
con = duckdb.connect("fpl_dev.duckdb", read_only=True)
q = lambda sql: con.sql(sql).fetchall()

print("raw data last loaded:", q("select max(_loaded_at)::varchar from raw.gw_fixtures")[0][0])
print("my team last loaded: ", q("select max(_loaded_at)::varchar from raw.fpl_api_entry_picks")[0][0])
print("latest gameweek played:", q(
    "select season, max(last_played_gameweek) from main.int_fpl__played_gameweeks group by 1 order by 1"))
print("my team latest gameweek:", q(
    "select season, entry_id, max(gameweek) from main.fct_my_team_pick group by all order by all"))
print("my squad rows without points:", q(
    "select season, gameweek, count(*) from main.fct_my_team_pick "
    "where player_gameweek_points is null group by all order by all"))

missing = q("""
    select m.season, m.gameweek, m.match_id, m.kickoff_time::varchar
    from main.stg_fpl__matches_gw as m
    where m.is_premier_league and m.is_finished
      and not exists (select 1 from main.fct_player_match as p
                      where p.season = m.season and p.match_id = m.match_id)
    order by m.season, m.kickoff_time, m.match_id""")
print(f"\nfinished matches with no player stats: {len(missing)}")
for season, gameweek, match_id, kickoff in missing:
    print(f"  {season} GW{gameweek}  {kickoff}  {match_id}")
if missing:
    print("  WARNING: form figures are unreliable for players in these matches")

print("\nmart row counts:")
for (table,) in q("select table_name from information_schema.tables where table_schema = 'main' "
                  "and regexp_matches(table_name, '^(dim|fct|obt)_') order by 1"):
    print(f"  {table:<20} {q(f'select count(*) from main.{table}')[0][0]:>8,}")
PY
git -C FPL-Core-Insights log -1 --format='source data last updated: %cd'
```

## Report

Lead with whether `dbt build` worked, then the state of the data. Keep it short.

1. **dbt build:** succeeded or failed, with the PASS / WARN / ERROR / SKIP totals. Name every
   test or model that warned, failed or was skipped.
2. **Data in the fpl_dbt project:** when the source was last updated, the latest gameweek
   played, my team's latest gameweek, squad rows missing points, and the mart row counts.
   Call out anything that looks wrong, such as an empty mart or my team being behind the
   latest gameweek played.
3. **Finished matches with no player stats:** if there are any, list every one (gameweek and
   teams) and warn clearly that form figures are unreliable. Missing match stats are filled
   with 0, so players in those matches show 0 minutes, xG and xA for that gameweek, which
   distorts `minutes_l6`, `starts_l6`, `xgi_l6` and the per-90 figures, including on
   upcoming-fixture rows in `obt_player_match`. FPL points are not affected. Suggest
   refreshing again after the next source update. If there are none, say so in a few words.
4. **Earlier steps:** only mention them if one failed or did something unexpected.

- Known warning: the `gw_momentum` `abs(value) <= 100` source test. It had 6 rows on
  2026-12-31 and no model uses the table. Mention it only briefly unless the count grows.
- Finished matches without player stats usually mean FPL-Core-Insights has published the
  results but not the stats yet. It is not a load failure.
- Missing points for a recent gameweek usually mean FPL-Core-Insights is behind the API.
- My squad is as of the last deadline; later transfers don't show until the next one.

## If a step fails

- **Fetch fails:** report the git message. Don't reset, stash or discard anything in
  `FPL-Core-Insights` without asking. Don't continue on old data unless the user agrees.
- **Database locked:** another program has `fpl_dev.duckdb` open. Ask the user to close
  it, then retry. Don't kill the process or delete the database.
- **"Schema check FAILED":** nothing was loaded; the source files changed shape. Show the
  listed differences and ask before changing the loader.
- **FPL API error:** the API can be unavailable around deadlines. Retry once, then report it.
- **dbt test fails:** show the test and its failing rows. Don't loosen or remove it to pass.

Don't commit anything as part of a refresh.
