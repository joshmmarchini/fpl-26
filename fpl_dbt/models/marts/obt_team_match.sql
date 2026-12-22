-- Grain: one row per team per Premier League fixture (2 rows per match), past (is_future = false)
-- and upcoming (is_future = true). Built for the LLM: everything denormalised, no joins needed.
--   Past rows: match stats, result, team form as of the end of that gameweek (includes this match).
--   Future rows: latest team form carried forward, match stats null.
--   Filter fixture_number_ahead <= X for "next X fixtures".
-- _for = this team, _against = opponent. Each match appears once per team, so summing
-- _for and _against together across teams double counts.
-- Opponent form is as of the gameweek before the fixture on past rows, latest on future rows.
-- In a double gameweek both rows show team form after both matches.
-- Elo is left out: null on most finished matches.

{% set stats = {
    'expected_goals_xg': 'xg',
    'non_penalty_xg': 'non_penalty_xg',
    'xg_open_play': 'xg_open_play',
    'xg_set_play': 'xg_set_play',
    'total_shots': 'total_shots',
    'shots_on_target': 'shots_on_target',
    'shots_inside_box': 'shots_inside_box',
    'big_chances': 'big_chances',
    'touches_in_opposition_box': 'touches_opposition_box',
    'possession': 'possession',
    'corners': 'corners',
    'keeper_saves': 'saves'
} %}

with team_matches as (

    select * from {{ ref('int_fpl__team_matches_unpivoted') }}

),

fixtures as (

    select * from {{ ref('int_fpl__team_fixture_difficulty') }}

),

teams as (

    select season, team_code, team_name, team_short_name
    from {{ ref('stg_fpl__teams_current_state') }}

),

played_gameweeks as (

    select * from {{ ref('int_fpl__played_gameweeks') }}

),

form as (

    select * from {{ ref('int_fpl__team_form') }}

)

select
    tm.season,
    tm.team_code,
    t.team_name,
    t.team_short_name,
    tm.match_id,
    tm.gameweek,
    tm.kickoff_time,
    not tm.is_finished                                           as is_future,
    f.fixture_number_ahead,
    tm.is_home,
    -- opponent and difficulty
    tm.opponent_team_code,
    f.opponent_name,
    f.opponent_short_name,
    f.attack_fdr,
    f.defence_fdr,
    f.opponent_fpl_strength,
    f.opponent_xg_for_l6,
    f.opponent_xg_against_l6,
    f.opponent_clean_sheet_rate_l6,
    -- result
    tm.result,
    -- goals and stats are forced null unless finished, so a live or postponed match with a
    -- partial score in the source still reads as future
    case when tm.is_finished then tm.goals_for end               as goals_for,
    case when tm.is_finished then tm.goals_against end           as goals_against,
    tm.is_clean_sheet,
    -- match stats
    {% for source_name, name in stats.items() %}
    case when tm.is_finished then tm.{{ source_name }}_for end      as {{ name }}_for,
    case when tm.is_finished then tm.{{ source_name }}_against end  as {{ name }}_against,
    {% endfor %}
    -- team form: end of this gameweek on past rows, latest on future rows
    form.matches_played,
    form.xg_for_l6,
    form.xg_against_l6,
    form.goals_for_l6,
    form.goals_against_l6,
    form.big_chances_for_l6,
    form.big_chances_against_l6,
    form.clean_sheet_rate_l6,
    form.xg_for_season,
    form.xg_against_season
from team_matches as tm
left join fixtures as f
    on tm.season = f.season
   and tm.match_id = f.match_id
   and tm.team_code = f.team_code
left join teams as t
    on tm.season = t.season
   and tm.team_code = t.team_code
left join played_gameweeks as pg
    on tm.season = pg.season
left join form
    on tm.season = form.season
   and tm.team_code = form.team_code
   and form.gameweek = case when tm.is_finished then tm.gameweek
                            else pg.last_played_gameweek end
