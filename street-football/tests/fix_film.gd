extends Node
## Films the four situations of the 0.9.18 phone test in a real match, with the game's own camera
## (what the phone shows): a goal into the net, a sprint with the ball and a small bend of the stick,
## a calm back pass to our keeper, and passes received by different players.
##   xvfb-run -a -s "-screen 0 1280x576x24" godot --path . --rendering-driver opengl3 --resolution 1280x576 \
##     --fixed-fps 60 res://tests/fix_film.tscn -- out=/tmp/film case=goal
## Without a screen (--headless, no out=) it only prints what happened ("FILM ..." lines), which is
## fast and is how the setups were chosen. case: goal, dribble, back_pass, receive (or all).
## Optional: try=N picks a variant of the case (aim, distance), seed=N the match seed.
## Pictures: <out>/<case>/0000.jpg..., 30 a second; then make a video with ffmpeg.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const FRAMES := {"goal": 300, "dribble": 150, "back_pass": 240, "receive": 330, "stride": 200}


## The person's thumb, written frame by frame for each case.
class Scripted extends HumanInput:
	var frame: int = 0
	var plan: Callable

	func read(_attacking: bool, _clearing: bool = false) -> PlayerIntent:
		frame += 1
		var intent := PlayerIntent.new()
		plan.call(frame, intent)
		return intent


var _out := ""
var _cases: Array[String] = ["goal", "dribble", "back_pass", "receive"]
var _try := 0
var _seed := 7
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
			"try": _try = int(parts[1])
			"seed": _seed = int(parts[1])
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = 600.0
	MatchSetup.court_id = "city_night"
	MatchSetup.difficulty = "normal"
	if DisplayServer.get_name() != "headless" and not _out.is_empty():
		RenderingServer.render_loop_enabled = false
	var tries: Array[int] = [_try]
	if _try < 0:
		# A sweep: tries 100..100+N in one run.
		tries.assign(range(100, 100 - _try))
	for t in tries:
		_try = t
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
	var info := {"goal": 0, "own_goal": false, "clips": [], "far": 0.0, "lost": false}
	var setup: Dictionary = call("_setup_" + case_name, ctx, home, away, human, input, info)
	_match._camera.snap_to(ctx.ball.position, ctx.court)
	var dir := ""
	if not _out.is_empty():
		dir = _out.path_join(case_name)
		DirAccess.make_dir_recursive_absolute(dir)
	_shot = 0
	var watched: Array = setup.get("watch", [])
	var last_clip := {}
	var scores := [0, 0]
	for f in range(int(FRAMES[case_name])):
		await get_tree().physics_frame
		if _match.flow.scores != scores:
			for side in range(2):
				if _match.flow.scores[side] > scores[side]:
					info["goal"] = f
					info["own_goal"] = side != 0 if case_name == "back_pass" else false
			scores = _match.flow.scores.duplicate()
		for p: Player in watched:
			var a = p._animator
			if a.action.begins_with("receive") and last_clip.get(p, "") != a.clip:
				info["clips"].append("%s:%s at %.1f m/s" % [p.profile.id, a.clip, Steering.flat(p.motion.velocity).length()])
			last_clip[p] = a.clip if a.action.begins_with("receive") else ""
		if info["goal"] > 0 and f > info["goal"]:
			# How far the ball came back out of the goal, in front of the line (m).
			var out := ctx.court.half_length - absf(ctx.ball.position.x)
			info["back_out"] = snappedf(maxf(float(info.get("back_out", -9.0)), out), 0.01)
		if case_name == "stride":
			var r: Player = setup["runner"]
			if ctx.possession.holder == r:
				var vel := Steering.flat(r.motion.velocity)
				if vel.length() > 1.0:
					var along := Steering.flat(ctx.ball.position - r.position).dot(vel.normalized())
					info["behind"] = snappedf(maxf(float(info.get("behind", 0.0)), -along), 0.01)
				if not info.has("taken"):
					info["taken"] = "%d, ball %.2f m from him, %.2f m along his run" % [f, r.flat_distance_to(ctx.ball.position), Steering.flat(ctx.ball.position - r.position).dot(Steering.flat(r.motion.velocity).normalized())]
		if case_name == "dribble":
			var holder: Player = setup["runner"]
			if ctx.possession.holder == holder:
				info["far"] = maxf(info["far"], holder.flat_distance_to(ctx.ball.position))
			elif f > 10 and not info["lost"]:
				info["lost"] = true
				var now: Player = ctx.possession.holder
				info["lost_at"] = "%d to %s, ball %.1f m away" % [f, "nobody" if now == null else ("an opponent" if now.team != holder.team else "a teammate"), holder.flat_distance_to(ctx.ball.position)]
		if not dir.is_empty() and f % 2 == 0:
			await _save(dir)
	print("FILM %s try=%d %s: %s" % [case_name, _try, setup.get("note", ""), JSON.stringify(info)])
	_match.queue_free()
	await get_tree().process_frame


