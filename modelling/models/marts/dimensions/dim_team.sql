-- Definition: one conformed row per team appearing in scorer or standings data.
-- Natural key: team_id. Names are descriptive attributes, not historical versions.
with team_names as (
    select team_id, team_name
    from {{ ref('int_player_season_scoring') }}
    where team_id is not null
 
    union all
 
    select team_id, team_name
    from {{ ref('int_team_season_performance') }}
    where team_id is not null
)
select
    team_id,
    min(team_name) as team_name
from team_names
group by team_id
