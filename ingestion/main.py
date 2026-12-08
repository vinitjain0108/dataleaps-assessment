from __future__ import annotations

from .extract import fetch_scorers, fetch_standings
from .load import (
    create_raw_tables,
    get_connection,
    upsert_raw_response,
    count_scorers,
    count_standing_rows,
)


COMPETITIONS = ["PL", "PD", "SA"]
SEASONS = [2023, 2024]


def main() -> None:
    conn = get_connection()

    try:
        create_raw_tables(conn)

        for competition_id in COMPETITIONS:
            for season in SEASONS:
                print(f"\nProcessing {competition_id} — season {season}")

                # Extract
                scorers_payload = fetch_scorers(competition_id, season)
                standings_payload = fetch_standings(competition_id, season)

                # Load
                upsert_raw_response(
                    conn,
                    "raw_scorers",
                    competition_id,
                    season,
                    scorers_payload,
                )
                upsert_raw_response(
                    conn,
                    "raw_standings",
                    competition_id,
                    season,
                    standings_payload,
                )

                # Basic extraction metrics for the run log
                print(
                    f"Loaded {count_scorers(scorers_payload)} scorer records "
                    f"and {count_standing_rows(standings_payload)} standings rows."
                )

        print("\nIngestion completed successfully.")
        print("DuckDB file: data/football.duckdb")

    finally:
        conn.close()


if __name__ == "__main__":
    main()
