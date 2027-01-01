extends "res://tests/kick_film.gd"
## Films a ball in the air that comes to a player (a cross, a long lofted pass) and how he takes it: on his chest
## (ChestTouch), or as before with the raised foot (chest=0). Lights, places and cameras of kick_film:
##   xvfb-run -a -s "-screen 0 640x720x24" godot --path . --rendering-driver opengl3 --resolution 640x720 \
##     res://tests/chest_film.tscn -- series=right80:0,front:0 out=/tmp/chest view=side,front man=man_0_real every=1
## Headless, without out=: the numbers only ("CHEST" lines). dump=<file>: his joints and the ball at every picture. skin=1: also how far
## the middle of the ball as drawn is from his skin (below its radius: it is in him). Picture 500 is the first after the touch.
## goes=0.1: seconds after the touch when the stick is pushed. clean=0: a heavy touch. The number after the case: pictures of his run before.

## from: degrees to the right of where he goes next (+X) the ball comes from. far: how far the passer is. run: how much of the stick he
## holds before it comes (along `runs`, degrees to the right of +X). goes: the stick after it. near: an opponent that far from him.
const BALLS := {
	"front": {"from": 0.0, "far": 16.0, "goes": 0.0},
	"right30": {"from": 30.0, "far": 16.0, "goes": 0.0},
	"right80": {"from": 80.0, "far": 16.0, "goes": 0.0},
	"left80": {"from": -80.0, "far": 16.0, "goes": 0.0},
	"left30": {"from": -30.0, "far": 16.0, "goes": 0.0},
	"stays_front": {"from": 0.0, "far": 16.0},
	"stays_right": {"from": 80.0, "far": 16.0},
	"stays_left": {"from": -80.0, "far": 16.0},
	"back_to_goal": {"from": 170.0, "far": 14.0, "goes": 0.0},
	"holds_back": {"from": 170.0, "far": 14.0},
	"short": {"from": 20.0, "far": 8.0, "goes": 0.0},
	"long": {"from": 20.0, "far": 24.0, "goes": 0.0},
	"chip": {"from": 20.0, "far": 6.0, "goes": 0.0},
	"walk": {"from": 20.0, "far": 16.0, "run": 0.4, "goes": 0.0},
	"run_front": {"from": 10.0, "far": 18.0, "run": 1.0, "goes": 0.0},
	"run_right": {"from": 45.0, "far": 18.0, "run": 1.0, "goes": 0.0},
	"run_left": {"from": -45.0, "far": 18.0, "run": 1.0, "goes": 0.0},
	# The same, the ball a little too long for his feet: it comes on his chest in his stride.
	"over_front": {"from": 10.0, "far": 18.0, "run": 1.0, "goes": 0.0, "over": 2.5},
	"over_right": {"from": 45.0, "far": 18.0, "run": 1.0, "goes": 0.0, "over": 2.5},
	"over_left": {"from": -45.0, "far": 18.0, "run": 1.0, "goes": 0.0, "over": 2.5},
	"over_wide": {"from": 80.0, "far": 18.0, "run": 1.0, "goes": 0.0, "over": 2.5},
	"sprint": {"from": 10.0, "far": 18.0, "run": 1.0, "goes": 0.0, "sprint": true},
	"behind": {"from": 175.0, "far": 14.0, "run": 1.0, "goes": 0.0},
	"pressed": {"from": 30.0, "far": 16.0, "goes": 0.0, "near": 1.3},
	"turns_back": {"from": 0.0, "far": 16.0, "goes": 180.0},
	# Real ones: a mate runs down the wing and crosses with his own movement (WingCross), the ball leaves when his foot meets it.
	"real_cross": {"from": -80.0, "far": 11.0, "goes": 0.0, "at": Vector3(12.0, 0.0, 1.5), "wing": Vector3(3.0, 0.0, -7.5), "hold": 12},
	"real_cross_right": {"from": 80.0, "far": 11.0, "goes": 0.0, "at": Vector3(12.0, 0.0, -1.5), "wing": Vector3(3.0, 0.0, 7.5), "hold": 12},
	"cross_goal": {"from": 75.0, "far": 14.0, "goes": 0.0, "at": Vector3(13.0, 0.0, -1.0)},
}

var _skin := false
var _clean := true
var _goes_at := 0.1
## hold=: pictures the finger stays on the button for a real cross (how far it goes).
var _hold := 0
## Pictures after the ball meets his chest when he asks for a pass (-1: not), and where the ball was when it left.
var _asks := -1
var _kicked := Vector3.INF
var _skins: Array = []


func _film(name: String) -> void:
	for arg in OS.get_cmdline_user_args():
		match arg.get_slice("=", 0):
			"skin":
				_skin = arg.get_slice("=", 1) == "1"
			"hold":
				_hold = int(arg.get_slice("=", 1))
			"asks":
				_asks = int(arg.get_slice("=", 1))
			"clean":
				_clean = arg.get_slice("=", 1) != "0"
			"goes":
				_goes_at = float(arg.get_slice("=", 1))
			"chest":
				if arg.get_slice("=", 1) == "0":
					Config.get_section("player")["chest_speed_min"] = 999.0
	if not BALLS.has(name):
		return
	var contact := await _receive(name, -1)
	if contact < 0:
		print("CHEST %s: he does not get it" % name)
		return
	_kicked = Vector3.INF
	await _receive(name, contact)
	if _asks >= 0:
		print("CHEST %s: asked at %.2f s, the ball leaves at %.2f s, %.2f m high, %.2f m from him" % [name, _asks * DT, _kicked.x, _kicked.y, _kicked.z])


