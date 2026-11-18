-- Grain: one row per player per played gameweek.
-- The source ships a players snapshot for every gameweek folder (GW1-38); folders after the latest
-- played gameweek are copies of it. Keep only gameweeks up to the latest one with a finished
-- Premier League match. For future gameweeks, join fixtures to stg_fpl__players_current_state.

with played_gameweeks as (

    select
        season,
        max(gameweek) as last_played_gameweek
    from {{ ref('stg_fpl__matches_gw') }}
    where is_premier_league
      and is_finished
    group by season

),

snapshots as (

    select * from {{ ref('stg_fpl__players_gw') }}

)

select snapshots.*
from snapshots
inner join played_gameweeks
    on snapshots.season = played_gameweeks.season
   and snapshots.gameweek <= played_gameweeks.last_played_gameweek
