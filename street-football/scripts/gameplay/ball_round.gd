class_name BallRound
extends RefCounted
## The ball comes round with a man who turns on the spot (SpotTurn):
##  - a quarter turn: the inside of the foot that is outside the turn plays it across his body to the place where he
##    will set off, and it dies there while he comes round;
##  - the same quarter turn, slowly (the stick hardly pushed): his sole goes on top of it and rolls it across to that place;
##  - nearly right round: the sole goes on top of it and rolls it back past his standing foot, on the side he turns to.
## Used by Dribbling, for whoever has the ball. Numbers: data/config/player.json (round_*).

## 0: none, 1: with the inside of the foot, 2: back under the sole, 3: across under the sole.
var kind: int = 0

## Seconds since it began, and how long the ball rolls.
var _time: float = 0.0
var _wait: float = 0.1
var _rolls: float = 0.3
## The way he goes, to which side he turns (+1 left), the ball from him when it began to move.
var _dir: Vector3 = Vector3.ZERO
var _side: float = 1.0
var _start: Vector3 = Vector3.ZERO


func active() -> bool:
	return kind != 0


func stop() -> void:
	kind = 0


## He begins to turn on the spot toward `dir`, the ball at `to_ball` from him, rolling at `rolls`. False: this is no such turn.
func starts(player: Player, to_ball: Vector3, rolls: Vector3, dir: Vector3) -> bool:
	var spot := player.motion.spot
	if spot.slow < 0.5 or not DribblePace.in_round_reach(to_ball + (Steering.flat(rolls) - Steering.flat(player.motion.velocity)) * _n("round_wait", 0.12), player.motion.facing):
		return false
	# On his way there already: his next step pushes it on.
	if player.motion.velocity.dot(dir) > _n("round_on_his_way", 0.9):
		return false
	var left := spot.left if spot.left != 0.0 else player.motion.facing.signed_angle_to(dir, Vector3.UP)
	if absf(left) < deg_to_rad(_n("round_from_degrees", 50.0)):
		return false
	_side = signf(left)
	_dir = dir
	_time = 0.0
	# His sole lies on it already: it rolls at once.
	var rests := player.acts.sole_rests()
	_wait = _n("round_wait", 0.12) if not rests else 1.0 / 60.0
	kind = 2 if absf(left) > deg_to_rad(_n("round_sole_degrees", 125.0)) else 1
	if kind == 2:
		# From farther away it takes longer.
		_rolls = _n("round_sole_seconds", 0.36) * maxf(1.0, to_ball.length() / _n("round_sole_near", 0.62))
		# The foot of the side he turns to: he opens that way over the other one.
		player.animate_sole(-_side, _wait, _rolls, -to_ball)
	elif (player.intent.walk or rests) and to_ball.length() < _n("round_across_near", 0.62):
		kind = 3
		_rolls = _n("round_across_seconds", 0.42)
		player.animate_sole(_side, _wait, _rolls, dir)
	else:
		_rolls = _n("round_inside_seconds", 0.3)
		var from := to_ball + (Steering.flat(rolls) - Steering.flat(player.motion.velocity)) * _wait
		player.animate_touch(_side, _wait, true, (_across(player, from, dir, _n("round_ahead", 0.5)) - Steering.flat(rolls)).normalized())
	return true


## False when it is over: he wants to go another way, a kick waits, the ball is gone, or it lies in front of him.
func goes_on(player: Player, ball: BallPhysics, dir: Vector3, kick_waiting: bool) -> bool:
	var to_ball := Steering.flat(ball.position - player.position)
	if kick_waiting or to_ball.length() > _n("round_lost", 1.1) or _time >= _wait + _rolls:
		return false
	# Played, and he is about to run past it: his next step takes it on.
	var gains := (player.motion.velocity - Steering.flat(ball.velocity)).dot(dir)
	if kind == 1 and _time > _wait and gains > 0.0 and to_ball.dot(dir) < _n("round_takes_on", 0.25):
		return false
	# On its way there still, his foot plays it where he wants to go now.
	return _time < _wait and kind == 1 or dir.dot(_dir) > cos(deg_to_rad(_n("round_other_way_degrees", 40.0)))


## One step of the game. Returns true when the foot plays the ball in this step.
func step(player: Player, ball: BallPhysics, delta: float, dir: Vector3, far: float) -> bool:
	var before := _time
	_time += delta
	if _time < _wait:
		# His foot is on its way to it: it still rolls by itself.
		return false
	var from := Steering.flat(ball.position - player.position)
	if before < _wait:
		_start = from
		_dir = dir
	var ahead := _n("round_ahead", 0.5) * far
	if kind == 1:
		if before >= _wait:
			return false
		var way := _across(player, from, dir, ahead)
		ball.velocity.x = way.x
		ball.velocity.z = way.z
		return true
	var part := clampf((_time - _wait) / _rolls, 0.0, 1.0)
	if kind == 3:
		# His sole brings it up to speed, then it rolls on by itself and dies where he meets it.
		var across := _across(player, from, dir, ahead) * smoothstep(0.0, 1.0, part)
		ball.velocity.x = across.x
		ball.velocity.z = across.z
		return true
	# Back under the sole, round the standing foot.
	var aside := Vector3(_dir.z, 0.0, -_dir.x) * -_side * _n("round_aside", 0.34)
	var s := _pace(part)
	var at := _start * (1.0 - s) * (1.0 - s) + aside * 2.0 * s * (1.0 - s) + _dir * ahead * s * s
	var goal := (at - from) / maxf(delta, 0.001)
	goal = (goal + Steering.flat(player.motion.velocity)).limit_length(_n("round_fastest", 4.0) * 1.5)
	ball.velocity.x = goal.x
	ball.velocity.z = goal.z
	return true


## The speed the inside of his foot gives it: to where he will be when he sets off. He brakes, but not what takes him there already, and
## gathers speed as he comes round.
func _across(player: Player, from: Vector3, dir: Vector3, ahead: float) -> Vector3:
	var speed := Steering.flat(player.motion.velocity)
	var there := speed * speed.length() * 0.5 / maxf(1.0, _cfg("deceleration", 11.0)) + dir * (ahead + _n("round_sets_off", 0.2)) \
		+ dir * maxf(0.0, speed.dot(dir)) * _rolls
	var travel := there - from
	# It dies there and waits for him.
	var friction := _cfg("dribble_ball_friction", 3.0) + float(Config.get_value("ball", "rolling_friction", 1.6))
	return travel.normalized() * minf(sqrt(2.0 * friction * travel.length()), _n("round_fastest", 4.0))


## It starts softly and still rolls on at the end.
static func _pace(part: float) -> float:
	return lerpf(part * part * (3.0 - 2.0 * part), part * part * (2.0 - part), 0.5)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))


static func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
