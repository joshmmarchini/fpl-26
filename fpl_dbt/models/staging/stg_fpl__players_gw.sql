-- Grain: one row per player per snapshot gameweek (team and position at that gameweek), all 38 gameweeks.
-- GW folders after the latest played gameweek are copies of it; int_fpl__players_gw removes them.

with source as (

    select * from {{ source('fpl_raw', 'gw_players') }}

),

renamed as (

    select
        -- keys
        _season                                as season,
        player_id::double::int                 as player_id,
        player_code::double::int               as player_code,
        _gameweek                              as gameweek,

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
