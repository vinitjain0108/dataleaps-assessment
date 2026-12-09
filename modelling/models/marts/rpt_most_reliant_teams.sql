-- Grain: team + competition + season.
-- Answers the assessment question: who is most reliant on top scorers?
select
    competition_id,
    season,
    team_id,
    team_name,
    goals_for,
    top_10_scorer_goals,
    top_10_scorer_count,
    scorer_reliance_percentage,
    rank() over (
        partition by competition_id, season
        order by scorer_reliance_percentage desc nulls last
    ) as reliance_rank_in_competition,
    rank() over (
        order by scorer_reliance_percentage desc nulls last
    ) as reliance_rank_overall
from {{ ref('fct_team_scorer_reliance') }}