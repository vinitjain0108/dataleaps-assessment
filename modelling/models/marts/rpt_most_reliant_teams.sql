
WITH ranked_teams AS (

    SELECT
        competition_id,
        season,
        team_id,
        team_name,
        goals_for,
        top_10_scorer_goals,
        top_10_scorer_count,
        scorer_reliance_percentage,

        RANK() OVER (
            PARTITION BY competition_id, season
            ORDER BY scorer_reliance_percentage DESC
        ) AS reliance_rank

    FROM {{ ref('fct_team_scorer_reliance') }}

)

SELECT
    competition_id,
    season,
    reliance_rank,
    team_id,
    team_name,
    goals_for,
    top_10_scorer_goals,
    top_10_scorer_count,
    scorer_reliance_percentage

FROM ranked_teams
