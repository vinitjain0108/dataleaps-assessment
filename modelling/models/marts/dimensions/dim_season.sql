-- Definition: one row per season start year represented in the assessment data.
-- Keep the source season value; do not convert it to a different calendar-year convention.
select distinct
    season
from (
    select season
    from {{ ref('int_player_season_scoring') }}
    where season is not null
 
    union
 
    select season
    from {{ ref('int_team_season_performance') }}
    where season is not null
) seasons
