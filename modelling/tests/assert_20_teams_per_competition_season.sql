
SELECT
    competition_id,
    season,
    COUNT(DISTINCT team_id) AS team_count
FROM {{ ref('fct_team_scorer_reliance') }}
GROUP BY
    competition_id,
    season
HAVING COUNT(DISTINCT team_id) != 20
