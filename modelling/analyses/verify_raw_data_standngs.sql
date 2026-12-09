SELECT
    competition_id,
    season,
    fetched_at
FROM raw_standings
ORDER BY competition_id, season;