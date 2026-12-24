class_name ReceiveAssist
extends RefCounted
## Receive assist: the player a pass is aimed at runs by himself to the earliest point where he
## can meet the ball, then waits there, so a pass is not lost because the receiver stood still
## or ran the wrong way. The joystick keeps aiming a first-time shot or pass.
## intercept_point() is also used by PRESS and MATCH-UP on a loose ball, and by the AI.
## Numbers: data/config/player.json (receive_*).


## Earliest point of the ball's predicted path (walls included) this player can reach in time,
## or where the ball will be at the end of the prediction.
static func intercept_point(player: Player, ctx: MatchContext) -> Vector3:
	var sim := ctx.ball.copy()
	var step := 1.0 / maxf(1.0, _cfg("receive_prediction_rate", 20.0))
	var horizon := _cfg("receive_prediction_seconds", 2.0)
	var speed := player.motion.top_speed(true) * _cfg("receive_speed_margin", 0.85)
	var reach := _cfg("control_radius", 0.9)
	var max_height := _cfg("control_max_ball_height", 0.6)
	var t := 0.0
	while t < horizon:
		sim.step(step)
		CourtBounds.resolve(sim, ctx.court)
		t += step
		if sim.position.y > max_height:
			continue
		var run := maxf(0.0, player.flat_distance_to(sim.position) - reach)
		if run <= speed * t:
			return Vector3(sim.position.x, 0.0, sim.position.z)
	return Vector3(sim.position.x, 0.0, sim.position.z)


## A through pass is on its way to him: he runs onto it at full speed, without slowing down for it.
static func run_onto(player: Player, ctx: MatchContext) -> PlayerIntent:
	var intent := PlayerIntent.new()
	var goal := Vector3(player.team.target_goal_x(ctx.court), 0.0, 0.0)
	var meet := intercept_point(player, ctx)
	var on := Steering.flat(goal - meet).normalized() * _cfg("receive_run_on_distance", 1.5)
	intent.move = Steering.flat(meet + on - player.position).normalized()
	intent.sprint = true
	return intent


static func apply(player: Player, intent: PlayerIntent, ctx: MatchContext) -> PlayerIntent:
	var assisted := PlayerIntent.new()
	var stick := Steering.flat(intent.move)
	assisted.aim = stick if stick.length() > 0.3 else Vector3(player.team.attack_sign, 0.0, 0.0)
	assisted.shoot_held = intent.shoot_held
	assisted.pass_pressed = intent.pass_pressed
	assisted.through_pressed = intent.through_pressed
	assisted.clear_pressed = intent.clear_pressed
	assisted.pass_held = intent.pass_held
	assisted.through_held = intent.through_held
	assisted.clear_held = intent.clear_held
	assisted.pass_lofted = intent.pass_lofted
	assisted.through_lofted = intent.through_lofted
	assisted.shot_type = intent.shot_type
	var stride := _in_stride(player, ctx, stick)
	if stride != Vector3.ZERO:
		assisted.move = stride
		assisted.sprint = intent.sprint
		return assisted
	var target := intercept_point(player, ctx)
	var to := Steering.flat(target - player.position)
	var d := to.length()
	if d > 0.15:
		assisted.move = to / d * clampf(d / _cfg("receive_arrive_distance", 0.8), 0.0, 1.0)
	assisted.sprint = d > _cfg("receive_sprint_distance", 2.5)
	if settling(player, ctx):
		assisted.move = assisted.move.limit_length(_cfg("receive_settle_move", 0.35))
		assisted.sprint = false
		assisted.face = Steering.flat(ctx.ball.position - player.position)
	return assisted


## The stick already takes him where the ball will be: he keeps running and takes it in his stride,
## bending his run a little toward it. ZERO when he has to go to the ball instead.
static func _in_stride(player: Player, ctx: MatchContext, stick: Vector3) -> Vector3:
	# Not after a skill move: he played the ball to himself and must go and get it.
	if stick.length() < 0.3 or ctx.possession.last_kick_kind != "pass":
		return Vector3.ZERO
	var run := stick.normalized() * player.motion.top_speed(false)
	var sim := ctx.ball.copy()
	var step := 1.0 / maxf(1.0, _cfg("receive_prediction_rate", 20.0))
	var best := _cfg("receive_stride_miss", 1.1)
	var way := Vector3.ZERO
	var t := 0.0
	while t < _cfg("receive_stride_seconds", 1.2):
		sim.step(step)
		CourtBounds.resolve(sim, ctx.court)
		t += step
		var miss := Steering.flat(sim.position - player.position) - run * t
		if sim.position.y <= _cfg("control_max_ball_height", 0.6) and miss.length() < best:
			best = miss.length()
			way = (run + miss / maxf(t, 0.25)).normalized()
	return way


## The pass is about to reach him and no opponent is near: he slows down to control it.
static func settling(player: Player, ctx: MatchContext) -> bool:
	if ctx.possession.last_kick_kind != "pass":
		return false
	var left := FirstTouch.seconds_to_foot(player, ctx)
	if left < 0.0 or left > _cfg("receive_settle_seconds", 0.35):
		return false
	for p in ctx.all_players:
		if p.team != player.team and p.flat_distance_to(player.position) < _cfg("receive_settle_room", 3.0):
			return false
	return true


static func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
