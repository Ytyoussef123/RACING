extends Node
## Films the moves that follow each other in a real match (the person's player, the game's camera): a skill move asked with
## SPRINT, then a hard shot or a cross from the wing; and a hard shot from the wide lane of the team sheet (1-2-1).
##   xvfb-run -a -s "-screen 0 1280x576x24" godot --path . --rendering-driver opengl3 --resolution 1280x576 \
##     --fixed-fps 60 res://tests/moves_film.tscn -- out=/tmp/film case=dodge_shot
## Headless without out= it only prints what happened, one "MOVES ..." line a case: which movement, how long after the
## finger the ball leaves, how far the foot is from it then. case: names of CASES with commas, or all.
## seed=, wait= (frames between the move and the finger on the kick), hold= (frames the kick is held), body= (0..3: which man),
## shown=a,b: the hard shots his team has just shown, so that another one plays. view=side (near, on his right) or left, front, back. dump=<file>: his joints at every frame (tools/motion_lab/smooth.py).

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
## from: where he starts (m past the middle toward their goal, m to his right); move: the slide on SPRINT; then: the kick;
## walk: at his normal speed; way: where a cross is aimed (ahead, to his right).
const CASES := {
	"dodge_shot": {"from": Vector2(-3.0, 2.0), "move": "dodge_left", "then": "shot"},
	"dodge_run_shot": {"from": Vector2(-1.0, -2.0), "move": "dodge_right", "then": "shot", "walk": true},
	"roulette_shot": {"from": Vector2(-3.0, 1.0), "move": "roulette", "then": "shot"},
	"dodge_cross": {"from": Vector2(-1.0, -6.5), "move": "dodge_left", "then": "cross", "way": Vector2(0.35, 0.94)},
	"dodge_cross_right": {"from": Vector2(-1.0, 6.5), "move": "dodge_right", "then": "cross", "way": Vector2(0.35, -0.94)},
	"dodge_run_cross": {"from": Vector2(2.0, -8.0), "move": "dodge_right", "then": "cross", "walk": true, "way": Vector2(0.35, 0.94)},
	"roulette_cross": {"from": Vector2(1.0, -7.0), "move": "roulette", "then": "cross", "way": Vector2(0.35, 0.94)},
	"wide_shot": {"from": Vector2(3.0, 7.5), "move": "", "then": "shot"},
	"wide_shot_left": {"from": Vector2(3.0, -7.5), "move": "", "then": "shot"},
}
const FRAMES := 260


class Scripted extends HumanInput:
	var frame: int = 0
	var plan: Callable

	func read(_attacking: bool, _clearing: bool = false) -> PlayerIntent:
		frame += 1
		var intent := PlayerIntent.new()
		plan.call(frame, intent)
		return intent


var _args := {"out": "", "case": "all", "seed": "7", "wait": "14", "hold": "34", "body": "-1", "view": "game", "dump": "", "every": "2", "near": "3.0", "from": "0", "to": "9999", "shown": ""}
var _match: Node
var _camera := Camera3D.new()
var _rows: Array = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		if parts.size() == 2 and _args.has(parts[0]):
			_args[parts[0]] = parts[1]
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = 600.0
	MatchSetup.court_id = "city_night"
	MatchSetup.difficulty = "normal"
	MatchSetup.formation_id = "1-2-1"
	if DisplayServer.get_name() != "headless" and not _args["out"].is_empty():
		RenderingServer.render_loop_enabled = false
	_camera.fov = 32.0
	add_child(_camera)
	for c: String in CASES:
		if _args["case"] == "all" or _args["case"].split(",").has(c):
			await _film(c)
	if not _args["dump"].is_empty():
		FileAccess.open(_args["dump"], FileAccess.WRITE).store_string(JSON.stringify(_rows))
	print("MOVES FILM DONE")
	get_tree().quit()


