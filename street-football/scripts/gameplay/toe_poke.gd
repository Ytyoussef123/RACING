class_name ToePoke
extends RefCounted
## A defender will be on the ball before the next touch: the man with the ball stretches his leg and pokes it past him with the tip of his shoe, a
## step earlier than he would play it (Dribbling asks). Only then: a touch that comes in time is always the better one.
## Numbers: data/config/player.json (poke_*).

const STEP := 1.0 / 60.0

## Seconds until the tip of his shoe is there (0: no poke on its way), and how the ball leaves it (m/s, flat).
var left: float = 0.0
var goes: Vector3 = Vector3.ZERO


func stop() -> void:
	left = 0.0


## Does he have to poke it now? Then his leg sets off. `mine`: seconds until his next touch (-1: none soon); `slows`: what the ball loses (m/s2).
func starts(player: Player, ctx: MatchContext, to_ball: Vector3, dir: Vector3, mine: float, slows: float) -> bool:
	var ball := ctx.ball
	if ball.position.y > ball.radius + 0.1 or player.footing.stagger_left > 0.0:
		return false
	var rival := _comes_for_it(player, ctx)
	if rival == null:
		return false
	var rolls := Steering.flat(ball.velocity)
	var his := _lost(player, rival, ctx, to_ball, rolls, rolls, 0.0, dir, mine if mine >= 0.0 else _n("poke_foresees", 0.5), slows)
	if his < 0.0:
		return false
	# The soonest that his stretched leg gets to it.
	var lead := _n("poke_lead", 0.1)
	var closes := rolls - Steering.flat(player.motion.velocity)
	while lead < his and not _stretches(to_ball + closes * lead, player.motion.facing):
		lead += STEP
	if lead >= his:
		return false
	goes = _past(player, rival, ctx, to_ball, rolls, lead, dir)
	if goes == Vector3.ZERO:
		return false
	left = lead
	player.animate_touch(0.0, lead, false, goes.normalized(), TouchChoice.TOES)
	return true


## One step of the game while the leg is on its way. True: the ball leaves his toes now.
func goes_on(delta: float, ball: BallPhysics) -> bool:
	left -= delta
	if left > 0.002:
		return false
	left = 0.0
	ball.velocity.x = goes.x
	ball.velocity.z = goes.z
	return true


## The nearest opponent on his feet who goes for the ball.
func _comes_for_it(player: Player, ctx: MatchContext) -> Player:
	var near := _n("poke_sees", 2.5)
	var out: Player = null
	for other: Player in player.team.opponent.players if player.team != null and player.team.opponent != null else []:
		var to := Steering.flat(ctx.ball.position - other.position)
		if to.length() < near and other.down_time <= 0.0 and other.stun_timer <= 0.0 and Steering.flat(other.motion.velocity).dot(to) >= 0.0:
			near = to.length()
			out = other
	return out


## Seconds until that man has the ball (-1: not within `within`), which rolls by `rolls` (m/s) for `lead` seconds, then by `then`. Both men run
## on: he the way he goes (`dir`), the other after the ball. `to_ball`: from his middle.
static func _lost(player: Player, rival: Player, ctx: MatchContext, to_ball: Vector3, rolls: Vector3, then: Vector3, lead: float, dir: Vector3, within: float, slows: float) -> float:
	var ball := Vector3.ZERO
	var he := -Steering.flat(to_ball)
	var other := Steering.flat(rival.position - ctx.ball.position)
	var runs := Steering.flat(player.motion.velocity)
	var comes := Steering.flat(rival.motion.velocity)
	var speed := maxf(runs.length(), player.motion.goal_speed())
	var top := maxf(comes.length(), rival.motion.goal_speed())
	var gathers := _n("poke_gathers", 9.0) * STEP * 2.0
	var exposed := _n("dribble_exposed_distance", 0.8)
	var reach := _n("poke_his_foot", 0.95)
	var t := 0.0
	var on_it := 0.0
	while t < within:
		t += STEP * 2.0
		if t >= lead and lead > 0.0:
			rolls = then
			lead = 0.0
		ball += rolls * STEP * 2.0
		rolls = rolls.move_toward(Vector3.ZERO, slows * STEP * 2.0)
		runs = runs.move_toward(dir * speed, gathers)
		comes = comes.move_toward((ball - other).normalized() * top, gathers)
		he += runs * STEP * 2.0
		other += comes * STEP * 2.0
		var his := (ball - other).length()
		var mine := (ball - he).length()
		if mine > exposed and his < mine and his < reach:
			on_it += STEP * 2.0
			if on_it >= _n("poke_his_time", 0.06):
				return t
		else:
			on_it = 0.0
			if lead <= 0.0 and then != Vector3.ZERO and then != rolls and mine < _n("reach_ahead", 0.7) and t > 0.25:
				return -1.0
	return -1.0


static func _stretches(to_ball: Vector3, facing: Vector3) -> bool:
	var ahead := to_ball.dot(facing)
	return ahead > 0.3 and DribblePace.in_reach(Vector3(to_ball.x, 0.0, to_ball.z) * _n("reach_ahead", 0.7) / _n("poke_reach", 0.95), facing)


## Past the man who comes, as near his own way and as softly as it can be for him to get it back first (ZERO: that man gets it anyway).
static func _past(player: Player, rival: Player, ctx: MatchContext, to_ball: Vector3, rolls: Vector3, lead: float, dir: Vector3) -> Vector3:
	var along := maxf(0.0, Steering.flat(player.motion.velocity).dot(dir))
	var slows := DribblePace.of(Dribbling.Mode.SPRINT, "slows") + float(Config.get_value("ball", "rolling_friction", 1.6))
	for push: float in Config.get_value("player", "poke_pushes", [1.5, 2.5, 3.5]):
		for k: int in [0, 1, -1, 2, -2, 3, -3]:
			var v := dir.rotated(Vector3.UP, deg_to_rad(_n("poke_turns", 20.0) * k)) * (along + push)
			if _lost(player, rival, ctx, to_ball, rolls, v, lead, dir, _n("poke_safe_for", 0.7), slows) < 0.0:
				return v
	return Vector3.ZERO


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
