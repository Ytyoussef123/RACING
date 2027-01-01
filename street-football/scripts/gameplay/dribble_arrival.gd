class_name DribbleArrival
extends RefCounted
## The ball comes to him fast: it dies at his foot, in front of his legs, or rolls off a heavy first touch (Dribbling, FirstControl).

var _bounced: bool = false


## It still comes nearer, and no foot can be on it yet: it is behind him or wide of him, or his foot, taken by surprise, needs one
## or two steps of the game more. It is played when the foot is there, at the latest as it passes him.
func _comes_nearer(d: Dribbling, player: Player, ball: BallPhysics, to_ball: Vector3, delta: float) -> bool:
	var closing := Steering.flat(ball.velocity - player.motion.velocity)
	if -to_ball.dot(closing) <= closing.length_squared() * delta:
		return false
	if not DribblePace.in_reach(to_ball / _cfg("dribble_turn_reach_margin", 1.15), player.motion.facing, d._feet._low(d, player)):
		return true
	var foot := minf(player.acts.foot_from_ball(1.0), player.acts.foot_from_ball(-1.0))
	return foot != INF and foot > _cfg("first_touch_foot_near", 0.3) and (to_ball + closing * delta).length() >= _cfg("first_touch_nearest", 0.42)


## The foot gives way with the ball, which loses its speed against it and stays in front of him.
func _dies_at_his_foot(d: Dribbling, player: Player, ball: BallPhysics, to_ball: Vector3, delta: float) -> void:
	_hold_at_feet(d, player, ball, 1.0 - exp(-_cfg("first_touch_die_rate", 40.0) * delta))
	_out_of_his_legs(player, ball, to_ball, delta)


## A very hard ball goes 40 cm in a step of the game: his foot stops it `first_touch_nearest` from his middle, not in his legs.
func _out_of_his_legs(player: Player, ball: BallPhysics, to_ball: Vector3, delta: float) -> void:
	var dist := to_ball.length()
	if dist < 0.01:
		return
	var out := to_ball / dist
	var comes := -Steering.flat(ball.velocity - player.motion.velocity).dot(out)
	var stopped := comes - maxf(0.0, dist - _cfg("first_touch_nearest", 0.42)) / maxf(delta, 0.001)
	if stopped > 0.0:
		ball.velocity.x += out.x * stopped
		ball.velocity.z += out.z * stopped


## The ball does not die at a heavy foot: it rolls off it a little, and he has to go after it.
func _heavy_touch(d: Dribbling, player: Player, ctx: MatchContext, delta: float) -> void:
	var ball := ctx.ball
	ball.controlled = false
	if not _bounced:
		_bounced = true
		var next := player.intent.aim if Steering.flat(player.intent.aim).length() > 0.3 else player.intent.move
		var off := FirstControl.bounce(Steering.flat(ball.velocity), next)
		ball.velocity.x = off.x + player.motion.velocity.x * 0.5
		ball.velocity.z = off.z + player.motion.velocity.z * 0.5
		ctx.possession.touched(player)
	Dribbling._slow_ball(ball, delta, _cfg("heavy_bounce_friction", 3.0))
	d._heavy -= delta
	if d._heavy <= 0.0:
		d._fresh = false
		d._dying = 0.0


## Ball stopped under the sole: it follows the feet closely.
## `grip`: how much of its speed changes now (1: all).
func _hold_at_feet(d: Dribbling, player: Player, ball: BallPhysics, grip: float = 1.0) -> void:
	ball.controlled = true
	d._long_touch = false
	d.sprint_touch = false
	var target := player.position + player.motion.facing * (_cfg("air_carry_distance", 0.6) if d._cushion > 0.0 and d._release > 0.0 else _cfg("dribble_distance", 0.55))
	var to_target := Vector3(target.x - ball.position.x, 0.0, target.z - ball.position.z)
	var v := player.motion.velocity + to_target * _cfg("dribble_stiffness", 14.0)
	ball.velocity.x = lerpf(ball.velocity.x, v.x, grip)
	ball.velocity.z = lerpf(ball.velocity.z, v.z, grip)


static func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
