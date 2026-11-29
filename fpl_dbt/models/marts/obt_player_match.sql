-- Grain: one row per player per Premier League match, past (is_future = false) and upcoming
-- (is_future = true). Built for the LLM: everything denormalised, no joins needed.
--   Past rows: match stats, gameweek FPL points/price, form as of the end of that gameweek.
--   Future rows: the player's current team fixtures, latest form/price carried forward,
--   match stats null. Filter fixture_number_ahead <= X for "next X fixtures".
-- gameweek_points is per gameweek: in a double gameweek it repeats on both match rows.

with dim_player as (

    select * from {{ ref('dim_player') }}

),

fixtures as (

    select * from {{ ref('int_fpl__team_fixture_difficulty') }}

),

teams as (

    select season, team_code, team_short_name from {{ ref('stg_fpl__teams_current_state') }}

),

form as (

    select * from {{ ref('int_fpl__player_form') }}

),

latest_form as (

    select * from form
    qualify row_number() over (partition by season, player_id order by gameweek desc) = 1

),

past as (

    select
        pm.season,
        pm.player_id,
        pm.match_id,
        pm.gameweek,
        pm.kickoff_time,
        false                                                    as is_future,
        pm.team_code,
        pm.position,
        pm.opponent_team_code,
        pm.is_home,
        -- match stats
        pm.minutes_played,
        pm.started,
        pm.goals,
        pm.assists,
        pm.xg,
        pm.xa,
        pm.xg + pm.xa                                            as xgi,
        pm.total_shots,
        pm.shots_on_target,
        pm.touches_opposition_box,
        pm.chances_created,
        pm.saves,
        pm.goals_conceded,
        -- FPL gameweek
        gw.gameweek_points,
        gw.bonus,
        gw.defensive_contribution,
        gw.team_fixture_count,
        gw.price                                                 as price_at_gameweek,
        gw.selected_by_percent                                   as selected_by_percent_at_gameweek,
        -- form as of the end of this gameweek
        form.points_l6,
        form.minutes_l6,
        form.starts_l6,
        form.xgi_l6,
        form.xgi_per_90_l6,
        form.points_per_90_l6,
        form.points_per_fixture_l6,
        form.points_per_million_l6,
        form.points_season,
        form.points_per_million_season
    from {{ ref('int_fpl__player_matches') }} as pm
    left join {{ ref('int_fpl__player_gameweeks') }} as gw
        on pm.season = gw.season
       and pm.player_id = gw.player_id
       and pm.gameweek = gw.gameweek
    left join form
        on pm.season = form.season
       and pm.player_id = form.player_id
       and pm.gameweek = form.gameweek

),

future as (

    select
        p.season,
        p.player_id,
        f.match_id,
        f.gameweek,
        f.kickoff_time,
        true                                                     as is_future,
        p.team_code,
        p.position,
        f.opponent_team_code,
        f.is_home,
        -- match stats and gameweek FPL columns are null-filled by union all by name
        p.price                                                  as price_at_gameweek,
        p.selected_by_percent                                    as selected_by_percent_at_gameweek,
        lf.points_l6,
        lf.minutes_l6,
        lf.starts_l6,
        lf.xgi_l6,
        lf.xgi_per_90_l6,
        lf.points_per_90_l6,
        lf.points_per_fixture_l6,
        lf.points_per_million_l6,
        lf.points_season,
        lf.points_per_million_season
    from dim_player as p
    inner join fixtures as f
        on p.season = f.season
       and p.team_code = f.team_code
       and not f.is_finished
    left join latest_form as lf
        on p.season = lf.season
       and p.player_id = lf.player_id

),

unioned as (

    select * from past
    union all by name
    select * from future

)

select
    u.season,
    u.player_id,
    p.web_name,
    p.first_name,
    p.second_name,
    u.position,
    u.team_code,
    t.team_short_name,
    u.match_id,
    u.gameweek,
    u.kickoff_time,
    u.is_future,
    f.fixture_number_ahead,
    u.is_home,
    u.opponent_team_code,
    f.opponent_name,
    f.opponent_short_name,
    f.attack_fdr,
    f.defence_fdr,
    f.opponent_fpl_strength,
    f.opponent_xg_for_l6,
    f.opponent_xg_against_l6,
    f.goals_for                                                  as team_goals,
    f.goals_against                                              as team_goals_conceded,
    f.result,
    u.* exclude (
        season, player_id, position, team_code, match_id, gameweek, kickoff_time,
        is_future, is_home, opponent_team_code
    ),
    -- current state (same on every row of a player)
    p.price                                                      as current_price,
    p.selected_by_percent                                        as current_selected_by_percent,
    p.status                                                     as current_status,
    p.chance_of_playing_next_round,
    p.news,
    p.penalties_order,
    p.team_code = u.team_code                                    as is_current_team
from unioned as u
left join dim_player as p
    on u.season = p.season
   and u.player_id = p.player_id
left join teams as t
    on u.season = t.season
   and u.team_code = t.team_code
left join fixtures as f
    on u.season = f.season
   and u.match_id = f.match_id
   and u.team_code = f.team_code
