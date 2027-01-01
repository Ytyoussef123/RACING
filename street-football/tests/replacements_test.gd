extends Node
## Replacements during the match, through the real match, pause menu and screen:
##   godot --headless --path . res://tests/replacements_test.tscn

const MATCH_SCENE := preload("res://scenes/match/match.tscn")

var _failures := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	Screens.test_mode = true
	MatchSetup.test_mode = false
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	SaveGame.in_memory = true
	SaveGame.start_new()
	_run.call_deferred()


func _run() -> void:
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	await _steps(30)
	var team: Team = game.ctx.teams[0]
	var bench: MatchBench = game._bench
	var menu: PauseMenu = game._pause_menu
	var view: ReplacementsView = menu._replacements
	_check("the two on the bench", bench.waiting == ["tomas_velarrubia", "rayan_ouaddi"], str(bench.waiting))

	# The man on the ball goes off.
	var p := _who(team, "moussa_kandere")
	game.ctx.possession.take(p, game.ctx.ball)
	p.energy = 0.3
	var spot := p.position
	var slot := p.slot_index
	var starters := SaveGame.starters.duplicate()
	game._pauses._open_pause(game)
	_tap(menu, "TITLE_REPLACEMENTS")
	_check("the screen opens", view.visible)
	_tap(view, "Player_moussa_kandere")
	_tap(view, "Player_leon_achterbosch")
	_check("a second tap on the same row only chooses another", view._lineup == bench.on_court())
	_tap(view, "Player_moussa_kandere")
	_tap(view, "Player_rayan_ouaddi")
	_check("nothing changes before CONFIRM", p.profile.id == "moussa_kandere")
	_check("back leaves the screen, not the pause", menu.go_back() and get_tree().paused and not menu.go_back())
	_tap(menu, "TITLE_REPLACEMENTS")
	_check("the arrow forgets the changes", view._lineup == bench.on_court())
	_swap(view, "moussa_kandere", "rayan_ouaddi")
	_tap(view, "BTN_CONFIRM_PLAY")
	_check("CONFIRM goes back to the match", not get_tree().paused and not menu.visible)
	_check("he has taken his place", p.profile.id == "rayan_ouaddi" and p.slot_index == slot and p.position.is_equal_approx(spot))
	_check("with the ball", game.ctx.possession.holder == p)
	_check("fresh, with his name and number", p.energy == 1.0 and p.display_name == Roster.player("rayan_ouaddi").short_name and p.number == 7, "%s %d" % [p.display_name, p.number])
	_check("five different numbers", _numbers(team) == 5)
	_check("the other is on the bench", bench.waiting.has("moussa_kandere") and not bench.waiting.has("rayan_ouaddi"))
	_check("the text says who", game._hud._court_name.visible and game._hud._court_name.text.contains(p.display_name), game._hud._court_name.text)
	_check("My Crew is not changed", SaveGame.starters == starters)
	await _steps(120)
	_check("one body only", p._body.get_child_count() == 2, str(p._body.get_child_count()))
	var rested := bench.energy_of("moussa_kandere")
	_check("he rests on the bench", rested > 0.3 and rested < 0.6, str(rested))

	# He comes back, for the keeper, during a celebration: at the kick-off.
	var keeper := team.keeper
	game._celebration = GoalCelebration.new(game.ctx, team.outfield()[0], "celebrate")
	game.flow.stop(0.5, {"type": "kickoff", "team": team.opponent})
	game._pauses._open_pause(game)
	_tap(menu, "TITLE_REPLACEMENTS")
	_swap(view, keeper.profile.id, "moussa_kandere")
	_check("a warning without a keeper", view._warning.text == "REPLACE_NO_KEEPER")
	_tap(view, "BTN_CONFIRM_PLAY")
	_check("celebration: he waits", keeper.profile.id == "bruno_sallestra" and bench.lineup().has("moussa_kandere"))
	await _steps(60)
	_check("kick-off: he is in goal", keeper.profile.id == "moussa_kandere" and keeper.is_keeper)
	_check("still tired", keeper.energy < 0.7, str(keeper.energy))
	game._pauses._on_formation_pressed(game)
	_check("a new formation leaves him in goal", team.keeper == keeper)
	for change: Array in [["ilyes_benzerrak", "bruno_sallestra"], ["leon_achterbosch", "tomas_velarrubia"]]:
		bench.plan(_with(bench.on_court(), change[0], change[1]))
		game._pauses._make_changes(game)
	await _steps(30)
	_check("several changes: nobody twice", _ids(team).size() == 5 and bench.waiting.size() == 2)
	game.free()

	# A crew without a bench has no button.
	MatchSetup.home_team_id = "concrete_kings"
	game = MATCH_SCENE.instantiate()
	add_child(game)
	game._pauses._open_pause(game)
	_check("no bench, no button", not game._pause_menu._replace_button.visible)
	game._pauses._close_pause(game)
	print("REPLACEMENTS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _steps(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame


func _swap(view: Node, out: String, into: String) -> void:
	_tap(view, "Player_" + out)
	_tap(view, "Player_" + into)


func _with(ids: Array[String], out: String, into: String) -> Array[String]:
	ids[ids.find(out)] = into
	return ids


func _who(team: Team, id: String) -> Player:
	return team.players.filter(func(p: Player) -> bool: return p.profile.id == id)[0]


func _ids(team: Team) -> Dictionary:
	var ids := {}
	for p in team.players:
		ids[p.profile.id] = true
	return ids


func _numbers(team: Team) -> int:
	var numbers := {}
	for p in team.players:
		numbers[p.number] = true
	return numbers.size()


func _tap(root: Node, text_or_name: String) -> void:
	var found := root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool:
		return b.text == text_or_name or b.name == text_or_name)
	if found.is_empty():
		_check("button %s" % text_or_name, false)
		return
	(found[0] as Button).pressed.emit()


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if not ok:
		_failures += 1
	print("TEST %s %s %s" % ["PASS" if ok else "FAIL", test_name, "" if ok else detail])
