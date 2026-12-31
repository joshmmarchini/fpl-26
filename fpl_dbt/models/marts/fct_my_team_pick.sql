-- Grain: one row per FPL entry per gameweek per player in the squad (15 per gameweek).
-- pick_position / multiplier come from the API after automatic subs, so is_starter is the
-- final XI and points_scored is what the player actually contributed to the entry's score.
-- Player points come from Core-Insights, which can lag the API: left join, null until loaded.

with picks as (

    select * from {{ ref('stg_fpl_api__entry_picks') }}

),

entry_gameweeks as (

    select * from {{ ref('stg_fpl_api__entry_gameweeks') }}

),

auto_subs as (

    select * from {{ ref('stg_fpl_api__entry_auto_subs') }}

),

players as (

    select * from {{ ref('dim_player') }}

),

player_gameweeks as (

    select * from {{ ref('int_fpl__player_gameweeks') }}

),

joined as (

    select
        picks.season,
        picks.entry_id,
        picks.gameweek,
        picks.player_id,
        players.web_name,
        players.position,
        players.team_short_name,

        -- selection
        picks.pick_position,
        picks.pick_position <= 11                                    as is_starter,
        picks.pick_position > 11                                     as is_bench,
        sub_in.player_id_in is not null                              as was_auto_subbed_in,
        sub_out.player_id_out is not null                            as was_auto_subbed_out,
        -- the XI picked before the deadline, undoing automatic subs
        (picks.pick_position <= 11 and sub_in.player_id_in is null)
            or sub_out.player_id_out is not null                     as was_selected_starter,
        picks.is_captain,
        picks.is_vice_captain,
        picks.multiplier,
        entry_gameweeks.active_chip,

        -- points
        player_gameweeks.gameweek_points                             as player_gameweek_points,
        player_gameweeks.gameweek_points * picks.multiplier          as points_scored,
        player_gameweeks.price                                       as price_that_gameweek

    from picks
    left join entry_gameweeks
        on  entry_gameweeks.season   = picks.season
        and entry_gameweeks.entry_id = picks.entry_id
        and entry_gameweeks.gameweek = picks.gameweek
    left join auto_subs as sub_in
        on  sub_in.season       = picks.season
        and sub_in.entry_id     = picks.entry_id
        and sub_in.gameweek     = picks.gameweek
        and sub_in.player_id_in = picks.player_id
    left join auto_subs as sub_out
        on  sub_out.season        = picks.season
        and sub_out.entry_id      = picks.entry_id
        and sub_out.gameweek      = picks.gameweek
        and sub_out.player_id_out = picks.player_id
    left join players
        on  players.season    = picks.season
        and players.player_id = picks.player_id
    left join player_gameweeks
        on  player_gameweeks.season    = picks.season
        and player_gameweeks.player_id = picks.player_id
        and player_gameweeks.gameweek  = picks.gameweek

)

select * from joined
