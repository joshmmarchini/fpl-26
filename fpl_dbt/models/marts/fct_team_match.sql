-- Grain: one row per team per finished Premier League match.

select * from {{ ref('int_fpl__team_matches_unpivoted') }}
where is_finished
