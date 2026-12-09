-- Model: int_ranked_competition_scorers
-- Definition: Ranks players within each competition-season and keeps everyone ranked 10th or higher.
-- Grain: One row per qualifying player + team + competition + season.
-- Input: int_player_season_scoring.
-- Rule: RANK() includes all players tied at the 10th-place cutoff.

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

    FROM {{ ref('int_player_season_scoring') }}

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
