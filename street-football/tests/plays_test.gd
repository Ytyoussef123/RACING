extends "res://tests/team_ai_test.gd"
## Headless checks of the tactics played together (TeamPlays), run by CI:
##   godot --headless --path street-football res://tests/plays_test.tscn
## Prints "TEST PASS" / "TEST FAIL" lines, then "PLAYS TESTS DONE: N failure(s)".

const Play := TeamPlays.Play
const Part := TeamPlays.Part


func _ready() -> void:
	# The usual behaviour, without a team sheet (sheet_test checks the sheets).
	TeamSheet.sides_override = 0
	_build()
	for team in _ctx.teams:
		team.tuning.play_chance = 1.0
		team.tuning.press_back_chance = 1.0
	_test_counter()
	_test_cut_back()
	_test_overlap()
	_test_third_man()
	_test_press_back()
	_test_human_and_chance()
	print("PLAYS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## The home player with this part, or null.
func _with(part: Part) -> Player:
	return _home.brain.plays.parts.find_key(part)


func _counter_setup() -> void:
	_place([[-17, 0], [-13, 0], [-8, 1], [-5, -4], [-3, 4]],
		[[17, 0], [7, 0], [-10.5, 4], [-10.5, -3], [2, -3]], _home.players[2])
	_home.brain.plays.they_had = true


func _test_counter() -> void:
	_counter_setup()
	_home.brain.plays.tick(_home, DT, _ctx, null)
	var left := _with(Part.LEFT)
	var right := _with(Part.RIGHT)
	_check("counter: ball won, the two highest go", _home.brain.plays.play == Play.COUNTER
		and left == _home.players[3] and right == _home.players[4])
	if left != null and right != null:
		var one := _home.brain.plays.spot(left, _ctx)
		var two := _home.brain.plays.spot(right, _ctx)
		_check("counter: one on each side, ahead of the ball", one.z < -4.0 and two.z > 4.0
			and one.x > _ctx.ball.position.x + 8.0 and two.x > _ctx.ball.position.x + 8.0, "%s %s" % [one, two])
	_ctx.possession.take(_away.players[1], _ctx.ball)
	_home.brain.plays.tick(_home, DT, _ctx, null)
	_check("counter: over when the ball is lost", _home.brain.plays.play == Play.NONE)


func _test_cut_back() -> void:
	_place([[-17, 0], [-4, 0], [14, 7], [9, 0], [12, -2]],
		[[20, 0], [15.5, 3], [13, 4.5], [14, -4], [3, 5]], _home.players[2])
	var carrier := _home.players[2]
	var plays := _home.brain.plays
	plays.look(_home, _ctx, null)
	var edge := _with(Part.EDGE)
	_check("cut-back: one in front of the goal, one at the edge", plays.play == Play.CUT_BACK
		and _with(Part.NEAR) == _home.players[4] and edge == _home.players[3])
	_check("cut-back: the carrier goes to the end of his side first", plays.way(carrier, _ctx, Vector3(21, 0, 0)).z > 4.0)
	if edge == null:
		return
	# He is there: the shooter alone at the edge gets the ball, although he is behind it.
	carrier.position.x = 17.5
	edge.position = plays.spot(edge, _ctx)
	_away.players[1].position = Vector3(19.0, 0.0, 1.0)
	_away.players[2].position = Vector3(18.5, 0.0, 4.5)
	_check("cut-back: the ball goes back to the free shooter", plays.wanted(carrier, _ctx) == edge)


func _test_overlap() -> void:
	_place([[-17, 0], [-10, -2], [-1, 5], [-6, 6], [9, -3]],
		[[17, 0], [11, -2], [3.5, 5], [2, -1], [-3, -4]], _home.players[2])
	var carrier := _home.players[2]
	var plays := _home.brain.plays
	plays.look(_home, _ctx, null)
	var runner := _with(Part.WIDE)
	_check("overlap: the teammate behind runs", plays.play == Play.OVERLAP and runner == _home.players[3])
	if runner == null:
		return
	var spot := plays.spot(runner, _ctx)
	_check("overlap: between the carrier and the wall, ahead of him", spot.z > carrier.position.z + 2.0 and spot.x > carrier.position.x + 5.0)
	_check("overlap: the carrier waits for him", plays.waits(carrier) and plays.wanted(carrier, _ctx) == null)
	runner.position = Vector3(3.0, 0.0, 10.5)
	_check("overlap: past the carrier he gets the ball", not plays.waits(carrier) and plays.wanted(carrier, _ctx) == runner)


func _test_third_man() -> void:
	_place([[-17, 0], [-11, -3], [-5, 0], [-2, 6], [4.5, 1]],
		[[17, 0], [7, 0.5], [11, 5], [-2, -3], [4, -6]], _home.players[2])
	var plays := _home.brain.plays
	plays.tick(_home, DT, _ctx, null)
	_ctx.possession.kicked(_home.players[2], _home.players[4], _ctx.ball, "pass")
	plays.tick(_home, DT, _ctx, null)
	var third := _with(Part.THIRD)
	_check("third man: runs while the ball goes to another", plays.play == Play.THIRD_MAN and third == _home.players[3])
	if third != null:
		_check("third man: to a place beyond him", plays.spot(third, _ctx).x > _home.players[4].position.x + 4.0)


func _test_press_back() -> void:
	# The marking of before the zones (ai.json zone_sides 0): it still plays while nobody has the ball.
	ZoneDefence.sides_override = 0
	_place([[-17, 0], [-4, 0], [4, 3], [2, 7], [8, -3]],
		[[17, 0], [11, 1], [7, 7], [6, 2], [3, -5]], _home.players[2])
	_home.brain.update(DT, _ctx, null)
	_ctx.possession.take(_away.players[3], _ctx.ball)
	_home.brain._think_timer = 0.0
	_home.brain.update(DT, _ctx, null)
	_check("press back: starts when the ball is lost", _home.brain.plays.press_left > 0.0)
	# He turns and speeds up little by little (SteadyRun).
	for i in range(60):
		_home.brain.update(DT, _ctx, null)
	var cover := _home.brain.cover
	_check("press back: a second one comes at the ball too", cover != null and cover != _home.brain.chaser
		and cover.intent.sprint and cover.intent.move.dot(_ctx.ball.position - cover.position) > 0.0,
		"%s" % [[cover, _home.brain.chaser, cover.intent.sprint, cover.intent.move, cover.position] if cover != null else "nobody"])
	for i in range(200):
		_home.brain.plays.tick(_home, DT, _ctx, null)
	_check("press back: over after a few seconds", _home.brain.plays.press_left <= 0.0)
	ZoneDefence.sides_override = -1


func _test_human_and_chance() -> void:
	_counter_setup()
	_home.brain.plays.tick(_home, DT, _ctx, _home.players[4])
	_check("plays: the human's player never gets a part", _home.brain.plays.part_of(_home.players[4]) == Part.NONE
		and _home.brain.plays.play == Play.COUNTER)
	_home.tuning.play_chance = 0.0
	_counter_setup()
	_home.brain.plays.tick(_home, DT, _ctx, null)
	_check("plays: none when the difficulty says never", _home.brain.plays.play == Play.NONE)
