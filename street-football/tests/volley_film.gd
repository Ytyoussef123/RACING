extends Node
## A teammate crosses from the wing (the game's own cross) and the person's striker volleys it first time (Volley).
## Films it from several sides at once, and measures it:
##   xvfb-run -a -s "-screen 0 480x540x24" godot --path . --rendering-driver opengl3 --resolution 480x540 \
##     res://tests/volley_film.tscn -- out=/tmp/volley only=right,left views=right,left,front,back,game every=1
## The crosser is out wide and a little behind the striker (cases: where each starts and runs). The striker's
## finger: SHOOT held for `hold` frames from `press` frames after the cross leaves (the ball is then in the air).
## Pictures: <case>_<view>_<number>.jpg, the volley leaves at number 500. Headless, without out=: the numbers only
## ("VOLLEY FILM" lines). dump=<file>: his joints at every frame, for tools/motion_lab/joints.py. court=: where (cage_concrete is quick to draw). quick=1: no shadows. debug=1: the ball and the
## striker each frame before the volley; debug=2: the standing foot around it. Only the two players are on the court.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0
## striker / crosser: where they start; run: the striker's stick; cross: the crosser's stick.
const CASES := {
	"right": {"striker": Vector3(10.0, 0.0, 1.5), "run": Vector3(1.0, 0.0, 0.0), "crosser": Vector3(6.5, 0.0, 8.0), "cross": Vector3(1.0, 0.0, 0.0)},
	"left": {"striker": Vector3(10.0, 0.0, -1.5), "run": Vector3(1.0, 0.0, 0.0), "crosser": Vector3(6.5, 0.0, -8.0), "cross": Vector3(1.0, 0.0, 0.0)},
	"right_stand": {"striker": Vector3(13.0, 0.0, 1.0), "run": Vector3.ZERO, "crosser": Vector3(8.0, 0.0, 8.0), "cross": Vector3.ZERO},
	"left_stand": {"striker": Vector3(13.0, 0.0, -1.0), "run": Vector3.ZERO, "crosser": Vector3(8.0, 0.0, -8.0), "cross": Vector3.ZERO},
	"right_jog": {"striker": Vector3(11.0, 0.0, 2.5), "run": Vector3(0.8, 0.0, -0.6), "crosser": Vector3(7.0, 0.0, 8.5), "cross": Vector3(1.0, 0.0, 0.0), "slow": true},
	"left_jog": {"striker": Vector3(11.0, 0.0, -2.5), "run": Vector3(0.8, 0.0, 0.6), "crosser": Vector3(7.0, 0.0, -8.5), "cross": Vector3(1.0, 0.0, 0.0), "slow": true},
}
const VIEWS := {"hips": Vector3(0.7, 0.3, 2.3), "right": Vector3(0.0, 0.45, 3.6), "left": Vector3(0.0, 0.45, -3.6), "front": Vector3(3.6, 0.45, 0.0), "back": Vector3(-3.6, 0.45, 0.0)}

var _args := {"out": "", "only": "", "views": "right,left,front,back", "every": "1", "press": "20", "hold": "8", "from": "-0.6", "to": "0.9",
	"court": "cage_concrete", "quick": "", "cross_at": "30", "game_from": "", "dump": ""}
var _rows: Array = []
var _game: Node
var _camera := Camera3D.new()
var _last_toe := Vector3.INF
var _slide := 0.0
var _down := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		if _args.has(parts[0]) and parts.size() == 2:
			_args[parts[0]] = parts[1]
		if parts[0] == "set":
			# set=animation.volley_turn_push:20,animation.kick_shapes.volley.kick_run_out:0.6 : other numbers to try.
			for change in parts[1].split(",", false):
				var way := change.get_slice(":", 0).split(".")
				var at: Variant = Config.get_section(way[0])
				for k in range(1, way.size() - 1):
					at = at[way[k]]
				at[way[-1]] = float(change.get_slice(":", 1))
	await _open()
	for name: String in CASES:
		if _args["only"].is_empty() or _args["only"].split(",").has(name):
			# Played twice: the first time finds the moment the volley leaves.
			var contact := await _play(name, -1)
			await _play(name, contact)
	if not _args["dump"].is_empty():
		FileAccess.open(_args["dump"], FileAccess.WRITE).store_string(JSON.stringify(_rows))
	print("VOLLEY FILM DONE")
	get_tree().quit()


## The match, stopped, with only what the film needs.
func _open() -> void:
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


