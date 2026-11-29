-- Grain: one row per player per finished Premier League match (including unused subs).
-- FPL points are per gameweek, not per match: see obt_player_match or int_fpl__player_gameweeks.

select * from {{ ref('int_fpl__player_matches') }}
