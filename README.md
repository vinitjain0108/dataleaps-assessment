# Football Scorer Reliance Analysis

Which teams are most reliant on their top scorers?

This project answers that question for **La Liga (`PD`)**, **Premier League (`PL`)** and **Serie A (`SA`)** across the **2023** and **2024** seasons (2023/24 and 2024/25), using the [Football-Data.org API v4](https://www.football-data.org/documentation/quickstart).

- **Ingestion:** Python (`requests`) loads raw API responses into DuckDB.
- **Transformation:** dbt (`dbt-duckdb`) parses, models, ranks and tests the data.

## Definitions

- **Top scorers:** the top 10 goal scorers of each competition in each season. Ranking is done per competition and season.
- **Reliance:** the percentage of a team's total league goals scored by its top scorers.

```text
scorer_reliance_percentage = 100 * goals scored by the team's top-10 scorers / team total league goals
```

**Tie handling:** players are ranked with SQL `RANK()` on goals, so everyone tied at the 10th-place cutoff is included. A competition-season can therefore have more than 10 qualifying players (for example, the Premier League has 11 in both seasons).

## Architecture

```text
Football-Data.org API v4
        |
        v
Python ingestion (ingestion/)        -> raw JSON, one row per competition/season
        |
        v
DuckDB  (data/football.duckdb)       -> raw_scorers, raw_standings
        |
        v
dbt staging       stg_scorers, stg_standings
dbt intermediate  int_top_10_scorers, int_team_top_scorer_goals
dbt marts         fct_team_scorer_reliance  -> one row per team / competition / season
                  rpt_most_reliant_teams    -> teams ranked by reliance within each competition/season
```

Raw responses are stored unparsed (one JSON document per competition and season), so models can be changed and re-run without calling the API again.

## Project structure

```text
.
├── ingestion/
│   ├── extract.py              # API client: auth, rate limiting, retries
│   ├── load.py                 # DuckDB connection, raw tables, idempotent upsert
│   ├── main.py                 # Entry point: fetch + load all 6 combinations
│   └── validate_ingestion.py   # Coverage / JSON validity check on raw tables
├── modelling/                  # dbt project
│   ├── models/
│   │   ├── staging/            # sources.yml, stg_scorers, stg_standings
│   │   ├── intermediate/       # int_top_10_scorers, int_team_top_scorer_goals
│   │   └── marts/              # fct_team_scorer_reliance (+ .yml), rpt_most_reliant_teams (+ .yml)
│   ├── tests/                  # singular tests, see "Data quality tests"
│   ├── profiles.yml            # DuckDB profile (path: ../data/football.duckdb)
│   └── dbt_project.yml
├── data/                       # football.duckdb is created here (not committed)
├── .env.example
├── requirements.txt
└── README.md
```

## Prerequisites

- Python 3.12
- A free API key from [football-data.org](https://www.football-data.org/client/register). The free tier allows 10 requests per minute.

## How to run

All commands are run from the repository root unless stated otherwise.

### 1. Create a virtual environment and install dependencies

macOS / Linux:

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

Windows (PowerShell):

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

### 2. Configure the API key

macOS / Linux:

```bash
cp .env.example .env
```

Windows (PowerShell):

```powershell
Copy-Item .env.example .env
```

Edit `.env` and set your key:

```text
FOOTBALL_DATA_API_KEY=your_api_key_here
```

`.env` is gitignored. Never commit it.

### 3. Ingest the data

```bash
python -m ingestion.main
```

This creates `data/football.duckdb` and, for each of the 6 competition/season combinations, fetches the scorers and standings endpoints (12 requests in total) and stores the raw JSON in `raw_scorers` and `raw_standings`.

- Requests are spaced 6.5 seconds apart to respect the rate limit, so expect roughly 1.5 minutes.
- Failed requests are retried with backoff, and HTTP 429 responses honour `Retry-After`.
- Re-running is safe: each competition/season row is replaced inside a transaction.

Optionally check that all expected raw records are present:

```bash
python -m ingestion.validate_ingestion
```

### 4. Run the dbt models and tests

The dbt project uses the `profiles.yml` inside `modelling/`, which points at `../data/football.duckdb`. Run dbt **from the `modelling` directory** so that relative path resolves correctly:

```bash
cd modelling
dbt run  --profiles-dir .
dbt test --profiles-dir .
```

To browse the generated documentation and lineage graph:

```bash
dbt docs generate --profiles-dir .
dbt docs serve    --profiles-dir .
```

### 5. Look at the result

Back in the repository root, show the most reliant team in each competition and season:

```bash
python -c "
import duckdb
con = duckdb.connect('data/football.duckdb', read_only=True)
print(con.sql('''
    SELECT competition_id, season, team_name, goals_for,
           top_10_scorer_goals, scorer_reliance_percentage
    FROM rpt_most_reliant_teams
    WHERE reliance_rank = 1
    ORDER BY competition_id, season
''').df().to_string(index=False))
"
```

To see the ten most reliant team-seasons across all competitions, query `fct_team_scorer_reliance` and order by `scorer_reliance_percentage DESC LIMIT 10`.

## Data models

| Model | Layer | Description |
|---|---|---|
| `stg_scorers` | staging | One row per scorer per competition/season, parsed from the raw JSON (player, team, goals, assists, matches). |
| `stg_standings` | staging | One row per team per competition/season from the `TOTAL` / `REGULAR_SEASON` table (goals for/against, points, played). Adds `competition_season_team_key` (`<competition>-<season>-<team_id>`). |
| `int_top_10_scorers` | intermediate | Ranks players by goals per competition/season with `RANK()` and keeps `scorer_rank <= 10`. |
| `int_team_top_scorer_goals` | intermediate | Sums qualifying scorers' goals and counts them per team, competition and season. |
| `fct_team_scorer_reliance` | mart | Joins team goals (standings) to top-scorer goals and computes `scorer_reliance_percentage`. Teams with no qualifying scorer get 0. One row per team, competition and season (120 rows). Takes `competition_season_team_key` from staging. |
| `rpt_most_reliant_teams` | mart | Ranks all teams by `scorer_reliance_percentage` within each competition/season (`reliance_rank`). Ties share a rank. Filter to `reliance_rank = 1` for the most reliant team in each. |

Division by zero is guarded with `NULLIF`.

## Data quality tests

`dbt test` runs 19 tests, all passing:

**`fct_team_scorer_reliance` (8, defined in the model's `.yml`)**

- `not_null` on `competition_id`, `season`, `team_id`, `team_name`, `goals_for`, `scorer_reliance_percentage` and `competition_season_team_key`.
- `unique` on `competition_season_team_key`, so there is exactly one row per team, competition and season.

**`rpt_most_reliant_teams` (7, defined in the model's `.yml`)**

- `not_null` on `competition_id`, `season`, `reliance_rank`, `team_id` and `scorer_reliance_percentage`.
- `accepted_values` on `competition_id` (`PL`, `PD`, `SA`) and `season` (`2023`, `2024`).

**Singular tests (4, in `modelling/tests/`)**

| Test | Fails when |
|---|---|
| `assert_20_teams_per_competition_season` | any of the six expected competition/season combinations does not have exactly 20 teams in the mart, including a combination that is missing entirely |
| `assert_scorer_reliance_valid` | a team's top-scorer goals exceed its total goals, or reliance falls outside 0-100% |
| `assert_top_scorer_teams_in_mart` | a team with top-scorer goals has no row in the mart for the same competition and season (guards the left join against silently dropping goals) |
| `assert_rpt_rank_1_per_competition_season` | any expected competition/season has no rank-1 team in `rpt_most_reliant_teams`, or a rank below 1 exists |

A dbt test passes when its query returns zero rows.

## Results

Most reliant team-seasons overall (top scorers' share of team league goals):

| Rank | Competition | Season | Team | Top-scorer goals | Team goals | Reliance |
|---:|---|---:|---|---:|---:|---:|
| 1 | Premier League | 2024 | Brentford FC | 38 | 66 | 57.58% |
| 2 | Serie A | 2023 | FC Internazionale Milano | 50 | 89 | 56.18% |
| 3 | La Liga | 2024 | Club Atlético de Madrid | 37 | 68 | 54.41% |
| 4 | Premier League | 2024 | Wolverhampton Wanderers FC | 29 | 54 | 53.70% |
| 5 | Serie A | 2024 | Atalanta BC | 40 | 78 | 51.28% |

Most reliant team in each competition and season (`rpt_most_reliant_teams`, `reliance_rank = 1`):

| Competition | Season | Team | Reliance |
|---|---:|---|---:|
| La Liga | 2023 | Club Atlético de Madrid | 44.29% |
| La Liga | 2024 | Club Atlético de Madrid | 54.41% |
| Premier League | 2023 | Manchester City FC | 47.92% |
| Premier League | 2024 | Brentford FC | 57.58% |
| Serie A | 2023 | FC Internazionale Milano | 56.18% |
| Serie A | 2024 | Atalanta BC | 51.28% |

Note that reliance is a *share*, not a measure of attacking quality. Teams that score a lot through many players (and so have few players in their league's top 10) score low, while strong teams with several elite scorers can still score high.

## Assumptions and limitations

- Season `2023` means 2023/24 and `2024` means 2024/25, matching the API's `season` parameter.
- Each scorer's goals are attributed to the team shown for that player in the scorers endpoint.
- Team totals come from the standings `goalsFor` column. Standings can include own goals credited to a team, which do not appear in any player's scorer tally.
- The scorers endpoint is requested with `limit=100`, which is more than enough to cover the top 10 plus ties.
- Ties at the 10th-place cutoff are all included (see Definitions). Using `ROW_NUMBER()` with a tiebreaker, such as assists, would give exactly 10 per competition-season at the cost of an arbitrary choice.
- `rpt_most_reliant_teams` ranks within each competition/season, not across all competitions. Cross-competition comparisons use `fct_team_scorer_reliance` directly.
- Re-running ingestion overwrites the stored response for a competition/season, so no history of earlier fetches is kept.
- API availability, rate limits and data completeness are outside this project's control.
