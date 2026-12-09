-- Definition: one row per player observed in the scorer data.
-- Scope: this is not a complete competition roster.
select
    player_id,
    min(player_name) as player_name
from {{ ref('int_player_season_scoring') }}
where player_id is not null
group by player_id
