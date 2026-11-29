-- Grain: one row per player per gameweek (FPL scoring data: points, price, ownership).
-- FPL points are per gameweek, not per match: double gameweeks cannot be split by match.

with source as (

    select * from {{ source('fpl_raw', 'gw_player_gameweek_stats') }}

),

renamed as (

    select
        -- keys
        _season                                                  as season,
        id::double::int                                          as player_id,
        _gameweek                                                as gameweek,

        -- availability
        status                                                   as status,
        news                                                     as news,
        chance_of_playing_next_round::double::int                as chance_of_playing_next_round,

        -- price and ownership
        now_cost::double                                         as price,
        cost_change_event::double / 10                           as price_change_event,
        selected_by_percent::double                              as selected_by_percent,
        transfers_in_event::double::int                          as transfers_in_event,
        transfers_out_event::double::int                         as transfers_out_event,

        -- FPL scoring
        coalesce(total_points::double::int, 0)                   as gameweek_points,
        coalesce(bonus::double::int, 0)                          as bonus,
        coalesce(bps::double::int, 0)                            as bps,
        coalesce(minutes::double::int, 0)                        as fpl_minutes,
        coalesce(starts::double::int, 0)                         as fpl_starts,
        coalesce(goals_scored::double::int, 0)                   as fpl_goals,
        coalesce(assists::double::int, 0)                        as fpl_assists,
        coalesce(clean_sheets::double::int, 0)                   as clean_sheets,
        coalesce(goals_conceded::double::int, 0)                 as fpl_goals_conceded,
        coalesce(own_goals::double::int, 0)                      as own_goals,
        coalesce(penalties_saved::double::int, 0)                as penalties_saved,
        coalesce(yellow_cards::double::int, 0)                   as yellow_cards,
        coalesce(red_cards::double::int, 0)                      as red_cards,
        coalesce(saves::double::int, 0)                          as fpl_saves,
        coalesce(defensive_contribution::double::int, 0)         as defensive_contribution,
        expected_goals::double                                   as fpl_xg,
        expected_assists::double                                 as fpl_xa,
        expected_goal_involvements::double                       as fpl_xgi,
        expected_goals_conceded::double                          as fpl_xgc,
        ict_index::double                                        as ict_index,
        ep_next::double                                          as ep_next,

        -- metadata
        _loaded_at                                               as loaded_at

    from source

)

select * from renamed
