extends Node
## Where the time of a picture goes: a whole match as on the phone (BalanceBot holds the person's side), without drawing:
##   godot --headless --fixed-fps 60 --path street-football res://tests/speed_lab.tscn -- seeds=1,2 seconds=60
## slow=1: the bodies as on a slow phone (FrameRate.full_motion false). court=, light=1 (the lighter body), off=UI/Hud,Players
## (parts not drawn) or off=shadows, try=section.key:value (ConfigTry), shots= (pictures to save). dump=x.bin: every bone of every player at every
## picture: tools/speed/same.py compares two versions number for number. Function by function: tools/speed/profile.py.
## warm=1: from the warm-up on (WarmUp), its pictures and steps counted apart; tap=2: the person starts the match 2 s after it appears.
## falls=0.7: somebody is brought down every 0.7 s, each man in turn, in every way (GetUp), wherever he is.
## Prints one "SPEED {...}" line: milliseconds of scripts for one step of the game and for one picture, and "engine", all the
## rest of a picture. A small fixed sum is timed at every picture ("sum"): the "even" numbers are what the others would be on
## a computer that always does it in SUM_MS, so that two runs compare whatever else the computer was doing (measures only).

const SUM_MS := 0.1
const MATCH_SCENE := preload("res://scenes/match/match.tscn")

var _seeds: Array[int] = [1]
var _seconds := 60.0
var _court := ""
var _slow := false
## Parts of the picture left out (off=UI/Hud,Players...), to see what each costs: nodes of the match, or "shadows".
var _off: PackedStringArray = []
var _index := -1
var _match: Node
var _step_from := 0
var _picture_from := 0
var _steps: PackedFloat32Array = []
var _pictures: PackedFloat32Array = []
var _began := 0
var _sums := 0.0
## What the graphics are asked for (0 without drawing).
var _calls := 0.0
var _triangles := 0.0
## dump=: every bone of every player at every picture.
var _dump: FileAccess = null
## shots=300,600 out=/tmp/x: only these pictures are drawn, and saved (x_300.png), to see two versions side by side.
var _shots: Array[int] = []
var _out := "user://shot"
var _picture_number := 0
var _table: Dictionary = {"a": 1.0, "b": 0.5}
## warm=, tap=: who plays the person's side, until he begins; what the warm-up cost.
var _tap := -1.0
var _waits: HumanControl = null
## falls=: how often somebody is brought down (s; 0: only as the match goes), how many were, and when the next one is.
var _falls := 0.0
var _fallen := 0
var _next_fall := 0.0
var _warm_steps: PackedFloat32Array = []
var _warm_pictures: PackedFloat32Array = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"seeds":
				_seeds.assign(Array(parts[1].split(",")).map(func(v: String) -> int: return int(v)))
			"seconds":
				_seconds = float(parts[1])
			"court":
				_court = parts[1]
			"dump":
				_dump = FileAccess.open(parts[1], FileAccess.WRITE)
			"shots":
				_shots.assign(Array(parts[1].split(",")).map(func(v: String) -> int: return int(v)))
				RenderingServer.render_loop_enabled = false
			"out":
				_out = parts[1]
			"off":
				_off = parts[1].split(",", false)
			"slow":
				_slow = parts[1] == "1"
			"warm":
				MatchSetup.test_warm_up = parts[1] == "1"
			"tap":
				_tap = float(parts[1])
			"falls":
				_falls = float(parts[1])
			"light":
				Settings.real_bodies = parts[1] != "1"
	ConfigTry.apply(OS.get_cmdline_user_args())
	Engine.max_fps = 0
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = _seconds
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	if not _court.is_empty():
		MatchSetup.court_id = _court
	var last := SpeedEnd.new()
	last.lab = self
	last.process_priority = 1000
	last.process_physics_priority = 1000
	add_child(last)
	process_priority = -1000
	process_physics_priority = -1000
	_next.call_deferred()


func _next() -> void:
	_index += 1
	if _index >= _seeds.size():
		_report()
		return
	if _off.has("shadows"):
		Settings.shadows_on = false
	MatchSetup.test_seed = _seeds[_index]
	seed(_seeds[_index])
	ModelDriver._men = 0
	_fallen = 0
	_next_fall = _falls
	_match = MATCH_SCENE.instantiate()
	add_child(_match)
	var place := 0
	for p: Player in _match.ctx.all_players:
		# Where each man is in his stride comes from a number of the engine: the same in every version here.
		place += 1
		var body := p._animator.model
		body.stride._phase = fposmod(place * 0.37, 1.0)
		body._clock = body.stride._phase * 10.0
		p._animator._clock = fposmod(place * 0.618, 10.0)
		body._idle = "idle_b" if body.stride._phase > 0.5 and body.recordings._clips.has("idle_b") else "idle"
	for part in _off:
		if part != "shadows":
			_match.get_node(part).visible = false
	_match.full_time.connect(func(_a: int, _b: int) -> void: _end.call_deferred())
	var home: Team = _match.ctx.teams[0]
	for p in home.players:
		p.motion.speed_factor = 1.0
	var human := HumanControl.new(home)
	human.select(RestartPlacer.most_attacking(home))
	var bot := BalanceBot.new(_match._touch)
	bot.ctx = _match.ctx
	bot.human = human
	bot.rng.seed = _seeds[_index]
	_match.set("_input", bot)
	_waits = human if _match._warm_up != null else null
	_match._human = human if _waits == null else null
	# As on the phone: the buttons are on the screen.
	_match._touch.visible = true
	if _began == 0:
		_began = Time.get_ticks_usec()


