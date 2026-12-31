-- Grain: one row per automatic substitution per entry per gameweek.

with source as (

    select * from {{ source('fpl_api', 'fpl_api_entry_auto_subs') }}

),

renamed as (

    select
        -- keys
        _season                                as season,
        _entry_id::int                         as entry_id,
        _gameweek                              as gameweek,

        -- attributes
        element_in::double::int                as player_id_in,
        element_out::double::int               as player_id_out,

        -- metadata
        _loaded_at                             as loaded_at

    from source

)

select * from renamed
