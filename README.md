# Football Team Scorer Reliance Analysis

## Overview

This project analyses how heavily football teams rely on their leading goal scorers across three European domestic leagues:

- Premier League (`PL`)
- La Liga (`PD`)
- Serie A (`SA`)

The analysis covers the 2023 and 2024 seasons (2023/24 and 2024/25).

The objective is to calculate the percentage of each team's total league goals scored by players ranked among the top 10 goal scorers in their competition and season.

The pipeline uses Python for API ingestion, DuckDB for raw data storage, and dbt for data transformation and testing.

## Business question

**What percentage of each team's total league goals was scored by players ranked in the top 10 goal scorers of their competition and season?**

The metric is calculated as:

```text
Scorer Reliance (%) =
    (Team goals scored by qualifying top-10 players
     / Team total league goals) * 100
```

Players are ranked separately for each competition and season.

**Tie-handling policy:** SQL `RANK()` is used to rank players by goals scored in descending order. All players tied at the 10th-place cutoff are included. Consequently, a competition-season can contain more than 10 qualifying players.

## Technology stack

| Technology | Purpose |
|---|---|
| Python | API extraction, ingestion orchestration and validation |
| Football-Data.org API v4 | Football scorer and standings data |
| Requests | HTTP API requests |
| python-dotenv | Environment variable management |
| DuckDB | Raw data storage and analytical database |
| dbt Core | Data transformation, testing and documentation |
| dbt-duckdb | DuckDB integration for dbt |

## Architecture

```text
Football-Data.org API v4
          |
          v
   Python ingestion
   - extract.py
   - load.py
   - main.py
   - validate_ingestion.py
          |
          v
       DuckDB
   - raw_scorers
   - raw_standings
          |
          v
       dbt staging
   - stg_scorers
   - stg_standings
          |
          v
    dbt intermediate
   - int_top_10_scorers
   - int_team_top_scorer_goals
          |
          v
       dbt mart
   - fct_team_scorer_reliance
          |
          v
     Analytical results
```

## Project structure

```text
dataleaps-assessment/
|
|-- ingestion/
|   |-- extract.py
|   |-- load.py
|   |-- main.py
|   |-- validate_ingestion.py
|   |-- __init__.py
|
|-- modelling/
|   |-- models/
|   |   |-- staging/
|   |   |   |-- sources.yml
|   |   |   |-- stg_scorers.sql
|   |   |   |-- stg_standings.sql
|   |   |
|   |   |-- intermediate/
|   |   |   |-- int_top_10_scorers.sql
|   |   |   |-- int_team_top_scorer_goals.sql
|   |   |
|   |   |-- marts/
|   |   |   |-- fct_team_scorer_reliance.sql
|   |   |   |-- fct_team_scorer_reliance.yml

|   |   |
|   |   |-- test/
|   |   |    |-- assert_scorer_reliance_valid.sql
|   |   |
|   |-- dbt_project.yml
|
|-- data/
|   |-- football.duckdb (generated locally; not committed)
|
|-- .env.example
|-- .gitignore
|-- requirements.txt
|-- check_duckdb.py
|-- README.md
```

## Data sources and scope

Data is retrieved from Football-Data.org API v4.

The pipeline processes the following competition and season combinations:

| Competition | API code | Seasons |
|---|---|---|
| Premier League | PL | 2023, 2024 |
| La Liga | PD | 2023, 2024 |
| Serie A | SA | 2023, 2024 |

For each combination, the pipeline retrieves:

1. Scorer information from the competition scorers endpoint.
2. League standings from the competition standings endpoint.

The raw API responses are stored in DuckDB in:

- `raw_scorers`
- `raw_standings`

Each raw record includes its competition, season, fetch timestamp and JSON response.

The standings transformation uses the total regular-season table.

## Data transformation

### 1. Staging

`stg_scorers`

- Extracts player and team information from the scorer JSON.
- Extracts goals, assists and appearances.
- Preserves competition and season identifiers.

`stg_standings`

- Extracts team standings.
- Selects the total regular-season standings.
- Extracts goals scored, goals conceded, points and matches played.

### 2. Intermediate

`int_top_10_scorers`

- Ranks players by goals scored.
- Partitions ranking by competition and season.
- Includes all players with `scorer_rank <= 10`.
- Uses `RANK()` so ties at the cutoff are included.

`int_team_top_scorer_goals`

- Aggregates qualifying player goals by team, competition and season.
- Calculates the number of qualifying scorers per team.

