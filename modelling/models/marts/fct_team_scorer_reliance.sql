
WITH team_goals AS (

    SELECT
        competition_id,
        season,
        team_id,
        team_name,
        goals_for,
        CONCAT(
            competition_id, '-',
            CAST(season AS VARCHAR), '-',
            CAST(team_id AS VARCHAR)
        ) AS competition_season_team_key
    FROM {{ ref('stg_standings') }}

),

top_scorer_goals AS (

    SELECT
        competition_id,
        season,
        team_id,
        team_name,
        top_10_scorer_goals,
        top_10_scorer_count
    FROM {{ ref('int_team_top_scorer_goals') }}

)

SELECT
    t.competition_id,
    t.season,
    t.team_id,
    t.team_name,
    t.competition_season_team_key,
    t.goals_for,
    COALESCE(s.top_10_scorer_goals, 0) AS top_10_scorer_goals,
    COALESCE(s.top_10_scorer_count, 0) AS top_10_scorer_count,

    ROUND(
        100.0 * COALESCE(s.top_10_scorer_goals, 0)
        / NULLIF(t.goals_for, 0),
        2
    ) AS scorer_reliance_percentage

FROM team_goals t

LEFT JOIN top_scorer_goals s
    ON t.competition_id = s.competition_id
    AND t.season = s.season
    AND t.team_id = s.team_id
