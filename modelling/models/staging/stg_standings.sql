-- Model: stg_standings
-- Definition: One row per team in the TOTAL / REGULAR_SEASON standings table for each competition and season.
-- Grain: competition_id + season + team_id.
-- Purpose: Extract typed league-position and team-performance attributes from raw standings JSON.

WITH source AS (

    SELECT
        competition_id,
        season,
        fetched_at,
        response_json
    FROM {{ source('football_raw', 'raw_standings') }}

),

standings AS (

    SELECT
        source.competition_id,
        source.season,
        source.fetched_at,

        json_extract_string(standing.value, '$.type')
            AS table_type,

        json_extract_string(standing.value, '$.stage')
            AS stage,

        CAST(json_extract_string(team_row.value, '$.position') AS INTEGER)
            AS position,

        CAST(json_extract_string(team_row.value, '$.team.id') AS INTEGER)
            AS team_id,

        CONCAT(
            source.competition_id, '-',
            CAST(source.season AS VARCHAR), '-',
            json_extract_string(team_row.value, '$.team.id')
        ) AS competition_season_team_key,

        json_extract_string(team_row.value, '$.team.name')
            AS team_name,

        CAST(json_extract_string(team_row.value, '$.playedGames') AS INTEGER)
            AS played_games,

        CAST(json_extract_string(team_row.value, '$.won') AS INTEGER)
            AS wins,

        CAST(json_extract_string(team_row.value, '$.draw') AS INTEGER)
            AS draws,

        CAST(json_extract_string(team_row.value, '$.lost') AS INTEGER)
            AS losses,

        CAST(json_extract_string(team_row.value, '$.points') AS INTEGER)
            AS points,

        CAST(json_extract_string(team_row.value, '$.goalsFor') AS INTEGER)
            AS goals_for,

        CAST(json_extract_string(team_row.value, '$.goalsAgainst') AS INTEGER)
            AS goals_against,

        CAST(json_extract_string(team_row.value, '$.goalDifference') AS INTEGER)
            AS goal_difference

    FROM source

    CROSS JOIN LATERAL
        json_each(source.response_json, '$.standings') AS standing

    CROSS JOIN LATERAL
        json_each(standing.value, '$.table') AS team_row

    WHERE
        json_extract_string(standing.value, '$.type') = 'TOTAL'
        AND json_extract_string(standing.value, '$.stage') = 'REGULAR_SEASON'

)

SELECT *
FROM standings
