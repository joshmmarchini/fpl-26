-- Grain: one row per player, current state.

with source as (

    select * from {{ source('fpl_raw', 'season_players') }}

),

renamed as (

    select
        -- keys
        _season                                as season,
        player_id::double::int                 as player_id,
        player_code::double::int               as player_code,

        -- attributes
        first_name                             as first_name,
        second_name                            as second_name,
        web_name                               as web_name,
        team_code::double::int                 as team_code,
        position                               as position,

        -- metadata
        _loaded_at                             as loaded_at

    from source

)

select * from renamed
