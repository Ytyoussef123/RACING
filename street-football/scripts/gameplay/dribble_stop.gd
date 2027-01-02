class_name DribbleStop
extends RefCounted
## Stopping with the ball: a foot meets it and it rolls dead where he will stand, in front of him (Dribbling). Not faster than a jog his sole
## goes on top of it, rolls it to its place and stays there as long as he waits. With a defender near he taps it from foot to foot (FootTaps).

var taps: FootTaps = FootTaps.new()
## Seconds he has stood with a ball that lies still.
var _still: float = 0.0
## He has just played it dead; the next touch of a sprint is the one he explodes away with (goes_again).
var _dead: bool = false
var burst: bool = false


## He lets go of the joystick: a foot meets the ball and it rolls dead where he will stand, in front of him. Out of reach it
## rolls on and he goes to it (DribbleAssist). At rest near his feet it stays where it is; from under him he rolls it out.
func _stop(d: Dribbling, player: Player, ctx: MatchContext, to_ball: Vector3, delta: float) -> void:
	var ball := ctx.ball
	var speed := Steering.flat(player.motion.velocity)
	var ball_vel := Steering.flat(ball.velocity)
	var dist := to_ball.length()
	if taps.active() and taps.goes_on(player, ctx, to_ball, delta):
		return
	if not d._stopping and d.shield.goes_on(player, ctx, to_ball, delta):
		return
	if not d._stopping and ball_vel.length() < _cfg("stop_still_speed", 0.45) and dist < _cfg("stop_near", 0.75) and dist > _cfg("stop_too_near", 0.32):
		# It lies there: nothing moves it any more.
		ball.controlled = true
		d._long_touch = false
		d.sprint_touch = false
		ball.velocity.x *= exp(-_cfg("stop_still_rate", 14.0) * delta)
		ball.velocity.z *= exp(-_cfg("stop_still_rate", 14.0) * delta)
		if d.shield.man != null or not taps.goes_on(player, ctx, to_ball, delta):
			_rests(player, ball, to_ball, speed, delta)
		return
	ball.controlled = false
	d._touch_timer = maxf(0.0, d._touch_timer - delta)
	Dribbling._slow_ball(ball, delta, d._slows + (_cfg("dribble_check_friction", 4.0) if d.sprint_touch else 0.0))
	if not d._stopping:
		# He has just played it dead: it rolls out.
		if d._touch_timer > 0.0:
			return
		var wait := _cfg("dribble_touch_windup", 0.1)
		if DribblePace.in_reach(to_ball + (ball_vel - speed) * wait, player.motion.facing, d._feet._low(d, player)):
			# Too slow to get where he will stand, his toes send it on; too fast, his sole or the inside of his foot holds it back.
			var change := _dies_in_front(player, to_ball) - ball_vel
			var push := change.normalized() if change.length() > 0.5 else Vector3.ZERO
			if speed.length() < _cfg("stop_sole_speed", 3.0) and dist < _cfg("stop_sole_far", 0.72):
				player.animate_sole(0.0, wait, ball_vel.length() / _cfg("dribble_stop_friction", 8.0), ball_vel, true)
			else:
				player.animate_touch(DribbleFeet.foot_for(player, to_ball), wait, true, push)
			d._windup = wait
			d._stopping = true
		return
	d._comes_to_the_ball(delta)
	if d._windup > 0.0:
		return
	d._stopping = false
	if dist > _cfg("dribble_first_touch_reach", 1.2):
		return
	d._slows = _cfg("dribble_stop_friction", 8.0)
	_dead = true
	var goes := _dies_in_front(player, to_ball)
	ball.velocity.x = goes.x
	ball.velocity.z = goes.z
	d._touch_timer = _cfg("stop_rolls_out", 0.5)
	d._long_touch = false
	d.sprint_touch = false
	ctx.possession.touched(player)


## The stick asks him to go: he does not wait for the ball he has just played dead, it is his to play at once. From a stand or a stop the first
## touch of a sprint sends it farther (burst): he explodes away after it.
func goes_again(d: Dribbling, player: Player) -> void:
	taps.stop()
	if Steering.flat(player.motion.velocity).length() < _cfg("burst_below", 2.5):
		burst = true
	if _dead:
		_dead = false
		burst = true
		d._slows = _cfg("dribble_ball_friction", 3.0)
		d._touch_timer = minf(d._touch_timer, _cfg("go_again_wait", 0.05))


## It lies still and he stands there: after a moment his sole goes on top of it and stays.
func _rests(player: Player, ball: BallPhysics, to_ball: Vector3, speed: Vector3, delta: float) -> void:
	_still = _still + delta if not player.acts.busy() and speed.length() < _cfg("taps_still", 0.3) and Steering.flat(ball.velocity).length() < 0.1 else 0.0
	if _still > _cfg("stop_rest_after", 0.45) and to_ball.dot(player.motion.facing) > absf(to_ball.cross(player.motion.facing).y) and not player.acts.sole_rests():
		player.animate_sole(0.0, _cfg("stop_rest_seconds", 0.3), 0.0, Vector3.ZERO, true)


## How fast a ball `to_ball` from him must roll to die where he will stand, in front of him.
func _dies_in_front(player: Player, to_ball: Vector3) -> Vector3:
	var speed := Steering.flat(player.motion.velocity)
	var there := speed * speed.length() * 0.5 / maxf(1.0, _cfg("deceleration", 11.0)) + player.motion.facing * _cfg("dribble_distance", 0.48)
	var travel := there - to_ball
	if travel.dot(speed) <= 0.0 and speed.length() >= 0.5:
		return Vector3.ZERO
	return travel.normalized() * minf(DribblePace.dies_at(travel.length(), _cfg("dribble_stop_friction", 8.0)), _cfg("stop_fastest", 5.0))


static func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
