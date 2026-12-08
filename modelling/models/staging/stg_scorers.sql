
WITH source AS (

    SELECT *
    FROM {{ source('football_raw', 'raw_scorers') }}

),

scorers AS (

    SELECT
        source.competition_id,
        source.season,
        source.fetched_at,

        CAST(
            json_extract_string(scorer.value, '$.player.id')
            AS INTEGER
        ) AS player_id,

        json_extract_string(
            scorer.value, '$.player.name'
        ) AS player_name,

        CAST(
            json_extract_string(scorer.value, '$.team.id')
            AS INTEGER
        ) AS team_id,

        json_extract_string(
            scorer.value, '$.team.name'
        ) AS team_name,

        CAST(
            json_extract_string(scorer.value, '$.goals')
            AS INTEGER
        ) AS goals,

        CAST(
            json_extract_string(scorer.value, '$.assists')
            AS INTEGER
        ) AS assists,

        CAST(
            json_extract_string(scorer.value, '$.playedMatches')
            AS INTEGER
        ) AS played_matches

    FROM source

    CROSS JOIN LATERAL
        json_each(source.response_json, '$.scorers') AS scorer

)

SELECT *
FROM scorers
