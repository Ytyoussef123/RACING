class_name BodyDuel
extends RefCounted
## Shoulder to shoulder: two opponents who run the same way side by side, near the ball, lean on each
## other. The defender closes the last centimeters, each one shoves the other a little off his line, and
## both lose their footing (Footing), the weaker one and the one with the ball sooner: he staggers, then
## may fall, and the ball is loose. No foul: it is a fair duel, from the side.
## A player who kicks at speed with an opponent on him may fall after his kick.
## At a walk or standing it is HoldOff.
## `beside` is where a defender runs to get there. Numbers: data/config/player.json (duel_*, footing_*).

var _kick_seen: int = -1


## Once per frame while the ball is in play, after PlayerCollisions.
func update(ctx: MatchContext, delta: float) -> void:
	for p in ctx.all_players:
		p.footing.rest(delta)
	for a in ctx.teams[0].players:
		for b in ctx.teams[1].players:
			if side_by_side(a, b, ctx):
				_lean(a, b, ctx, delta)
			elif HoldOff.against(a, b, ctx):
				HoldOff.lean(a, b, ctx, delta)
			elif HoldOff.against(b, a, ctx):
				HoldOff.lean(b, a, ctx, delta)
	_watch_kicks(ctx)
	for p in ctx.all_players:
		if p.footing.fall_in >= 0.0:
			p.footing.fall_in -= delta
			if p.footing.fall_in < 0.0:
				bring_down(p, p.footing.fall_by, ctx)


## Running the same way, close, neither ahead of the other, with the ball near one of them.
static func side_by_side(a: Player, b: Player, ctx: MatchContext) -> bool:
	if not _on_his_legs(a) or not _on_his_legs(b):
		return false
	var to := Steering.flat(b.position - a.position)
	var gap := to.length()
	if gap < 0.01 or gap > a.radius + b.radius + _n("duel_reach", 0.4):
		return false
	if ctx.ball.position.y > _n("duel_ball_height", 1.0) \
			or minf(a.flat_distance_to(ctx.ball.position), b.flat_distance_to(ctx.ball.position)) > _n("duel_ball_distance", 1.8):
		return false
	var run_a := Steering.flat(a.motion.velocity)
	var run_b := Steering.flat(b.motion.velocity)
	if minf(run_a.length(), run_b.length()) < _n("duel_min_speed", 2.5):
		return false
	if run_a.normalized().dot(run_b.normalized()) < _n("duel_same_way", 0.7):
		return false
	return absf((run_a + run_b).normalized().dot(to / gap)) < _n("duel_beside", 0.75)


static func _on_his_legs(p: Player) -> bool:
	return not p.is_keeper and not p.is_down() and p.slide_time <= 0.0 and p.stun_timer <= 0.0 and not p.in_a_trick()


func _lean(a: Player, b: Player, ctx: MatchContext, delta: float) -> void:
	var to := Steering.flat(b.position - a.position)
	var gap := to.length()
	# Straight across their run: nobody is pushed forward or held back.
	var run := (Steering.flat(a.motion.velocity) + Steering.flat(b.motion.velocity)).normalized()
	var across := (to - run * to.dot(run)).normalized()
	a.touch_body(across, b)
	b.touch_body(-across, a)
	var edge := clampf((ShoulderCharge.duel_power(a) - ShoulderCharge.duel_power(b)) * _n("duel_strength_factor", 0.01), -0.4, 0.4)
	var touching := gap < a.radius + b.radius + _n("duel_touch", 0.26)
	for one: Array in [[a, b, across, edge], [b, a, -across, -edge]]:
		var p: Player = one[0]
		var other: Player = one[1]
		var way: Vector3 = one[2]
		var hold: float = one[3]
		var has_ball := ctx.possession.holder == p
		if not touching:
			# The one without the ball leans in, unless he is on his way elsewhere.
			if not has_ball and p.intent.move.dot(way) > -0.3:
				p.motion.velocity += way * _n("duel_close_in", 5.0) * delta
			continue
		p.motion.velocity -= way * _n("duel_shove", 3.0) * (0.5 - hold) * delta
		var wear := _n("duel_wear", 0.4) * lerpf(_n("duel_wear_slow", 0.6), 1.0, Footing.pace(p.motion.velocity.length()))
		wear *= (1.0 - 2.0 * hold) * (_n("duel_wear_ball", 1.25) if has_ball else 1.0)
		if other.team.tuning != null:
			wear *= other.team.tuning.duel_force
		p.footing.press(wear * ctx.rng.randf_range(0.5, 1.5) * delta)
	if touching:
		_settle(a, b, -across, ctx)
		_settle(b, a, across, ctx)


