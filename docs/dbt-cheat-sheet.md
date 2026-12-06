# dbt Cheat Sheet

Common commands for building and documenting the FPL dbt project.

## Setup and sanity checks

```bash
dbt debug          # check profile and warehouse connection
dbt deps           # install packages from packages.yml (after adding codegen, dbt_utils, etc.)
dbt parse          # validate project + YAML without hitting the warehouse; fast way to catch YAML typos
```

## Looking at models and data

```bash
dbt ls -s +obt_player_match                 # list everything upstream (lineage)
dbt compile -s obt_player_match             # render Jinja to plain SQL (see target/compiled/...)
dbt show -s obt_player_match --limit 20     # preview rows
dbt show --inline "select count(*), count(distinct (season, player_id, match_id)) from {{ ref('obt_player_match') }}"
                                            # ad-hoc query, e.g. checking the grain
```

## Building and testing

```bash
dbt run -s obt_player_match          # build one model
dbt test -s obt_player_match         # run its tests
dbt build -s obt_player_match        # run + test in DAG order (default choice)
dbt build -s +obt_player_match       # include upstream models
dbt build -s obt_player_match+       # include downstream models
dbt run -s my_model --full-refresh   # rebuild an incremental model from scratch
dbt retry                            # rerun only what failed last time
```

## Documentation

```bash
dbt run-operation generate_model_yaml --args '{"model_names": ["obt_player_match"], "upstream_descriptions": true}'
                                     # codegen: scaffold column YAML from the built table
dbt docs generate                    # build docs site + catalog
dbt docs serve                       # browse lineage graph and descriptions locally
```

dbt-osmosis (optional): `dbt-osmosis yaml refactor` organises YAML and passes column
descriptions down to downstream models. Check its docs for the exact flags in your version.

## Selector syntax

| Selector | Meaning |
|---|---|
| `-s model_name` | one model |
| `-s +model` | model plus upstream |
| `-s model+` | model plus downstream |
| `-s path:models/marts` | a whole folder |
| `-s tag:finance` | by tag |
| `--exclude ...` | leave something out |

## Documentation loop

1. Edit `_marts__models.yml`
2. `dbt parse`: catch YAML errors
3. `dbt show --inline ...`: check claims against the data
4. `dbt build -s obt_player_match`: rebuild and run new tests
5. Periodically `dbt docs generate && dbt docs serve`: see how it reads

## Documentation approach (summary)

- **Marts decide what to document; lineage decides where to write it.** Start from a mart's
  columns, trace each back, and document where its meaning is set (staging for pass-through
  columns, the transforming model for derived ones).
- **Write the model-level doc yourself first:** purpose, grain, primary key, questions it answers.
- **Column descriptions answer "what does one value in one row mean?"** Include definition,
  unit, grain/time context, null meaning, origin, gotchas. Ask: is SUM/COUNT/AVG across rows
  meaningful? If not, say what to do instead.
- **Re-describe any column whose grain changes** (GROUP BY, re-graining joins). Don't let
  propagated descriptions go stale.
- **Hand-write 4–5 example columns** (key, measure, repeated attribute, flag, calculated), then
  have Claude draft the rest in that style, tagged
  `meta: {confidence: from_code | from_data | inferred | unknown}`. Review only `inferred` and `unknown`.
- **Turn confirmed claims into tests:** `unique` / `not_null` for grain, `relationships`,
  `accepted_values`, `dbt_utils.expression_is_true`.
- **Golden questions:** 10–20 questions with known answers; run them through the AI-on-top
  setup to check that the docs actually work.
- **FPL traps:** double gameweeks (fan-out), blank gameweeks, player ids not stable across
  seasons, `now_cost` in tenths of £m, mid-season transfers, `total_points` grain differs
  between bootstrap-static (season-to-date) and element-summary history (per fixture),
  `chance_of_playing_next_round` NULL = no flag.
