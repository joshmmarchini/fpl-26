-- Grain: one row per team, current state.
-- Dropped: strength, elo, fotmob_name (100% null); strength_attack_*/strength_defence_* (constant 0).

with source as (

    select * from {{ source('fpl_raw', 'season_teams') }}

),

renamed as (

    select
        -- keys
        _season                                as season,
        id::double::int                        as team_id,
        code::double::int                      as team_code,
        pulse_id::double::int                  as pulse_id,

        -- attributes
        name                                   as team_name,
        short_name                             as team_short_name,
        strength_overall_home::double::int     as strength_overall_home,
        strength_overall_away::double::int     as strength_overall_away,

        -- metadata
        _loaded_at                             as loaded_at

    from source

)

select * from renamed
