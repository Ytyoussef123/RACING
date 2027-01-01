extends Node
## Where the ball is beside the skin of every man near it, 60 times a second, for tools/motion_lab/ball_skin.py: how often and how
## deep it is inside a body, whether a foot is there when it is played, how far ahead he pushes it.
##   godot --headless --fixed-fps 60 --path . res://tests/ball_skin_lab.tscn -- out=/tmp/x seeds=1 seconds=60
## a whole match, BalanceBot on the person's side (feints=1: he also uses the skill moves and the second pull of the stick). Or
##   ... -- out=/tmp/x case=calm
## the person's man alone, his thumb on the real stick and the real SPRINT button (CASES: seconds, way, how far the stick is pushed, SPRINT).
## man=0..2: which of his men. film=/tmp/f (under xvfb-run, without --headless): the pictures too, by the camera of the match (fov=), or
## near=side: from beside him; hud=1: the stick and the buttons, his fingers in fingers.json.
## Writes <out>.json (names, bodies' skins), <out>.bin (one row for each man near the ball) and <out>.csv (one line a picture).

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const NEAR := 1.7
## Seconds, way of the stick (degrees to his left from +x), how far it is pushed (0..1), SPRINT held. "pull": the second pull of the stick.
const CASES := {
	"calm": [[0.5, 0, 0.0, false], [3.6, 0, 1.0, false], [0.9, 0, 0.0, false]],
	"soft": [[0.5, 0, 0.0, false], [3.6, 0, 0.45, false], [0.9, 0, 0.0, false]],
	"sprint": [[0.4, 0, 0.0, false], [3.4, 0, 1.0, true], [0.9, 0, 0.0, false]],
	"push": [[0.4, 0, 0.0, false], [0.7, 0, 1.0, false], [0.1, 0, 0.3, false], [2.4, 0, 1.0, false], [0.9, 0, 0.0, false]],
	"three": [[0.4, 0, 0.0, false], [2.2, 0, 1.0, false], [1.7, 0, 1.0, true], [0.1, 0, 0.3, true], [1.7, 0, 1.0, true], [0.9, 0, 0.0, false]],
	"turns_calm": [[0.4, 0, 0.0, false], [1.2, 0, 1.0, false], [1.2, 90, 1.0, false], [1.2, 180, 1.0, false], [1.2, 225, 1.0, false], [1.2, 0, 1.0, false], [1.2, -90, 1.0, false], [1.2, 90, 1.0, false]],
	"turns_sprint": [[0.4, 0, 0.0, false], [1.4, 0, 1.0, true], [1.3, 90, 1.0, true], [1.3, 180, 1.0, true], [1.3, 270, 1.0, true], [1.3, 90, 1.0, true]],
	"circle": [[0.4, 0, 0.0, false], [1.0, 0, 1.0, false], [5.0, 360, 1.0, false], [1.0, 360, 1.0, false]],
	"spot": [[0.7, 0, 0.0, false], [0.7, 90, 1.0, false], [0.8, 90, 0.0, false], [0.7, -90, 1.0, false], [0.8, -90, 0.0, false], [0.8, 90, 1.0, false], [0.8, 90, 0.0, false]],
}

var _out := "/tmp/ball_skin"
var _seeds: Array[int] = [1]
var _seconds := 60.0
var _case := ""
var _man := 0
var _film := ""
var _near := ""
var _fov := 0.0
var _feints := false
var _from := 0.0
var _until := 99.0
var _hud := false
var _match: Node
var _bin: FileAccess
var _csv: FileAccess
var _bodies: Dictionary = {}
var _clips: Array[String] = [""]
var _picture := 0
var _index := -1
var _thumb: Thumb = null
var _fingers: Array = []
var _eye: Camera3D = null
var _shot := 0


