-- Grain: one row per season.
-- The latest gameweek with a finished Premier League match. Snapshot folders after it are copies.

select
    season,
    max(gameweek) as last_played_gameweek
from {{ ref('stg_fpl__matches_gw') }}
where is_premier_league
  and is_finished
group by season
