-- Model: int_team_top_scorer_contributions
-- Definition: Aggregates goals and counts qualifying top-10 scorers by team, competition and season.
-- Grain: One row per team + competition + season represented among qualifying scorers.
-- Input: int_ranked_competition_scorers.

SELECT
    competition_id,
    season,
    team_id,
    team_name,
    SUM(goals) AS top_10_scorer_goals,
    COUNT(*) AS top_10_scorer_count
FROM {{ ref('int_ranked_competition_scorers') }}
GROUP BY
    competition_id,
    season,
    team_id,
    team_name
