extends Node
## The rainy night court (NightMatch) changes the look only: the same match is played as on the day court
## of the same size, a player who comes on is in the reflections, and a slow phone gets lighter steps.
##   godot --headless --fixed-fps 60 --path . res://tests/night_test.tscn --quit-after 6000
## Prints "TEST PASS/FAIL ..." and "NIGHT TESTS DONE: N failure(s)".

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const PLAYED_FRAMES := 900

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
	_check("the day court has no night", day._night == null)
	day.free()
	var night := await _play("city_night")
	_check("the same match is played by night", _trace(night) == trace_day, "%s / %s" % [_trace(night), trace_day])
	_check("no shadows of the sun by night", not (night.get_node("Sun") as DirectionalLight3D).shadow_enabled)
	_test_players(night)
	_test_steps(night)
	night.free()
	MatchSetup.court_id = ""
	NightMatch._step = 0
	print("NIGHT TESTS DONE: %d failure(s)" % _failures)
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


func _test_players(stage: Node) -> void:
	var p: Player = stage.ctx.teams[0].players[1]
	p.use_model_body()
	_check("a new body is not in the reflections yet", not _all_mirrored(p))
	stage._night.show_players()
	_check("after a replacement he is", _all_mirrored(p))


## All that is seen of him is in the reflections. Of one of the user's men: his lightest copy, and no other of his bodies.
func _all_mirrored(p: Player) -> bool:
	var mirror := NightMatch.MIRROR_LAYER | LighterCopy.MIRROR_ONLY
	var bodies: Array = []
	for copies: LighterCopy in p.get_node("Body").find_children("*", "LighterCopy", true, false):
		var his: Array = copies._full + copies._copies
		if his.filter(func(m: MeshInstance3D) -> bool: return (m.layers & mirror) != 0) != [copies._copies[-1]]:
			return false
		bodies.append_array(his)
	for mesh: MeshInstance3D in p.get_node("Body").find_children("*", "MeshInstance3D", true, false):
		if not bodies.has(mesh) and mesh.layers & NightMatch.MIRROR_LAYER == 0:
			return false
	return true


func _test_steps(stage: Node) -> void:
	var night: NightMatch = stage._night
	var steps: Array = Config.get_value("night", "steps", [])
	for i in range(steps.size()):
		night._apply_step(i)
		_check("step %d: drops of rain" % i, night._rain._drops.visible_instance_count == roundi(int(steps[i]["drops"]) * stage.ctx.court.growth.x * stage.ctx.court.growth.y))
	_check("the last step has no reflections", night._mirror.render_target_update_mode == SubViewport.UPDATE_DISABLED)


func _check(what: String, passed: bool, detail: String = "") -> void:
	if not passed:
		_failures += 1
	print("TEST %s: %s%s" % ["PASS" if passed else "FAIL", what, "" if passed or detail.is_empty() else " (%s)" % detail])
