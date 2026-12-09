-- Definition: team standings measures at team-competition-season grain.

SELECT
    team_id,
    competition_id,
    season,
    team_name,
    position,
    played_games,
    wins,
    draws,
    losses,
    points,
    goals_for,
    goals_against,
    goal_difference
FROM {{ ref('int_team_season_performance') }}