func _save(dir: String) -> void:
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [dir, _shot], 0.9)
	_shot += 1


## x from our own goal line toward the other goal, z across: a place on the court for `team`.
static func _at(team: Team, ctx: MatchContext, from_own_line: float, z: float) -> Vector3:
	return Vector3(team.own_goal_x(ctx.court) + team.attack_sign * from_own_line, 0.0, z)


static func _keep_away(team: Team, ctx: MatchContext, from_own_line: float) -> void:
	var z := -6.0
	for p in team.players:
		if p.is_keeper:
			p.reset_to(_at(team, ctx, 1.0, 0.0), Vector3(team.attack_sign, 0.0, 0.0))
		else:
			p.reset_to(_at(team, ctx, from_own_line, z), Vector3(team.attack_sign, 0.0, 0.0))
			z += 4.0


static func _give(ctx: MatchContext, p: Player, human: HumanControl) -> void:
	ctx.possession.reset(ctx.ball)
	ctx.ball.place(p.position + p.motion.facing * 0.5 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(p, ctx.ball)
	human.select(p)


## A hard shot from the edge of the area into the far corner (try: other aims, curled).
func _setup_goal(ctx: MatchContext, home: Team, away: Team, human: HumanControl, input: Scripted, _info: Dictionary) -> Dictionary:
	_keep_away(home, ctx, 16.0)
	_keep_away(away, ctx, 14.0)
	var s := home.attack_sign
	var striker: Player = home.outfield()[home.outfield().size() - 1]
	striker.reset_to(_at(home, ctx, ctx.court.length - 10.0, 2.5), Vector3(s, 0.0, 0.0))
	_give(ctx, striker, human)
	var aims := [-1.2, -1.35, 1.2, -1.0]
	var corner := Vector3(home.attack_sign * ctx.court.half_length, 0.0, float(aims[_try % aims.size()]))
	var curled := _try >= 4
	input.plan = func(f: int, intent: PlayerIntent) -> void:
		var way := Steering.flat(corner - striker.position).normalized()
		intent.move = way if f < 40 else Vector3.ZERO
		intent.aim = way
		intent.shoot_held = f >= 20 and f < 20 + 34
		intent.shot_type = "curl" if curled else ""
	return {"watch": []}


## Sprinting with the ball, then the stick bends a little (about 20 degrees), as on the phone.
func _setup_dribble(ctx: MatchContext, home: Team, away: Team, human: HumanControl, input: Scripted, _info: Dictionary) -> Dictionary:
	_keep_away(home, ctx, 4.0)
	_keep_away(away, ctx, 4.0)
	var s := home.attack_sign
	var runner: Player = home.outfield()[1]
	runner.reset_to(_at(home, ctx, 9.0, -6.0), Vector3(s, 0.0, 0.0))
	_give(ctx, runner, human)
	var bends := [22.0, 18.0, 28.0, -22.0]
	var bend := deg_to_rad(float(bends[_try % bends.size()]))
	var straight := Vector3(s, 0.0, 0.25).normalized()
	input.plan = func(f: int, intent: PlayerIntent) -> void:
		var t := f / 60.0
		var way := straight if t < 1.15 + _try * 0.03 else straight.rotated(Vector3.UP, bend * s)
		intent.move = way
		intent.sprint = true
	return {"runner": runner, "watch": []}


## A calm pass back to our own keeper, nobody pressing (try: other places).
func _setup_back_pass(ctx: MatchContext, home: Team, away: Team, human: HumanControl, input: Scripted, _info: Dictionary) -> Dictionary:
	_keep_away(home, ctx, 18.0)
	_keep_away(away, ctx, 24.0)
	var spots := [[11.0, 3.0], [9.0, -4.0], [13.0, 0.0], [8.0, 5.0], [12.0, -2.5], [10.0, 6.0], [7.0, 2.0], [14.0, 4.0]]
	var spot: Array = spots[_try % spots.size()]
	var hold := 6
	var walk := 0.7
	var keeper_at := Vector2(1.0, 0.0)
	var keep_stick := true
	if _try >= 100:
		# A sweep of random calm back passes (headless): place, power, his run, where the keeper stands.
		var rng := RandomNumberGenerator.new()
		rng.seed = _try
		spot = [rng.randf_range(6.0, 20.0), rng.randf_range(-9.0, 9.0)]
		hold = rng.randi_range(4, 22)
		walk = [0.0, 0.5, 1.0][rng.randi_range(0, 2)]
		keeper_at = Vector2(rng.randf_range(0.5, 3.0), rng.randf_range(-1.3, 1.3))
		keep_stick = rng.randf() < 0.6
	var defender: Player = home.outfield()[0]
	var keeper := home.keeper
	keeper.reset_to(_at(home, ctx, keeper_at.x, keeper_at.y), Vector3(home.attack_sign, 0.0, 0.0))
	defender.reset_to(_at(home, ctx, float(spot[0]), float(spot[1])), Vector3(-home.attack_sign, 0.0, 0.0))
	_give(ctx, defender, human)
	input.plan = func(f: int, intent: PlayerIntent) -> void:
		var way := Steering.flat(keeper.position - defender.position).normalized()
		intent.aim = way
		# The thumb stays on the stick toward our goal after the pass, as when he ran back with the ball.
		intent.move = Vector3(-home.attack_sign, 0.0, 0.0) * (0.0 if f < 30 else maxf(walk, 0.6)) if keep_stick or f < 50 + hold + 10 else Vector3.ZERO
		intent.pass_held = f >= 50 and f < 50 + hold
	return {"watch": [keeper], "note": "stick kept" if keep_stick else "stick released"}


## Passes from the middle to teammates who are moving (the reception animation of each one).
func _setup_receive(ctx: MatchContext, home: Team, away: Team, human: HumanControl, input: Scripted, _info: Dictionary) -> Dictionary:
	_keep_away(away, ctx, 6.0)
	var s := home.attack_sign
	var mates := home.outfield()
	var passer: Player = mates[0]
	passer.reset_to(_at(home, ctx, 16.0, 0.0), Vector3(s, 0.0, 0.0))
	var a: Player = mates[1]
	var b: Player = mates[2]
	var c: Player = mates[mates.size() - 1]
	a.reset_to(_at(home, ctx, 24.0, -6.0), Vector3(s, 0.0, 0.0))
	b.reset_to(_at(home, ctx, 25.0, 5.0), Vector3(s, 0.0, 0.0))
	c.reset_to(_at(home, ctx, 30.0, -1.0), Vector3(s, 0.0, 0.0))
	home.keeper.reset_to(_at(home, ctx, 1.0, 0.0), Vector3(s, 0.0, 0.0))
	_give(ctx, passer, human)
	input.plan = func(f: int, intent: PlayerIntent) -> void:
		var holder: Player = ctx.possession.holder
		if holder == null or holder.team != home:
			return
		# Each one passes to the next after a short run.
		var to: Player = {passer: a, a: b, b: c, c: a}.get(holder, a)
		var way := Steering.flat(to.position - holder.position).normalized()
		intent.aim = way
		intent.move = Vector3(s, 0.0, 0.0) * 0.8
		var held: int = holder.handling.time_on_ball * 60.0
		intent.pass_held = held >= 40 and held < 46
	return {"watch": [a, b, c]}


## Like the user's match video (0:46): a teammate runs forward along the wall, the stick pushed the
## same way, and a pass from behind reaches him on the run: he must take it ahead of him, not run past it.
func _setup_stride(ctx: MatchContext, home: Team, away: Team, human: HumanControl, input: Scripted, _info: Dictionary) -> Dictionary:
	_keep_away(home, ctx, 8.0)
	_keep_away(away, ctx, 6.0)
	var s := home.attack_sign
	var rng := RandomNumberGenerator.new()
	rng.seed = _try
	var gap := 9.0 if _try == 0 else rng.randf_range(5.0, 13.0)
	var aside := 1.5 if _try == 0 else rng.randf_range(0.0, 3.0)
	var sprint := true if _try == 0 else rng.randf() < 0.5
	var hold := 6 if _try == 0 else rng.randi_range(4, 14)
	var passer: Player = home.outfield()[0]
	var runner: Player = home.outfield()[home.outfield().size() - 1]
	passer.reset_to(_at(home, ctx, 12.0, 9.0 - aside), Vector3(s, 0.0, 0.0))
	runner.reset_to(_at(home, ctx, 12.0 + gap, 10.5), Vector3(s, 0.0, 0.0))
	_give(ctx, passer, human)
	var forward := Vector3(s, 0.0, 0.0)
	var first := {"done": false}
	input.plan = func(f: int, intent: PlayerIntent) -> void:
		if ctx.possession.holder == passer:
			intent.aim = Steering.flat(runner.position + forward * 2.0 - passer.position).normalized()
			intent.move = forward * 0.5
			intent.pass_held = f >= 30 and f < 30 + hold
			return
		# Then the thumb pushes forward for the runner, as in the video.
		intent.move = forward
		intent.sprint = sprint
	# The runner already runs before the pass (the computer runs him until he is ours).
	runner.motion.velocity = forward * 4.0
	return {"runner": runner, "watch": [runner], "note": "gap %.1f aside %.1f %s hold %d" % [gap, aside, "sprint" if sprint else "run", hold]}
