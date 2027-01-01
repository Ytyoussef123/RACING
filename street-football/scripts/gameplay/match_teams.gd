class_name MatchTeams
extends RefCounted
## Makes the two teams of a match from the crews and what was picked (MatchScene, TeamFactory).


func _build_teams(m: MatchScene) -> void:
	var home_data: TeamData = Roster.team(MatchSetup.get_home_team_id())
	var away_data: TeamData = Roster.team(MatchSetup.get_away_team_id())
	var mates_tuning := AiTuning.for_difficulty(str(Config.get_value("ai", "teammates_difficulty", "normal")))
	var opp_tuning := AiTuning.for_difficulty(MatchSetup.get_difficulty())
	var home_speed := mates_tuning.speed_factor if MatchSetup.test_mode else 1.0
	var away_alt := TeamFactory.kits_clash(home_data.color("kit", Color.WHITE), away_data.color("kit", Color.BLACK))
	var home := TeamFactory.build(m._players_root, MatchScene.PLAYER_SCENE, 0, home_data, MatchSetup.get_formation_id(),
		false, mates_tuning, home_speed)
	var away := TeamFactory.build(m._players_root, MatchScene.PLAYER_SCENE, 1, away_data,
		str(Config.get_value("ai", "opponent_formation", "1-2-1")), away_alt, opp_tuning, opp_tuning.speed_factor)
	home.opponent = away
	away.opponent = home
	m.ctx.add_team(home)
	m.ctx.add_team(away)
	m._bench = MatchBench.new(home)
