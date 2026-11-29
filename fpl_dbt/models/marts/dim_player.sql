-- Grain: one row per player per season, current state.

with players as (

    select * from {{ ref('stg_fpl__players_current_state') }}

),

fpl as (

    select * from {{ ref('stg_fpl__playerstats_current_state') }}

),

teams as (

    select * from {{ ref('stg_fpl__teams_current_state') }}

)

select
    players.season,
    players.player_id,
    players.player_code,
    players.first_name,
    players.second_name,
    players.web_name,
    players.position,
    players.team_code,
    teams.team_name,
    teams.team_short_name,
    fpl.as_of_gameweek,
    fpl.status,
    fpl.news,
    fpl.chance_of_playing_next_round,
    fpl.price,
    fpl.price_change_start,
    fpl.selected_by_percent,
    fpl.total_points,
    fpl.points_per_game,
    fpl.form,
    fpl.value_season,
    fpl.minutes,
    fpl.starts,
    fpl.xgi,
    fpl.ep_next,
    fpl.penalties_order,
    fpl.direct_freekicks_order,
    fpl.corners_order
from players
left join fpl
    on players.season = fpl.season
   and players.player_id = fpl.player_id
left join teams
    on players.season = teams.season
   and players.team_code = teams.team_code