func _end() -> void:
	_match.queue_free()
	_match = null
	_next.call_deferred()


func _process(_delta: float) -> void:
	# Not what this computer manages: the same bodies at every run.
	FrameRate.stop_watching()
	FrameRate.full_motion = not _slow
	_picture_from = Time.get_ticks_usec()


func _physics_process(_delta: float) -> void:
	if _match != null and _waits != null and (_match._warm_up == null or _tap >= 0.0 and _match._warm_up._clock >= _tap):
		_match._human = _waits
		_waits = null
	if _match != null and _falls > 0.0 and _match.flow.state == MatchFlow.State.PLAYING:
		_next_fall -= 1.0 / Engine.physics_ticks_per_second
		if _next_fall <= 0.0:
			_next_fall = _falls
			_bring_down()
	_step_from = Time.get_ticks_usec()


## As BodyDuel and Fouls do it: the ball is free, he falls. The keepers stay on their feet.
func _bring_down() -> void:
	var ctx: MatchContext = _match.ctx
	for i in range(ctx.all_players.size()):
		_fallen += 1
		var p: Player = ctx.all_players[_fallen % ctx.all_players.size()]
		if p.is_keeper or p.is_down() or p.ball_in_hands:
			continue
		if ctx.possession.holder == p:
			ctx.possession.release(ctx.ball)
		var way := _fallen / ctx.all_players.size()
		if way % 2 == 0:
			p.falls.stumble_down()
		else:
			p.falls.fall(way % 4 == 1, 1.0 if way % 3 == 0 else -1.0, 1.3 if way % 7 == 5 else 0.0)
		return


func picture_done() -> void:
	if _match != null:
		(_pictures if _match._warm_up == null else _warm_pictures).append((Time.get_ticks_usec() - _picture_from) / 1000.0)
		var from := Time.get_ticks_usec()
		_sum_of_the_same()
		_sums += (Time.get_ticks_usec() - from) / 1000.0
		_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		_triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		if _dump != null:
			var row := _bodies()
			_dump.store_32(row.size())
			_dump.store_buffer(row.to_byte_array())
		_picture_number += 1
		if _shots.has(_picture_number):
			_shoot(_picture_number)


func _shoot(number: int) -> void:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%d.png" % [_out, number])
	RenderingServer.render_loop_enabled = false


## The ball, and every man: his place, where he looks, every bone.
func _bodies() -> PackedFloat32Array:
	var ctx: MatchContext = _match.ctx
	var row: PackedFloat32Array = [ctx.ball.position.x, ctx.ball.position.y, ctx.ball.position.z]
	for p in ctx.all_players:
		var s: Skeleton3D = p._animator.model._skeleton
		row.append_array([p.position.x, p.position.z, p.motion.facing.x, p.motion.facing.z, s.get_parent_node_3d().rotation.y])
		for i in range(s.get_bone_count()):
			var q := s.get_bone_pose_rotation(i)
			var at := s.get_bone_pose_position(i)
			row.append_array([q.x, q.y, q.z, q.w, at.x, at.y, at.z])
	return row


func _sum_of_the_same() -> float:
	var turn := Quaternion.IDENTITY
	var by := Quaternion(Vector3.UP, 0.01)
	var total := 0.0
	for i in range(700):
		turn = (turn * by).normalized()
		total += float(_table.get("b", 0.0)) * turn.y
	return total


func step_done() -> void:
	if _match != null:
		(_steps if _match._warm_up == null else _warm_steps).append((Time.get_ticks_usec() - _step_from) / 1000.0)


func _report() -> void:
	var count := float(maxi(1, _pictures.size() + _warm_pictures.size()))
	var all := (Time.get_ticks_usec() - _began) / 1000.0 / count
	var one := _sums / count
	var step: float = _sum(_steps)["mean"]
	var picture: float = _sum(_pictures)["mean"]
	var even := SUM_MS / one
	if not _warm_pictures.is_empty():
		print("SPEED of the warm-up ", JSON.stringify({"pictures": _warm_pictures.size(),
			"even": {"step": snappedf(float(_sum(_warm_steps)["mean"]) * even, 0.001), "picture": snappedf(float(_sum(_warm_pictures)["mean"]) * even, 0.001)}}))
	print("SPEED ", JSON.stringify({"step": _sum(_steps), "picture": _sum(_pictures), "steps": _steps.size(),
		"pictures": _pictures.size(), "sum": snappedf(one, 0.0001), "whole": snappedf(all, 0.001), "draw calls": int(_calls / count), "triangles": int(_triangles / count),
		"even": {"step": snappedf(step * even, 0.001), "picture": snappedf(picture * even, 0.001), "engine": snappedf((all - one - picture - step * _steps.size() / count) * even, 0.001)}}))
	get_tree().quit()


func _sum(times: PackedFloat32Array) -> Dictionary:
	if times.is_empty():
		return {}
	var total := 0.0
	for t in times:
		total += t
	var sorted := times.duplicate()
	sorted.sort()
	return {"mean": snappedf(total / times.size(), 0.001), "median": snappedf(sorted[times.size() / 2], 0.001),
		"p95": snappedf(sorted[int(times.size() * 0.95)], 0.001), "worst": snappedf(sorted[-1], 0.001)}


class SpeedEnd extends Node:
	var lab: Node

	func _process(_delta: float) -> void:
		lab.picture_done()

	func _physics_process(_delta: float) -> void:
		lab.step_done()
