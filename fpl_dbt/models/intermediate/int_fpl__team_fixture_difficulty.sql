-- Grain: one row per team per Premier League fixture (past and future).
-- Difficulty uses the opponent's form as of the gameweek before the fixture (no leakage).
--   attack: opponent's xG conceded per match (higher = easier for this team's attackers)
--   defence: opponent's xG created per match (higher = harder for this team's defenders)
-- FDR buckets are 1 (easiest) to 5 (hardest), ranked across all fixtures in the season.
-- Opponent form is null before their first match; FPL strength ratings are kept as a fallback.

with fixtures as (

    select
        season, match_id, gameweek, kickoff_time, is_finished,
        team_code, opponent_team_code, is_home, goals_for, goals_against, result
    from {{ ref('int_fpl__team_matches_unpivoted') }}

),

opponent_form as (

    select * from {{ ref('int_fpl__team_form') }}

),

teams as (

    select * from {{ ref('stg_fpl__teams_current_state') }}

),

joined as (

    select
        fixtures.*,
        opp.team_name                                            as opponent_name,
        opp.team_short_name                                      as opponent_short_name,
        case when fixtures.is_home then opp.strength_overall_away
             else opp.strength_overall_home end                  as opponent_fpl_strength,
        form.xg_for_l6                                           as opponent_xg_for_l6,
        form.xg_against_l6                                       as opponent_xg_against_l6,
        form.clean_sheet_rate_l6                                 as opponent_clean_sheet_rate_l6
    from fixtures
    left join teams as opp
        on fixtures.season = opp.season
       and fixtures.opponent_team_code = opp.team_code
    asof left join opponent_form as form
        on fixtures.season = form.season
       and fixtures.opponent_team_code = form.team_code
       and fixtures.gameweek > form.gameweek

)

select
    *,
    case when opponent_xg_against_l6 is not null then
        ntile(5) over (partition by season order by opponent_xg_against_l6 desc nulls last)
    end                                                          as attack_fdr,
    case when opponent_xg_for_l6 is not null then
        ntile(5) over (partition by season order by opponent_xg_for_l6 nulls last)
    end                                                          as defence_fdr,
    case when not is_finished then
        row_number() over (
            partition by season, team_code, is_finished
            order by gameweek, kickoff_time nulls last
        )
    end                                                          as fixture_number_ahead
from joined
