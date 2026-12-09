-- Definition: player scoring measures at player-team-competition-season grain.
-- A player can have multiple rows across teams, competitions or seasons.
select
    player_id,
    team_id,
    competition_id,
    season,
    player_name,
    team_name,
    goals,
    assists,
    played_matches
from {{ ref('int_player_season_scoring') }}