## `away`: from the other one to him.
func _settle(p: Player, other: Player, away: Vector3, ctx: MatchContext) -> void:
	if p.is_down() or other.is_down():
		return
	if p.footing.gives_way():
		p.motion.velocity += away * _n("footing_stagger_push", 0.8)
		if not p.handling.has_queued_kick():
			p.animate("stumble", _side(p, away))
		ctx.emit_event("duel_stagger", p.position)
		# Running fast, he may not catch himself.
		if p.footing.safe_left <= 0.0 and ctx.rng.randf() < _n("footing_stagger_fall_chance", 0.35) * Footing.pace(p.motion.velocity.length()):
			p.footing.fall_in = _n("footing_stagger_fall_seconds", 0.3)
			p.footing.fall_by = other
	elif p.footing.left <= 0.0 and p.footing.safe_left <= 0.0:
		p.motion.velocity += away * _n("footing_fall_push", 1.2)
		bring_down(p, other, ctx)


## He falls in a fair duel and gets up by himself. `by`: who won it (null: he lost his footing alone).
static func bring_down(p: Player, by: Player, ctx: MatchContext) -> void:
	if p.is_keeper or p.is_down():
		return
	if ctx.possession.holder == p:
		ctx.possession.release(ctx.ball)
		ctx.ball.velocity *= _n("duel_ball_keep", 0.7)
		if by != null:
			ctx.possession.touched(by)
			ctx.stats.balls_won[by.team.index] += 1
	if ctx.possession.pass_target == p:
		ctx.possession.pass_target = null
	p.falls.stumble_down()
	p.footing.reset()
	p.footing.safe_left = p.down_time + _n("footing_safe_seconds", 1.5)
	if by != null:
		by.footing.safe_left = _n("footing_safe_seconds", 1.5)
		by.footing.fall_in = -1.0
	ctx.emit_event("duel_fall", p.position)


## A knock from `by` (a won charge or tackle): true when it puts him down.
static func knock(p: Player, by: Player, amount: float, ctx: MatchContext) -> bool:
	if p.is_keeper or not p.footing.knock(amount, p.motion.velocity.length()):
		return false
	bring_down(p, by, ctx)
	return true


## A long ball or a shot, at speed, with an opponent against him: his footing decides if he stays up.
func _watch_kicks(ctx: MatchContext) -> void:
	if ctx.possession.kick_count == _kick_seen:
		return
	_kick_seen = ctx.possession.kick_count
	var p := ctx.possession.last_kicker
	if p == null or p.is_keeper or p.is_down() or p.footing.safe_left > 0.0:
		return
	var near := p.team.opponent.nearest_distance_to(p.position)
	if near > p.radius * 2.0 + _n("duel_kick_reach", 0.5):
		return
	var full := ctx.possession.last_kick_kind == "shot" or ctx.ball.velocity.y > _n("duel_kick_lift", 2.0)
	var chance := (_n("duel_kick_fall_chance", 0.3) + (1.0 - p.footing.left) * 0.5) * Footing.pace(p.motion.velocity.length())
	if ctx.rng.randf() < chance * (1.0 if full else _n("duel_kick_short_mult", 0.2)):
		p.footing.fall_in = _n("duel_kick_fall_seconds", 0.3)
		p.footing.fall_by = null


## Where a defender runs when the carrier gets away from him: at his shoulder, on the side he is
## already, a little ahead. ZERO when it is not the moment (far, in front of him, or the carrier is slow).
static func beside(p: Player, carrier: Player) -> Vector3:
	var run := Steering.flat(carrier.motion.velocity)
	var from := Steering.flat(p.position - carrier.position)
	if run.length() < _n("duel_run_speed", 3.0) or from.length() > _n("duel_run_distance", 2.5):
		return Vector3.ZERO
	var way := run.normalized()
	if from.dot(way) > _n("duel_run_ahead", 0.6):
		return Vector3.ZERO
	var right := Vector3(-way.z, 0.0, way.x)
	var side := 1.0 if from.dot(right) >= 0.0 else -1.0
	return carrier.position + run * _n("duel_run_lead_seconds", 0.3) + right * side * (p.radius + carrier.radius + 0.05)


static func _side(p: Player, way: Vector3) -> float:
	return 1.0 if way.dot(Vector3(-p.motion.facing.z, 0.0, p.motion.facing.x)) >= 0.0 else -1.0


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
