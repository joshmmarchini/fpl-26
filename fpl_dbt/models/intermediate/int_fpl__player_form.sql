-- Grain: one row per player per played gameweek.
-- Rolling last-6-gameweek totals and per-90 rates as of the end of each gameweek, plus value
-- (points per £m at the gameweek's price).

{% set n = 6 %}

with gameweeks as (

    select * from {{ ref('int_fpl__player_gameweeks') }}

),

rolled as (

    select
        season,
        player_id,
        gameweek,
        price,
        sum(gameweek_points)  over last_n                        as points_l{{ n }},
        sum(minutes_played)   over last_n                        as minutes_l{{ n }},
        sum(starts)           over last_n                        as starts_l{{ n }},
        sum(team_fixture_count) over last_n                      as team_fixtures_l{{ n }},
        sum(goals)            over last_n                        as goals_l{{ n }},
        sum(assists)          over last_n                        as assists_l{{ n }},
        sum(xg)               over last_n                        as xg_l{{ n }},
        sum(xa)               over last_n                        as xa_l{{ n }},
        sum(xgi)              over last_n                        as xgi_l{{ n }},
        sum(bonus)            over last_n                        as bonus_l{{ n }},
        sum(defensive_contribution) over last_n                  as defensive_contribution_l{{ n }},
        sum(gameweek_points)  over season_to_date                as points_season,
        sum(minutes_played)   over season_to_date                as minutes_season
    from gameweeks
    window
        last_n as (
            partition by season, player_id order by gameweek
            rows between {{ n - 1 }} preceding and current row
        ),
        season_to_date as (
            partition by season, player_id order by gameweek
            rows between unbounded preceding and current row
        )

)

select
    *,
    points_l{{ n }} / nullif(team_fixtures_l{{ n }}, 0)          as points_per_fixture_l{{ n }},
    xgi_l{{ n }} * 90 / nullif(minutes_l{{ n }}, 0)              as xgi_per_90_l{{ n }},
    points_l{{ n }} * 90 / nullif(minutes_l{{ n }}, 0)           as points_per_90_l{{ n }},
    points_l{{ n }} / nullif(price, 0)                           as points_per_million_l{{ n }},
    points_season / nullif(price, 0)                             as points_per_million_season
from rolled
