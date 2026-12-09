# Football Scorer Reliance Analysis

**Dataleaps Data Engineering Assessment**

> **Question:** Which teams are most reliant on their top scorers?

This project pulls league data from the [Football-Data.org API v4](https://www.football-data.org/), stores the raw API responses in a local DuckDB database, and uses dbt to turn them into a small star schema and a ranked report. It covers three competitions over two seasons:

| Competition | API code | Seasons (API value → season) |
|---|---|---|
| Premier League | `PL` | `2023` → 2023/24, `2024` → 2024/25 |
| La Liga | `PD` | `2023` → 2023/24, `2024` → 2024/25 |
| Serie A | `SA` | `2023` → 2023/24, `2024` → 2024/25 |

**Stack:** Python 3.12 · `requests` · DuckDB · dbt-core 1.12 + dbt-duckdb · dbt_utils

---

## Quick start: how to run the code

From the repository root (the folder that contains `requirements.txt`):

```bash
# 1. Create and activate a virtual environment
python -m venv .venv
source .venv/bin/activate            # Windows PowerShell: .\.venv\Scripts\Activate.ps1

# 2. Install dependencies
pip install -r requirements.txt

# 3. Add your API key
cp .env.example .env                 # Windows PowerShell: Copy-Item .env.example .env
#    then edit .env:  FOOTBALL_DATA_API_KEY=your_api_key_here

# 4. Ingest the raw API data into data/football.duckdb (~1–2 minutes)
python -m ingestion.main

# 5. (Optional) Check that all 6 competition-seasons were loaded
python -m ingestion.validate_ingestion

# 6. Build the dbt models and run the tests
cd modelling
dbt deps --profiles-dir .            # installs dbt_utils (first run only)
dbt build --profiles-dir .           # = dbt run + dbt test
```

Then look at the answer:

```bash
python -c "import duckdb; print(duckdb.connect('../data/football.duckdb', read_only=True).sql('SELECT competition_id, season, team_name, top_10_scorer_goals, goals_for, scorer_reliance_percentage FROM rpt_most_reliant_teams WHERE reliance_rank_in_competition = 1 ORDER BY 1, 2'))"
```

That's all you need. The rest of this README explains what each step does, how reliance is defined, the results, and how to troubleshoot.

> **Important:** Run `python -m ingestion.*` from the **repository root**, and run `dbt` from inside **`modelling/`**. The dbt profile points to `../data/football.duckdb` with a relative path, so it only resolves from that folder.

---

## Results

### Most reliant team in each competition-season

| Competition | Season | Team | Top-10 scorer goals | Team league goals | Reliance |
|---|---|---|---:|---:|---:|
| La Liga | 2023/24 | Club Atlético de Madrid | 31 | 70 | 44.29% |
| La Liga | 2024/25 | Club Atlético de Madrid | 37 | 68 | 54.41% |
| Premier League | 2023/24 | Manchester City FC | 46 | 96 | 47.92% |
| Premier League | 2024/25 | Brentford FC | 38 | 66 | **57.58%** |
| Serie A | 2023/24 | FC Internazionale Milano | 50 | 89 | 56.18% |
| Serie A | 2024/25 | Atalanta BC | 40 | 78 | 51.28% |

**Headline:** Across all 120 team-seasons, **Brentford FC (Premier League 2024/25)** relied most on top scorers: **57.58%** of its 66 league goals came from players in that season's Premier League top-10 scorer list.

### Top 5 team-seasons overall

| Rank | Competition | Season | Team | Top-10 scorer goals | Team goals | Reliance |
|---:|---|---|---|---:|---:|---:|
| 1 | Premier League | 2024/25 | Brentford FC | 38 | 66 | 57.58% |
| 2 | Serie A | 2023/24 | FC Internazionale Milano | 50 | 89 | 56.18% |
| 3 | La Liga | 2024/25 | Club Atlético de Madrid | 37 | 68 | 54.41% |
| 4 | Premier League | 2024/25 | Wolverhampton Wanderers FC | 29 | 54 | 53.70% |
| 5 | Serie A | 2024/25 | Atalanta BC | 40 | 78 | 51.28% |



### Competition-level view

| Competition | Mean reliance (all team-seasons) | Highest observed |
|---|---:|---:|
| Premier League | 15.00% | 57.58% |
| La Liga | 14.47% | 54.41% |
| Serie A | 11.92% | 56.18% |

Only 49 of 120 team-seasons have any player in their league's top-10 scorer list. The other 71 score 0%, so the **median is 0% in every league**. The mean and the maximum are the more informative numbers here.

---

## How "reliance" is defined

### 1. Top scorers

Top scorers are ranked **within each competition-season** by goals, using `RANK()`:

```sql
RANK() OVER (PARTITION BY competition_id, season ORDER BY goals DESC) AS scorer_rank
-- keep scorer_rank <= 10
```

**Tie policy:** everyone tied at 10th place is included, so a list can have more than ten players. In this data the Premier League has 11 qualifying players in both seasons; La Liga and Serie A have exactly 10.

### 2. Reliance percentage

For each team, competition and season:

```text
scorer_reliance_percentage = ROUND(100 × top_10_scorer_goals / goals_for, 2)
```

- `top_10_scorer_goals`: sum of goals by that team's players who are in the competition's top-10 list (from the `/scorers` endpoint).
- `goals_for`: the team's total league goals (from the `/standings` endpoint, `TOTAL` table, `REGULAR_SEASON` stage).

Every team in the standings is kept. A team with no qualifying scorer gets `0`. If `goals_for` were 0, the percentage would be `NULL` instead of a division error.

**How to read it:** this is a **share of goals**, a measure of how concentrated a team's scoring is in elite league scorers. It does not measure team quality, and it says nothing about how the team would perform without those players.

---

## Pipeline architecture

```text
Football-Data.org API v4
   /v4/competitions/{id}/scorers?season=…&limit=100
   /v4/competitions/{id}/standings?season=…
            │
            ▼
Python ingestion  (ingestion/)
   extract.py → rate-limited, retried HTTP calls
   load.py    → raw JSON upserted into DuckDB
            │
            ▼
DuckDB raw tables (data/football.duckdb)
   raw_scorers, raw_standings      one JSON document per competition + season
            │
            ▼  dbt (modelling/)
staging        stg_scorers, stg_standings                       (views)
            │
intermediate   int_player_season_scoring
               int_team_season_performance
               int_ranked_competition_scorers
               int_team_top_scorer_contributions                (views)
            │
marts          dim_competition, dim_season, dim_team, dim_player
               fct_player_season_scoring
               fct_team_season_performance
               fct_team_scorer_reliance
               rpt_most_reliant_teams                           (tables)
```

The raw responses are stored as complete JSON, so you can rebuild every dbt model without calling the API again.

---

## Repository layout

```text
.
├── ingestion/
│   ├── __init__.py
│   ├── extract.py               # API client: auth, rate limiting, retries, response checks
│   ├── load.py                  # DuckDB connection, raw table DDL, transactional upsert
│   ├── main.py                  # Entry point: loops over competitions × seasons
│   └── validate_ingestion.py    # Checks all 6 competition-seasons exist and JSON is valid
├── modelling/                   # dbt project
│   ├── dbt_project.yml          # Views by default, marts as tables
│   ├── profiles.yml             # DuckDB connection → ../data/football.duckdb
│   ├── packages.yml             # dbt-labs/dbt_utils 1.3.0
│   ├── macros/
│   │   └── generate_surrogate_key.sql   # Project wrapper around dbt_utils
│   ├── models/
│   │   ├── staging/             # sources.yml + JSON parsing models
│   │   ├── intermediate/        # Ranking and aggregation logic
│   │   └── marts/
│   │       ├── dimensions/      # dim_* models + dimensions.yml (tests)
│   │       ├── facts/           # fct_* models + facts.yml (tests)
│   │       └── rpt_most_reliant_teams.sql
│   └── analyses/                # Ad-hoc check queries (see below)
├── data/
│   └── football.duckdb          # Created by ingestion; git-ignored
├── .env.example                 # Template for the API key
├── requirements.txt
└── README.md
```

---

## Step-by-step details

### Prerequisites

- **Python 3.12** (the project was developed on 3.12.9)
- A free **Football-Data.org API key**: register at <https://www.football-data.org/client/register>
- Internet access to `api.football-data.org` for the ingestion step

### 1. Virtual environment and dependencies

**macOS / Linux**

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

**Windows PowerShell**

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

If PowerShell refuses to run the activation script, run `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once and try again.

Pinned versions (`requirements.txt`):

| Package | Version |
|---|---|
| duckdb | 2.0.1 |
| requests | 2.34.2 |
| python-dotenv | 1.2.4 |
| dbt-core | 1.12.8 |
| dbt-duckdb | 1.11.1 |

### 2. API key

Create `.env` in the repository root (copy it from `.env.example`) and add:

```dotenv
FOOTBALL_DATA_API_KEY=your_api_key_here
```

`extract.py` loads this file from the repository root, wherever you start the command. `.env` is git-ignored. **Never commit it or share it.**

### 3. Ingestion: `python -m ingestion.main`

For each of the 3 competitions × 2 seasons, the script:

1. Calls `/scorers` (with `limit=100`) and `/standings`, for **12 API requests** in total.
2. Checks that each response is a JSON object containing a `scorers` or `standings` array.
3. Writes the full response into `raw_scorers` or `raw_standings`. Each table has primary key `(competition_id, season)` and a `fetched_at` UTC timestamp.

Behaviour worth knowing:

- **Rate limiting:** the free tier allows 10 requests per minute, so requests are spaced at least 6.5 s apart. A full run takes roughly 1–2 minutes.
- **Retries:** up to 4 attempts. On HTTP `429`, the script waits for the `Retry-After` header (60 s if the header is absent). On `500/502/503/504` and network errors, it backs off exponentially (2 s, 4 s, 8 s, …, max 30 s).
- **Idempotent:** each competition-season is replaced inside a transaction (`DELETE` + `INSERT`), so re-running never creates duplicates. Older snapshots are not kept.

Expected output looks like:

```text
Processing PL — season 2023
Loaded <n> scorer records and 20 standings rows.
...
Ingestion completed successfully.
DuckDB file: data/football.duckdb
```

### 4. Validate ingestion: `python -m ingestion.validate_ingestion`

This opens the database read-only and checks that:

- both raw tables contain exactly the 6 expected `(competition, season)` pairs, with no missing or unexpected pairs
- every stored response is valid JSON

It also prints scorer counts per competition-season. If any check fails, it raises an error.

### 5. dbt: build and test

```bash
cd modelling
dbt deps  --profiles-dir .     # install dbt_utils (needed once, or after `dbt clean`)
dbt debug --profiles-dir .     # optional: confirm the DuckDB connection works
dbt build --profiles-dir .     # run all models and tests in dependency order
```

You can also run the two steps separately: `dbt run --profiles-dir .`, then `dbt test --profiles-dir .`.

**Documentation and lineage graph (optional):**

```bash
dbt docs generate --profiles-dir .
dbt docs serve    --profiles-dir .     # opens http://localhost:8080
```

### 6. Query the results

**With Python** (from the repository root):

```python
import duckdb

con = duckdb.connect("data/football.duckdb", read_only=True)

print(con.sql("""
    SELECT reliance_rank_overall, competition_id, season, team_name,
           top_10_scorer_goals, goals_for, scorer_reliance_percentage
    FROM rpt_most_reliant_teams
    ORDER BY reliance_rank_overall
    LIMIT 10
"""))

con.close()
```

---

## Data models

| Model | Layer | Materialization | Grain | Purpose |
|---|---|---|---|---|
| `stg_scorers` | Staging | view | competition + season + player | Unnests `$.scorers` JSON into typed columns (player, team, goals, assists, matches) |
| `stg_standings` | Staging | view | competition + season + team | Unnests `$.standings[].table`, keeps only the `TOTAL` / `REGULAR_SEASON` table |
| `int_player_season_scoring` | Intermediate | view | player + team + competition + season | Standardised player scoring input |
| `int_team_season_performance` | Intermediate | view | team + competition + season | Standardised standings input |
| `int_ranked_competition_scorers` | Intermediate | view | qualifying player per competition-season | `RANK()` by goals, keeps rank ≤ 10 including ties |
| `int_team_top_scorer_contributions` | Intermediate | view | team + competition + season | Sum of goals and count of qualifying scorers per team |
| `dim_competition` | Mart | table | competition | Distinct competitions |
| `dim_season` | Mart | table | season | Distinct season start years |
| `dim_team` | Mart | table | team | One row per `team_id` from scorers and standings |
| `dim_player` | Mart | table | player | One row per `player_id` seen in scorer data (not a full squad list) |
| `fct_player_season_scoring` | Mart | table | player + team + competition + season | Player goals, assists, matches |
| `fct_team_season_performance` | Mart | table | team + competition + season | Position, W/D/L, points, goals for/against |
| `fct_team_scorer_reliance` | Mart | table | team + competition + season | All teams from standings, left-joined to top-scorer goals; calculates reliance % |
| `rpt_most_reliant_teams` | Mart | table | team + competition + season | Adds `reliance_rank_in_competition` and `reliance_rank_overall` (`RANK()`, ties share a rank) |

The `generate_surrogate_key` macro wraps `dbt_utils.generate_surrogate_key` so that hashed keys can be created from one place in the project.

---

## Data quality

### dbt tests (18, all passing in the latest run)

Defined in `models/marts/dimensions/dimensions.yml` and `models/marts/facts/facts.yml`:

| Model | Tests |
|---|---|
| `dim_team`, `dim_player`, `dim_competition`, `dim_season` | `not_null` + `unique` on the natural key (8 tests) |
| `fct_player_season_scoring` | `not_null` on `player_id`, `team_id`, `competition_id`, `season` (4 tests) |
| `fct_team_season_performance` | `not_null` on `team_id`, `competition_id`, `season` (3 tests) |
| `fct_team_scorer_reliance` | `not_null` on `team_id`, `competition_id`, `season` (3 tests) |

A test passes when its query returns zero rows.

### Ingestion checks

`python -m ingestion.validate_ingestion` covers completeness (all 6 pairs present) and JSON validity.

### Analyses (`modelling/analyses/`)

These are ad-hoc sanity checks. dbt compiles them (`dbt compile`) but does not run them, so run them yourself against the database:

| File | What it checks | Expected result |
|---|---|---|
| `check_duplicate_team_season_records.sql` | Duplicate team-season rows in the fact table | 0 rows |
| `top_scorer_not_exceeding_team.sql` | Top-scorer goals greater than team goals | 0 rows |
| `percentage_from_scored_fact_table.sql` | Recomputes reliance % next to the stored value | The two columns match |
| `reliant_team_per_competition_season.sql` | Rank-1 team per competition-season | 6 rows |
| `verify_raw_data_standngs.sql` | Lists raw standings loads and `fetched_at` | 6 rows |
| `verify_raw_data_scorers.sql` | Lists raw Scorers | 6 rows |

Current state of the data: 6 competition-seasons × 20 teams = **120 rows** in `fct_team_scorer_reliance`, with no duplicates.

---