## His thumb on the glass: the real stick and the real SPRINT button, by the clock of the game.
class Thumb extends HumanInput:
	var plan: Array = []
	var time := 0.0
	var on := false
	var base := Vector2.ZERO
	var knob := Vector2.ZERO
	var held := false

	func _init(touch: TouchControls, steps: Array) -> void:
		super(touch)
		plan = steps

	func read(attacking: bool, clearing: bool = false) -> PlayerIntent:
		var stick := _touch._joystick
		var left := time
		var step: Array = []
		var before: Array = []
		for one: Array in plan:
			if left < float(one[0]):
				step = one
				break
			left -= float(one[0])
			before = one
		time += 1.0 / 60.0
		var push := 0.0 if step.is_empty() else float(step[2])
		var turn := 0.0 if step.is_empty() else float(step[1])
		if plan.size() == 4 and not step.is_empty() and turn == 360.0 and float(step[0]) > 2.0:
			turn = 360.0 * left / float(step[0])
		var way := Vector2.RIGHT.rotated(-deg_to_rad(turn))
		if push > 0.0 and not on:
			base = _touch.size * Vector2(0.16, 0.66)
			knob = base
			stick.begin(0, base, time)
			on = true
		elif push <= 0.0 and on:
			stick.end(time)
			stick.consume_flick()
			on = false
		if on:
			var full := stick.radius * (stick.dead_zone + push * (1.0 - stick.dead_zone))
			# A thumb takes a moment to go there.
			knob = knob.lerp(base + way * full, 0.55)
			stick.drag(knob, time)
		var button: ActionButton = _touch._buttons["sprint"]
		var wants := not step.is_empty() and bool(step[3])
		if wants and not button.is_held():
			button.press(1, button.center)
		elif not wants and button.is_held():
			button.release()
		held = wants
		return super.read(attacking, clearing)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"out": _out = value
			"seeds": _seeds.assign(Array(value.split(",")).map(func(v: String) -> int: return int(v)))
			"seconds": _seconds = float(value)
			"case": _case = value
			"man": _man = int(value)
			"film": _film = value
			"near": _near = value
			"fov": _fov = float(value)
			"feints": _feints = value == "1"
			"hud": _hud = value == "1"
			"from": _from = float(value)
			"until": _until = float(value)
			"light": Settings.real_bodies = value != "1"
	ConfigTry.apply(OS.get_cmdline_user_args())
	Engine.max_fps = 0
	SaveGame.in_memory = true
	MatchSetup.test_mode = true
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	if _film != "":
		DirAccess.make_dir_recursive_absolute(_film)
		RenderingServer.render_loop_enabled = false
	_bin = FileAccess.open(_out + ".bin", FileAccess.WRITE)
	_csv = FileAccess.open(_out + ".csv", FileAccess.WRITE)
	_csv.store_line("picture,seed,time,holder,team,number,mode,x,z,vx,vz,fx,fz,bx,by,bz,bvx,bvy,bvz,touch,lead,side,clip,kick,stick,sprint,knock,controlled,playing")
	var last := After.new()
	last.lab = self
	last.process_priority = 1000
	add_child(last)
	process_priority = -1000
	_next.call_deferred()


func _next() -> void:
	_index += 1
	if _index >= _seeds.size():
		_finish()
		return
	MatchSetup.test_match_seconds = _seconds if _case == "" else 900.0
	MatchSetup.test_seed = _seeds[_index]
	seed(_seeds[_index])
	ModelDriver._men = 0
	_match = MATCH_SCENE.instantiate()
	add_child(_match)
	var place := 0
	for p: Player in _match.ctx.all_players:
		place += 1
		var body := p._animator.model
		body.stride._phase = fposmod(place * 0.37, 1.0)
		body._clock = body.stride._phase * 10.0
		p._animator._clock = fposmod(place * 0.618, 10.0)
	var home: Team = _match.ctx.teams[0]
	for p in home.players:
		p.motion.speed_factor = 1.0
	var human := HumanControl.new(home)
	_match._human = human
	_match._touch.visible = _hud
	if _case == "":
		_match.full_time.connect(func(_a: int, _b: int) -> void: _end.call_deferred())
		human.select(RestartPlacer.most_attacking(home))
		var bot := (Feints.new(_match._touch) if _feints else BalanceBot.new(_match._touch)) as BalanceBot
		bot.ctx = _match.ctx
		bot.human = human
		bot.rng.seed = _seeds[_index]
		_match.set("_input", bot)
	else:
		_alone(human)


## The stand-in, with a skill move or the second pull of the stick now and then.
class Feints extends BalanceBot:
	var next := 1.0
	var pulls := 0.0

	func read(attacking: bool, clearing: bool = false) -> PlayerIntent:
		var intent := super.read(attacking, clearing)
		next -= 1.0 / 60.0
		pulls = maxf(0.0, pulls - 1.0 / 60.0)
		if attacking and ctx.possession.holder == human.controlled and next <= 0.0 and not intent.pass_held and not intent.shoot_held:
			next = rng.randf_range(0.8, 2.0)
			match rng.randi_range(0, 4):
				0: intent.skill_move = "dodge_left"
				1: intent.skill_move = "dodge_right"
				2: intent.skill_move = "roulette"
				3: intent.skill = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
				4: pulls = 1.5
		intent.knock_on = pulls > 0.0 and attacking and intent.move.length() > 0.3
		return intent


