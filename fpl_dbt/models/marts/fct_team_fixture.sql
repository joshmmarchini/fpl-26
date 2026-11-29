-- Grain: one row per team per Premier League fixture, past and future, with difficulty.
-- Past rows: how hard the schedule played was. Future rows: what is coming (fixture_number_ahead).

select * from {{ ref('int_fpl__team_fixture_difficulty') }}
