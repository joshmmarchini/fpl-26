-- Grain: one row per player per played gameweek.
-- FPL points/price (per gameweek) joined to match stats rolled up to the gameweek.
-- team_fixture_count: 0 = blank gameweek, 2 = double gameweek.

with fpl as (

    select fpl.*
    from {{ ref('stg_fpl__player_gameweek_stats') }} as fpl
    inner join {{ ref('int_fpl__played_gameweeks') }} as played
        on fpl.season = played.season
       and fpl.gameweek <= played.last_played_gameweek

),

players as (

    select * from {{ ref('int_fpl__players_gw') }}

),

team_fixtures as (

    select season, team_code, gameweek, count(*) as team_fixture_count
    from {{ ref('int_fpl__team_matches_unpivoted') }}
    where is_finished
    group by all

),

match_stats as (

    select
        season,
        player_id,
        gameweek,
        count(*) filter (where appeared)                         as appearances,
        count(*) filter (where started)                          as starts,
        sum(minutes_played)                                      as minutes_played,
        sum(goals)                                               as goals,
        sum(assists)                                             as assists,
        sum(xg)                                                  as xg,
        sum(xa)                                                  as xa,
        sum(xg + xa)                                             as xgi,
        sum(total_shots)                                         as total_shots,
        sum(shots_on_target)                                     as shots_on_target,
        sum(touches_opposition_box)                              as touches_opposition_box,
        sum(chances_created)                                     as chances_created,
        sum(saves)                                               as saves,
        sum(goals_conceded)                                      as goals_conceded
    from {{ ref('int_fpl__player_matches') }}
    group by all

)

select
    fpl.season,
    fpl.player_id,
    fpl.gameweek,
    players.team_code,
    players.position,
    coalesce(team_fixtures.team_fixture_count, 0)                as team_fixture_count,
    fpl.* exclude (season, player_id, gameweek, loaded_at),
    coalesce(match_stats.appearances, 0)                         as appearances,
    coalesce(match_stats.starts, 0)                              as starts,
    coalesce(match_stats.minutes_played, 0)                      as minutes_played,
    coalesce(match_stats.goals, 0)                               as goals,
    coalesce(match_stats.assists, 0)                             as assists,
    coalesce(match_stats.xg, 0)                                  as xg,
    coalesce(match_stats.xa, 0)                                  as xa,
    coalesce(match_stats.xgi, 0)                                 as xgi,
    coalesce(match_stats.total_shots, 0)                         as total_shots,
    coalesce(match_stats.shots_on_target, 0)                     as shots_on_target,
    coalesce(match_stats.touches_opposition_box, 0)              as touches_opposition_box,
    coalesce(match_stats.chances_created, 0)                     as chances_created,
    coalesce(match_stats.saves, 0)                               as saves,
    coalesce(match_stats.goals_conceded, 0)                      as goals_conceded
from fpl
left join players
    on fpl.season = players.season
   and fpl.player_id = players.player_id
   and fpl.gameweek = players.gameweek
left join team_fixtures
    on fpl.season = team_fixtures.season
   and players.team_code = team_fixtures.team_code
   and fpl.gameweek = team_fixtures.gameweek
left join match_stats
    on fpl.season = match_stats.season
   and fpl.player_id = match_stats.player_id
   and fpl.gameweek = match_stats.gameweek
