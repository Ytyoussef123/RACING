extends "res://tests/motion_lab.gd"
## Films any situation of the motion lab (MotionLabCases, MoveFilmCases) in the light of a
## real court, from several sides at once, on any body, and writes every bone 60 times a second for
## tools/motion_lab/joints.py (speed jumps, sliding feet, angles outside a human range).
##   xvfb-run -a -s "-screen 0 640x720x24" godot --path . --rendering-driver opengl3 --resolution 640x720 \
##     res://tests/move_film.tscn -- out=/tmp/f case=shot_power body=man_2 views=right,left,front,back from=40 to=90 every=2
## Headless with dump=<file.json> (several cases allowed): the numbers only.
## who: the player filmed (the one the situation is about); body: man_0..2, body_0..3 (empty: his own);
## near: how close (1: whole body, 2: twice closer), aim: height looked at (m; 0.9 = the hips);
## slow=1: as on a slow phone, the movements read at every other picture (FrameRate.full_motion).
## mine=1: he is the one the person plays (his kicks leave sooner).
## foot: his good foot (left, right). set: other numbers to try (set=animation.look_rate:9). phase: his stride at the start (0..1). from, to, every: frames (1/60 s). Pictures: <case>_<view>_<frame>.jpg.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const VIEWS := {"right": Vector3(0.0, 0.0, 1.0), "left": Vector3(0.0, 0.0, -1.0), "front": Vector3(1.0, 0.0, 0.0),
	"back": Vector3(-1.0, 0.0, 0.0), "front_right": Vector3(0.7, 0.0, 0.7), "back_left": Vector3(-0.7, 0.0, -0.7)}

var _game: Node
var _camera: Camera3D
var _opt := {"set": "", "foot": "", "out": "", "case": "dribble", "who": "", "body": "", "views": "right", "from": "0", "to": "100000", "every": "2",
	"near": "1", "aim": "0.95", "phase": "0", "dump": "", "seed": "0", "turn": "1", "wait": "0", "mine": "0", "slow": "0"}
var _look := Vector3.ZERO
var _way := Vector3.RIGHT
## The player it is about, and the seed that ends as its name says.
var _filmed: Player
var _number: int = 1


func _ready() -> void:
	_read_options()
	if not str(_opt["out"]).is_empty():
		DirAccess.make_dir_recursive_absolute(_opt["out"])
		await _build_court()
	var all := {}
	for name: String in str(_opt["case"]).split(","):
		all[name] = await _film(name)
	if not str(_opt["dump"]).is_empty():
		var file := FileAccess.open(_opt["dump"], FileAccess.WRITE)
		file.store_string(JSON.stringify(all))
		file.close()
	print("MOVE FILM DONE")
	get_tree().quit()


## What was asked after -- : name=value. set=animation.look_rate:9,animation.x:2 tries other numbers without changing the files.
func _read_options() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		if parts.size() == 2:
			_opt[parts[0]] = parts[1]
	for change in str(_opt.get("set", "")).split(",", false):
		Config.get_section(change.get_slice(".", 0))[change.get_slice(".", 1).get_slice(":", 0)] = float(change.get_slice(":", 1))


## A real court in the light of a match, nobody on it, and the camera.
func _build_court() -> void:
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 3
	_game = MATCH_SCENE.instantiate()
	get_tree().root.add_child.call_deferred(_game)
	for i in range(4):
		await get_tree().process_frame
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	for child in _game.get_children():
		if child is CanvasLayer:
			child.visible = false
	for p in _game.ctx.all_players:
		p.visible = false
	_game._ball.visible = false
	_camera = Camera3D.new()
	get_tree().root.add_child(_camera)
	_camera.fov = 26.0


func _clear() -> void:
	for p: Player in _cast.values():
		remove_child(p)
		p.free()
	if _ball != null:
		remove_child(_ball)
		_ball.free()
		_ball = null
	_cast.clear()


## The situations it can play, and who gives the orders in them (the test room has more of them).
func _every() -> Dictionary:
	return MoveFilmCases.every()


func _new_cases() -> MoveFilmCases:
	return MoveFilmCases.new()


