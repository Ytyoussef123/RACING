extends Node
## Films what the person's player does after a pass or a cross, in a real match with everybody's own head: until the
## ball arrives and a moment after.
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 \
##     --fixed-fps 60 res://tests/watch_pass_film.tscn -- out=/tmp/film case=side,cross_left view=game,right
## Headless with dump=<file>: every bone at every picture (tools/motion_lab/joints.py). case: names of CASES, or all. view: game, or
## near him from the right, left, front, back of the way he runs. body=man_0_real...: his body (his own without it).
## go=0/1: never or always a give-and-go. from, to: seconds from the kick.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
## at: where he starts (m past the middle toward their goal, m to his right); run: how much of the stick, straight on (way: or so);
## pass: the way of the ball (ahead, to his right); mate: where the other one stands; air: a cross (seconds PASS is held).
const CASES := {
	"short": {"at": Vector2(-6.0, 2.0), "run": 0.6, "mate": Vector2(6.0, 7.0)},
	"short_stand": {"at": Vector2(-6.0, 2.0), "run": 0.0, "mate": Vector2(3.0, 9.0)},
	"side": {"at": Vector2(-8.0, -4.0), "run": 1.0, "mate": Vector2(-3.0, 8.0)},
	"side_left": {"at": Vector2(-8.0, 4.0), "run": 1.0, "mate": Vector2(-3.0, -8.0)},
	"back": {"at": Vector2(0.0, 2.0), "run": 1.0, "mate": Vector2(-7.0, -3.0)},
	"ahead": {"at": Vector2(-10.0, 0.0), "run": 1.0, "mate": Vector2(8.0, 2.0)},
	"defender": {"at": Vector2(-17.0, 3.0), "run": 0.8, "mate": Vector2(-3.0, -7.0), "last": true},
	"defender_long": {"at": Vector2(-17.0, -2.0), "run": 0.7, "mate": Vector2(6.0, 6.0), "last": true, "air": 0.5},
	"cross_left": {"at": Vector2(4.0, -10.5), "run": 1.0, "mate": Vector2(17.0, 2.0), "air": 0.42},
	"cross_right": {"at": Vector2(4.0, 10.5), "run": 1.0, "mate": Vector2(17.0, -2.0), "air": 0.42},
	"cross_sprint": {"at": Vector2(0.0, -10.5), "run": 1.0, "sprint": true, "mate": Vector2(17.0, 2.0), "air": 0.42},
	"cross_stand": {"at": Vector2(12.0, -10.5), "run": 0.0, "mate": Vector2(17.0, 2.0), "air": 0.42},
}


class Scripted extends HumanInput:
	var frame: int = 0
	var plan: Callable

	func read(_attacking: bool, _clearing: bool = false) -> PlayerIntent:
		frame += 1
		var intent := PlayerIntent.new()
		plan.call(frame, intent)
		return intent


var _args := {"out": "", "case": "all", "view": "game", "body": "", "go": "", "from": "-0.5", "to": "3.0", "every": "2", "dump": "", "seed": "7", "press": "40", "away": "1.0"}
var _camera := Camera3D.new()
var _dump := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		if parts.size() == 2 and _args.has(parts[0]):
			_args[parts[0]] = parts[1]
	SaveGame.in_memory = true
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = 600.0
	MatchSetup.court_id = "city_night"
	MatchSetup.difficulty = "normal"
	MatchSetup.away_team_id = "rooftop_rebels"
	if DisplayServer.get_name() != "headless" and not _args["out"].is_empty():
		RenderingServer.render_loop_enabled = false
	_camera.fov = 32.0
	add_child(_camera)
	for c: String in CASES:
		if _args["case"] == "all" or _args["case"].split(",").has(c):
			await _film(c)
	if not _args["dump"].is_empty():
		FileAccess.open(_args["dump"], FileAccess.WRITE).store_string(JSON.stringify(_dump))
	print("WATCH PASS FILM DONE")
	get_tree().quit()


