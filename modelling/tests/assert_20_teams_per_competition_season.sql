-- Fails if any expected competition/season does not have exactly 20 teams,
-- including combinations that are missing from the mart entirely.
WITH expected AS (

    SELECT
        c.competition_id,
        s.season
    FROM (VALUES ('PL'), ('PD'), ('SA')) AS c(competition_id)
    CROSS JOIN (VALUES (2023), (2024)) AS s(season)

),

actual AS (

    SELECT
        competition_id,
        season,
        COUNT(DISTINCT team_id) AS team_count
    FROM {{ ref('fct_team_scorer_reliance') }}
    GROUP BY
        competition_id,
        season

)

SELECT
    e.competition_id,
    e.season,
    COALESCE(a.team_count, 0) AS team_count
FROM expected AS e
LEFT JOIN actual AS a
    ON e.competition_id = a.competition_id
    AND e.season = a.season
WHERE COALESCE(a.team_count, 0) <> 20