-- Grain: one row per player, current state (latest gw snapshot in season_playerstats).
-- The source holds one row per player per gw; only the latest is kept.

with source as (

    select * from {{ source('fpl_raw', 'season_playerstats') }}
    qualify row_number() over (partition by _season, id order by gw::double desc) = 1

),

renamed as (

    select
        -- keys
        _season                                                  as season,
        id::double::int                                          as player_id,
        gw::double::int                                          as as_of_gameweek,

        -- availability
        status                                                   as status,
        news                                                     as news,
        chance_of_playing_next_round::double::int                as chance_of_playing_next_round,

        -- price and ownership
        now_cost::double                                         as price,
        cost_change_start::double / 10                           as price_change_start,
        selected_by_percent::double                              as selected_by_percent,

        -- season performance
        coalesce(total_points::double::int, 0)                   as total_points,
        points_per_game::double                                  as points_per_game,
        form::double                                             as form,
        value_season::double                                     as value_season,
        coalesce(minutes::double::int, 0)                        as minutes,
        coalesce(starts::double::int, 0)                         as starts,
        expected_goal_involvements::double                       as xgi,
        ep_next::double                                          as ep_next,

        -- set pieces
        penalties_order::double::int                             as penalties_order,
        direct_freekicks_order::double::int                      as direct_freekicks_order,
        corners_and_indirect_freekicks_order::double::int        as corners_order,

        -- metadata
        _loaded_at                                               as loaded_at

    from source

)

select * from renamed