func _alone(human: HumanControl) -> void:
	var ctx: MatchContext = _match.ctx
	_match._hud.visible = _hud
	_match.flow.state = MatchFlow.State.PLAYING
	var man: Player = ctx.teams[0].outfield()[_man]
	var i := 0
	for p in ctx.all_players:
		if p != man:
			p.reset_to(Vector3(lerpf(-0.45, 0.45, i / 8.0) * ctx.court.length, 0.0, -ctx.court.half_width + 0.6), Vector3.BACK)
			p.visible = _near == ""
			i += 1
	man.reset_to(Vector3(-6.0 if not _case.contains("turns") else -3.0, 0.0, 1.0), Vector3.RIGHT)
	ctx.possession.reset(ctx.ball)
	ctx.ball.place(man.position + Vector3(0.5, ctx.ball.radius, 0.0))
	ctx.possession.take(man, ctx.ball)
	human.select(man)
	_thumb = Thumb.new(_match._touch, CASES[_case])
	_match.set("_input", _thumb)
	_seconds = 0.0
	for one: Array in CASES[_case]:
		_seconds += float(one[0])
	if _film != "" and (_near != "" or _fov > 0.0):
		_eye = Camera3D.new()
		add_child(_eye)
		_eye.fov = _fov if _fov > 0.0 else 26.0


func _physics_process(_delta: float) -> void:
	if _match == null or _thumb == null:
		return
	for p: Player in _match.ctx.all_players:
		if p != _match._human.controlled:
			p.lead(Vector3.ZERO)
	if _thumb.time >= _seconds:
		_end.call_deferred()


func _end() -> void:
	if _match == null:
		return
	_match.queue_free()
	_match = null
	_thumb = null
	_next.call_deferred()


func done() -> void:
	if _match == null:
		return
	var ctx: MatchContext = _match.ctx
	var ball: Node3D = _match._ball
	var at: Vector3 = (ball.get_node("Visual") as Node3D).global_position
	_picture += 1
	var h: Player = ctx.possession.holder
	var man: Player = h if h != null else _match._human.controlled
	var a := man._animator
	_csv.store_line(",".join([_picture, _seeds[_index], snappedf(_picture / 60.0, 0.001), ctx.all_players.find(h), man.team.index, man.number, Dribbling.mode_of(man, false),
		man.position.x, man.position.z, man.motion.velocity.x, man.motion.velocity.z, man.motion.facing.x, man.motion.facing.z, at.x, at.y, at.z,
		ctx.ball.velocity.x, ctx.ball.velocity.y, ctx.ball.velocity.z, a.touch_time, a.touch_lead, a.touch_side, a.clip if not a.action.is_empty() else "", ctx.possession.kick_count,
		man.intent.move.length(), int(man.intent.sprint), int(man.intent.knock_on), int(ctx.ball.controlled), int(_match.flow.state == MatchFlow.State.PLAYING)].map(func(v: Variant) -> String: return str(v))))
	for i in range(ctx.all_players.size()):
		var p: Player = ctx.all_players[i]
		var where: Vector3 = p._body.global_position
		if Vector2(where.x - at.x, where.z - at.z).length() < NEAR and at.y < 3.0:
			_write(p, i, at, ctx)
	if _film != "":
		_take_picture(man)


func _write(p: Player, i: int, at: Vector3, ctx: MatchContext) -> void:
	var model := p._animator.model
	var a := p._animator
	var s := model._skeleton
	var body := model.worn + ("" if not Settings.real_bodies else "*")
	if not _bodies.has(body):
		_bodies[body] = _skin_of(model, body)
	var skin: Skin = _bodies[body]["skin"]
	var clip := a.clip if not a.action.is_empty() else ""
	if not _clips.has(clip):
		_clips.append(clip)
	var bones: PackedInt32Array = _bodies[body]["bones"]
	var row: PackedFloat32Array = [_picture, i, _bodies.keys().find(body), _clips.find(clip), 1.0 if ctx.possession.holder == p else 0.0,
		a.touch_time, a.touch_lead, a.touch_side, a.action_time, a.lead, at.x, at.y, at.z, p.team.index, 1.0 if p.is_keeper else 0.0, bones.size(),
		p.position.x, p.position.z, p.motion.velocity.x, p.motion.velocity.z, 1.0 if ctx.possession.holder == null else 0.0, 1.0 if p.ball_in_hands else 0.0,
		a.sole_time, ctx.possession.kick_count]
	for k in range(bones.size()):
		var t := s.global_transform * s.get_bone_global_pose(bones[k]) * skin.get_bind_pose(k)
		row.append_array([t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z])
	_bin.store_32(row.size())
	_bin.store_buffer(row.to_byte_array())