func _film(name: String) -> void:
	var setup: Dictionary = CASES[name]
	MatchSetup.test_seed = int(_args["seed"])
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	for i in range(3):
		await get_tree().physics_frame
	var ctx: MatchContext = game.ctx
	var home: Team = ctx.teams[0]
	var away: Team = ctx.teams[1]
	for p in home.players:
		p.motion.speed_factor = 1.0
	var human := HumanControl.new(home)
	var input := Scripted.new(game._touch)
	game._touch.visible = false
	game.set("_input", input)
	game._human = human
	game.flow.state = MatchFlow.State.PLAYING
	var ahead := Vector3(home.attack_sign, 0.0, 0.0)
	var right := Vector3(0.0, 0.0, home.attack_sign)
	var place := func(at: Vector2) -> Vector3: return ahead * at.x + right * at.y
	var men := home.outfield()
	var a: Player = men[1]
	for p in men:
		if (p.role == "DEF") == setup.has("last"):
			a = p
			break
	if not str(_args["body"]).is_empty():
		a.use_model_body("res://assets/art/players/bodies/%s.glb" % _args["body"])
	var others: Array[Player] = []
	for p in men:
		if p != a:
			others.append(p)
	a.reset_to(place.call(setup["at"]), ahead)
	others[0].reset_to(place.call(setup["mate"]), -ahead)
	others[1].reset_to(place.call(Vector2(-14.0 if not setup.has("last") else 10.0, -6.0)), ahead)
	others[2].reset_to(place.call(Vector2(-4.0, 11.0 * (-signf((setup["mate"] as Vector2).y)))), ahead)
	var z := -7.0
	for p in away.outfield():
		p.reset_to(place.call(Vector2(20.0, z)), -ahead)
		z += 4.0
	if not str(_args["go"]).is_empty():
		home.tuning.give_go_chance = float(_args["go"])
	home.tuning.play_chance = 0.0
	ctx.possession.reset(ctx.ball)
	ctx.ball.place(a.position + ahead * 0.5 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(a, ctx.ball)
	human.select(a)
	a._animator.model.stride._phase = 0.0
	a._animator.model._clock = 1.0
	var press := int(_args["press"])
	var hold := int(60.0 * float(setup.get("air", 0.1)))
	input.plan = func(f: int, intent: PlayerIntent) -> void:
		intent.move = ahead * float(setup["run"])
		intent.sprint = setup.has("sprint") and f < press
		if f >= press and ctx.possession.holder == a:
			intent.aim = Steering.flat(others[0].position - a.position).normalized()
		intent.pass_held = f >= press and f < press + hold
		intent.pass_lofted = setup.has("air") and f >= press
	game._camera.snap_to(ctx.ball.position, ctx.court)
	var kicked := -1
	var arrived := -1
	var start := press + hold
	var look := a.position
	var record := {"bones": [], "frames": [], "action": [], "events": [], "ball": [], "speed": [], "rows": []}
	var log_line := {}
	for f in range(start + 20 + int(float(_args["to"]) * 60.0)):
		await get_tree().physics_frame
		await get_tree().process_frame
		if kicked < 0 and ctx.possession.last_kicker == a and ctx.possession.kick_count > 0 and ctx.possession.holder == null:
			kicked = f
			log_line["clip"] = a._animator.clip
			log_line["go"] = a.ai.go_left > 0.0
		if kicked >= 0 and arrived < 0 and ctx.possession.holder != null:
			arrived = f
			log_line["arrives"] = snappedf((f - kicked) / 60.0, 0.01)
			log_line["with"] = "mate" if ctx.possession.holder.team == home else "opponent"
		look = look.lerp(a.position, 0.25)
		if not _args["dump"].is_empty():
			_bones(record, a, ctx, f)
		var since := (f - (start + 8)) / 60.0
		if _args["out"].is_empty() or f % int(_args["every"]) != 0 or since < float(_args["from"]) or since > float(_args["to"]):
			continue
		for view: String in _args["view"].split(","):
			var folder: String = _args["out"].path_join(name).path_join(view)
			DirAccess.make_dir_recursive_absolute(folder)
			if view == "game":
				game._camera.current = true
			else:
				var off: Vector3 = {"right": right * 4.6, "left": right * -4.6, "front": ahead * 4.6, "back": ahead * -4.6}[view]
				_camera.current = true
				_camera.look_at_from_position(look + off * float(_args["away"]) + Vector3.UP * 1.5, look + Vector3.UP * 0.88, Vector3.UP)
			RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [folder, 500 + f - (kicked if kicked >= 0 else start + 8)], 0.9)
	record["kicked"] = kicked
	record["arrived"] = arrived
	_dump[name] = record
	print("WATCH PASS FILM %s: %s" % [name, JSON.stringify(log_line)])
	game.queue_free()
	await get_tree().process_frame


func _bones(record: Dictionary, p: Player, ctx: MatchContext, _f: int) -> void:
	var s := ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D
	if record["bones"].is_empty():
		for k in range(s.get_bone_count()):
			record["bones"].append(s.get_bone_name(k).replace("mixamorig_", "").replace("mixamorig:", ""))
	var all: Array = []
	for k in range(s.get_bone_count()):
		var at := s.global_transform * s.get_bone_global_pose(k)
		var q := at.basis.orthonormalized().get_rotation_quaternion()
		all.append_array([at.origin.x, at.origin.y, at.origin.z, q.x, q.y, q.z, q.w])
	record["frames"].append(all)
	record["action"].append(p._animator.action)
	record["ball"].append([ctx.ball.position.x, ctx.ball.position.y, ctx.ball.position.z])
	record["speed"].append(p.motion.velocity.length())
	record["rows"].append([p.position.x, p.position.z, p.motion.velocity.x, p.motion.velocity.z, p.motion.facing.x, p.motion.facing.z])
