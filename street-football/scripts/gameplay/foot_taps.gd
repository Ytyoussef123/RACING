class_name FootTaps
extends RefCounted
## He stands with the ball at his feet and waits for his moment, a defender near: he taps it from the inside of one foot to the inside of the
## other. Each tap is a touch: between two of them the ball rolls by itself over the ground. The stick, a pass or a shot ends it at once
## (DribbleStop asks). Numbers: data/config/player.json (taps_*).

## Seconds he has stood with a ball that lies still, and until the foot on its way plays it (0: none).
var _stands: float = 0.0
var _wait: float = 0.0
## The foot that plays it next (+1 right); 0: he does not tap.
var _foot: float = 0.0


func stop() -> void:
	_stands = 0.0
	_wait = 0.0
	_foot = 0.0


func active() -> bool:
	return _foot != 0.0


## One step of the game. True: the ball is his feet's business, nothing else stops or holds it.
func goes_on(player: Player, ctx: MatchContext, to_ball: Vector3, delta: float) -> bool:
	var ball := ctx.ball
	var facing := player.motion.facing
	var right := Vector3(-facing.z, 0.0, facing.x)
	var ahead := to_ball.dot(facing)
	var aside := to_ball.dot(right)
	var presses := TouchAim.rival(player, ctx)
	if player.acts.busy() or Steering.flat(player.motion.velocity).length() > _n("taps_still", 0.3) or presses == Vector3.ZERO \
			or ahead < _n("taps_near", 0.24) or ahead > _n("taps_far", 0.62) or absf(aside) > _n("taps_aside", 0.34):
		stop()
		return false
	if _foot == 0.0:
		_stands += delta
		if _stands < _n("taps_after", 0.7):
			return false
		# The foot that is free begins: the one the ball is nearer to.
		_foot = signf(aside) if absf(aside) > 0.03 else 1.0 if player.preferred_foot != "left" else -1.0
		_sets_off(player, right)
		return true
	ball.controlled = false
	Dribbling._slow_ball(ball, delta, _n("taps_slows", 0.6))
	_wait -= delta
	if _wait > 0.001:
		return true
	if ball.position.y > ball.radius + 0.05:
		return true
	# Across to the other foot, and back in front of him when it has drifted.
	var goes := right * (-_foot * _n("taps_wide", 0.13) - aside) + facing * (_n("taps_ahead", 0.4) - ahead)
	var seconds := _n("taps_seconds", 0.34)
	var slows := _n("taps_slows", 0.6) + float(Config.get_value("ball", "rolling_friction", 1.6))
	var push := goes.normalized() * (goes.length() / seconds + 0.5 * slows * seconds)
	ball.velocity.x = push.x
	ball.velocity.z = push.z
	ctx.possession.touched(player)
	_foot = -_foot
	_sets_off(player, right)
	return true


func _sets_off(player: Player, right: Vector3) -> void:
	_wait = _n("taps_seconds", 0.34)
	player.animate_tap(_foot, _wait, -right * _foot)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
