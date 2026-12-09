SELECT
    competition_id,
    season,
    team_id,
    COUNT(*) AS record_count
FROM fct_team_scorer_reliance
GROUP BY
    competition_id,
    season,
    team_id
HAVING COUNT(*) > 1;