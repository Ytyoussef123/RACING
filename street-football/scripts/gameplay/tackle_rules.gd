class_name TackleRules
extends RefCounted
## A tackle: in reach of an opponent's ball, it may knock the ball loose; a miss slows the tackler.
## Tackling when nobody has the ball is a slide for nothing (he is slow to get up).
## Numbers: data/config/player.json (tackle_*), plus the AI difficulty bonus.


## slide: the human's TACKLE (and the AI now and then). Otherwise a standing tackle: decided when
## the foot reaches the ball, a miss slows him.
static func attempt(tackler: Player, ctx: MatchContext, slide: bool = true) -> bool:
	var possession := ctx.possession
	var carrier := possession.holder
	var ball := ctx.ball
	if not slide:
		if carrier == null or carrier.team == tackler.team:
			return false
		# The leg swings first (tackle_swing_seconds): it is decided when the foot is there (stab_update).
		tackler.handling.stab_left = _cfg("tackle_swing_seconds", 0.12)
		tackler.acts.animate_kick("tackle_stand", 0.0, tackler.handling.stab_left, tackler.motion.facing)
		return false
	# TACKLE is a slide: a running slide at speed, a slide tackle from slow or standing. He slides
	# on along his way, and the ball is his if it comes in reach during the slide (slide_update).
	var speed := Steering.flat(tackler.motion.velocity).length()
	var running := speed >= _cfg("slide_run_speed", 2.5)
	if SlideTackle.plays(speed):
		tackler.animate("tackle_run", SlideTackle.leg(tackler, ball.position, tackler.acts.leg_coming(0.1)), 0.0, 0.0, SlideTackle.CLIP)
	else:
		tackler.animate("tackle_run" if running else "tackle")
	tackler.falls.start_slide(_cfg("slide_seconds", 0.8), maxf(speed * _cfg("slide_speed_mult", 1.2), _cfg("slide_min_speed", 4.5)))
	tackler.tackle_pending = true
	return _resolve(tackler, ctx)


## Called every frame: a standing tackle whose foot has just reached the ball is decided.
static func stab_update(tackler: Player, ctx: MatchContext, delta: float) -> void:
	if tackler.handling.stab_left < 0.0:
		return
	tackler.handling.stab_left -= delta
	if tackler.handling.stab_left > 0.0:
		return
	tackler.handling.stab_left = -1.0
	tackler.tackle_pending = true
	var carrier := ctx.possession.holder
	if not _resolve(tackler, ctx) and carrier != null and carrier.team != tackler.team \
			and not carrier.ball_in_hands and Fouls.leg_contact(tackler, carrier, ctx):
		tackler.tackle_pending = false
		return
	if tackler.tackle_pending:
		tackler.tackle_pending = false
		tackler.stun_timer = _cfg("tackle_whiff_stun", 0.35)


## Called every frame: a slide in progress wins (or misses) the ball when it comes in reach; a
## slide that never reaches it is a miss (the tackler is slow to get up).
static func slide_update(tackler: Player, ctx: MatchContext, delta: float) -> void:
	if tackler.slide_wins != null:
		_foot_comes(tackler, ctx, delta)
		return
	if Fouls.slide_contact(tackler, ctx):
		tackler.tackle_pending = false
		return
	if not tackler.tackle_pending:
		return
	if tackler.slide_time <= 0.0:
		tackler.tackle_pending = false
		tackler.stun_timer = maxf(tackler.stun_timer, _cfg("tackle_whiff_stun", 0.35))
		return
	_resolve(tackler, ctx)


static func _resolve(tackler: Player, ctx: MatchContext) -> bool:
	var possession := ctx.possession
	var carrier := possession.holder
	var ball := ctx.ball
	if carrier == null or carrier.team == tackler.team:
		return false
	if tackler.flat_distance_to(ball.position) > _cfg("tackle_reach", 1.3):
		return false
	tackler.tackle_pending = false
	if is_protected(carrier, ctx):
		tackler.stun_timer = _cfg("tackle_whiff_stun", 0.35)
		return false
	if ctx.rng.randf() >= success_chance(tackler, carrier, ball):
		tackler.stun_timer = _cfg("tackle_fail_stun", 0.6)
		return false
	tackler.slide_judged = true
	if tackler.slide_time > 0.0:
		# Won, but the ball leaves when his foot is there (it was 30 to 50 cm away).
		tackler.slide_wins = carrier
		tackler.slide_wins_left = _cfg("slide_touch_wait", 0.15)
		_foot_comes(tackler, ctx, 0.0)
		return true
	_take(tackler, carrier, ctx)
	return true


