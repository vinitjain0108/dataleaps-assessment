
WITH ranked_scorers AS (

    SELECT
        competition_id,
        season,
        player_id,
        player_name,
        team_id,
        team_name,
        goals,
        assists,
        played_matches,

        RANK() OVER (
            PARTITION BY competition_id, season
            ORDER BY goals DESC
        ) AS scorer_rank

    FROM {{ ref('stg_scorers') }}

)

SELECT
    competition_id,
    season,
    scorer_rank,
    player_id,
    player_name,
    team_id,
    team_name,
    goals,
    assists,
    played_matches

FROM ranked_scorers
WHERE scorer_rank <= 10
