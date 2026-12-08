import duckdb

conn = duckdb.connect("data/football.duckdb", read_only=True)

try:
    print("--- Tables ---")
    print(conn.execute("SHOW TABLES").fetchdf())

    print("\n--- raw_scorers metadata ---")
    print(conn.execute("""
        SELECT competition_id, season, fetched_at
        FROM raw_scorers
        ORDER BY competition_id, season
    """).fetchdf())

    print("\n--- Scorer count per competition/season ---")
    print(conn.execute("""
        SELECT competition_id, season,
               json_array_length(json_extract(response_json, '$.scorers')) AS scorer_count
        FROM raw_scorers
        ORDER BY competition_id, season
    """).fetchdf())
finally:
    conn.close()