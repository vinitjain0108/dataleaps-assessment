SELECT *
FROM rpt_most_reliant_teams
WHERE reliance_rank_in_competition = 1
ORDER BY competition_id, season;