## The skin he shows: his points, their normals, bones and shares.
func _skin_of(model: ModelBody, _body: String) -> Dictionary:
	var best: MeshInstance3D = null
	var most := 0
	for mesh in model._meshes:
		if mesh.skin == null or not mesh.visible or mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var count := 0
		for k in range(mesh.mesh.get_surface_count()):
			count += (mesh.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if count > most:
			most = count
			best = mesh
	var points: Array = []
	var ways: Array = []
	var joints: Array = []
	var shares: Array = []
	for k in range(best.mesh.get_surface_count()):
		var arrays := best.mesh.surface_get_arrays(k)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var b: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var each := b.size() / v.size()
		var step := maxi(1, most / 16000)
		for i in range(0, v.size(), step):
			points.append([v[i].x, v[i].y, v[i].z])
			ways.append([n[i].x, n[i].y, n[i].z])
			var j: Array = []
			var s: Array = []
			for q in range(4):
				j.append(b[i * each + q])
				s.append(w[i * each + q])
			joints.append(j)
			shares.append(s)
	var skin := best.skin
	var bones: PackedInt32Array = []
	var names: Array = []
	for k in range(skin.get_bind_count()):
		var bone := skin.get_bind_bone(k)
		if bone < 0:
			bone = model._skeleton.find_bone(skin.get_bind_name(k))
		bones.append(bone)
		names.append(model._skeleton.get_bone_name(bone))
	print("SKIN %s: %s, %d points of %d, %d bones" % [_body, best.name, points.size(), most, bones.size()])
	return {"skin": skin, "bones": bones, "names": names, "points": points, "ways": ways, "joints": joints, "shares": shares}


func _finish() -> void:
	var bodies := {}
	for body: String in _bodies:
		var one: Dictionary = (_bodies[body] as Dictionary).duplicate()
		one.erase("skin")
		one["bones"] = Array(one["bones"])
		bodies[body] = one
	var file := FileAccess.open(_out + ".json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"clips": _clips, "bodies": bodies, "order": _bodies.keys(), "radius": float(Config.get_value("ball", "radius", 0.11)) * float(Config.get_value("animation", "ball_visual_scale", 1.0))}))
	if _film != "":
		FileAccess.open(_film + "/fingers.json", FileAccess.WRITE).store_string(JSON.stringify(_fingers))
	print("BALL SKIN LAB DONE: %d pictures, %d drawn" % [_picture, _shot])
	get_tree().quit()


func _take_picture(man: Player) -> void:
	var t := _thumb.time if _thumb != null else _picture / 60.0
	if t < _from or t > _until:
		return
	if _eye != null:
		var there := man.shown_position(1.0)
		var far := {"side": Vector3(0.6, 0.9, 6.2), "front": Vector3(6.0, 1.2, 1.4), "back": Vector3(-5.6, 1.6, 1.6), "game": Vector3(0.0, 10.4, 16.0)}.get(_near if _near != "" else "game", Vector3(0.0, 10.4, 16.0)) as Vector3
		_eye.look_at_from_position(there + far, there + Vector3(0.35 if _near != "" else 0.0, 0.8 if _near == "" else 0.78, 0.0), Vector3.UP)
		_eye.current = true
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [_film, _shot], 0.93)
	if _thumb != null:
		var button: ActionButton = _match._touch._buttons["sprint"]
		_fingers.append([_thumb.knob.x if _thumb.on else -1.0, _thumb.knob.y if _thumb.on else -1.0, button.center.x if _thumb.held else -1.0, button.center.y if _thumb.held else -1.0,
			Steering.flat(man.motion.velocity).length(), _picture])
	_shot += 1


class After extends Node:
	var lab: Node

	func _process(_delta: float) -> void:
		lab.done()
