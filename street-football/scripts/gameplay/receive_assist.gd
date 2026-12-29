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
	var step := 1.0 / maxf(1.0, _cfg("receive_prediction_rate", 20.0))
	var ball := ctx.forecast.of(ctx.ball, ctx.court, step)
	var place := ctx.ball.position
	var steps := 0
	var horizon := _cfg("receive_prediction_seconds", 2.0)
	var speed := player.motion.top_speed(true) * _cfg("receive_speed_margin", 0.85)
	var reach := _cfg("control_radius", 0.9)
	var max_height := _cfg("control_max_ball_height", 0.6)
	var t := 0.0
	# How far he was from being in time at the step before, and where the ball was.
	var late := 0.0
	var before := Vector3.ZERO
	while t < horizon:
		steps += 1
		place = ball.place(steps)
		t += step
		if place.y > max_height:
			late = 0.0
			continue
		var run := maxf(0.0, player.flat_distance_to(place) - reach)
		var here := Vector3(place.x, 0.0, place.z)
		var short := run - speed * t
		if short <= 0.0:
			# Between two steps: the meeting point glides instead of jumping, and he runs straight.
			return before.lerp(here, late / maxf(0.0001, late - short)) if late > 0.0 else here
		late = short
		before = here
	return Vector3(place.x, 0.0, place.z)


## A through pass is on its way to him: he runs onto it at full speed, without slowing down for it.
static func run_onto(player: Player, ctx: MatchContext) -> PlayerIntent:
	var intent := PlayerIntent.new()
	var goal := Vector3(player.team.target_goal_x(ctx.court), 0.0, 0.0)
	var to := Steering.flat(intercept_point(player, ctx) - player.position)
	if to.length() < _cfg("receive_run_on_distance", 0.4):
		# On the ball's way already: he keeps running toward the goal, it comes to his foot.
		to = Steering.flat(goal - player.position)
	intent.move = to.normalized()
	intent.sprint = true
	return intent


## Where the player a pass is aimed at meets the ball: of the points he can reach in time, the one that
## asks the least change of his run, and soon rather than late (sooner still with an opponent near). The
## earliest point would send him back toward the passer, then make him turn round again.
static func meeting_point(player: Player, ctx: MatchContext) -> Vector3:
	return meeting(player, ctx)[0]


## [meeting_point, seconds until the ball is there].
static func meeting(player: Player, ctx: MatchContext) -> Array:
	var chest := ChestBall.spot(player, ctx)
	if not chest.is_empty():
		# There a little before the ball: the movement begins on the spot.
		return [chest["at"], maxf(0.1, float(chest["t"]) - ChestBall.number("chest_lead", 0.37))]
	var step := 1.0 / maxf(1.0, _cfg("receive_prediction_rate", 20.0))
	var ball := ctx.forecast.of(ctx.ball, ctx.court, step)
	var steps := 0
	var speed := player.motion.top_speed(true) * _cfg("receive_speed_margin", 0.85)
	var reach := _cfg("receive_meet_reach", 0.5)
	var max_height := _cfg("control_max_ball_height", 0.6)
	var change_cost := _cfg("receive_change_cost", 0.12)
	if player.team.opponent != null and player.team.opponent.nearest_distance_to(player.position) < _cfg("receive_settle_room", 3.0):
		change_cost = _cfg("receive_change_cost_pressed", 0.04)
	var run := Steering.flat(player.motion.velocity)
	var best := INF
	var point := Vector3.INF
	var when := 0.0
	var t := 0.0
	var horizon := _cfg("receive_prediction_seconds", 2.0)
	var from := Steering.flat(player.position)
	while t < horizon:
		steps += 1
		var place := ball.place(steps)
		t += step
		if place.y > max_height:
			continue
		var here := Vector3(place.x, 0.0, place.z)
		var to := here - from
		var needed := to.normalized() * maxf(0.0, to.length() - reach) / t
		if needed.length() > speed:
			continue
		var cost := t + (needed - run).length() * change_cost
		if cost < best:
			best = cost
			point = here
			when = t
	return [point, when] if point != Vector3.INF else [intercept_point(player, ctx), 0.0]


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
	assisted.curl_to = intent.curl_to
	var chest := ChestBall.in_stride(player, ctx, stick)
	if chest != Vector3.ZERO:
		assisted.sprint = chest.length() > player.motion.top_speed(false)
		assisted.move = (chest / player.motion.top_speed(assisted.sprint)).limit_length(1.0)
		return assisted
	var stride := _in_stride(player, ctx, stick)
	if stride != Vector3.ZERO:
		assisted.move = stride
		assisted.sprint = intent.sprint
		return assisted
	_go_to_meet(player, ctx, assisted)
	if settling(player, ctx):
		_settle(player, ctx, assisted)
	return assisted