static func _way(degrees: float) -> Vector3:
	# + to the right of +X, seen from above.
	return Vector3(cos(deg_to_rad(degrees)), 0.0, sin(deg_to_rad(degrees)))


func _receive(name: String, contact: int) -> int:
	var setup: Dictionary = BALLS[name]
	var ctx: MatchContext = _game.ctx
	ctx.rng.seed = 5
	for p in ctx.all_players:
		p.reset_to(Vector3(-18.0 + p.slot_index, 0.0, 11.0 if p.team.index == 0 else -11.0), Vector3.RIGHT)
		p.set_selected(false)
	var a: Player = ctx.teams[0].outfield()[0]
	for p in ctx.teams[0].outfield():
		var body := p.wears.model_scene().get_file().get_basename()
		if BodyDress.is_photo(body) and (_man.is_empty() or body == _man):
			a = p
			break
	DumpBones.dress(a)
	if not _good.is_empty():
		a.preferred_foot = _good
	var b: Player = ctx.teams[0].outfield()[3] if ctx.teams[0].outfield()[3] != a else ctx.teams[0].outfield()[2]
	var run := float(setup.get("run", 0.0))
	var before := 40 + _press
	var from := _way(float(setup["from"]))
	var far := float(setup["far"])
	# Both inside the lines.
	var home: Vector3 = setup.get("at", Vector3(-from.x * far * 0.5 - run * 5.0, 0.0, -from.z * far * 0.5))
	a.reset_to(home, Vector3.RIGHT if run > 0.0 else _way(float(setup["from"]) * 0.6))
	a.sheet["air_control_chance"] = 5.0 if _clean else -5.0
	a.set_selected(true)
	a._ring.visible = _ring
	(_game._ball.get_node("Trail") as Node3D).visible = false
	a._animator.model.stride._phase = 0.0
	a._animator.model._clock = 1.0
	a._animator.model._idle = "idle"
	a._animator._clock = 1.0
	# Where he will be when it comes.
	var there := home + Vector3.RIGHT * run * a.motion.top_speed(bool(setup.get("sprint", false))) * (before / 60.0 + LoftedKick.flight_time(far) * 0.95)
	b.reset_to(there + from * far, -from)
	there -= from * float(setup.get("over", 0.0))
	ctx.ball.place(b.position + b.motion.facing * 0.5 + Vector3.UP * ctx.ball.radius)
	var wing: Vector3 = setup.get("wing", Vector3.ZERO)
	if wing != Vector3.ZERO:
		before = 200
		ctx.possession.last_kicker = null
		b.reset_to(wing, Vector3.RIGHT)
		b.set_selected(true)
		a.set_selected(false)
		ctx.ball.place(b.position + Vector3(0.48, ctx.ball.radius, 0.0))
	ctx.possession.take(b, ctx.ball)
	if setup.has("near"):
		var foe: Player = ctx.teams[1].outfield()[0]
		foe.reset_to(there - from.rotated(Vector3.UP, 1.2) * float(setup["near"]), from)
	var met := -1
	var look := a.position
	var stage := ""
	for i in range(before + 420):
		if wing != Vector3.ZERO and ctx.possession.last_kicker == b and before == 200:
			# It has left his foot: the person has the other one now.
			before = i
			a.set_selected(true)
			b.set_selected(false)
		elif i == before:
			ctx.possession.kicked(b, a, ctx.ball, "pass")
			b.handling.after_kick()
			ctx.ball.kick(LoftedKick.velocity(ctx.ball.position, there - ctx.ball.position, Steering.flat(there - ctx.ball.position).length()), 0.0)
		var stick := PlayerIntent.new()
		var after := contact >= 0 and (i - contact) * DT >= _goes_at or contact < 0 and met >= 0 and (i - met) * DT >= _goes_at
		if after and setup.has("goes"):
			stick.move = _way(float(setup["goes"]))
		elif not after and run > 0.0:
			stick.move = Vector3.RIGHT * run
			stick.sprint = bool(setup.get("sprint", false))
		a.intent = ReceiveAssist.apply(a, stick, ctx) if ctx.possession.holder == null and ctx.possession.pass_target == a else stick
		if _asks >= 0 and contact >= 0 and i == contact + _asks:
			a.intent.pass_pressed = true
			a.intent.kick_power = 0.4
		b.intent = PlayerIntent.new()
		b.intent.face = Steering.flat(ctx.ball.position - b.position)
		if wing != Vector3.ZERO and before == 200:
			b.intent.face = Vector3.ZERO
			b.intent.move = Vector3.RIGHT
			b.intent.aim = Steering.flat(a.position - b.position).normalized()
			b.intent.pass_held = i >= _press and i < _press + (_hold if _hold > 0 else int(setup["hold"]))
			b.intent.pass_lofted = i >= _press
		for p: Player in [a, b]:
			DribbleAssist.adjust(p, ctx)
			p.reception.guide(p, ctx, DT)
			p.move(DT, ctx.court, ctx.possession.holder == p)
		var kicks := ctx.possession.kick_count
		for p: Player in [a, b]:
			p.handling.update(DT, p, ctx)
		if contact >= 0 and i > contact and ctx.possession.kick_count > kicks and ctx.possession.last_kicker == a and _kicked == Vector3.INF:
			_kicked = Vector3((i - contact) * DT, ctx.ball.position.y, a.flat_distance_to(ctx.ball.position))
		_game._ball.simulate(DT, ctx.court)
		_game._ball._show()
		ctx.events.clear()
		for p in ctx.all_players:
			p.update_look(DT)
		if met < 0 and i > before and _met(a, ctx):
			met = i
			stage = a._animator.action
			if contact >= 0:
				print("CHEST %s: %s, ball %.2f m high, %.2f m from him, he goes %.1f m/s, his place misses it by %.2f m" % [name, stage, ctx.ball.position.y,
					a.flat_distance_to(ctx.ball.position), Steering.flat(a.motion.velocity).length(), _off(a)])
		look = look.lerp(a.position, 0.3)
		if _view == "game":
			_game._camera.follow(DT, ctx.ball.position, ctx.ball.velocity, ctx.court)
		if contact < 0:
			if OS.get_cmdline_user_args().has("trace=1") and i >= before and i % 5 == 0:
				print("%d ball %s v %s him %s goes %s act %s stage %s target %s holder %s" % [i - before, ctx.ball.position, ctx.ball.velocity, a.position, a.motion.velocity, a._animator.action,
					a.handling.chest.stage if "chest" in a.handling else -1, ctx.possession.pass_target == a, ctx.possession.holder])
			if met >= 0 and i > met + 2:
				return met
			continue
		var off := i - contact
		if not _dump.is_empty() and off * DT >= _from and off * DT <= _to:
			var row := _joints(name, a, off)
			row["action"] = a._animator.action
			row["has"] = ctx.possession.holder == a
			row["face"] = [a.motion.facing.x, a.motion.facing.z]
			row["speed"] = Steering.flat(a.motion.velocity).length()
			if _skin:
				row["skin"] = _to_skin(a, _game._ball._visual.global_position)
			_rows.append(row)
		if not _out.is_empty() and off * DT >= _from and off * DT <= _to and off % _every == 0:
			for view in _views:
				await _picture(view, look, "%s%s_%03d.jpg" % [_prefix, name, 500 + off])
		if off * DT > _to:
			break
	return met


