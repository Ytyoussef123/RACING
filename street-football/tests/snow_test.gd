extends Node
## The snow court (SnowMatch) changes the look only: the same match is played as on the day court of the
## same size, the players leave steps behind them, and a slow phone gets lighter steps of the look.
##   godot --headless --fixed-fps 60 --path . res://tests/snow_test.tscn --quit-after 9000
## Prints "TEST PASS/FAIL ..." and "SNOW TESTS DONE: N failure(s)".

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const PLAYED_FRAMES := 900
const COURTS := ["snow_peak"]

var _failures := 0


func _ready() -> void:
	SaveGame.in_memory = true
	SaveGame.start_new()
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 5
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	Engine.max_fps = 0
	var day := await _play("cage_concrete")
	var trace_day := _trace(day)
	_check("the day court has no snow", _snow(day) == null)
	day.free()
	for court_id: String in COURTS:
		var stage := await _play(court_id)
		_check("%s: the same match is played" % court_id, _trace(stage) == trace_day, "%s / %s" % [_trace(stage), trace_day])
		_test_steps(court_id, _snow(stage), stage.ctx.court.growth)
		stage.free()
	MatchSetup.court_id = ""
	SnowMatch._step = 0
	print("SNOW TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _play(court_id: String) -> Node:
	MatchSetup.court_id = court_id
	var stage := MATCH_SCENE.instantiate()
	add_child(stage)
	# Counted by the match itself, so that both stop at the same step.
	while stage._frame < PLAYED_FRAMES:
		await get_tree().physics_frame
	return stage


func _trace(stage: Node) -> String:
	var out := str(stage.ctx.ball.position)
	for p: Player in stage.ctx.all_players:
		out += str(p.position)
	return out


func _snow(stage: Node) -> SnowMatch:
	for node: Node in stage.get_children():
		if node is SnowMatch:
			return node
	return null


func _test_steps(court_id: String, snow: SnowMatch, growth: Vector2) -> void:
	_check("%s: the players leave steps in the snow" % court_id, snow._air._prints.visible_instance_count > 50, str(snow._air._prints.visible_instance_count))
	var steps: Array = SnowMatch.value("steps", [])
	for i in range(steps.size()):
		snow._apply_step(i)
		_check("%s, step %d: flakes" % [court_id, i], snow._air._flakes.visible_instance_count == roundi(int(steps[i]["flakes"]) * growth.x * growth.y))
		_check("%s, step %d: steps kept" % [court_id, i], snow._air._prints.visible_instance_count <= int(steps[i]["prints"]))
	snow._apply_step(0)


func _check(what: String, passed: bool, detail: String = "") -> void:
	if not passed:
		_failures += 1
	print("TEST %s: %s%s" % ["PASS" if passed else "FAIL", what, "" if passed or detail.is_empty() else " (%s)" % detail])
