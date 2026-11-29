-- Grain: one row per player per Premier League match, including unused subs (0 minutes).
-- Team and position come from the player's snapshot at that gameweek (handles transfers).

with stats as (

    select * from {{ ref('stg_fpl__playermatchstats_gw') }}

),

matches as (

    select * from {{ ref('stg_fpl__matches_gw') }}
    where is_premier_league

),

players as (

    select * from {{ ref('int_fpl__players_gw') }}

)

select
    stats.season,
    stats.player_id,
    stats.match_id,
    matches.gameweek,
    matches.kickoff_time,
    players.team_code,
    players.position,
    players.team_code = matches.home_team_code                   as is_home,
    case when players.team_code = matches.home_team_code
         then matches.away_team_code
         else matches.home_team_code end                         as opponent_team_code,
    players.team_code in (matches.home_team_code, matches.away_team_code)
                                                                 as is_team_in_match,
    stats.minutes_played > 0                                     as appeared,
    coalesce(stats.start_min = 0, false)                         as started,
    stats.* exclude (season, player_id, match_id, gameweek, loaded_at)
from stats
inner join matches
    on stats.season = matches.season
   and stats.match_id = matches.match_id
left join players
    on stats.season = players.season
   and stats.player_id = players.player_id
   and matches.gameweek = players.gameweek
