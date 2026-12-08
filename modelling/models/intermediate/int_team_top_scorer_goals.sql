
SELECT
    competition_id,
    season,
    team_id,
    team_name,
    SUM(goals) AS top_10_scorer_goals,
    COUNT(*) AS top_10_scorer_count

FROM {{ ref('int_top_10_scorers') }}

GROUP BY
    competition_id,
    season,
    team_id,
    team_name
