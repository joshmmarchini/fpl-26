-- Fails if an intermediate snapshot model holds a gameweek with no finished Premier League match.
with played as (
    select season, max(gameweek) as last_played_gameweek
    from {{ ref('stg_fpl__matches_gw') }}
    where is_premier_league and is_finished
    group by season
),

snapshots as (
    select 'int_fpl__players_gw' as model, season, gameweek from {{ ref('int_fpl__players_gw') }}
    union all
    select 'int_fpl__teams_gw', season, gameweek from {{ ref('int_fpl__teams_gw') }}
)

select snapshots.*
from snapshots
left join played using (season)
where played.last_played_gameweek is null
   or snapshots.gameweek > played.last_played_gameweek
