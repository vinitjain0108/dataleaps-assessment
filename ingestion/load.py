from __future__ import annotations

import json
import os
from datetime import datetime, timezone
from typing import Any

import duckdb

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = os.path.join(PROJECT_ROOT, "data")
DB_PATH = os.path.join(DATA_DIR, "football.duckdb")


def get_connection() -> duckdb.DuckDBPyConnection:
    """Open the project's DuckDB database, creating the file if needed."""
    os.makedirs(DATA_DIR, exist_ok=True)
    return duckdb.connect(DB_PATH)


def create_raw_tables(conn: duckdb.DuckDBPyConnection) -> None:
    """Create raw source tables if they do not already exist."""
    conn.execute("""
        CREATE TABLE IF NOT EXISTS raw_scorers (
            competition_id VARCHAR NOT NULL,
            season INTEGER NOT NULL,
            fetched_at TIMESTAMPTZ NOT NULL,
            response_json JSON NOT NULL,
            PRIMARY KEY (competition_id, season)
        )
    """)

    conn.execute("""
        CREATE TABLE IF NOT EXISTS raw_standings (
            competition_id VARCHAR NOT NULL,
            season INTEGER NOT NULL,
            fetched_at TIMESTAMPTZ NOT NULL,
            response_json JSON NOT NULL,
            PRIMARY KEY (competition_id, season)
        )
    """)


def upsert_raw_response(
    conn: duckdb.DuckDBPyConnection,
    table_name: str,
    competition_id: str,
    season: int,
    payload: dict[str, Any],
) -> None:
    """
    Replace the stored response for a competition/season.

    table_name is restricted to the two known raw tables to avoid
    interpolating arbitrary SQL identifiers.
    """
    allowed_tables = {"raw_scorers", "raw_standings"}
    if table_name not in allowed_tables:
        raise ValueError(f"Unsupported raw table: {table_name}")

    fetched_at = datetime.now(timezone.utc)
    response_text = json.dumps(payload, ensure_ascii=False)

    conn.execute("BEGIN TRANSACTION")
    try:
        conn.execute(
            f"DELETE FROM {table_name} "
            "WHERE competition_id = ? AND season = ?",
            [competition_id, season],
        )
        conn.execute(
            f"""
            INSERT INTO {table_name}
                (competition_id, season, fetched_at, response_json)
            VALUES (?, ?, ?, CAST(? AS JSON))
            """,
            [competition_id, season, fetched_at, response_text],
        )
        conn.execute("COMMIT")
    except Exception:
        conn.execute("ROLLBACK")
        raise


def count_scorers(payload: dict[str, Any]) -> int:
    """Return the number of scorer objects in an API response."""
    return len(payload.get("scorers", []))


def count_standing_rows(payload: dict[str, Any]) -> int:
    """Count rows across the returned standings tables."""
    return sum(
        len(standing.get("table", []))
        for standing in payload.get("standings", [])
    )
