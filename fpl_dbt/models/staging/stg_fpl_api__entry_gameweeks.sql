-- Grain: one row per entry per gameweek.
-- points are before transfer hits; bank/value converted from tenths to £m.

with source as (

    select * from {{ source('fpl_api', 'fpl_api_entry_gameweeks') }}

),

renamed as (

    select
        -- keys
        _season                                as season,
        _entry_id::int                         as entry_id,
        _gameweek                              as gameweek,

        -- points and rank
        points::double::int                    as gameweek_points,
        total_points::double::int              as total_points,
        rank::double::int                      as gameweek_rank,
        overall_rank::double::int              as overall_rank,
        points_on_bench::double::int           as points_on_bench,

        -- squad value
        bank::double / 10                      as bank,
        value::double / 10                     as squad_value,

        -- transfers and chips
        event_transfers::double::int           as transfers_made,
        event_transfers_cost::double::int      as transfer_cost,
        active_chip                            as active_chip,

        -- metadata
        _loaded_at                             as loaded_at

    from source

)

select * from renamed