### 3. Mart

`fct_team_scorer_reliance`

Combines team goals from the standings with qualifying scorer goals.

The model calculates:

```sql
ROUND(
    100.0 * COALESCE(top_10_scorer_goals, 0)
    / NULLIF(goals_for, 0),
    2
)
```

Teams without a qualifying top-10 scorer receive zero qualifying scorer goals. `NULLIF` protects against division by zero.

## Setup and execution

### Prerequisites

- Python 3.12
- PowerShell (Windows instructions below)
- Access to Football-Data.org API v4
- A Football-Data.org API key

### 1. Clone the repository

```powershell
git clone <your-repository-url>
cd dataleaps-assessment
```

### 2. Create and activate a virtual environment

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
```

### 3. Install dependencies

```powershell
pip install -r requirements.txt
```

### 4. Configure the API key

Create a local `.env` file using the example:

```powershell
Copy-Item .env.example .env
```

Update `.env` with your own API key:

```text
FOOTBALL_DATA_API_KEY=your_actual_api_key
```

Do not commit `.env` or expose API credentials.

### 5. Run ingestion

From the project root:

```powershell
python -m ingestion.main
```

The ingestion process:

- Creates the raw DuckDB tables if they do not exist.
- Fetches scorer and standings responses for all six competition-season combinations.
- Upserts raw responses into DuckDB.
- Prints basic ingestion record counts.
- Closes the database connection.

The database is stored locally at:

```text
data/football.duckdb
```

### 6. Configure dbt

The dbt project is located in the `modelling` directory.

Create or update the dbt profile at:

`C:\Users\<your-windows-user>\.dbt\profiles.yml`

The profile name must be `modelling`, matching the `profile` setting in `dbt_project.yml`.

Example configuration:

```yaml
modelling:
  target: dev
  outputs:
    dev:
      type: duckdb
      path: path: 'C:/Users/vinit/Documents/dataleaps-assessment/data/football.duckdb'
      threads: 4

### 7. Run dbt transformations

```powershell
dbt run
```

### 8. Run data quality tests

```powershell
dbt test
```

### 9. Generate dbt documentation

```powershell
dbt docs generate
dbt docs serve
```

## Data quality and validation

The project includes dbt tests for:

- Non-null competition identifiers.
- Non-null season values.
- Non-null team identifiers and names.
- Non-null team goals.
- Non-null scorer reliance percentages.
- A custom validation test ensuring scorer goals do not exceed team goals and reliance remains between 0% and 100%.

The final validation also checks that each competition-season contains 20 teams.

## Results

The final model contains 120 team-level records: 20 teams for each of the six competition-season combinations.

### Highest scorer reliance by competition and season

| Competition | Season | Team | Qualifying scorer goals | Team goals | Reliance |
|---|---:|---|---:|---:|---:|
| La Liga | 2023 | Atlético de Madrid | 31 | 70 | 44.29% |
| La Liga | 2024 | Atlético de Madrid | 37 | 68 | 54.41% |
| Premier League | 2023 | Manchester City | 46 | 96 | 47.92% |
| Premier League | 2024 | Brentford | 38 | 66 | 57.58% |
| Serie A | 2023 | Inter Milan | 50 | 89 | 56.18% |
| Serie A | 2024 | Atalanta | 40 | 78 | 51.28% |

### Validation summary

| Validation | Result |
|---|---|
| Competition-season combinations | 6 |
| Teams per combination | 20 |
| Final team records | 120 |
| dbt models | 5 |
| dbt tests | 7 passed |
| Invalid scorer reliance records | 0 |

## Assumptions and limitations

- Seasons `2023` and `2024` represent the 2023/24 and 2024/25 football seasons.
- The top-10 ranking is calculated independently for each competition and season.
- Players tied at the 10th-place cutoff are all included.
- Scorer goals are attributed to the team associated with the player in the scorer API response.
- Team total goals are taken from the total regular-season standings table.
- The metric measures the contribution of qualifying players to a team's total goals; it is not a measure of a team's overall attacking quality.
- API availability, rate limits and data completeness may affect ingestion.

## Reproducibility and security

- Python dependencies are pinned in `requirements.txt`.
- API credentials are supplied through environment variables.
- `.env`, the local DuckDB database, virtual environment and generated dbt files are excluded from Git.
- `.env.example` is provided as a safe configuration template.

## Author

Dataleaps Data Engineering Assessment

