-- Grain: one row per team per played gameweek.
-- Team form as of the end of each gameweek: rolling last-6-match and season-to-date per-match
-- averages from finished Premier League matches. Blank gameweeks carry the previous form forward.

{% set n = 6 %}

with finished as (

    select * from {{ ref('int_fpl__team_matches_unpivoted') }}
    where is_finished

),

match_form as (

    select
        season,
        team_code,
        gameweek,
        kickoff_time,
        count(*)                 over season_to_date            as matches_played,
        avg(expected_goals_xg_for)     over last_n              as xg_for_l{{ n }},
        avg(expected_goals_xg_against) over last_n              as xg_against_l{{ n }},
        avg(goals_for)           over last_n                    as goals_for_l{{ n }},
        avg(goals_against)       over last_n                    as goals_against_l{{ n }},
        avg(big_chances_for)     over last_n                    as big_chances_for_l{{ n }},
        avg(big_chances_against) over last_n                    as big_chances_against_l{{ n }},
        avg(is_clean_sheet::int) over last_n                    as clean_sheet_rate_l{{ n }},
        avg(expected_goals_xg_for)     over season_to_date      as xg_for_season,
        avg(expected_goals_xg_against) over season_to_date      as xg_against_season
    from finished
    window
        last_n as (
            partition by season, team_code order by kickoff_time
            rows between {{ n - 1 }} preceding and current row
        ),
        season_to_date as (
            partition by season, team_code order by kickoff_time
            rows between unbounded preceding and current row
        )

),

end_of_gameweek as (

    select * from match_form
    qualify row_number() over (
        partition by season, team_code, gameweek order by kickoff_time desc
    ) = 1

),

spine as (

    select distinct
        teams.season,
        teams.team_code,
        gws.gameweek
    from {{ ref('int_fpl__team_matches_unpivoted') }} as teams
    inner join {{ ref('int_fpl__played_gameweeks') }} as played
        on teams.season = played.season
    cross join (select unnest(range(1, 39)) as gameweek) as gws
    where gws.gameweek <= played.last_played_gameweek

)

select
    spine.season,
    spine.team_code,
    spine.gameweek,
    eog.gameweek = spine.gameweek                                as played_this_gameweek,
    eog.* exclude (season, team_code, gameweek, kickoff_time)
from spine
asof left join end_of_gameweek as eog
    on spine.season = eog.season
   and spine.team_code = eog.team_code
   and spine.gameweek >= eog.gameweek
