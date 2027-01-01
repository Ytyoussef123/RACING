extends "res://tests/balance_lab.gd"
## What the replay of a goal (GoalReplay) costs, from the kick-off to the kick-off after the first goal: while they play (the
## last seconds are written down at every picture), while they celebrate, and while the goal is shown again. Measures only.
##   godot --headless --fixed-fps 60 --path . res://tests/replay_lab.tscn -- seeds=12
## With a screen it also counts what the graphics are asked for, one picture of `draw` (default 20):
##   xvfb-run -a -s "-screen 0 2400x1080x24" godot --path . --rendering-driver opengl3 --resolution 2400x1080 --fixed-fps 60 \
##     res://tests/replay_lab.tscn -- seeds=12 court=city_night
## from=: only the pictures from that frame on are drawn. Prints one "REPLAY LAB" line for each part: milliseconds of scripts for a picture and a step of
## the game, "even" (beside a small sum timed at every picture, as in speed_lab, to compare two runs), and "writes": GoalReplay's own share.

const SUM_MS := 0.1

var _parts := {"play": {}, "party": {}, "replay": {}}
var _draw_every := 20
var _from := 0
var _frame := 0
var _at := {}
var _memory := 0
var _screen := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"court": MatchSetup.court_id = parts[1]
			"draw": _draw_every = int(parts[1])
			"from": _from = int(parts[1])
			"light": Settings.real_bodies = parts[1] != "1"
			"off": Config.get_section("replay")["on"] = 0
	ConfigTry.apply(OS.get_cmdline_user_args())
	MatchSetup.test_replay = true
	_screen = DisplayServer.get_name() != "headless"
	RenderingServer.render_loop_enabled = false
	for mark: Array in [["first", -1000], ["before", 89], ["after", 91], ["last", 1000]]:
		var post := Mark.new()
		post.lab = self
		post.key = mark[0]
		post.process_priority = mark[1]
		post.process_physics_priority = mark[1]
		add_child(post)
	super()


func _start_next() -> void:
	super()
	FrameRate.stop_watching()


func _part() -> String:
	if _match._replay != null and _match._replay.playing:
		return "replay"
	return "party" if _match._celebration != null else "play"


func note(key: String, steps: bool) -> void:
	if _match == null or _over:
		return
	var now := Time.get_ticks_usec()
	_at[key] = now
	if key != "last":
		return
	var sums: Dictionary = _parts[_part()]
	if steps:
		_add_to(sums, "step", now - int(_at["first"]))
		return
	_frame += 1
	_add_to(sums, "picture", now - int(_at["first"]))
	_add_to(sums, "writes", int(_at["after"]) - int(_at["before"]))
	var from := Time.get_ticks_usec()
	var turn := Quaternion.IDENTITY
	var table := {"b": 0.5}
	var total := 0.0
	for i in range(700):
		turn = (turn * Quaternion(Vector3.UP, 0.01)).normalized()
		total += float(table.get("b", 0.0)) * turn.y
	_add_to(sums, "sum", Time.get_ticks_usec() - from)
	if _screen and _frame >= _from and _frame % (_draw_every if _part() == "play" else _draw_every / 2) == 0:
		_draw.call_deferred(sums)
	if not _match._referee._goals.is_empty() and _match.flow.state == MatchFlow.State.PLAYING:
		_tell()


func _add_to(sums: Dictionary, key: String, usec: float) -> void:
	if not sums.has(key):
		sums[key] = []
	(sums[key] as Array).append(usec / 1000.0)


func _draw(sums: Dictionary) -> void:
	RenderingServer.force_draw(false)
	for pair: Array in [["triangles", RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME], ["orders", RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME]]:
		_add_to(sums, pair[0], RenderingServer.get_rendering_info(pair[1]) * 1000.0)


func _tell() -> void:
	for part: String in _parts:
		var sums: Dictionary = _parts[part]
		var line := {}
		var even := SUM_MS / _middle(sums["sum"]) if sums.has("sum") else 1.0
		for key: String in sums:
			line[key] = {"middle": snappedf(_middle(sums[key]), 0.001), "mean": snappedf(_mean(sums[key]), 0.001), "worst": snappedf(_worst(sums[key]), 0.001)}
			if key in ["step", "picture", "writes"]:
				line[key]["even"] = snappedf(_middle(sums[key]) * even, 0.001)
		print("REPLAY LAB %s %d pictures %s" % [part, (sums.get("picture", []) as Array).size(), JSON.stringify(line)])
	get_tree().quit()
	_over = true


static func _middle(times: Array) -> float:
	var sorted := times.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


static func _mean(times: Array) -> float:
	var total := 0.0
	for t in times:
		total += t
	return total / times.size()


static func _worst(times: Array) -> float:
	var sorted := times.duplicate()
	sorted.sort()
	return sorted[-1]


class Mark extends Node:
	var lab: Node
	var key: String

	func _process(_delta: float) -> void:
		lab.note(key, false)

	func _physics_process(_delta: float) -> void:
		lab.note(key, true)
