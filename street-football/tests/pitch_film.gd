extends Node
## The same start on courts of several sizes, with the game's camera, to choose a size by eye.
##   xvfb-run -a -s "-screen 0 1200x540x24" godot --path . --rendering-driver opengl3 --resolution 1200x540 \
##     --fixed-fps 60 res://tests/pitch_film.tscn -- out=/tmp/film court=50x28 case=run
## case=run: the person's man runs with the ball from his goal line to the other. case=play: the person's side
## (BalanceBot) has the ball in its half, everybody at the place the game gives him at that size, and the match goes on.
## case=attack: the same action whatever the size and the speeds: he sprints up the wing with the ball, passes to the man
## in the middle, who shoots; everybody else is played by the game.
## still=150: only the picture of that step; with top=1 also the whole court seen from above. place=<court id>. seed=. from=<share of the
## court>, side=<share of the half width>: where the ball starts. view=close|normal|wide.
## try=player.sprint_speed:6.5,...: other numbers (ConfigTry).
## Pictures: <out>/<case>/0000.jpg..., 30 a second. "PITCH ..." lines say what happened.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")

var _out := ""
var _case := "run"
var _seed := 3
## Several starts in a row without a screen, to find a good one.
var _seeds: Array[int] = []
var _top := false
var _view := "normal"
var _from := 0.4
var _side := 0.0
var _frames := 660
## Only this step is saved (and the court from above), not the film.
var _still := -1
var _match: Node
var _shot := 0


class Runner extends HumanInput:
	func read(_attacking: bool, _clearing: bool = false) -> PlayerIntent:
		var intent := PlayerIntent.new()
		intent.move = Vector3.RIGHT
		intent.sprint = true
		return intent


## The thumbs of the attack: what they do depends on where he is, never on the time.
class Attack extends HumanInput:
	var ctx: MatchContext
	var human: HumanControl
	var wing := -1.0
	var till := 0.74
	var step := "run"
	var held := 0
	var said: Array[String] = []
	var frame := 0

	func read(_attacking: bool, _clearing: bool = false) -> PlayerIntent:
		frame += 1
		var intent := PlayerIntent.new()
		var me := human.controlled
		var team := me.team
		var mine := ctx.possession.holder == me
		var goal := Vector3(team.target_goal_x(ctx.court), 0.0, 0.0)
		match step:
			"run":
				var end := Vector3(team.frac_to_x(till + 0.05, ctx.court), 0.0, wing * ctx.court.half_width * 0.72)
				intent.move = Steering.flat(end - me.position).normalized()
				intent.sprint = true
				if team.to_frac(me.position.x, ctx.court) > till:
					_go("pass")
			"pass":
				var mate := _mate(me)
				intent.move = Steering.flat(mate.position + mate.motion.velocity * 0.35 - me.position).normalized()
				held += 1
				intent.pass_held = held < 7
				if held >= 7 and not mine and ctx.possession.last_kicker == me:
					_go("meet")
			"meet":
				intent.move = Steering.flat(goal - me.position).normalized()
				if mine and me != ctx.possession.last_kicker:
					_go("shoot")
			"shoot":
				intent.move = Steering.flat(goal + Vector3(0.0, 0.0, -wing * 1.0) - me.position).normalized()
				held += 1
				intent.shoot_held = held > 6 and held < 30
				if held >= 30 and not mine:
					_go("after")
			"after":
				intent.move = Steering.flat(goal - me.position).normalized() * 0.5
		return intent

	func _go(next: String) -> void:
		said.append("%s %.2f" % [next, frame / 60.0])
		step = next
		held = 0

	## The man nearest the spot in front of their goal.
	func _mate(me: Player) -> Player:
		var spot := Vector3(me.team.frac_to_x(0.8, ctx.court), 0.0, 0.0)
		var best: Player = null
		for p in me.team.outfield():
			if p != me and (best == null or p.flat_distance_to(spot) < best.flat_distance_to(spot)):
				best = p
		return best


func _ready() -> void:
	ConfigTry.apply(OS.get_cmdline_user_args())
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"case": _case = parts[1]
			"seed": _seed = int(parts[1])
			"seeds": _seeds.assign(Array(parts[1].split(",")).map(func(v: String) -> int: return int(v)))
			"top": _top = parts[1] == "1"
			"view": _view = parts[1]
			"from": _from = float(parts[1])
			"side": _side = float(parts[1])
			"frames": _frames = int(parts[1])
			"still": _still = int(parts[1])
			"place": MatchSetup.court_id = parts[1]
			"formation": MatchSetup.formation_id = parts[1]
			"court":
				var size := parts[1].split("x")
				CourtData.test_size = Vector2(float(size[0]), float(size[1]))
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = 600.0
	MatchSetup.test_seed = _seed
	MatchSetup.difficulty = "normal"
	SaveGame.in_memory = true
	TranslationServer.set_locale("fr")
	if DisplayServer.get_name() != "headless":
		RenderingServer.render_loop_enabled = false
	_all.call_deferred()


func _all() -> void:
	for one in _seeds if not _seeds.is_empty() else [_seed]:
		_seed = one
		MatchSetup.test_seed = one
		await _film()
		_match.queue_free()
		await get_tree().process_frame
	print("PITCH FILM DONE: %d pictures" % _shot)
	get_tree().quit()


func _film() -> void:
	_match = MATCH_SCENE.instantiate()
	add_child(_match)
	for i in range(3):
		await get_tree().physics_frame
	var ctx: MatchContext = _match.ctx
	var home: Team = ctx.teams[0]
	for p in home.players:
		p.motion.speed_factor = 1.0
	var human := HumanControl.new(home)
	_match._touch.visible = false
	_match._human = human
	_match._camera.apply_preset(_view)
	_match._hud.hide_message()
	_match.flow.state = MatchFlow.State.PLAYING
	var dir := _out.path_join(_case)
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(dir)
	if _case == "run":
		await _run(ctx, home, human, dir)
	else:
		await _play(ctx, home, human, dir)


