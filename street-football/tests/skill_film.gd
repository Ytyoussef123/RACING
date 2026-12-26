extends Node
## Films the skill moves asked with the SPRINT button in a real match, with the game's camera:
## L. Achterbosch runs at a defender and the thumb presses SPRINT again and slides the finger:
## left (dodge left), right (dodge right, at normal speed) or down (roulette).
##   xvfb-run -a -s "-screen 0 1280x576x24" godot --path . --rendering-driver opengl3 --resolution 1280x576 \
##     --fixed-fps 60 res://tests/skill_film.tscn -- out=/tmp/film case=dodge
## Headless without out= it only prints what happened ("FILM ..." lines). case: dodge, dodge_run,
## roulette (or all). On a build without the moves the same thumb only sprints (the "before").

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const FRAMES := {"dodge": 170, "dodge_run": 190, "roulette": 200}
const SLIDE := {"dodge": "dodge_left", "dodge_run": "dodge_right", "roulette": "roulette"}


class Scripted extends HumanInput:
	var frame: int = 0
	var plan: Callable

	func read(_attacking: bool, _clearing: bool = false) -> PlayerIntent:
		frame += 1
		var intent := PlayerIntent.new()
		plan.call(frame, intent)
		return intent


var _out := ""
var _cases: Array[String] = ["dodge", "dodge_run", "roulette"]
var _seed := 7
var _gap := 7.0
var _near := 3.2
var _match: Node
var _shot := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"case":
				if parts[1] != "all":
					_cases.assign([parts[1]])
			"seed": _seed = int(parts[1])
			"gap": _gap = float(parts[1])
			"near": _near = float(parts[1])
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = 600.0
	MatchSetup.court_id = "city_night"
	MatchSetup.difficulty = "normal"
	if DisplayServer.get_name() != "headless" and not _out.is_empty():
		RenderingServer.render_loop_enabled = false
	for c in _cases:
		await _film(c)
	print("FILM DONE")
	get_tree().quit()


func _film(case_name: String) -> void:
	MatchSetup.test_seed = _seed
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
	_keep_away(home, ctx, 6.0)
	_keep_away(away, ctx, 4.0)
	var runner: Player = home.outfield()[home.outfield().size() - 1]
	for p in home.outfield():
		if p.profile != null and p.profile.id == "leon_achterbosch":
			runner = p
	var start := _at(home, ctx, 12.0, 0.5)
	runner.reset_to(start, Vector3(s, 0.0, 0.0))
	var defender: Player = away.outfield()[0]
	# In the sprint dodge the defender comes a little to his right, so he dodges left (the person's example).
	var aside := 1.2 * s if case_name == "dodge" else 0.0
	defender.reset_to(start + Vector3(s * (_gap + 3.0), 0.0, aside), Vector3(-s, 0.0, 0.0))
	_give(ctx, runner, human)
	var sprinting := case_name != "dodge_run"
	var info := {}
	# The thumb presses again with the slide when the defender is _near m ahead, the dodge
	# at normal speed to the side away from him (as the person would); in the sprint always left.
	var state := {"press": 100000}
	input.plan = func(f: int, intent: PlayerIntent) -> void:
		intent.move = Vector3(s, 0.0, 0.0)
		var press: int = state["press"]
		if press > 99999 and (defender.position - runner.position).x * s < _near:
			state["press"] = f + 6
			press = f + 6
		# Sprint held, lifted for a moment, then pressed again with the slide (as the person does).
		intent.sprint = sprinting and (f < press - 6 or f >= press)
		if f == press:
			var move: String = SLIDE[case_name]
			if case_name == "dodge_run":
				var right := Vector3(0.0, 0.0, s)
				move = "dodge_left" if (defender.position - runner.position).dot(right) > 0.0 else "dodge_right"
			info["slide"] = move
			intent.set("skill_move", move)
	_match._camera.snap_to(ctx.ball.position, ctx.court)
	var dir := ""
	if not _out.is_empty():
		dir = _out.path_join(case_name)
		DirAccess.make_dir_recursive_absolute(dir)
	_shot = 0
	info.assign({"move": "", "holder_end": "", "past": false})
	# Where the runner is on each picture (for a close crop of the video).
	var spots: Array[String] = []
	for f in range(int(FRAMES[case_name])):
		await get_tree().physics_frame
		for e in ctx.events:
			if str(e.get("kind", "")) == "skill":
				info["move"] = str(e.get("label", ""))
		if runner.roulette.active:
			info["move"] = "roulette"
		elif ctx.possession.last_kick_kind == "skill" and ctx.possession.last_kicker == runner and str(info["move"]).is_empty():
			info["move"] = "skill touch"
		if ctx.possession.holder == runner and (ctx.ball.position.x - defender.position.x) * s > 0.5:
			info["past"] = true
		if not dir.is_empty() and f % 2 == 0:
			var at: Vector2 = _match._camera.unproject_position(runner.position + Vector3.UP * 0.9)
			spots.append("%d %d" % [int(at.x), int(at.y)])
			await _save(dir)
	if not dir.is_empty():
		var file := FileAccess.open(dir.path_join("spots.txt"), FileAccess.WRITE)
		file.store_string("\n".join(spots))
	var holder: Player = ctx.possession.holder
	info["holder_end"] = "nobody" if holder == null else ("him" if holder == runner else ("an opponent" if holder.team != home else "a teammate"))
	info["runner"] = runner.profile.id if runner.profile != null else "?"
	print("FILM %s: %s" % [case_name, JSON.stringify(info)])
	_match.queue_free()
	await get_tree().process_frame


func _save(dir: String) -> void:
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [dir, _shot], 0.9)
	_shot += 1


static func _at(team: Team, ctx: MatchContext, from_own_line: float, z: float) -> Vector3:
	return Vector3(team.own_goal_x(ctx.court) + team.attack_sign * from_own_line, 0.0, z)


static func _keep_away(team: Team, ctx: MatchContext, from_own_line: float) -> void:
	var z := -7.0
	for p in team.players:
		if p.is_keeper:
			p.reset_to(_at(team, ctx, 1.0, 0.0), Vector3(team.attack_sign, 0.0, 0.0))
		else:
			p.reset_to(_at(team, ctx, from_own_line, z), Vector3(team.attack_sign, 0.0, 0.0))
			z += 4.5


static func _give(ctx: MatchContext, p: Player, human: HumanControl) -> void:
	ctx.possession.reset(ctx.ball)
	ctx.ball.place(p.position + p.motion.facing * 0.5 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(p, ctx.ball)
	human.select(p)
