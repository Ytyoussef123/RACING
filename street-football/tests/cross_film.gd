extends Node
## Films the crosses of the person's player from several sides at once, and measures them:
##   xvfb-run -a -s "-screen 0 480x540x24" godot --path . --rendering-driver opengl3 --resolution 480x540 \
##     res://tests/cross_film.tscn -- out=/tmp/cross only=run,sprint views=right,left,front,back,game every=1
## old=1: the cross the game had (CrossKick) instead of the cross from the wing (WingCross). press=: the frame the button
## is pressed, another one meets another stride. dump=<file>: his joints at every frame, for tools/motion_lab/smooth.py.
## body=: another man of the team (0..3). Pictures: <case>_<view>_<number>.jpg, the ball leaves at number 500.
## court=: where (cage_concrete is quick to draw). quick=1: no shadows, small pictures are enough, for checking.
## Headless, without out=: the numbers only ("CROSS FILM" lines).

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0
## at: where he starts; move: his stick; way: where he aims; mate: where the teammate waits, from where he kicks.
const CASES := {
	"run": {"at": Vector3(3.0, 0.0, -7.5), "move": Vector3.RIGHT, "way": Vector3(0.35, 0.0, 0.94)},
	"sprint": {"at": Vector3(0.0, 0.0, -7.5), "move": Vector3.RIGHT, "way": Vector3(0.35, 0.0, 0.94), "sprint": true},
	"stand": {"at": Vector3(11.0, 0.0, -7.5), "move": Vector3.ZERO, "way": Vector3(0.35, 0.0, 0.94)},
	"wide": {"at": Vector3(3.0, 0.0, -7.5), "move": Vector3.RIGHT, "way": Vector3(-0.2, 0.0, 0.98)},
	"far": {"at": Vector3(3.0, 0.0, -7.5), "move": Vector3.RIGHT, "way": Vector3(0.75, 0.0, 0.66)},
	"inside": {"at": Vector3(3.0, 0.0, -9.5), "move": Vector3(0.94, 0.0, 0.34), "way": Vector3(0.35, 0.0, 0.94)},
	"right": {"at": Vector3(3.0, 0.0, 7.5), "move": Vector3.RIGHT, "way": Vector3(0.35, 0.0, -0.94)},
	"rightsprint": {"at": Vector3(0.0, 0.0, 7.5), "move": Vector3.RIGHT, "way": Vector3(0.35, 0.0, -0.94), "sprint": true},
	"rightstand": {"at": Vector3(11.0, 0.0, 7.5), "move": Vector3.ZERO, "way": Vector3(0.35, 0.0, -0.94)},
	"rightwide": {"at": Vector3(3.0, 0.0, 7.5), "move": Vector3.RIGHT, "way": Vector3(-0.2, 0.0, -0.98)},
	"rightfar": {"at": Vector3(3.0, 0.0, 7.5), "move": Vector3.RIGHT, "way": Vector3(0.75, 0.0, -0.66)},
}
const VIEWS := {"right": Vector3(0.0, 0.45, 3.6), "left": Vector3(0.0, 0.45, -3.6), "front": Vector3(3.6, 0.45, 0.0), "back": Vector3(-3.6, 0.45, 0.0)}

var _args := {"out": "", "only": "", "views": "right,left,front,back", "every": "1", "press": "70", "hold": "24", "from": "-0.6", "to": "0.9", "dump": "", "old": "", "body": "-1", "court": "cage_concrete", "quick": ""}
var _game: Node
var _camera := Camera3D.new()
var _rows: Array = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		if _args.has(parts[0]) and parts.size() == 2:
			_args[parts[0]] = parts[1]
	if not _args["old"].is_empty():
		Config.get_section("animation")["cross_wing_sides"] = []
	if not _args["out"].is_empty():
		DirAccess.make_dir_recursive_absolute(_args["out"])
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 3
	MatchSetup.court_id = _args["court"]
	_game = MATCH_SCENE.instantiate()
	add_child(_game)
	for i in range(4):
		await get_tree().process_frame
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	for child in _game.get_children():
		if child is CanvasLayer:
			child.visible = false
	add_child(_camera)
	_camera.fov = 32.0
	if not _args["quick"].is_empty():
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		(_game.get_node("Sun") as DirectionalLight3D).shadow_enabled = false
	for name: String in CASES:
		if _args["only"].is_empty() or _args["only"].split(",").has(name):
			# Played twice: the first time finds the moment the ball leaves.
			var contact := await _play(name, -1)
			await _play(name, contact)
	if not _args["dump"].is_empty():
		FileAccess.open(_args["dump"], FileAccess.WRITE).store_string(JSON.stringify(_rows))
	print("CROSS FILM DONE")
	get_tree().quit()


