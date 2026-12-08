from __future__ import annotations

import os
import time
from typing import Any

import requests
from requests import Response
from requests.exceptions import RequestException
from dotenv import load_dotenv

# Resolve the repository root from this file:
# <repo>/ingestion/extract.py -> <repo>
PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
load_dotenv(os.path.join(PROJECT_ROOT, ".env"))

BASE_URL = "https://api.football-data.org/v4"
API_KEY = os.getenv("FOOTBALL_DATA_API_KEY")

# The API free tier allows 10 requests per minute.
# A 6.5-second gap is a conservative interval between successful requests.
REQUEST_INTERVAL_SECONDS = 6.5
MAX_ATTEMPTS = 4
TIMEOUT_SECONDS = 30

_last_request_time = 0.0


class FootballDataAPIError(RuntimeError):
    """Raised when Football-Data.org returns an unusable response."""


def _wait_for_rate_limit() -> None:
    """Keep requests sufficiently far apart to respect the free-tier limit."""
    global _last_request_time

    elapsed = time.monotonic() - _last_request_time
    wait_for = REQUEST_INTERVAL_SECONDS - elapsed
    if wait_for > 0:
        time.sleep(wait_for)


def _request_json(endpoint: str, params: dict[str, Any]) -> dict[str, Any]:
    """Request one endpoint and return its JSON object."""
    global _last_request_time

    if not API_KEY:
        raise ValueError(
            "FOOTBALL_DATA_API_KEY is missing. Add it to the .env file "
            "in the repository root."
        )

    url = f"{BASE_URL}/{endpoint.lstrip('/')}"
    headers = {"X-Auth-Token": API_KEY}

    for attempt in range(1, MAX_ATTEMPTS + 1):
        _wait_for_rate_limit()

        try:
            response: Response = requests.get(
                url,
                headers=headers,
                params=params,
                timeout=TIMEOUT_SECONDS,
            )
            _last_request_time = time.monotonic()

            # Rate limiting: honour Retry-After if the API supplies it.
            if response.status_code == 429:
                retry_after = response.headers.get("Retry-After")
                delay = float(retry_after) if retry_after else 60.0
                if attempt == MAX_ATTEMPTS:
                    response.raise_for_status()
                print(f"Rate limited. Waiting {delay:.1f} seconds...")
                time.sleep(delay)
                continue

            # Retry transient server errors.
            if response.status_code in (500, 502, 503, 504):
                if attempt == MAX_ATTEMPTS:
                    response.raise_for_status()
                delay = min(2 ** attempt, 30)
                print(
                    f"Server error {response.status_code}. "
                    f"Retrying in {delay} seconds..."
                )
                time.sleep(delay)
                continue

            response.raise_for_status()

            try:
                payload = response.json()
            except ValueError as exc:
                raise FootballDataAPIError(
                    f"API returned non-JSON content for {url}"
                ) from exc

            if not isinstance(payload, dict):
                raise FootballDataAPIError(
                    f"Expected a JSON object from {url}, got {type(payload).__name__}"
                )

            return payload

        except RequestException as exc:
            if attempt == MAX_ATTEMPTS:
                raise FootballDataAPIError(
                    f"Request failed after {MAX_ATTEMPTS} attempts: {url}: {exc}"
                ) from exc

            delay = min(2 ** attempt, 30)
            print(f"Request error: {exc}. Retrying in {delay} seconds...")
            time.sleep(delay)

    raise FootballDataAPIError(f"Could not retrieve {url}")


def fetch_scorers(competition_id: str, season: int) -> dict[str, Any]:
    """Fetch scorer data for one competition and season."""
    endpoint = f"competitions/{competition_id}/scorers"
    payload = _request_json(
        endpoint,
        params={"season": season, "limit": 100},
    )

    if "scorers" not in payload or not isinstance(payload["scorers"], list):
        raise FootballDataAPIError(
            f"Scorers response for {competition_id}/{season} "
            "does not contain a valid 'scorers' array."
        )

    return payload


def fetch_standings(competition_id: str, season: int) -> dict[str, Any]:
    """Fetch standings data for one competition and season."""
    endpoint = f"competitions/{competition_id}/standings"
    payload = _request_json(endpoint, params={"season": season})

    if "standings" not in payload or not isinstance(payload["standings"], list):
        raise FootballDataAPIError(
            f"Standings response for {competition_id}/{season} "
            "does not contain a valid 'standings' array."
        )

    return payload
