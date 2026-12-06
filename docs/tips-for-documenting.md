What a good column description contains

Not every column needs every item, but these are the ones that matter:

Definition: what it measures, in domain terms, not a restatement of the name.
Unit and scale: £m vs tenths of £m, percent stored as 0–100 or 0–1, string vs number.
Grain or time context: per fixture, per gameweek, season-to-date, or a snapshot as of when the data was pulled.
Null meaning: missing, not applicable, or "default value".
Origin: raw from source or calculated by you, and if calculated, the rule in one line.
Gotchas: "don't sum across gameweeks", "can change retroactively".

Bad: total_points: Total points of the player.

Good: total_points: FPL points scored in this single fixture (includes bonus). Per-fixture grain; sum across fixtures for gameweek or season totals. In a double gameweek a player has two rows per GW.

That second one is a real trap. In the FPL API, total_points in bootstrap-static is season-to-date, while in element-summary history it's per fixture. Same name, different grain. An AI analyst will mix those up unless the docs say so.

Approach

1. Group columns by type and use a template for each. Each type needs different information:

Keys: what entity they identify, whether they're stable across seasons.
Measures: unit, grain, whether it's additive.
Dimensions: allowed values.
Flags: what true, false and null each mean.
Timestamps: timezone, what event they mark.

This makes AI drafts consistent and makes gaps obvious.

2. Document each column once, where its meaning starts. Describe a column at the staging or source layer, then carry it downstream with doc blocks or dbt-osmosis. Only write a new description when a model changes the meaning, for example aggregating per-fixture points to per-GW. That usually cuts the number of descriptions you write by a factor of 3–5. The new ones are also the risky ones, so they deserve your attention.

3. Keep a glossary for domain terms. Gameweek, double/blank GW, element, deadline, bonus/BPS: each gets one doc block. Column descriptions then refer to the glossary instead of redefining these terms slightly differently each time.

4. Have AI draft from evidence and label where each claim came from. Give it the SQL lineage plus a profile of each column: sample values, distinct count, min/max, null rate. Ask it to tag each description:

from code: traced through transformations.
from data: observed in the profile.
inferred: guessed from the name.
unknown: needs you.

You only review the last two groups. Profiling also catches wrong meanings fast. If AI says "percentage" but the values run 0.0–1.0, or it says "required" but the column is 30% null, something is off.

5. Turn meanings into tests where you can. Allowed values, ranges (minutes between 0 and 90-ish, plus stoppage time), not-null where the definition says required. A description backed by a test stays true.

Example
yaml
- name: chance_of_playing_next_round
  description: >
    FPL's injury/availability estimate for the next gameweek, 0–100 in steps of 25.
    NULL means no flag (treat as fully available), not unknown.
    Snapshot at extraction time; not historical.
  meta: {origin: source, confidence: from_data}
  tests:
    - accepted_values: {values: [0, 25, 50, 75, 100]}

The null = available line is exactly what an AI analyst would get wrong. Leave it out and "average chance of playing" quietly drops every healthy player.

Prioritise ruthlessly

Start with measures and keys used in your marts. Those are what AI aggregates and joins on, so mistakes there produce wrong numbers. Obvious dimensions like web_name and team_name can get a quick AI one-liner with little review. Check your progress by giving a fresh session only the docs and running your golden questions: any wrong answer points to the column whose description needs work.

If you connect the repo, I can profile the columns and produce the labelled first draft, so you only have to deal with the "inferred" and "unknown" ones.