## Plays a case; returns the frame the volley left (-1: none).
func _play(name: String, contact: int) -> int:
	var setup: Dictionary = CASES[name]
	var ctx: MatchContext = _game.ctx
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
	var b: Player = men[3] if men[3] != a else men[2]
	a.reset_to(setup["striker"], Vector3.RIGHT)
	b.reset_to(setup["crosser"], Vector3.RIGHT)
	b.set_selected(true)
	for p: Player in [a, b]:
		p.handling.reset()
		p._animator.model._phase = 0.0
		p._animator.model._clock = 1.0
		p._animator._clock = 1.0
	for p in ctx.all_players:
		p.visible = p == a or p == b
	ctx.ball.place(b.position + Vector3(0.48, ctx.ball.radius, 0.0))
	ctx.possession.take(b, ctx.ball)
	_last_toe = Vector3.INF
	_slide = 0.0
	_down = 0.0
	var cross_at := int(_args["cross_at"])
	var crossed := -1
	var volleyed := -1
	var kicks := ctx.possession.kick_count
	var played := ""
	var miss := 9.0
	var height := 0.0
	var leaves := Vector3.ZERO
	var look := a.position
	var frames := 260
	for i in range(frames):
		b.intent = PlayerIntent.new()
		b.intent.move = setup["cross"]
		b.intent.aim = Steering.flat(a.position - b.position).normalized()
		# A tap: the game lands the cross where the striker will be (the bar would set its length instead).
		b.intent.pass_pressed = i == cross_at
		b.intent.pass_lofted = i >= cross_at and crossed < 0
		a.intent = PlayerIntent.new()
		a.intent.move = setup["run"] * (0.6 if setup.has("slow") else 1.0)
		if crossed >= 0 and volleyed < 0:
			# Like the person's thumb: he runs to be where his foot meets the ball when it comes down.
			a.intent.move = _to_meet(a, ctx, setup["run"] != Vector3.ZERO)
		a.intent.aim = Vector3(1.0, 0.0, -a.position.z * 0.05).normalized()
		if crossed >= 0:
			var press := crossed + int(_args["press"])
			a.intent.shoot_held = i >= press and i < press + int(_args["hold"])
			if a.intent.move == Vector3.ZERO:
				a.intent.face = Steering.flat(ctx.ball.position - a.position)
		var last_ball := ctx.ball.position
		for p: Player in [a, b]:
			DribbleAssist.adjust(p, ctx)
			# As in a match: he turns to the ball that comes to him.
			p.reception.guide(p, ctx, DT)
			p.move(DT, ctx.court, ctx.possession.holder == p)
		for p: Player in [a, b]:
			p.handling.update(DT, p, ctx)
		if ctx.possession.kick_count > kicks:
			kicks = ctx.possession.kick_count
			if crossed < 0:
				crossed = i
				b.set_selected(false)
				a.set_selected(true)
			elif volleyed < 0 and ctx.possession.last_kicker == a:
				volleyed = i
				leaves = ctx.ball.velocity
		_game._ball.simulate(DT, ctx.court)
		_game._ball._show()
		ctx.events.clear()
		for p in ctx.all_players:
			p.update_look(DT)
		if not a._animator.action.is_empty() and a._animator.lead > 0.0:
			played = a._animator.clip
		look = look.lerp(a.position, 0.35)
		if volleyed == i:
			miss = _foot_to(a, last_ball)
			height = last_ball.y
		if contact >= 0 and absi(i - contact) <= 18:
			# The standing foot: how far it slides while it is down.
			var sk := ModelLibrary.find(a.get_node("Body"), "Skeleton3D") as Skeleton3D
			var other := "Left" if a._animator.side > 0.0 else "Right"
			var toe := sk.global_transform * sk.get_bone_global_pose(a._animator.model._bones[other + "ToeBase"]).origin
			if OS.get_cmdline_user_args().has("debug=2"):
				print("  toe off %d %s stand_w %.2f" % [i - contact, toe.snappedf(0.01), a._animator.model.limbs.stand_weight])
			if toe.y < 0.07 and _last_toe != Vector3.INF:
				_slide += Vector2(toe.x - _last_toe.x, toe.z - _last_toe.z).length()
				_down += DT
			_last_toe = toe if toe.y < 0.07 else Vector3.INF
		if OS.get_cmdline_user_args().has("debug=1") and crossed >= 0 and volleyed < 0 and i > 100:
			print("  %d ball %s v %s striker %s action %s left %.3f kicks %d" % [i, ctx.ball.position.snappedf(0.01), ctx.ball.velocity.snappedf(0.1), a.position.snappedf(0.01), a._animator.action, a.handling._volley._left, ctx.possession.kick_count])
		if contact >= 0 and OS.get_cmdline_user_args().has("debug=3") and i % 2 == 0 and i > contact - 64 and i < contact + 12:
			print("  yaw %d facing %.0f face %s turn %.0f travel %.0f w %.2f speed %s ball %s way %s action %s" % [i - contact, rad_to_deg(atan2(a.motion.facing.x, a.motion.facing.z)), a.intent.face.snappedf(0.1), rad_to_deg(a._animator._driver._stance.turn), rad_to_deg(a._animator.model.limbs.travel), a._animator.model.action_weight, a.motion.velocity.snappedf(0.1), (ctx.ball.position - a.position).snappedf(0.1), a._animator.next_way.snappedf(0.1), a._animator.action])
		if contact < 0:
			if false:
				print("  %d ball %s v %s striker %s action %s queued %s holder %s" % [i, ctx.ball.position.snappedf(0.01), ctx.ball.velocity.snappedf(0.1), a.position.snappedf(0.01), a._animator.action, a.handling.has_queued_kick(), ctx.possession.holder.name if ctx.possession.holder else "-"])
			if volleyed >= 0 and i > volleyed + 2:
				break
			continue
		var off := i - contact
		if not _args["dump"].is_empty() and absi(off) <= 80:
			_rows.append(_joints(name, a, off))
		if off == 0:
			if OS.get_cmdline_user_args().has("debug=1"):
				var sk := ModelLibrary.find(a.get_node("Body"), "Skeleton3D") as Skeleton3D
				var nm := "Right" if a._animator.side > 0.0 else "Left"
				var toe := sk.global_transform * sk.get_bone_global_pose(a._animator.model._bones[nm + "ToeBase"]).origin
				print("  contact off %d: ball %s striker %s vel %s toe %s expected %s model turn %.0f" % [off, last_ball.snappedf(0.01), a.position.snappedf(0.01), a.motion.velocity.snappedf(0.1), toe.snappedf(0.01),
					Volley.contact_point(a.position, Vector3(1, 0, -a.position.z * 0.05).normalized(), a._animator.side).snappedf(0.01), rad_to_deg(a._animator.model._model.rotation.y)])
		var game_from := crossed - 10 if _args["game_from"].is_empty() else int(_args["game_from"])
		var in_window: bool = off * DT >= float(_args["from"]) and off * DT <= float(_args["to"]) and off % int(_args["every"]) == 0
		var game_window: bool = str(_args["views"]).contains("game") and i >= game_from and off * DT <= float(_args["to"]) + 0.6
		_game._camera.follow(DT, ctx.ball.position, ctx.ball.velocity, ctx.court)
		if _args["out"].is_empty() or not (in_window or game_window):
			continue
		for view: String in _args["views"].split(","):
			if view == "game":
				if not game_window:
					continue
				_game._camera.current = true
			else:
				if not in_window:
					continue
				_camera.current = true
				var middle := look + Vector3.UP * 0.88
				_camera.look_at_from_position(middle + (VIEWS[view] as Vector3), middle, Vector3.UP)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(_args["out"].path_join("%s_%s_%03d.jpg" % [name, view, 500 + off]), 0.92)
	if contact < 0:
		print("VOLLEY FILM %s first pass: cross at %d, volley at %d, foot %.2f m from the ball" % [name, crossed, volleyed, miss])
	if contact >= 0:
		print("VOLLEY FILM %s: cross left at %d, plays %s with the %s foot, volley at %d (%.2f s after the cross), foot %.2f m from the ball, ball %.2f m high, leaves at %.1f m/s, %.1f up, standing foot slides %.2f m/s while down (%.2f s)" % [name, crossed,
			played, "right" if a._animator.side > 0.0 else "left", volleyed, (volleyed - crossed) * DT, miss, height, Vector2(leaves.x, leaves.z).length(), leaves.y, _slide / maxf(0.01, _down), _down])
	return volleyed


