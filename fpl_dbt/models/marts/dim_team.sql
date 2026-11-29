-- Grain: one row per team per season, current state plus latest form.

with teams as (

    select * from {{ ref('stg_fpl__teams_current_state') }}

),

latest_form as (

    select * from {{ ref('int_fpl__team_form') }}
    qualify row_number() over (partition by season, team_code order by gameweek desc) = 1

)

select
    teams.season,
    teams.team_code,
    teams.team_id,
    teams.team_name,
    teams.team_short_name,
    teams.strength_overall_home,
    teams.strength_overall_away,
    latest_form.gameweek                                         as form_as_of_gameweek,
    latest_form.matches_played,
    latest_form.xg_for_l6,
    latest_form.xg_against_l6,
    latest_form.goals_for_l6,
    latest_form.goals_against_l6,
    latest_form.clean_sheet_rate_l6,
    latest_form.xg_for_season,
    latest_form.xg_against_season
from teams
left join latest_form
    on teams.season = latest_form.season
   and teams.team_code = latest_form.team_code
