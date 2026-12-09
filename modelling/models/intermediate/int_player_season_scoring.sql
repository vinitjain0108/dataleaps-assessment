-- Model: int_player_season_scoring
-- Definition: Standardises player scoring records for downstream player facts and scorer ranking.
-- Grain: One row per player + team + competition + season in the scorer response.
-- Input: stg_scorers.

SELECT
    competition_id,
    season,
    fetched_at,
    player_id,
    player_name,
    team_id,
    team_name,
    goals,
    assists,
    played_matches
FROM {{ ref('stg_scorers') }}
