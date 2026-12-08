from __future__ import annotations

import os
import duckdb

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DB_PATH = os.path.join(PROJECT_ROOT, "data", "football.duckdb")

EXPECTED_COMPETITIONS = {"PL", "PD", "SA"}
EXPECTED_SEASONS = {2023, 2024}
EXPECTED_PAIRS = {
    (competition, season)
    for competition in EXPECTED_COMPETITIONS
    for season in EXPECTED_SEASONS
}


def main() -> None:
    if not os.path.exists(DB_PATH):
        raise FileNotFoundError(
            f"DuckDB file not found: {DB_PATH}. Run ingestion first."
        )

    conn = duckdb.connect(DB_PATH, read_only=True)

    try:
        for table_name in ("raw_scorers", "raw_standings"):
            rows = conn.execute(
                f"""
                SELECT competition_id, season, fetched_at,
                       json_valid(response_json::VARCHAR) AS valid_json
                FROM {table_name}
                ORDER BY competition_id, season
                """
            ).fetchall()

            actual_pairs = {(row[0], row[1]) for row in rows}
            missing = EXPECTED_PAIRS - actual_pairs
            unexpected = actual_pairs - EXPECTED_PAIRS

            print(f"\n{table_name}")
            print(f"Response rows: {len(rows)}")
            print(f"Missing pairs: {sorted(missing)}")
            print(f"Unexpected pairs: {sorted(unexpected)}")

            if missing or unexpected:
                raise AssertionError(
                    f"Coverage check failed for {table_name}"
                )

            if len(rows) != len(EXPECTED_PAIRS):
                raise AssertionError(
                    f"Expected {len(EXPECTED_PAIRS)} rows in {table_name}, "
                    f"found {len(rows)}"
                )

            if not all(row[3] for row in rows):
                raise AssertionError(
                    f"Invalid JSON found in {table_name}"
                )

        # Print scorer counts and standings row counts from JSON.
        scorer_summary = conn.execute("""
            SELECT
                competition_id,
                season,
                json_array_length(
                    json_extract(response_json, '$.scorers')
                ) AS scorer_count
            FROM raw_scorers
            ORDER BY competition_id, season
        """).fetchdf()

        print("\nScorer response counts:")
        print(scorer_summary.to_string(index=False))

        standings_summary = conn.execute("""
            SELECT
                competition_id,
                season,
                json_array_length(
                    json_extract(response_json, '$.standings')
                ) AS standings_table_count
            FROM raw_standings
            ORDER BY competition_id, season
        """).fetchdf()

        print("\nStandings table counts:")
        print(standings_summary.to_string(index=False))

        print("\nValidation passed: all expected raw response records are present.")

    finally:
        conn.close()


if __name__ == "__main__":
    main()