## From goal line to goal line with the ball, the thumb on SPRINT; the others stand along the far side.
func _run(ctx: MatchContext, home: Team, human: HumanControl, dir: String) -> void:
	var court := ctx.court
	var man: Player = null
	for p in home.outfield():
		if man == null or p.motion._sprint_mult > man.motion._sprint_mult:
			man = p
	var i := 0
	for p in ctx.all_players:
		if p == man:
			continue
		p.reset_to(Vector3(lerpf(-0.42, 0.42, i / 8.0) * court.length, 0.0, -court.half_width + 1.6), Vector3.BACK)
		p.lead(Vector3.ZERO)
		i += 1
	man.reset_to(Vector3(-court.half_length + 0.4, 0.0, 0.0), Vector3.RIGHT)
	ctx.possession.reset(ctx.ball)
	ctx.ball.place(man.position + Vector3.RIGHT * 0.5 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(man, ctx.ball)
	human.select(man)
	_match.set("_input", Runner.new(_match._touch))
	_match._camera.snap_to(ctx.ball.position, court)
	var arrived := -1.0
	for f in range(_frames):
		await get_tree().physics_frame
		for p in ctx.all_players:
			if p != man:
				p.lead(Vector3.ZERO)
		if arrived < 0.0 and man.position.x > court.half_length - 0.75:
			arrived = (f + 1) / 60.0
			print("PITCH RUN %.0fx%.0f: %.2f s with the ball, energy %.2f" % [court.length, court.width, arrived, man.energy])
		if f % 2 == 0 and not dir.is_empty():
			_save(dir)
		if arrived > 0.0:
			break


func _play(ctx: MatchContext, home: Team, human: HumanControl, dir: String) -> void:
	var court := ctx.court
	ctx.possession.reset(ctx.ball)
	ctx.ball.place(Vector3(home.frac_to_x(_from, court), ctx.ball.radius, _side * court.half_width))
	for team: Team in ctx.teams:
		team.brain.reset()
		for p in team.players:
			var at := Vector3(team.own_goal_x(court) + team.attack_sign * 1.0, 0.0, 0.0) if p.is_keeper \
				else FormationPositions.slot_target(p, ctx, team == home)
			p.reset_to(at, Vector3(team.attack_sign, 0.0, 0.0))
	var man := home.closest_outfield_to(ctx.ball.position)
	man.reset_to(ctx.ball.position - Vector3(home.attack_sign * 0.5, ctx.ball.radius, 0.0), Vector3(home.attack_sign, 0.0, 0.0))
	ctx.possession.take(man, ctx.ball)
	human.select(man)
	var hands := Attack.new(_match._touch)
	if _case == "attack":
		hands.ctx = ctx
		hands.human = human
		hands.wing = signf(_side) if _side != 0.0 else -1.0
		_match.set("_input", hands)
	else:
		var bot := BalanceBot.new(_match._touch)
		bot.ctx = ctx
		bot.human = human
		bot.rng.seed = _seed
		_match.set("_input", bot)
	_match._camera.snap_to(ctx.ball.position, court)
	var events: Array[String] = []
	var kick := ctx.possession.kick_count
	var goal_at := -1
	for f in range(_frames):
		await get_tree().physics_frame
		if ctx.possession.kick_count != kick:
			kick = ctx.possession.kick_count
			events.append("%.1f %s %s" % [f / 60.0, "home" if ctx.possession.last_kicker.team == home else "away", ctx.possession.last_kick_kind])
		if (f % 2 == 0 if _still < 0 else f == _still) and not dir.is_empty():
			_save(dir)
			if f == _still:
				print("PITCH COST %.0fx%.0f: %d draw calls, %d triangles" % [court.length, court.width,
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		if f == _still and _top and not dir.is_empty():
			await _from_above(court, dir)
			break
		if _match.flow.scores[0] + _match.flow.scores[1] > 0 and goal_at < 0:
			goal_at = f
		if goal_at >= 0 and f > goal_at + 45:
			break
	print("PITCH PLAY %.0fx%.0f seed %d: score %s at %.1f s, %s [%s]" % [court.length, court.width, _seed, str(_match.flow.scores), goal_at / 60.0, ", ".join(events), ", ".join(hands.said)])


## The whole court from above, always 34 m from top to bottom: sizes compare as they are. The places of the men
## and the ball are printed (PITCH TOP), to draw them larger.
func _from_above(court: CourtData, dir: String, tag: String = "") -> void:
	if dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	var cam := Camera3D.new()
	_match.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 34.0
	cam.look_at_from_position(Vector3(0.0, 40.0, 0.0), Vector3.ZERO, Vector3.FORWARD)
	cam.make_current()
	cam.force_update_transform()
	_match._hud.visible = false
	# From so high the sun's shadows are only spots.
	(_match.get_node("Sun") as DirectionalLight3D).shadow_enabled = false
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/top%s.jpg" % [dir, tag], 0.93)
	var places := []
	for p in _match.ctx.all_players:
		places.append([p.team.index, p.is_keeper, snappedf(p.position.x, 0.01), snappedf(p.position.z, 0.01)])
	print("PITCH TOP%s %s" % [tag, JSON.stringify({"men": places, "ball": [_match.ctx.ball.position.x, _match.ctx.ball.position.z]})])
	_match._hud.visible = true
	_match._camera.make_current()
	cam.queue_free()


func _save(dir: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [dir, _shot], 0.93)
	_shot += 1
