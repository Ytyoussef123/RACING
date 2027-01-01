extends "res://tests/balance_lab.gd"
## Films the first goal of a real match as the phone shows it: from a moment before the goal to a few
## seconds after the kick-off. It saves pictures (30 a second), and writes for every picture how each
## player holds his head and arms. Without a screen (--headless) it only writes the numbers.
##   xvfb-run -a -s "-screen 0 1280x576x24" godot --path . --rendering-driver opengl3 --resolution 1280x576 \
##     --fixed-fps 60 res://tests/celebration_video.tscn -- out=/tmp/film seeds=2 way=celebrate goal=1234
## way: the celebration to film. goal: the frame of the goal, printed by a run without a screen (the
## pictures before it are not drawn, which saves minutes). after: seconds filmed after the kick-off. from: the first picture to draw.

const BEFORE := 75

var _out := "user://celebration"
var _goal := -1
var _after := 4.0
var _frame := 0
var _goal_seen := -1
var _kicked_off := -1
var _shot := 0
var _from := 0
var _rows: Array = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"way": Config.get_section("animation")["celebrations"] = [parts[1]]
			"goal": _goal = int(parts[1])
			"after": _after = float(parts[1])
			"from": _from = int(parts[1])
	process_priority = 100
	DirAccess.make_dir_recursive_absolute(_out)
	if DisplayServer.get_name() != "headless":
		# Only the pictures that are kept are drawn (_save).
		RenderingServer.render_loop_enabled = false
	super()


func _start_next() -> void:
	super()
	# Filming is slow: the players still move as on a fast phone, and the match stays the one of the run without a screen.
	FrameRate.stop_watching()
	if _match != null and not _over:
		for p: Player in _match.ctx.all_players:
			if p._animator.model == null:
				p.use_model_body()


func _process(_delta: float) -> void:
	if _match == null or _over:
		return
	_frame += 1
	if _goal > 0 and _goal_seen < 0 and _frame > _goal + 60:
		print("VIDEO: no goal at that frame")
		get_tree().quit(1)
	if _goal_seen < 0 and not _match._referee._goals.is_empty():
		_goal_seen = _frame
		print("VIDEO goal=%d by %s, team %d" % [_frame, _match._referee._goals[0]["scorer"], _match._referee._goals[0]["team"]])
		if _match._celebration != null:
			# This match has nobody at the buttons: the words a person sees are shown all the same.
			_match._show._tap.begin(0.8, _match._hud.corner_buttons())
	if _goal_seen > 0 and _kicked_off < 0 and _match.flow.state == MatchFlow.State.PLAYING:
		_kicked_off = _frame
		print("VIDEO kick-off, %.1f s after the goal" % ((_frame - _goal_seen) / 60.0))
	if _goal_seen > 0:
		for p: Player in _match.ctx.all_players:
			_rows.append(_row(p))
	if _kicked_off > 0 and _frame > _kicked_off + _after * 60.0:
		var file := FileAccess.open(_out + "/bodies.json", FileAccess.WRITE)
		file.store_string(JSON.stringify({"goal": _goal_seen, "kick_off": _kicked_off, "rows": _rows}))
		file.close()
		print("CELEBRATION VIDEO DONE: %d pictures" % _shot)
		get_tree().quit()
	elif _goal > 0 and _frame > _goal - BEFORE and _frame % 2 == 0:
		_save.call_deferred()


func _save() -> void:
	if _shot < _from:
		_shot += 1
		return
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [_out, _shot], 0.92)
	_shot += 1


## [frame, player, action, head against the chest: turn, nod, roll; head in the world: turn, nod; hands above the shoulders: left, right (m)].
func _row(p: Player) -> Array:
	var a := p._animator
	var s: Skeleton3D = a.model._skeleton
	var b: Dictionary = a.model._bones
	var chest := _turned(s, b.get("Spine2", b["Spine"]))
	var head := _turned(s, b["Head"])
	var here := (chest.inverse() * head).get_euler()
	var world := (s.global_transform.basis.orthonormalized() * head).get_euler()
	var row: Array = [_frame, ("K" if p.is_keeper else "P") + str(_match.ctx.all_players.find(p)), a.action, here.y, here.x, here.z, world.y, world.x]
	for side in ["Left", "Right"]:
		row.append((s.global_transform * s.get_bone_global_pose(b[side + "Hand"]).origin - s.global_transform * s.get_bone_global_pose(b[side + "Arm"]).origin).y)
	return row


## How a bone is turned from the resting body, in the skeleton's space.
static func _turned(s: Skeleton3D, bone: int) -> Basis:
	return s.get_bone_global_pose(bone).basis.orthonormalized() * s.get_bone_global_rest(bone).basis.orthonormalized().inverse()
