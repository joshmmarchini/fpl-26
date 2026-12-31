-- Grain: one row per entry per gameweek per squad slot (15 per gameweek).
-- Positions/multipliers already reflect automatic subs (see source description).

with source as (

    select * from {{ source('fpl_api', 'fpl_api_entry_picks') }}

),

renamed as (

    select
        -- keys
        _season                                as season,
        _entry_id::int                         as entry_id,
        _gameweek                              as gameweek,
        element::double::int                   as player_id,

        -- attributes
        position::double::int                  as pick_position,
        multiplier::double::int                as multiplier,
        is_captain = 'True'                    as is_captain,
        is_vice_captain = 'True'               as is_vice_captain,
        element_type::double::int              as element_type,

        -- metadata
        _loaded_at                             as loaded_at

    from source

)

select * from renamed
