-- Fails if a team with top-scorer goals has no row in the mart
-- for the same competition and season.
SELECT
    i.competition_id,
    i.season,
    i.team_id,
    i.team_name
FROM {{ ref('int_team_top_scorer_goals') }} AS i
LEFT JOIN {{ ref('fct_team_scorer_reliance') }} AS m
    ON i.competition_id = m.competition_id
    AND i.season = m.season
    AND i.team_id = m.team_id
WHERE m.team_id IS NULL