class_name Containment
extends RefCounted
## The defender sent to the man with the ball does not throw himself at him: he gets between him and
## our goal, stays contain_room (m) away, facing him and moving with him, and goes in when it is the
## moment: after contain_seconds, when the ball is loose from the carrier's feet, near our goal, or
## while his side presses back. After going in for contain_go_seconds he steps back again. While a pass
## goes to an opponent he only runs at the ball when it comes by near him.
## Used by SupportAI for the chaser. Numbers: data/config/ai.json (contain_*; room and seconds by
## difficulty).


## What he does while he keeps his distance, or null when he goes in at the ball (SupportAI._chase).
static func intent_for(player: Player, carrier: Player, delta: float, ctx: MatchContext) -> PlayerIntent:
	var s := player.ai
	if s.contain_man != carrier:
		s.contain_man = carrier
		s.contain_left = _wait(player, ctx)
		s.contain_go = 0.0
		s.going_in = false
	if s.contain_go > 0.0:
		s.contain_go -= delta
		return null
	var run := Steering.flat(carrier.motion.velocity)
	var at_his_back := _at_his_back(player, carrier, run)
	if _must_go(player, carrier, ctx):
		if not s.going_in:
			s.going_in = true
			s.body_first = at_his_back or ctx.rng.randf() < _n("hold_first_chance", 0.6)
		return null
	s.going_in = false
	var to_goal := _to_goal(player, carrier.position, ctx)
	var room := _room(player, carrier, to_goal, run)
	if player.flat_distance_to(carrier.position) < room + _n("contain_near", 1.0):
		# At the back of a man who goes slowly he comes up against him sooner, with his body.
		s.contain_left -= delta * (_n("hold_back_hurry", 3.0) if at_his_back else 1.0)
		if s.contain_left <= 0.0:
			s.contain_left = _wait(player, ctx)
			s.contain_go = _n("contain_go_seconds", 0.9)
			s.body_first = at_his_back or ctx.rng.randf() < _n("hold_first_chance", 0.6)
			return null
	var intent := _keep_off(player, carrier, carrier.position + run * _n("contain_lead_seconds", 0.25), to_goal, room, ctx)
	if player.flat_distance_to(carrier.position) < room and run.dot(to_goal) > _n("contain_turn_speed", 3.2):
		# The carrier runs at him: he turns and runs with him instead of going backward too slowly.
		intent.face = Vector3.ZERO
		intent.sprint = true
	return intent


## A pass of the other side on its way: he waits for the man it goes to, unless he can be on its way
## before that man (within contain_cut_distance). Null: he goes for the ball (nobody's ball, or his to cut).
static func waiting_for(player: Player, ctx: MatchContext) -> PlayerIntent:
	var man := ctx.possession.pass_target
	if man == null or man.team == player.team or _pressing(player):
		return null
	var at := ReceiveAssist.meeting_point(man, ctx)
	var cut := ReceiveAssist.intercept_point(player, ctx)
	if player.flat_distance_to(cut) < _n("contain_cut_distance", 3.5) \
			and ctx.ball.position.distance_to(cut) < ctx.ball.position.distance_to(at):
		return null
	var to_goal := _to_goal(player, at, ctx)
	return _keep_off(player, man, at, to_goal, _room(player, man, to_goal, Vector3.ZERO), ctx)


## The carrier gets past him on the way to our goal: only then he runs at his shoulder (BodyDuel.beside).
static func is_passed(player: Player, carrier: Player, ctx: MatchContext) -> bool:
	var to_goal := _to_goal(player, carrier.position, ctx)
	return Steering.flat(carrier.motion.velocity).normalized().dot(to_goal) > _n("contain_past_dot", 0.6) \
		and Steering.flat(player.position - carrier.position).dot(to_goal) < _n("contain_past_ahead", 0.4)


## Between the man at `at` and our goal, `room` from him, facing the ball.
static func _keep_off(player: Player, man: Player, at: Vector3, to_goal: Vector3, room: float, ctx: MatchContext) -> PlayerIntent:
	var spot := AttackShape.clamp_to_court(at + to_goal * room, ctx.court)
	spot = AttackShape.around_carrier(player, spot, man, room * 0.8)
	var to := Steering.flat(spot - player.position)
	var away := player.flat_distance_to(at)
	var intent := PlayerIntent.new()
	if away < _n("contain_face_distance", 5.0):
		intent.face = Steering.flat(ctx.ball.position - player.position)
	if to.length() > _n("contain_still_distance", 0.35):
		intent.move = to.normalized() * clampf(to.length() / _n("contain_slow_distance", 2.0), 0.3, 1.0)
	intent.sprint = away > _n("contain_sprint_distance", 9.0)
	return intent


## No more waiting: his side presses back, the ball is loose from the carrier's feet and his to win, or
## the carrier is about to shoot.
static func _must_go(player: Player, carrier: Player, ctx: MatchContext) -> bool:
	if _pressing(player):
		return true
	if carrier.flat_distance_to(Vector3(player.team.own_goal_x(ctx.court), 0.0, 0.0)) < _n("contain_goal_distance", 10.0):
		return true
	var loose := carrier.flat_distance_to(ctx.ball.position)
	return loose > _n("contain_loose_ball", 1.2) and player.flat_distance_to(ctx.ball.position) < loose + _n("contain_loose_margin", 0.3)


static func _pressing(player: Player) -> bool:
	return player.team.brain != null and player.team.brain.plays.press_left > 0.0


## How far he stays: nearer a carrier who turns his back to our goal, further from one who runs at him.
static func _room(player: Player, carrier: Player, to_goal: Vector3, run: Vector3) -> float:
	var room := player.team.tuning.contain_room
	if carrier.motion.facing.dot(to_goal) < _n("contain_back_dot", -0.2):
		return room * _n("contain_back_mult", 0.75)
	return room + maxf(0.0, run.dot(to_goal)) * _n("contain_run_seconds", 0.3)


static func _at_his_back(player: Player, carrier: Player, run: Vector3) -> bool:
	return run.length() < _n("hold_back_speed", 2.6) \
		and Steering.flat(player.position - carrier.position).normalized().dot(carrier.motion.facing) < _n("hold_back_dot", -0.4)


static func _to_goal(player: Player, from: Vector3, ctx: MatchContext) -> Vector3:
	return Steering.flat(Vector3(player.team.own_goal_x(ctx.court), 0.0, 0.0) - from).normalized()


static func _wait(player: Player, ctx: MatchContext) -> float:
	return player.team.tuning.contain_seconds * ctx.rng.randf_range(0.6, 1.4)


static func _n(key: String, fallback: float) -> float:
	return Steering.num(key, fallback)
