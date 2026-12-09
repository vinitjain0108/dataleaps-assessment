-- Definition: one row per competition represented in the assessment data.
-- Both input sets are unioned so the dimension covers all fact populations.
select distinct
    competition_id
from (
    select competition_id
    from {{ ref('int_player_season_scoring') }}
    where competition_id is not null
 
    union
 
    select competition_id
    from {{ ref('int_team_season_performance') }}
    where competition_id is not null
) competitions
