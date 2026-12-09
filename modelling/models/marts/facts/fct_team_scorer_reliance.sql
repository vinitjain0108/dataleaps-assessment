-- Definition: team-season share of team goals scored by players ranked in the competition's top 10.
-- Keep all teams from standings, including teams with no qualifying top-10 scorer.
with team_contributions as (
    select
        team_id,
        competition_id,
        season,
        top_10_scorer_goals,
        top_10_scorer_count
    from {{ ref('int_team_top_scorer_contributions') }}
)
select
    performance.team_id,
    performance.competition_id,
    performance.season,
    performance.team_name,
    performance.goals_for,
    coalesce(contributions.top_10_scorer_goals, 0) as top_10_scorer_goals,
    coalesce(contributions.top_10_scorer_count, 0) as top_10_scorer_count,
    case
        when performance.goals_for = 0 then null
        else round(
            100.0 * coalesce(contributions.top_10_scorer_goals, 0)
            / nullif(performance.goals_for, 0),
            2
        )
    end as scorer_reliance_percentage
from {{ ref('fct_team_season_performance') }} as performance
left join team_contributions as contributions
    on performance.team_id = contributions.team_id
    and performance.competition_id = contributions.competition_id
    and performance.season = contributions.season
