SELECT
    team_name,
    competition_id,
    season,
    goals_for,
    top_10_scorer_goals,
    scorer_reliance_percentage,

    ROUND(
        100.0 * top_10_scorer_goals
        / NULLIF(goals_for, 0),
        2
    ) AS manually_calculated_percentage

FROM fct_team_scorer_reliance
ORDER BY scorer_reliance_percentage DESC;