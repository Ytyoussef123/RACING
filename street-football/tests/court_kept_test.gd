extends Node
## The court he chose stays his court: during a whole match with a goal and its celebration, a pause and a replacement, in
## the next match, and after the phone has closed the game (user, 2026-12-29: the snow was gone "a certains moments").
##   godot --headless --fixed-fps 60 --path . res://tests/court_kept_test.tscn --quit-after 40000
## Prints "TEST PASS/FAIL ..." and "COURT KEPT TESTS DONE: N failure(s)". Needs a new home (XDG_DATA_HOME).

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const COURT_SCENE := preload("res://scenes/menus/court_select.tscn")
const SNOW := "snow_peak"

var _failures := 0


func _ready() -> void:
	SaveGame.in_memory = true
	SaveGame.start_new()
	Screens.test_mode = true
	Engine.max_fps = 0
	await _test_tile()
	_test_opened_again()
	await _test_whole_match()
	print("COURT KEPT TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


func _test_tile() -> void:
	_check("new on the phone: the first court", MatchSetup.get_court_id() == "cage_concrete", MatchSetup.get_court_id())
	var page := COURT_SCENE.instantiate()
	add_child(page)
	(page.find_child("Court_" + SNOW, true, false) as Button).pressed.emit()
	_check("a tap on the snow court chooses it", MatchSetup.get_court_id() == SNOW)
	page.queue_free()
	await get_tree().process_frame


## The game closed by the phone and opened again: nothing in memory, only what is written.
func _test_opened_again() -> void:
	MatchSetup.court_id = ""
	Settings.court = ""
	Settings._load()
	_check("opened again, the next match is on the snow", MatchSetup.get_court_id() == SNOW, MatchSetup.get_court_id())
	var page := COURT_SCENE.instantiate()
	add_child(page)
	_check("and the snow court is the one marked", (page.find_child("Court_" + SNOW, true, false) as Button).button_pressed)
	page.queue_free()
	var kept := Settings.court
	Settings.court = "beach_sand"
	_check("a court that is not his yet: the first one", MatchSetup.get_court_id() == "cage_concrete", MatchSetup.get_court_id())
	Settings.court = kept


## One match: the ground, the light and the snow in the air are looked at in every picture.
func _test_whole_match() -> void:
	MatchSetup.court_id = SNOW
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = 40.0
	MatchSetup.test_seed = 5
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	var game := MATCH_SCENE.instantiate()
	add_child(game)
	var over := [false]
	game.full_time.connect(func(_a = null, _b = null) -> void: over[0] = true)
	var first := _look(game)
	var lost := 0
	var celebrated := false
	for i in range(6000):
		if over[0]:
			break
		await get_tree().physics_frame
		if i == 400:
			# A goal for his side.
			var home: Team = game.ctx.teams[0]
			game.ctx.possession.kicked(home.players[4], null, game.ctx.ball, "shot")
			game.ctx.ball.place(Vector3(home.target_goal_x(game.ctx.court) - 0.3 * home.attack_sign, 0.9, game.ctx.court.half_goal_width * 0.7))
			game.ctx.ball.velocity = Vector3(16.0 * home.attack_sign, 0.0, 0.0)
		if i in [900, 960]:
			get_tree().paused = i == 900
			process_mode = PROCESS_MODE_ALWAYS
		if i == 1300:
			# The slowest phone: the lightest steps of the snow.
			for node: Node in game.get_children():
				if node is SnowMatch:
					node._apply_step(9)
		celebrated = celebrated or game._celebration != null
		if _look(game) != first:
			lost += 1
	_check("the match ended", over[0])
	_check("there was a goal and its celebration", celebrated)
	_check("snow: on the ground, in the light and in the air in every picture", first.size() > 4 and lost == 0, "%d pictures without, %s" % [lost, first])
	game.queue_free()
	MatchSetup.test_mode = false


## What makes the snow: the court, the light, the snow in the air, and the material of each piece of the ground.
func _look(game: Node) -> Array:
	var out := [game.ctx.court.id, game.get_node("WorldEnvironment").environment.background_color]
	for node: Node in game.get_children():
		if node is SnowMatch:
			out.append(node.visible)
	for node: Node in game._builder.get_children():
		if node is MeshInstance3D and node.visible:
			var worn: Material = node.material_override if node.material_override != null else node.get_active_material(0)
			out.append(worn.get_rid().get_id() if worn != null else 0)
	return out
