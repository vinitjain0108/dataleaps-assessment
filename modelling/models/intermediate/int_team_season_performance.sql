-- Model: int_team_season_performance
-- Definition: Prepares team standings measures for downstream team-season and scorer-reliance facts.
-- Grain: One row per team + competition + season in TOTAL / REGULAR_SEASON.
-- Input: stg_standings.

SELECT
    competition_id,
    season,
    fetched_at,
    team_id,
    team_name,
    competition_season_team_key,
    position,
    played_games,
    wins,
    draws,
    losses,
    points,
    goals_for,
    goals_against,
    goal_difference
FROM {{ ref('stg_standings') }}
