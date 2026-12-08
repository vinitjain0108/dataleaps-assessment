
SELECT *
FROM {{ ref('fct_team_scorer_reliance') }}
WHERE
    top_10_scorer_goals > goals_for
    OR scorer_reliance_percentage < 0
    OR scorer_reliance_percentage > 100
