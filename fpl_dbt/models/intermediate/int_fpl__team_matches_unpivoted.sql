-- Grain: one row per team per Premier League match (2 per match), all 38 gameweeks.
-- Unpivots home/away columns into team (_for) and opponent (_against) perspectives.
-- Stats are null for unfinished matches.

{% set stats = [
    'expected_goals_xg', 'non_penalty_xg', 'xg_open_play', 'xg_set_play', 'xg_on_target_xgot',
    'total_shots', 'shots_on_target', 'shots_inside_box', 'big_chances', 'big_chances_missed',
    'touches_in_opposition_box', 'possession', 'passes', 'accurate_passes_pct', 'corners',
    'keeper_saves', 'tackles_won', 'interceptions', 'clearances', 'yellow_cards', 'red_cards'
] %}

with matches as (

    select * from {{ ref('stg_fpl__matches_gw') }}
    where is_premier_league

),

{% for side, other in [('home', 'away'), ('away', 'home')] %}
{{ side }}_rows as (

    select
        season,
        match_id,
        gameweek,
        kickoff_time,
        is_finished,
        {{ side }}_team_code                    as team_code,
        {{ other }}_team_code                   as opponent_team_code,
        {{ 'true' if side == 'home' else 'false' }} as is_home,
        {{ side }}_score                        as goals_for,
        {{ other }}_score                       as goals_against,
        {{ side }}_team_elo                     as team_elo,
        {{ other }}_team_elo                    as opponent_elo,
        {% for s in stats %}
        {{ side }}_{{ s }}                      as {{ s }}_for,
        {{ other }}_{{ s }}                     as {{ s }}_against{{ ',' if not loop.last }}
        {% endfor %}
    from matches

){{ ',' if not loop.last }}
{% endfor %}

, unioned as (

    select * from home_rows
    union all
    select * from away_rows

)

select
    *,
    case
        when not is_finished then null
        when goals_for > goals_against then 'W'
        when goals_for = goals_against then 'D'
        else 'L'
    end                                                          as result,
    case when is_finished then goals_against = 0 end             as is_clean_sheet
from unioned