## The foot of a slide that has won the ball is on its way to it.
static func _foot_comes(tackler: Player, ctx: MatchContext, delta: float) -> void:
	tackler.slide_wins_left -= delta
	var there := tackler.flat_distance_to(ctx.ball.position) <= _cfg("slide_touch_reach", 0.8)
	if not there and tackler.slide_wins_left > 0.0 and tackler.slide_time > 0.0:
		return
	var carrier := tackler.slide_wins
	tackler.slide_wins = null
	# He may have played it in the meantime.
	if ctx.possession.holder == carrier:
		_take(tackler, carrier, ctx)
		tackler.slide_took = 0.0


## The ball is knocked away from `carrier`.
static func _take(tackler: Player, carrier: Player, ctx: MatchContext) -> void:
	var possession := ctx.possession
	var ball := ctx.ball
	possession.release(ball)
	carrier.handling.block_control(_cfg("tackle_victim_cooldown", 0.6))
	carrier.animate("tackled", -1.0 if tackler.preferred_foot == "left" else 1.0)
	if tackler.slide_time > 0.0:
		ball.kick(tackler.motion.facing * _cfg("tackle_ball_speed", 2.5), 0.0)
	else:
		ball.kick(_way_past(tackler, carrier, ball) * _cfg("tackle_through_speed", 4.0), 0.0)
		carrier.stun_timer = maxf(carrier.stun_timer, _cfg("tackle_victim_stun", 0.3))
	possession.touched(tackler)
	ctx.stats.balls_won[tackler.team.index] += 1
	ctx.emit_event("tackle_won", ball.position)
	# The slide takes the ball, and often his legs with it.
	if tackler.slide_time > 0.0:
		BodyDuel.knock(carrier, null, _cfg("tackle_slide_knock", 0.7), ctx)


## Where a standing tackle sends the ball: on along his run, past the carrier on the side it is already.
static func _way_past(tackler: Player, carrier: Player, ball: BallPhysics) -> Vector3:
	var ahead := tackler.motion.facing
	var right := Vector3(-ahead.z, 0.0, ahead.x)
	var off := (ball.position - carrier.position).dot(right)
	if absf(off) < 0.08:
		off = (tackler.position - carrier.position).dot(right)
	return (ahead + right * (1.0 if off >= 0.0 else -1.0) * _cfg("tackle_through_aside", 0.6)).normalized()


## Tackler's tackling, the AI difficulty bonus, the carrier's balance (harder to knock over), and
## where the tackler comes from (`ball` given): see way_in.
static func success_chance(tackler: Player, carrier: Player, ball: BallPhysics = null) -> float:
	var chance := tackler.stat("tackle_success", _cfg("tackle_success", 0.55))
	if tackler.team.tuning != null:
		chance += tackler.team.tuning.tackle_success_bonus
	chance += carrier.stat("tackle_resist", 0.0)
	if ball != null:
		chance *= way_in(tackler, carrier, ball)
	return clampf(chance, 0.05, 0.95)


## How open the ball is to the tackler: 1 from the side, down to 1 - tackle_behind_penalty when the
## carrier's body is between him and the ball, up to 1 + tackle_front_bonus from the ball's side.
static func way_in(tackler: Player, carrier: Player, ball: BallPhysics) -> float:
	var to_carrier := Steering.flat(carrier.position - tackler.position)
	var to_ball := Steering.flat(ball.position - carrier.position)
	if to_carrier.length() < 0.01 or to_ball.length() < _cfg("tackle_open_distance", 0.15):
		return 1.0
	var hidden := to_carrier.normalized().dot(to_ball.normalized())
	if hidden > 0.0:
		return 1.0 - hidden * _cfg("tackle_behind_penalty", 0.6)
	return 1.0 - hidden * _cfg("tackle_front_bonus", 0.15)


## A keeper with the ball in his hands (always inside his goal area) cannot be tackled; with the
## ball at his feet he can, like anyone.
static func is_protected(carrier: Player, _ctx: MatchContext) -> bool:
	return carrier.ball_in_hands


static func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
