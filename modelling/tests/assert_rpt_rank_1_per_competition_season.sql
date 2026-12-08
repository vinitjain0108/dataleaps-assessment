-- Fails if any expected competition/season has no rank-1 team,
-- or if the model contains a rank below 1.
WITH expected AS (

    SELECT
        c.competition_id,
        s.season
    FROM (VALUES ('PL'), ('PD'), ('SA')) AS c(competition_id)
    CROSS JOIN (VALUES (2023), (2024)) AS s(season)

),

top_ranked AS (

    SELECT
        competition_id,
        season,
        COUNT(*) AS rank_1_count
    FROM {{ ref('rpt_most_reliant_teams') }}
    WHERE reliance_rank = 1
    GROUP BY
        competition_id,
        season

)

SELECT
    e.competition_id,
    e.season,
    COALESCE(t.rank_1_count, 0) AS rank_1_count
FROM expected AS e
LEFT JOIN top_ranked AS t
    ON e.competition_id = t.competition_id
    AND e.season = t.season
WHERE COALESCE(t.rank_1_count, 0) < 1

UNION ALL

SELECT
    competition_id,
    season,
    reliance_rank
FROM {{ ref('rpt_most_reliant_teams') }}
WHERE reliance_rank < 1