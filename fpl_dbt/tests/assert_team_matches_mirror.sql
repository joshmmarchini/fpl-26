-- Every PL match has exactly 2 team rows, and one side's goals_for equals the other's goals_against.

select season, match_id
from {{ ref('int_fpl__team_matches_unpivoted') }}
group by season, match_id
having count(*) <> 2
    or sum(goals_for) is distinct from sum(goals_against)