## The ball is his, or has just bounced off him.
func _met(a: Player, ctx: MatchContext) -> bool:
	if "chest" in a.handling and a.handling.chest.stage == 1:
		return false
	return ctx.possession.holder == a or a.handling._air_kick == ctx.possession.kick_count


func _off(a: Player) -> float:
	return a.handling.chest.off.length() if "chest" in a.handling else 0.0


## How far this point is from his skin as it is drawn (his bones move it as on the graphics chip); below 0: inside.
func _to_skin(p: Player, at: Vector3) -> float:
	if _skins.is_empty() or _skins[0] != p:
		_skins = [p, []]
		for mesh in p._animator.model._meshes:
			if mesh.mesh == null or mesh.skin == null or not mesh.visible or mesh.name.contains("hadow"):
				continue
			for s in range(mesh.mesh.get_surface_count()):
				var arrays := mesh.mesh.surface_get_arrays(s)
				var tail: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				if tail.size() < 500:
					continue
				(_skins[1] as Array).append([mesh, tail, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS]])
	var best := INF
	for part: Array in _skins[1]:
		var mesh: MeshInstance3D = part[0]
		var bones := mesh.get_node(mesh.skeleton) as Skeleton3D
		var moves: Array[Transform3D] = []
		for k in range(mesh.skin.get_bind_count()):
			var bone := mesh.skin.get_bind_bone(k)
			if bone < 0:
				bone = bones.find_bone(mesh.skin.get_bind_name(k))
			moves.append(bones.global_transform * bones.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(k))
		var each: int = (part[3] as PackedInt32Array).size() / (part[1] as PackedVector3Array).size()
		var step := maxi(1, (part[1] as PackedVector3Array).size() / 12000)
		for v in range(0, (part[1] as PackedVector3Array).size(), step):
			var here := Vector3.ZERO
			var normal := Vector3.ZERO
			for w in range(each):
				var share: float = part[4][v * each + w]
				if share > 0.0:
					var move := moves[part[3][v * each + w]]
					here += move * (part[1][v] as Vector3) * share
					normal += move.basis * (part[2][v] as Vector3) * share
			var gap := at - here
			var far := gap.length()
			if far < absf(best):
				best = far if gap.dot(normal) >= 0.0 else -far
	return best