## Puts everybody of that situation in place: `_filmed` is the one it is about.
func _prepare(name: String) -> Dictionary:
	var setup: Dictionary = _every()[name]
	var more := _new_cases()
	more.pace = int(setup.get("pace", 0))
	more.act = setup.get("act", "")
	more.xmove = str(setup.get("xmove", ""))
	more.xpace = str(setup.get("xpace", "run"))
	more.xdeg = float(setup.get("xdeg", 90))
	more.xsprint = bool(setup.get("xsprint", false))
	_cases = more
	# The seed that ends as its name says, found without pictures.
	var number := int(_opt["seed"])
	if number == 0:
		number = 1
		while setup.has("want") and number < MAX_SEEDS:
			_play(setup, number, {"looks": {}, "bones": []})
			if _seen(str(setup["want"])):
				break
			number += 1
	_clear()
	_ctx = MatchContext.new()
	_ctx.court = CourtData.load_court("cage_concrete")
	_ctx.rng.seed = number
	_ball = BALL_SCENE.instantiate()
	add_child(_ball)
	_ctx.ball = _ball.physics
	var teams: Array[Team] = [Team.new(), Team.new()]
	for i in range(2):
		teams[i].index = i
		teams[i].attack_sign = 1.0 if i == 0 else -1.0
		teams[i].tuning = AiTuning.for_difficulty("normal")
		teams[i].opponent = teams[1 - i]
	var who := str(_opt["who"]) if not str(_opt["who"]).is_empty() else MotionLabCases.about(name)
	for id: String in setup["cast"]:
		var p := _spawn(id, setup["cast"][id], teams, {"looks": {}, "bones": []})
		_cast[id] = p
		if id == who:
			if not str(_opt["foot"]).is_empty():
				p.preferred_foot = str(_opt["foot"])
			if not str(_opt["body"]).is_empty():
				p._animator.model._model.free()
				p.use_model_body("res://assets/art/players/bodies/%s.glb" % _opt["body"])
				p.reset_to(setup["cast"][id]["at"], setup["cast"][id].get("facing", Vector3.RIGHT))
			p._animator.model.stride._phase = float(_opt["phase"])
			if str(_opt["mine"]) == "1":
				p.set_selected(true)
			p._animator.model._clock = 1.0
			p._animator.model._idle = "idle"
	for team in teams:
		_ctx.add_team(team)
	var holder: Player = _cast.get("A")
	_ball.physics.place(holder.position + holder.motion.facing * 0.48 + Vector3.UP * _ball.physics.radius)
	if bool(setup.get("free", false)):
		_ball.physics.place(Vector3(0.0, _ball.physics.radius, -9.0))
	else:
		_ctx.possession.take(holder, _ball.physics)
	_events = []
	_filmed = _cast[who]
	_look = _filmed.position
	_way = _filmed.motion.facing
	FrameRate.stop_watching()
	FrameRate.full_motion = str(_opt["slow"]) != "1"
	_number = number
	return setup


func _film(name: String) -> Dictionary:
	var setup := _prepare(name)
	var star := _filmed
	var skeleton := _skeleton(star)
	var record := {"bones": [], "frames": [], "ball": [], "action": [], "events": [], "facing": [], "speed": [], "inside": [], "held": []}
	for i in range(skeleton.get_bone_count()):
		record["bones"].append(ModelLibrary.short(skeleton.get_bone_name(i)))
	var skip := int(setup.get("skip", 0))
	for i in range(skip + int(setup["frames"])):
		# wait=N: he does the same a little later, in another moment of his stride.
		_step(setup["play"], maxi(0, i - int(_opt["wait"])))
		if star.motion.velocity.length() > 1.0 and str(_opt["turn"]) == "1":
			_way = _way.slerp(star.motion.velocity.normalized(), 0.04) if _way.dot(star.motion.velocity.normalized()) > -0.95 else _way
		_look = _look.lerp(star.position, 0.35)
		var at := i - skip
		if at < 0:
			continue
		if not str(_opt["dump"]).is_empty():
			var row := []
			for bone in range(skeleton.get_bone_count()):
				var g := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
				var q := g.basis.get_rotation_quaternion()
				row.append_array([snappedf(g.origin.x, 0.00001), snappedf(g.origin.y, 0.00001), snappedf(g.origin.z, 0.00001),
					snappedf(q.x, 0.00001), snappedf(q.y, 0.00001), snappedf(q.z, 0.00001), snappedf(q.w, 0.00001)])
			record["frames"].append(row)
			var seen := _ball.physics.shown(1.0)
			record["ball"].append(_round([seen.x, seen.y, seen.z]))
			record["held"].append(1 if star.ball_in_hands else 0)
			record["action"].append(star._animator.clip if not star._animator.action.is_empty() else "")
			record["facing"].append(_round([star.motion.facing.x, star.motion.facing.z]))
			record["inside"].append(_inside(star))
			record["speed"].append(snappedf(star.motion.velocity.length(), 0.001))
		if _camera != null and at >= int(_opt["from"]) and at <= int(_opt["to"]) and at % int(_opt["every"]) == 0:
			for view: String in str(_opt["views"]).split(","):
				_aim(view)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(str(_opt["out"]).path_join("%s_%s_%03d.jpg" % [name, view, at]), 0.92)
	for event in _events:
		record["events"].append([int(event[0]) - skip, event[1]])
	print("MOVE FILM %s seed %d: %s" % [name, _number, _event_list()])
	return record


func _aim(view: String) -> void:
	_camera.current = true
	var near := float(_opt["near"])
	var aim := Vector3(0.0, float(_opt["aim"]), 0.0)
	if view == "game":
		_camera.fov = 26.0
		_camera.look_at_from_position(_look + Vector3(-2.0, 7.0, 13.0), _look + aim, Vector3.UP)
		return
	var ahead := Vector3(_way.x, 0.0, _way.z).normalized()
	var side: Vector3 = VIEWS[view]
	var from := ahead * side.x + ahead.cross(Vector3.UP) * side.z
	_camera.fov = 26.0 / near
	_camera.look_at_from_position(_look + from * 5.2 + Vector3(0.0, 1.15, 0.0), _look + aim, Vector3.UP)


## What the layers of the pose do at this picture: a new join, the ball's foot, the gaps of the feet.
func _inside(p: Player) -> Array:
	var model: ModelBody = p._animator.model
	var limbs := model.limbs
	return _round([model.started, model.started_lead, limbs.foot_side, limbs.foot_weight, limbs.stand_weight,
		limbs._each[0].planter.offset.length(), limbs._each[1].planter.offset.length(), 1.0 if limbs._each[0].planter.planted else 0.0, 1.0 if limbs._each[1].planter.planted else 0.0,
		model.corrects._carry._places[1].glide.value().length(), model.corrects._carry._places[2].glide.value().length(), limbs.crouch, limbs.shift.length()])