func _film(case_name: String) -> void:
	var setup: Dictionary = CASES[case_name]
	MatchSetup.test_seed = int(_args["seed"])
	_match = MATCH_SCENE.instantiate()
	add_child(_match)
	for i in range(3):
		await get_tree().physics_frame
	var ctx: MatchContext = _match.ctx
	var home: Team = ctx.teams[0]
	var away: Team = ctx.teams[1]
	for p in ctx.all_players:
		if p._animator.model == null:
			p.use_model_body()
	for p in home.players:
		p.motion.speed_factor = 1.0
	var human := HumanControl.new(home)
	var input := Scripted.new(_match._touch)
	_match._touch.visible = false
	_match.set("_input", input)
	_match._human = human
	_match.flow.state = MatchFlow.State.PLAYING
	var s := home.attack_sign
	var ahead := Vector3(s, 0.0, 0.0)
	var right := Vector3(0.0, 0.0, s)
	var z := -6.0
	for team: Team in [home, away]:
		for p in team.outfield():
			p.reset_to(ahead * (-9.0 if team == home else -6.0) + right * z, ahead * (1.0 if team == home else -1.0))
			z += 1.7
	var men := home.outfield()
	var runner: Player = men[men.size() - 1]
	for p in men:
		if p.profile != null and p.profile.id == "leon_achterbosch":
			runner = p
	if int(_args["body"]) >= 0:
		runner = men[int(_args["body"]) % men.size()]
	DumpBones.dress(runner)
	var from: Vector2 = setup["from"]
	runner.reset_to(ahead * from.x + right * from.y, ahead)
	var defender: Player = away.outfield()[0]
	var with_move := not str(setup["move"]).is_empty()
	defender.reset_to(runner.position + (ahead * 9.0 if with_move else ahead * -6.0) + right * 0.3, -ahead)
	for p in men:
		if p != runner and p.role == "ATT":
			# Somebody to cross to (the last man stays behind, where the team sheet wants him).
			p.reset_to(ahead * 8.0 - right * signf(from.y) * 5.0, ahead)
			break
	ctx.possession.reset(ctx.ball)
	ctx.ball.place(runner.position + ahead * 0.5 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(runner, ctx.ball)
	human.select(runner)
	for which: String in _args["shown"].split(",", false):
		home.hard_shots.append("kick_hard_" + which)
	var hold := int(_args["hold"])
	var state := {"press": 100000 if with_move else 20, "kick": 100000}
	input.plan = func(f: int, intent: PlayerIntent) -> void:
		intent.move = ahead
		if int(state["press"]) > 99999 and (defender.position - runner.position).dot(ahead) < float(_args["near"]):
			state["press"] = f + 6
		var press: int = state["press"]
		var kick: int = state["kick"]
		var before := f < press - 6 or f >= press
		intent.sprint = not setup.has("walk") and before and f < kick
		if with_move and f == press:
			intent.skill_move = setup["move"]
		if kick > 99999 and f > press + 2 and f >= press + int(_args["wait"]) and not runner.roulette.active:
			state["kick"] = f
			kick = f
		if f >= kick and f < kick + hold:
			intent.shoot_held = setup["then"] == "shot"
			intent.pass_held = setup["then"] == "cross"
		if setup["then"] == "cross" and f >= kick:
			intent.pass_lofted = true
			intent.aim = (ahead * (setup["way"] as Vector2).x + right * (setup["way"] as Vector2).y).normalized()
	_match._camera.snap_to(ctx.ball.position, ctx.court)
	var dir: String = _args["out"]
	if not dir.is_empty():
		dir = dir.path_join(case_name)
		DirAccess.make_dir_recursive_absolute(dir)
	var info := {"who": runner.profile.id if runner.profile != null else "", "move": "", "plays": "none", "leaves": -1, "foot": 9.0, "keeps": ""}
	var kicks := -1
	var last_ball := ctx.ball.position
	var last_foot := 9.0
	var look := runner.position
	var spots: Array[String] = []
	for f in range(FRAMES):
		await get_tree().physics_frame
		for e in ctx.events:
			if str(e.get("kind", "")) == "skill" and str(info["move"]).is_empty():
				info["move"] = str(e.get("label", ""))
		if runner.roulette.active:
			info["move"] = "roulette"
		elif runner._animator.clip == "feint":
			info["move"] = "dodge"
		if f == int(state["kick"]):
			kicks = ctx.possession.kick_count
			info["keeps"] = "him" if ctx.possession.holder == runner else "nobody" if ctx.possession.holder == null else "other"
		var foot := _foot_to(runner, last_ball)
		if kicks >= 0 and ctx.possession.last_kicker == runner and ctx.possession.last_kick_kind in ["shot", "pass"] and ctx.possession.kick_count > kicks and int(info["leaves"]) < 0:
			info["leaves"] = input.frame - int(state["kick"]) - hold
			info["frame"] = f
			info["plays"] = runner._animator.clip
			info["side"] = "right" if runner._animator.side > 0.0 else "left"
			info["foot"] = snappedf(minf(foot, last_foot), 0.01)
		last_foot = foot
		last_ball = ctx.ball.position
		look = look.lerp(runner.position, 0.35)
		if not _args["dump"].is_empty():
			_rows.append(_joints(case_name, runner, f))
		if not dir.is_empty() and f % int(_args["every"]) == 0 and f >= int(_args["from"]) and f <= int(_args["to"]):
			if _args["view"] != "game":
				var off: Vector3 = {"side": right * 4.2, "left": right * -4.2, "front": ahead * 4.2, "back": ahead * -4.2}[_args["view"]]
				_camera.current = true
				_camera.look_at_from_position(look + off + Vector3.UP * 1.3, look + Vector3.UP * 0.88, Vector3.UP)
			var at: Vector2 = get_viewport().get_camera_3d().unproject_position(runner.position + Vector3.UP * 0.9)
			RenderingServer.force_draw(false)
			var picture := get_viewport().get_texture().get_image()
			at *= picture.get_height() / get_viewport().get_visible_rect().size.y
			spots.append("%d %d %d" % [f, int(at.x), int(at.y)])
			picture.save_jpg("%s/%04d.jpg" % [dir, f], 0.9)
	if not dir.is_empty():
		FileAccess.open(dir.path_join("spots.txt"), FileAccess.WRITE).store_string("\n".join(spots))
	info["goals"] = _match.flow.scores.duplicate()
	info["sheet"] = TeamSheet.for_team(home) != null
	print("MOVES %s: %s" % [case_name, JSON.stringify(info)])
	_match.queue_free()
	await get_tree().process_frame


## From his foot (ankle or toes, the one he kicks with) to the skin of the ball.
func _foot_to(p: Player, ball: Vector3) -> float:
	var s := ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D
	var side := "Right" if p._animator.side > 0.0 else "Left"
	var ankle := s.global_transform * s.get_bone_global_pose(p._animator.model._bones[side + "Foot"]).origin
	var toe := s.global_transform * s.get_bone_global_pose(p._animator.model._bones[side + "ToeBase"]).origin
	return Geometry3D.get_closest_point_to_segment(ball, ankle, toe).distance_to(ball) - 0.11


func _joints(name: String, p: Player, frame: int) -> Dictionary:
	var s := ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D
	var ball: Vector3 = _match.ctx.ball.position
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
