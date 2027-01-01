class_name HoldOff
extends RefCounted
## Body against body at a walk or standing: an opponent comes up against the man with the ball, in front of him, at his side or at
## his back. They lean on each other for about a second, the ball stays between their feet, and only then somebody has it: the
## one who loses his footing first. The man with the ball gives way first: it is knocked loose on the other one's side. The
## opponent gives way first: he is left behind. With his back to him, and with more strength, the man with the ball holds longer.
## Running side by side it is BodyDuel. Called by BodyDuel; he loses his footing in Footing, the body is BallStance.
## Numbers: data/config/player.json (hold_*).


## `b` is against `a`, who has the ball, and neither of them is on his way past the other.
static func against(a: Player, b: Player, ctx: MatchContext) -> bool:
	if ctx.possession.holder != a or not BodyDuel._on_his_legs(a) or not BodyDuel._on_his_legs(b) or a.ball_in_hands:
		return false
	var to := Steering.flat(b.position - a.position)
	var gap := to.length()
	# Once they lean they stay together a little further apart.
	var reach := _n("hold_reach", 0.3) + (_n("hold_keeps", 0.12) if a.footing.held_by == b else 0.0)
	if gap < 0.01 or gap > a.radius + b.radius + reach:
		return false
	if ctx.ball.position.y > _n("duel_ball_height", 1.0) or a.flat_distance_to(ctx.ball.position) > _n("hold_ball_distance", 1.1):
		return false
	if a.footing.free_of == b and a.footing.free_left > 0.0:
		return false
	var run_a := Steering.flat(a.motion.velocity)
	var run_b := Steering.flat(b.motion.velocity)
	if run_a.length() > _n("hold_speed_most", 4.0):
		return false
	# He is running off, or the other one runs past him.
	return (run_b - run_a).dot(to / gap) < _n("hold_parting", 2.2)


## They lean on each other for one more picture.
static func lean(a: Player, b: Player, ctx: MatchContext, delta: float) -> void:
	var to := Steering.flat(b.position - a.position)
	var gap := maxf(0.01, to.length())
	var way := to / gap
	if a.footing.held_by != b:
		a.footing.begin_hold(b, ctx.rng.randf_range(_n("hold_luck_least", 0.7), _n("hold_luck_most", 1.4)))
		b.footing.begin_hold(a, ctx.rng.randf_range(_n("hold_luck_least", 0.7), _n("hold_luck_most", 1.4)))
	a.touch_body(way, b)
	b.touch_body(-way, a)
	var edge := clampf((ShoulderCharge.duel_power(a) - ShoulderCharge.duel_power(b)) * _n("duel_strength_factor", 0.01), -0.35, 0.35)
	var touching := gap < a.radius + b.radius + _n("hold_touch", 0.22)
	if b.intent.move.dot(-way) > -0.3:
		# He stays on him, step for step.
		var with_him := Steering.flat(a.motion.velocity) - way * clampf((gap - a.radius - b.radius - _n("hold_rest", 0.16)) * 4.0, -0.5, 1.2)
		b.motion.velocity = b.motion.velocity.lerp(with_him, 1.0 - exp(-_n("hold_follow", 7.0) * delta))
	if touching:
		# The one who leans harder moves the other one, slowly.
		a.motion.velocity -= way * _n("hold_shove", 1.6) * (0.5 - edge) * delta
		b.motion.velocity += way * _n("hold_shove", 1.6) * (0.5 + edge) * delta
	a.footing.hold(_wear(a, b, edge, _shelter(a, way, ctx)) * delta, delta)
	b.footing.hold(_wear(b, a, -edge, _n("hold_wear_other", 0.9)) * delta, delta)
	if a.footing.gives_way():
		_ball_goes(a, b, way, ctx)
	elif b.footing.gives_way():
		_left_behind(b, a, -way, ctx)


## What the man with the ball loses of his footing: little with his back to the other one and the ball in front of him, much with the
## ball on the other one's side.
static func _shelter(a: Player, way: Vector3, ctx: MatchContext) -> float:
	var ball := Steering.flat(ctx.ball.position - a.position)
	var open := 0.5 + 0.5 * clampf(ball.normalized().dot(way) if ball.length() > 0.15 else a.motion.facing.dot(way), -1.0, 1.0)
	return lerpf(_n("hold_wear_back", 0.55), _n("hold_wear_open", 1.5), open)


static func _wear(p: Player, other: Player, hold: float, share: float) -> float:
	var wear := _n("hold_wear", 0.42) * (1.0 - 2.0 * hold) * share * p.footing.luck
	if other.team.tuning != null:
		wear *= lerpf(1.0, other.team.tuning.duel_force, _n("hold_force_share", 0.6))
	return wear


## The ball is knocked loose, beside the one who has won.
static func _ball_goes(a: Player, b: Player, way: Vector3, ctx: MatchContext) -> void:
	_steps_back(a, -way, ctx)
	var right := Vector3(-way.z, 0.0, way.x)
	var side := 1.0 if Steering.flat(ctx.ball.position - a.position).dot(right) >= 0.0 else -1.0
	ctx.possession.release(ctx.ball)
	a.handling.block_control(_n("hold_loser_waits", 0.5))
	ctx.ball.kick((way + right * side * _n("hold_ball_aside", 0.8)).normalized() * _n("hold_ball_speed", 2.6), 0.0)
	ctx.possession.touched(b)
	ctx.stats.balls_won[b.team.index] += 1
	ctx.emit_event("tackle_won", ctx.ball.position)
	_over(a, b)


static func _left_behind(b: Player, a: Player, away: Vector3, ctx: MatchContext) -> void:
	_steps_back(b, -away, ctx)
	_over(a, b)


## He gives way: a step or two back, slower for a moment.
static func _steps_back(p: Player, away: Vector3, ctx: MatchContext) -> void:
	p.motion.velocity += away * _n("hold_stagger_push", 2.6)
	if not p.handling.has_queued_kick():
		p.animate("stumble", BodyDuel._side(p, away))
	ctx.emit_event("duel_stagger", p.position)


static func _over(a: Player, b: Player) -> void:
	for one: Array in [[a, b], [b, a]]:
		one[0].footing.end_hold(one[1], _n("hold_free_seconds", 1.0))


static func _n(key: String, fallback: float) -> float:
	return BodyDuel._n(key, fallback)
