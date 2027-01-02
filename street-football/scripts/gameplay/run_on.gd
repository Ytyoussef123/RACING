class_name RunOn
extends RefCounted
## The person's player keeps running with the ball when the thumb goes from SPRINT to a kick button:
## he eases from his sprint into his run instead of braking, and a kick played on the run does not
## slow him down.
## Numbers: data/config/player.json (run_on_*).


## How hard he slows down now (m/s2), 0: the usual braking. Only when the stick still asks for a run,
## roughly the way he goes: a stop, a walk or a turn brake as always.
static func braking(player: Player, dribbling: bool) -> float:
	var intent := player.intent
	if player.ai.watch.active and not player.selected and not player.ball_in_hands and player.stun_timer <= 0.0:
		# He slows down out of his pass, he does not brake (PassWatch).
		return player.ai.watch.slowing
	var on_ball := player.selected and (dribbling or player.handling.just_kicked())
	if not on_ball or player.ball_in_hands or intent.walk or player.stun_timer > 0.0:
		return 0.0
	var move := Steering.flat(intent.move)
	var speed := Steering.flat(player.motion.velocity)
	if move.length() < _n("run_on_min_stick", 0.6) or speed.length() < 0.5:
		return 0.0
	if move.normalized().dot(speed.normalized()) < cos(deg_to_rad(_n("run_on_max_degrees", 40.0))):
		return 0.0
	return _n("run_on_braking", 5.0)


## The person's joystick alone: his calm speed with the ball (m/s). While a kick is held or waits he does not brake for it: he goes
## on as he goes, up to his run.
static func calm_pace(player: Player) -> float:
	var calm := player.motion.calm_speed()
	if player.handling.has_queued_kick() or player.handling.bar_shown() or not player.handling.held_kick.kind.is_empty():
		return clampf(Steering.flat(player.motion.velocity).length(), calm, maxf(calm, player.motion.top_speed(false, true)))
	return calm


## How hard he is slowing from his sprint into his run (m/s2), 0 when he runs steadily.
static func easing(player: Player) -> float:
	var steady := player.motion.calm_to if player.motion.calm_to > 0.0 else player.motion.top_speed(false, true)
	var fast := Steering.flat(player.motion.velocity).length() > steady + 0.3
	return player.motion.soft_braking if fast and not player.intent.sprint and not player.intent.knock_on else 0.0


## True when the person's player goes fast enough for a kick on the run (no shorter last steps).
static func running(player: Player) -> bool:
	return player.selected and Steering.flat(player.motion.velocity).length() > _n("run_on_min_speed", 2.5)


## A kick waits while he runs onto a ball his foot would not reach yet at the end of the swing (run_on_wait
## seconds at most). Only while he gains on it: a ball he has just pushed is played at once, the button answers.
## After a long sprint touch he waits even so: the ball slows for him (Dribbling) and his foot would be short.
static func still_far(player: Player, ctx: MatchContext, swing: float, waited: float) -> bool:
	if waited >= _n("run_on_wait", 0.2) or ctx.possession.holder != player or not running(player):
		return false
	var gap := Steering.flat(ctx.ball.position - player.position)
	var closing := Steering.flat(ctx.ball.velocity - player.motion.velocity)
	return (gap + closing * swing).length() > _n("run_on_contact", 0.8) \
		and (gap.dot(closing) < 0.0 or player.handling.dribbling.sprint_touch)


## His own ball runs off from him, too far for his foot: he catches it up first (run_on_chase seconds at most), a kick asked now does not play it
## from where he is. It slows down for him meanwhile (Dribbling).
static func runs_off(player: Player, ctx: MatchContext, waited: float) -> bool:
	if waited >= _n("run_on_chase", 0.6) or ctx.possession.holder != player or player.ball_in_hands:
		return false
	var gap := Steering.flat(ctx.ball.position - player.position)
	return gap.length() > _n("run_on_contact", 0.8) and gap.dot(Steering.flat(ctx.ball.velocity - player.motion.velocity)) > 0.0


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