## The stick that brings him where the recorded foot meets the ball when it comes down to volley_contact height.
func _to_meet(a: Player, ctx: MatchContext, running: bool) -> Vector3:
	var ball := ctx.ball
	var g := float(Config.get_value("ball", "gravity", 9.81))
	var aim := Vector3(1.0, 0.0, -a.position.z * 0.05).normalized()
	var t := 0.0
	while t < 3.0:
		var y := ball.position.y + ball.velocity.y * t - 0.5 * g * t * t
		if ball.velocity.y - g * t < 0.0 and y <= 0.4:
			break
		t += DT
	var at := Steering.flat(ball.position + ball.velocity * t)
	var side := 1.0 if Steering.flat(-ball.velocity).dot(Vector3(-aim.z, 0.0, aim.x)) >= 0.0 else -1.0
	var spot := at - (Volley.contact_point(Vector3.ZERO, aim, side))
	var to := spot - Steering.flat(a.position)
	var fast := 7.0 if running else 4.0
	return to / maxf(0.2, t) / fast if to.length() > 0.05 else Vector3.ZERO


func _joints(name: String, p: Player, frame: int) -> Dictionary:
	var s := ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D
	var ball: Vector3 = _game.ctx.ball.position
	var row := {"case": name, "frame": frame, "ball": [ball.x, ball.y, ball.z]}
	for bone: String in ["Hips", "Spine2", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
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