## The same for a player of the AI.
static func ai_intent(player: Player, ctx: MatchContext) -> PlayerIntent:
	var intent := PlayerIntent.new()
	_go_to_meet(player, ctx, intent)
	if settling(player, ctx):
		_settle(player, ctx, intent)
	return intent


static func _settle(player: Player, ctx: MatchContext, intent: PlayerIntent) -> void:
	intent.move = intent.move.limit_length(_cfg("receive_settle_move", 0.6))
	intent.sprint = false
	intent.face = Steering.flat(ctx.ball.position - player.position)


static func _go_to_meet(player: Player, ctx: MatchContext, intent: PlayerIntent) -> void:
	var meet := meeting(player, ctx)
	var to := Steering.flat((meet[0] as Vector3) - player.position)
	var d := to.length()
	if d > 0.15:
		intent.move = to / d * clampf(d / _cfg("receive_arrive_distance", 0.8), 0.0, 1.0)
	intent.sprint = d > _cfg("receive_sprint_distance", 2.5)
	var needed := d / maxf(0.1, float(meet[1]))
	if d > 0.15 and float(meet[1]) > 0.0 and _alone(player, ctx):
		# Nobody near: he arrives with the ball, not before it to stand and wait.
		var pace := needed * _cfg("receive_pace_margin", 1.15) / player.motion.top_speed(false)
		intent.move = to / d * clampf(pace, _cfg("receive_pace_min", 0.3), 1.0)
		intent.sprint = pace > 1.0
	if needed < _cfg("receive_shuffle_speed", 2.0) and d < _cfg("receive_shuffle_distance", 2.0):
		# A few steps to place himself: he keeps looking at the ball.
		intent.face = Steering.flat(ctx.ball.position - player.position)


## The stick already takes him where the ball will be: he keeps running and takes it in his stride,
## bending his run a little toward it. ZERO when he has to go to the ball instead.
static func _in_stride(player: Player, ctx: MatchContext, stick: Vector3) -> Vector3:
	# Not after a skill move: he played the ball to himself and must go and get it.
	if stick.length() < 0.3 or ctx.possession.last_kick_kind != "pass":
		return Vector3.ZERO
	if toward_own_goal(player, ctx, stick):
		# The thumb still holds the way the passer ran (back toward our goal): the keeper or a
		# defender near our goal would take the ball into his own net. He meets it instead.
		return Vector3.ZERO
	var run := stick.normalized() * player.motion.top_speed(false)
	var step := 1.0 / maxf(1.0, _cfg("receive_prediction_rate", 20.0))
	var ball := ctx.forecast.of(ctx.ball, ctx.court, step)
	var steps := 0
	var best := _cfg("receive_stride_miss", 1.1)
	var way := Vector3.ZERO
	var t := 0.0
	var horizon := _cfg("receive_stride_seconds", 1.2)
	var max_height := _cfg("control_max_ball_height", 0.6)
	while t < horizon:
		steps += 1
		var place := ball.place(steps)
		t += step
		var miss := Steering.flat(place - player.position) - run * t
		if place.y <= max_height and miss.length() < best:
			best = miss.length()
			way = (run + miss / maxf(t, 0.25)).normalized()
	return way


## True when `way` leads a player near his own goal (or the keeper anywhere) back toward his own goal
## line: receive_own_goal_room (m) from the line, within receive_own_goal_degrees of straight back.
static func toward_own_goal(player: Player, ctx: MatchContext, way: Vector3) -> bool:
	var team := player.team
	var from_line := (player.position.x - team.own_goal_x(ctx.court)) * team.attack_sign
	if not player.is_keeper and from_line > _cfg("receive_own_goal_room", 12.0):
		return false
	var back := Vector3(-team.attack_sign, 0.0, 0.0)
	return Steering.flat(way).normalized().dot(back) > cos(deg_to_rad(_cfg("receive_own_goal_degrees", 70.0)))


## The pass is about to reach him and no opponent is near: he slows down to control it.
static func settling(player: Player, ctx: MatchContext) -> bool:
	if ctx.possession.last_kick_kind != "pass":
		return false
	var left := FirstTouch.seconds_to_foot(player, ctx)
	if left < 0.0 or left > _cfg("receive_settle_seconds", 0.35):
		return false
	return _alone(player, ctx)


## No opponent within receive_settle_room.
static func _alone(player: Player, ctx: MatchContext) -> bool:
	for p in ctx.all_players:
		if p.team != player.team and p.flat_distance_to(player.position) < _cfg("receive_settle_room", 3.0):
			return false
	return true


static func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