## Plays a case; returns the frame the ball left.
func _play(name: String, contact: int) -> int:
	var setup: Dictionary = CASES[name]
	var ctx: MatchContext = _game.ctx
	var press := int(_args["press"])
	var hold := int(_args["hold"])
	ctx.rng.seed = 5
	for p in ctx.all_players:
		p.reset_to(Vector3(-18.0 + p.slot_index, 0.0, 11.0 if p.team.index == 0 else -11.0), Vector3.RIGHT)
		p.set_selected(false)
	var men := ctx.teams[0].outfield()
	var a: Player = men[0]
	for p in men:
		if BodyDress.is_photo(p.model_scene().get_file().get_basename()):
			a = p
			break
	if int(_args["body"]) >= 0:
		a = men[int(_args["body"]) % men.size()]
	DumpBones.dress(a)
	var b: Player = men[3] if men[3] != a else men[2]
	var way := (setup["way"] as Vector3).normalized()
	a.reset_to(setup["at"], Vector3.RIGHT)
	b.reset_to(Vector3(9.0 if setup["move"] != Vector3.ZERO else a.position.x, 0.0, a.position.z) + way * 9.5, Vector3.LEFT)
	a.set_selected(true)
	for p in ctx.all_players:
		p.visible = p == a or p == b
	a._animator.model._phase = 0.0
	a._animator.model._clock = 1.0
	a._animator._clock = 1.0
	ctx.ball.place(a.position + Vector3(0.48, ctx.ball.radius, 0.0))
	ctx.possession.take(a, ctx.ball)
	var kicks := ctx.possession.kick_count
	var kicked := -1
	var look := a.position
	var played := ""
	var miss := 9.0
	var turned := 0.0
	var leaves := Vector3.ZERO
	for i in range(press + hold + 100):
		a.intent = PlayerIntent.new()
		a.intent.move = setup["move"]
		a.intent.sprint = setup.has("sprint")
		a.intent.aim = way
		a.intent.pass_held = i >= press and i < press + hold
		a.intent.pass_lofted = i >= press
		b.intent = PlayerIntent.new()
		b.intent.face = Steering.flat(ctx.ball.position - b.position)
		var last_ball := ctx.ball.position
		for p: Player in [a, b]:
			DribbleAssist.adjust(p, ctx)
			p.move(DT, ctx.court, ctx.possession.holder == p)
		for p: Player in [a, b]:
			p.handling.update(DT, p, ctx)
		if kicked < 0 and ctx.possession.kick_count > kicks:
			kicked = i
			leaves = ctx.ball.velocity
		_game._ball.simulate(DT, ctx.court)
		_game._ball._show()
		ctx.events.clear()
		for p in ctx.all_players:
			p.update_look(DT)
		if not a._animator.action.is_empty() and a._animator.lead > 0.0:
			played = a._animator.clip
		look = look.lerp(a.position, 0.35)
		if contact < 0:
			if kicked >= 0 and i > kicked + 2:
				return kicked
			continue
		var off := i - contact
		if off == -1 or off == 0:
			miss = minf(miss, _foot_to(a, last_ball))
			turned = rad_to_deg(a._animator.model._model.rotation.y)
		if not _args["dump"].is_empty() and absi(off) <= 80:
			_rows.append(_joints(name, a, off))
		if _args["out"].is_empty() or off * DT < float(_args["from"]) or off * DT > float(_args["to"]) or off % int(_args["every"]) != 0:
			if _args["views"].contains("game"):
				_game._camera.follow(DT, ctx.ball.position, ctx.ball.velocity, ctx.court)
			continue
		if _args["views"].contains("game"):
			_game._camera.follow(DT, ctx.ball.position, ctx.ball.velocity, ctx.court)
		for view: String in _args["views"].split(","):
			if view == "game":
				_game._camera.current = true
			else:
				_camera.current = true
				var middle := look + Vector3.UP * 0.88
				_camera.look_at_from_position(middle + (VIEWS[view] as Vector3), middle, Vector3.UP)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(_args["out"].path_join("%s_%s_%03d.jpg" % [name, view, 500 + off]), 0.92)
	if contact >= 0:
		print("CROSS FILM %s press %d: plays %s with the %s foot, leaves %d frames after the finger, foot %.2f m from the ball, body turned %.0f degrees, ball leaves at %.1f m/s, %.1f up" % [name, press, played,
			"right" if a._animator.side > 0.0 else "left", contact - press - hold, miss, turned, Vector2(leaves.x, leaves.z).length(), leaves.y])
	return kicked if kicked >= 0 else press + 40


func _joints(name: String, p: Player, frame: int) -> Dictionary:
	var s := ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D
	var ball: Vector3 = _game.ctx.ball.position
	var row := {"case": name, "frame": frame, "place": [p.position.x, p.position.z], "ball": [ball.x, ball.y, ball.z], "side": p._animator.side}
	if OS.get_cmdline_user_args().has("bones=pose"):
		DumpBones.write(row, p)
		return row
	for bone: String in ["Hips", "Spine2", "Neck", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
			"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]:
		var at := s.global_transform * s.get_bone_global_pose(p._animator.model._bones[bone])
		var q := at.basis.orthonormalized().get_rotation_quaternion()
		row[bone] = [at.origin.x, at.origin.y, at.origin.z, q.x, q.y, q.z, q.w]
	return row


## From his foot (ankle or toes) to the skin of the ball.
func _foot_to(p: Player, ball: Vector3) -> float:
	var s := ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D
	var name := "Right" if p._animator.side > 0.0 else "Left"
	var ankle := s.global_transform * s.get_bone_global_pose(p._animator.model._bones[name + "Foot"]).origin
	var toe := s.global_transform * s.get_bone_global_pose(p._animator.model._bones[name + "ToeBase"]).origin
	return Geometry3D.get_closest_point_to_segment(ball, ankle, toe).distance_to(ball) - 0.11
