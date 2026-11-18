-- Grain: one row per match (all competitions), all 38 gameweeks including future fixtures.
-- Built on gw_fixtures: raw.gw_matches is an exact duplicate.
-- Dropped (100% null): *_tackles_won_pct and 12 tracking-data columns (distance/sprints/top speed).

with source as (

    select * from {{ source('fpl_raw', 'gw_fixtures') }}

),

renamed as (

    select
        -- keys
        _season                                                  as season,
        match_id                                                 as match_id,
        fotmob_id::double::int                                   as fotmob_id,
        gameweek::double::int                                    as gameweek,

        -- match info
        tournament                                               as tournament,
        tournament = 'prem'                                      as is_premier_league,
        kickoff_time::timestamp                                  as kickoff_time,
        match_url                                                as match_url,
        finished = 'True'                                        as is_finished,
        home_team::double::int                                   as home_team_code,
        away_team::double::int                                   as away_team_code,
        home_score::double::int                                  as home_score,
        away_score::double::int                                  as away_score,

        -- team match stats (null until finished)
        home_team_elo::double                                    as home_team_elo,
        away_team_elo::double                                    as away_team_elo,
        home_possession::double                                  as home_possession,
        away_possession::double                                  as away_possession,
        home_expected_goals_xg::double                           as home_expected_goals_xg,
        away_expected_goals_xg::double                           as away_expected_goals_xg,
        home_total_shots::double::int                            as home_total_shots,
        away_total_shots::double::int                            as away_total_shots,
        home_shots_on_target::double::int                        as home_shots_on_target,
        away_shots_on_target::double::int                        as away_shots_on_target,
        home_big_chances::double::int                            as home_big_chances,
        away_big_chances::double::int                            as away_big_chances,
        home_big_chances_missed::double::int                     as home_big_chances_missed,
        away_big_chances_missed::double::int                     as away_big_chances_missed,
        home_accurate_passes::double::int                        as home_accurate_passes,
        away_accurate_passes::double::int                        as away_accurate_passes,
        home_accurate_passes_pct::double                         as home_accurate_passes_pct,
        away_accurate_passes_pct::double                         as away_accurate_passes_pct,
        home_fouls_committed::double::int                        as home_fouls_committed,
        away_fouls_committed::double::int                        as away_fouls_committed,
        home_corners::double::int                                as home_corners,
        away_corners::double::int                                as away_corners,
        home_xg_open_play::double                                as home_xg_open_play,
        away_xg_open_play::double                                as away_xg_open_play,
        home_xg_set_play::double                                 as home_xg_set_play,
        away_xg_set_play::double                                 as away_xg_set_play,
        home_non_penalty_xg::double                              as home_non_penalty_xg,
        away_non_penalty_xg::double                              as away_non_penalty_xg,
        home_xg_on_target_xgot::double                           as home_xg_on_target_xgot,
        away_xg_on_target_xgot::double                           as away_xg_on_target_xgot,
        home_shots_off_target::double::int                       as home_shots_off_target,
        away_shots_off_target::double::int                       as away_shots_off_target,
        home_blocked_shots::double::int                          as home_blocked_shots,
        away_blocked_shots::double::int                          as away_blocked_shots,
        home_hit_woodwork::double::int                           as home_hit_woodwork,
        away_hit_woodwork::double::int                           as away_hit_woodwork,
        home_shots_inside_box::double::int                       as home_shots_inside_box,
        away_shots_inside_box::double::int                       as away_shots_inside_box,
        home_shots_outside_box::double::int                      as home_shots_outside_box,
        away_shots_outside_box::double::int                      as away_shots_outside_box,
        home_passes::double::int                                 as home_passes,
        away_passes::double::int                                 as away_passes,
        home_own_half::double::int                               as home_own_half,
        away_own_half::double::int                               as away_own_half,
        home_opposition_half::double::int                        as home_opposition_half,
        away_opposition_half::double::int                        as away_opposition_half,
        home_accurate_long_balls::double::int                    as home_accurate_long_balls,
        away_accurate_long_balls::double::int                    as away_accurate_long_balls,
        home_accurate_long_balls_pct::double                     as home_accurate_long_balls_pct,
        away_accurate_long_balls_pct::double                     as away_accurate_long_balls_pct,
        home_accurate_crosses::double::int                       as home_accurate_crosses,
        away_accurate_crosses::double::int                       as away_accurate_crosses,
        home_accurate_crosses_pct::double                        as home_accurate_crosses_pct,
        away_accurate_crosses_pct::double                        as away_accurate_crosses_pct,
        home_throws::double::int                                 as home_throws,
        away_throws::double::int                                 as away_throws,
        home_touches_in_opposition_box::double::int              as home_touches_in_opposition_box,
        away_touches_in_opposition_box::double::int              as away_touches_in_opposition_box,
        home_offsides::double::int                               as home_offsides,
        away_offsides::double::int                               as away_offsides,
        home_yellow_cards::double::int                           as home_yellow_cards,
        away_yellow_cards::double::int                           as away_yellow_cards,
        home_red_cards::double::int                              as home_red_cards,
        away_red_cards::double::int                              as away_red_cards,
        home_tackles_won::double::int                            as home_tackles_won,
        away_tackles_won::double::int                            as away_tackles_won,
        home_interceptions::double::int                          as home_interceptions,
        away_interceptions::double::int                          as away_interceptions,
        home_blocks::double::int                                 as home_blocks,
        away_blocks::double::int                                 as away_blocks,
        home_clearances::double::int                             as home_clearances,
        away_clearances::double::int                             as away_clearances,
        home_keeper_saves::double::int                           as home_keeper_saves,
        away_keeper_saves::double::int                           as away_keeper_saves,
        home_duels_won::double::int                              as home_duels_won,
        away_duels_won::double::int                              as away_duels_won,
        home_ground_duels_won::double::int                       as home_ground_duels_won,
        away_ground_duels_won::double::int                       as away_ground_duels_won,
        home_ground_duels_won_pct::double                        as home_ground_duels_won_pct,
        away_ground_duels_won_pct::double                        as away_ground_duels_won_pct,
        home_aerial_duels_won::double::int                       as home_aerial_duels_won,
        away_aerial_duels_won::double::int                       as away_aerial_duels_won,
        home_aerial_duels_won_pct::double                        as home_aerial_duels_won_pct,
        away_aerial_duels_won_pct::double                        as away_aerial_duels_won_pct,
        home_successful_dribbles::double::int                    as home_successful_dribbles,
        away_successful_dribbles::double::int                    as away_successful_dribbles,
        home_successful_dribbles_pct::double                     as home_successful_dribbles_pct,
        away_successful_dribbles_pct::double                     as away_successful_dribbles_pct,

        -- processing flags
        stats_processed = 'True'                                 as is_stats_processed,
        player_stats_processed = 'True'                          as is_player_stats_processed,
        bzzoiro_processed = 'True'                               as is_bzzoiro_processed,

        -- metadata
        _loaded_at as loaded_at

    from source

)

select * from renamed
