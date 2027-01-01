extends "res://tests/balance_lab.gd"
## Films the first goal of a real match as the phone shows it, with its replay (GoalReplay): the goal, the celebration, the
## goal shown again, the kick-off. Without a screen (--headless) it only says when each of them comes.
##   xvfb-run -a -s "-screen 0 1280x576x24" godot --path . --rendering-driver opengl3 --resolution 1280x576 \
##     --fixed-fps 60 res://tests/replay_film.tscn -- out=/tmp/film seeds=12
## way=celebrate_knees: the celebration. view=5x8: the replay from 5 m in front of the goal line, 8 m beside the middle (below 0: far side). skip=2: a finger taps 2 s
## after the replay has begun. party=2: a finger taps 2 s after the goal. every=2: draws one picture of two. part=replay: draws the replay only (goal: from the goal on).
## from=, to=: the pictures to draw, counted from 1.5 s before the goal (to share the work between several runs; goal= the frame of
## the goal). after: seconds filmed after the kick-off. court=, light=1. moves=/tmp/m.csv: how far each drawn joint goes from one picture of the replay to the next.

const BEFORE := 90

var _out := "user://replay"
var _goal := -1
var _after := 3.0
var _every := 2
var _part := ""
var _from := 0
var _to := 1 << 30
var _skip := -1.0
var _party_skip := -1.0
var _frame := 0
var _goal_seen := -1
var _began := -1
var _kicked_off := -1
var _drawn := 0
## The picture being drawn.
var _number := 0
var _jumps: FileAccess = null
var _before := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"way": Config.get_section("animation")["celebrations"] = [parts[1]]
			"view":
				var spot := parts[1].split("x")
				ReplayCamera.only = Vector2(float(spot[0]), float(spot[1]))
			"skip": _skip = float(parts[1])
			"party": _party_skip = float(parts[1])
			"every": _every = int(parts[1])
			"part": _part = parts[1]
			"goal": _goal = int(parts[1])
			"from": _from = int(parts[1])
			"to": _to = int(parts[1])
			"after": _after = float(parts[1])
			"court": MatchSetup.court_id = parts[1]
			"light": Settings.real_bodies = parts[1] != "1"
			"moves": _jumps = FileAccess.open(parts[1], FileAccess.WRITE)
	ConfigTry.apply(OS.get_cmdline_user_args())
	MatchSetup.test_replay = true
	process_priority = 200
	DirAccess.make_dir_recursive_absolute(_out)
	if DisplayServer.get_name() != "headless":
		# Only the pictures that are kept are drawn, at the moment the phone draws them: with force_draw() before the end of the
		# step, the ball, the men and the mirror of the wet ground were where they had been one picture earlier.
		RenderingServer.render_loop_enabled = false
		RenderingServer.frame_post_draw.connect(_save)
	super()


func _start_next() -> void:
	super()
	# Filming is slow: the players still move as on a fast phone.
	FrameRate.stop_watching()
	if _match != null and not _over:
		for p: Player in _match.ctx.all_players:
			if p._animator.model == null:
				p.use_model_body()


func _process(_delta: float) -> void:
	if _match == null or _over:
		return
	_frame += 1
	var replay: GoalReplay = _match._replay
	if _goal_seen < 0 and not _match._referee._goals.is_empty():
		_goal_seen = _frame
		print("REPLAY FILM goal=%d by %s, team %d, %s" % [_frame, _match._referee._goals[0]["scorer"], _match._referee._goals[0]["team"], _match._celebration.action if _match._celebration != null else "no celebration"])
		if _match._celebration != null:
			# This match has nobody at the buttons: the words a person sees are shown all the same.
			_match._show._tap.begin(0.8, _match._hud.corner_buttons())
	if _goal_seen > 0 and _party_skip >= 0.0 and _frame == _goal_seen + roundi(_party_skip * 60.0):
		_tap()
	if _began < 0 and replay.playing:
		_began = _frame
		print("REPLAY FILM replay %.1f s after the goal, %.1f s long, from %.1f s before the goal, seen from %s, cost %.2f" % [(_frame - _goal_seen) / 60.0,
			replay._to - replay._from, replay._goal_at - replay._from, replay._camera.place, replay._camera.least])
	if _began > 0 and _skip >= 0.0 and _frame == _began + roundi(_skip * 60.0):
		_tap()
	if replay.playing and _jumps != null:
		_write_jumps()
	if _goal_seen > 0 and _kicked_off < 0 and _match.flow.state == MatchFlow.State.PLAYING:
		_kicked_off = _frame
		print("REPLAY FILM kick-off, %.1f s after the goal" % ((_frame - _goal_seen) / 60.0))
	if _kicked_off > 0 and _frame > _kicked_off + _after * 60.0:
		print("REPLAY FILM DONE: %d pictures" % _drawn)
		get_tree().quit()
		return
	var number := _frame - _goal + BEFORE if _goal > 0 else _frame
	var shown := replay.playing if _part == "replay" else (_goal_seen > 0 or _goal > 0 and number >= 0)
	if shown and number >= _from and number < _to and _frame % _every == 0 and DisplayServer.get_name() != "headless":
		_number = number
		RenderingServer.render_loop_enabled = true


func _save() -> void:
	RenderingServer.render_loop_enabled = false
	var number := _number
	get_viewport().get_texture().get_image().save_jpg("%s/%05d.jpg" % [_out, number], 0.93)
	_drawn += 1


func _tap() -> void:
	var tap: SkipTap = _match._show._tap
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.pressed = down
		event.position = Vector2(500, 300)
		tap._input(event)
	print("REPLAY FILM tap at %.1f s" % ((_frame - _goal_seen) / 60.0))


## Where each man's joints are drawn (world), and how far they went since the picture before.
func _write_jumps() -> void:
	for p: Player in _match.ctx.all_players:
		var s := p.body_shown()._skeleton
		for bone: String in ["Hips", "Head", "LeftFoot", "RightFoot", "LeftHand", "RightHand"]:
			var at := s.global_transform * s.get_bone_global_pose(int(p.body_shown()._bones[bone])).origin
			var key := "%s %s" % [p.display_name, bone]
			if _before.has(key):
				_jumps.store_line("%d,%s,%s,%.4f" % [_frame, p.display_name, bone, at.distance_to(_before[key])])
			_before[key] = at
