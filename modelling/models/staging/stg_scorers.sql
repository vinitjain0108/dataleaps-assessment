-- Model: stg_scorers
-- Definition: One row per player returned by the scorers endpoint for each competition and season.
-- Grain: competition_id + season + player_id.
-- Purpose: Extract typed player, team and scoring attributes from raw JSON.

WITH source AS (

    SELECT
        competition_id,
        season,
        fetched_at,
        response_json
    FROM {{ source('football_raw', 'raw_scorers') }}

),

scorers AS (

    SELECT
        source.competition_id,
        source.season,
        source.fetched_at,

        CAST(json_extract_string(scorer.value, '$.player.id') AS INTEGER)
            AS player_id,

        json_extract_string(scorer.value, '$.player.name')
            AS player_name,

        CAST(json_extract_string(scorer.value, '$.team.id') AS INTEGER)
            AS team_id,

        json_extract_string(scorer.value, '$.team.name')
            AS team_name,

        CAST(json_extract_string(scorer.value, '$.goals') AS INTEGER)
            AS goals,

        CAST(json_extract_string(scorer.value, '$.assists') AS INTEGER)
            AS assists,

        CAST(json_extract_string(scorer.value, '$.playedMatches') AS INTEGER)
            AS played_matches

    FROM source

    CROSS JOIN LATERAL
        json_each(source.response_json, '$.scorers') AS scorer

)

SELECT *
FROM scorers