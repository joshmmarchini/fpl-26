-- Grain: one row per player per match (all competitions), including unused subs (0 minutes).
-- Null event counts mean zero, so they are coalesced to 0. Rates, xG-type metrics, minute markers
-- and physical tracking keep their nulls (null = not measured).
-- Dropped (100% null): big_chances_missed, corners, defensive_contributions, offsides, successful_dribbles, successful_dribbles_percent, tackles, tackles_won_percent.

with source as (

    select * from {{ source('fpl_raw', 'gw_playermatchstats') }}

),

renamed as (

    select
        -- keys
        _season                                                  as season,
        player_id::double::int                                   as player_id,
        match_id                                                 as match_id,
        _gameweek                                                as gameweek,

        -- match stats
        coalesce(minutes_played::double::int, 0)                 as minutes_played,
        coalesce(goals::double::int, 0)                          as goals,
        coalesce(assists::double::int, 0)                        as assists,
        coalesce(total_shots::double::int, 0)                    as total_shots,
        coalesce(xg::double, 0)                                  as xg,
        coalesce(xa::double, 0)                                  as xa,
        coalesce(shots_on_target::double::int, 0)                as shots_on_target,
        coalesce(touches_opposition_box::double::int, 0)         as touches_opposition_box,
        coalesce(touches::double::int, 0)                        as touches,
        coalesce(accurate_passes::double::int, 0)                as accurate_passes,
        accurate_passes_percent::double                          as accurate_passes_percent,
        coalesce(chances_created::double::int, 0)                as chances_created,
        coalesce(final_third_passes::double::int, 0)             as final_third_passes,
        coalesce(accurate_crosses::double::int, 0)               as accurate_crosses,
        accurate_crosses_percent::double                         as accurate_crosses_percent,
        coalesce(accurate_long_balls::double::int, 0)            as accurate_long_balls,
        accurate_long_balls_percent::double                      as accurate_long_balls_percent,
        coalesce(tackles_won::double::int, 0)                    as tackles_won,
        coalesce(interceptions::double::int, 0)                  as interceptions,
        coalesce(recoveries::double::int, 0)                     as recoveries,
        coalesce(blocks::double::int, 0)                         as blocks,
        coalesce(clearances::double::int, 0)                     as clearances,
        coalesce(headed_clearances::double::int, 0)              as headed_clearances,
        coalesce(dribbled_past::double::int, 0)                  as dribbled_past,
        coalesce(duels_won::double::int, 0)                      as duels_won,
        coalesce(duels_lost::double::int, 0)                     as duels_lost,
        coalesce(ground_duels_won::double::int, 0)               as ground_duels_won,
        ground_duels_won_percent::double                         as ground_duels_won_percent,
        coalesce(aerial_duels_won::double::int, 0)               as aerial_duels_won,
        aerial_duels_won_percent::double                         as aerial_duels_won_percent,
        coalesce(was_fouled::double::int, 0)                     as was_fouled,
        coalesce(fouls_committed::double::int, 0)                as fouls_committed,
        coalesce(saves::double::int, 0)                          as saves,
        coalesce(goals_conceded::double::int, 0)                 as goals_conceded,
        xgot_faced::double                                       as xgot_faced,
        goals_prevented::double                                  as goals_prevented,
        coalesce(sweeper_actions::double::int, 0)                as sweeper_actions,
        coalesce(gk_accurate_passes::double::int, 0)             as gk_accurate_passes,
        coalesce(gk_accurate_long_balls::double::int, 0)         as gk_accurate_long_balls,
        coalesce(dispossessed::double::int, 0)                   as dispossessed,
        coalesce(high_claim::double::int, 0)                     as high_claim,
        coalesce(saves_inside_box::double::int, 0)               as saves_inside_box,
        xgot::double                                             as xgot,
        start_min::double::int                                   as start_min,
        finish_min::double::int                                  as finish_min,
        coalesce(team_goals_conceded::double::int, 0)            as team_goals_conceded,
        coalesce(penalties_scored::double::int, 0)               as penalties_scored,
        coalesce(penalties_missed::double::int, 0)               as penalties_missed,
        top_speed::double                                        as top_speed,
        distance_covered::double::int                            as distance_covered,
        walking_distance::double::int                            as walking_distance,
        running_distance::double::int                            as running_distance,
        sprinting_distance::double::int                          as sprinting_distance,
        number_of_sprints::double::int                           as number_of_sprints,

        -- metadata
        _loaded_at as loaded_at

    from source

)

select * from renamed
