class_name PlayerMotion
extends RefCounted
## Pure player movement on the ground plane: acceleration, speed modes and turning.
## Speed modes: walk (soft joystick, fixed walking speed), run (the move length scales the run
## speed), sprint, and knock-on (with the ball: full sprint speed, the ball being pushed ahead).
## He pushes off and brakes over several steps: strongest at a standstill, less and less as he nears his
## speed, and never at full strength at once. Bending his run stays quick (turn_acceleration).
## Turning grip depends on the speed: sharper turns when slow, wider at full sprint.
## Base numbers come from data/config/player.json; the player's stat sheet scales them
## (apply_sheet) and tiredness lowers the top speed (energy_mult).

var velocity: Vector3 = Vector3.ZERO
## Unit vector the player looks at (on the ground plane).
var facing: Vector3 = Vector3.RIGHT
## Turning speed measured on the last step, rad/s. Positive = counter-clockwise seen from above.
var turn_rate: float = 0.0
## Multiplies the top speed: the AI difficulty.
var speed_factor: float = 1.0
## Multiplies the top speed: tiredness (1.0 = fresh), set by Player every frame.
var energy_mult: float = 1.0
## Below 1 while he leans on an opponent or staggers (Footing).
var duel_mult: float = 1.0
## Multiplies the turning speed: calmer while receiving a pass (Reception).
var turn_factor: float = 1.0
## Multiplies the grip that bends his run: more while he goes under a ball in the air (Reception).
var bend_factor: float = 1.0
## He slides for the ball or gets up from it: his body, not seen turning then, turns at turn_grip_slide at most (Player).
var in_a_slide: bool = false
## Above 0: with the ball he goes at this speed (m/s) instead of his run (DribblePace), set by Player every frame.
var calm_to: float = 0.0
## The speed he is on his way to (m/s).
var _goal: float = 0.0
## Above 0: he slows down this hard (m/s2) instead of `deceleration` (RunOn), set by Player every frame.
var soft_braking: float = 0.0

## Slowly on his way, with the ball or without: he turns on the spot like somebody with weight.
var spot: SpotTurn = SpotTurn.new()
## A kick waits: he turns to it as quickly as before.
var at_once: bool = false
## A keeper between his posts: without the ball he turns as quickly as before.
var keeps: bool = false

## The push he gives now, m/s2 (it takes push_seconds to change).
var _push: Vector3 = Vector3.ZERO
var _run_speed: float
var _sprint_speed: float
var _dribble_factor: float
var _acceleration: float
var _deceleration: float
var _turn_acceleration: float
var _fade: float
var _push_seconds: float
var _turn_speed: float
var _dribble_turn_speed: float
var _turn_ease: float
var _walk_speed: float
var _calm_speed: float
var _grip_walk: float
var _grip_sprint: float
var _grip_body: float
var _grip_slide: float
var _knock_on_factor: float
var _keeps_from: float
var _keeps_within: float
# From the stat sheet (1.0 = average player).
var _run_mult: float = 1.0
var _sprint_mult: float = 1.0
var _accel_mult: float = 1.0
var _turn_mult: float = 1.0
var _dribble_turn_mult: float = 1.0


func _init() -> void:
	_run_speed = _cfg("run_speed", 4.5)
	_sprint_speed = _cfg("sprint_speed", 7.2)
	_dribble_factor = _cfg("dribble_speed_factor", 0.92)
	_acceleration = _cfg("acceleration", 20.0)
	_deceleration = _cfg("deceleration", 20.0)
	_turn_acceleration = _cfg("turn_acceleration", 20.0)
	_fade = _cfg("acceleration_fade", 0.0)
	_push_seconds = _cfg("push_seconds", 0.0)
	_turn_speed = deg_to_rad(_cfg("turn_speed_degrees", 720.0))
	_dribble_turn_speed = deg_to_rad(_cfg("dribble_turn_speed_degrees", 540.0))
	_turn_ease = _cfg("turn_ease", 16.0)
	_walk_speed = _cfg("walk_speed", 1.8)
	_calm_speed = _cfg("dribble_calm_speed", 2.7)
	_grip_walk = _cfg("turn_grip_walk", 1.3)
	_grip_sprint = _cfg("turn_grip_sprint", 0.6)
	_grip_body = _cfg("turn_grip_body", 1.3)
	_grip_slide = _cfg("turn_grip_slide", 1.3)
	_keeps_from = _cfg("turn_keeps_from", 1.2)
	_keeps_within = cos(deg_to_rad(_cfg("turn_keeps_degrees", 30.0)))
	_knock_on_factor = _cfg("knock_on_speed_factor", 1.0)


## Takes the movement numbers from a stat sheet (StatEffects); missing ones stay neutral.
func apply_sheet(sheet: Dictionary) -> void:
	_run_mult = float(sheet.get("run_speed_mult", 1.0))
	_sprint_mult = float(sheet.get("sprint_speed_mult", 1.0))
	_accel_mult = float(sheet.get("acceleration_mult", 1.0))
	_turn_mult = float(sheet.get("turn_speed_mult", 1.0))
	_dribble_turn_mult = float(sheet.get("dribble_turn_speed_mult", 1.0))
	_dribble_factor = float(sheet.get("dribble_speed_factor", _cfg("dribble_speed_factor", 0.92)))


func reset(new_facing: Vector3) -> void:
	velocity = Vector3.ZERO
	_push = Vector3.ZERO
	turn_rate = 0.0
	spot.reset()
	var flat := Vector3(new_facing.x, 0.0, new_facing.z)
	facing = flat.normalized() if flat.length() > 0.001 else Vector3.RIGHT


## Becomes `other` as it is now, to run ahead in thought (TouchPlan).
func copy_from(other: PlayerMotion) -> void:
	velocity = other.velocity
	facing = other.facing
	speed_factor = other.speed_factor
	energy_mult = other.energy_mult
	duel_mult = other.duel_mult
	turn_factor = other.turn_factor
	bend_factor = other.bend_factor
	in_a_slide = other.in_a_slide
	calm_to = other.calm_to
	soft_braking = other.soft_braking
	at_once = other.at_once
	keeps = other.keeps
	_push = other._push
	_dribble_factor = other._dribble_factor
	_run_mult = other._run_mult
	_sprint_mult = other._sprint_mult
	_accel_mult = other._accel_mult
	_turn_mult = other._turn_mult
	_dribble_turn_mult = other._dribble_turn_mult
	spot.copy_from(other.spot)


## Current top speed, m/s.
func top_speed(sprint: bool, dribbling: bool = false) -> float:
	var speed := (_sprint_speed * _sprint_mult if sprint else _run_speed * _run_mult) * speed_factor * energy_mult * duel_mult
	return speed * _dribble_factor if dribbling else speed


## Walking speed (soft joystick), m/s.
func walk_speed(dribbling: bool = false) -> float:
	var speed := _walk_speed * _run_mult * speed_factor * energy_mult
	return speed * _dribble_factor if dribbling else speed


## With the ball and the person's joystick fully pushed, m/s.
func calm_speed() -> float:
	return _calm_speed * _run_mult * speed_factor * energy_mult * duel_mult * _dribble_factor


## The speed he is on his way to, m/s (0: he stops).
func goal_speed() -> float:
	return _goal


## How hard he brakes now when he slows down, m/s2.
func brakes() -> float:
	return soft_braking if soft_braking > 0.0 else _deceleration


## Knock-on speed: full sprint, without the dribbling slowdown (the ball is pushed ahead).
func knock_on_speed() -> float:
	return top_speed(true, false) * _knock_on_factor


## move: wanted direction on the ground, length 0..1 (joystick strength). walk: the player walks
## at walk_speed whatever the length. knock_on (with the ball): he runs at knock_on_speed.
func step(delta: float, move: Vector3, sprint: bool, dribbling: bool, walk: bool = false,
		knock_on: bool = false, face: Vector3 = Vector3.ZERO) -> void:
	var wanted := Vector3(move.x, 0.0, move.z).limit_length(1.0)
	var moving := wanted.length() > 0.05
	var target: Vector3
	if knock_on and dribbling:
		target = wanted.normalized() * knock_on_speed() if moving else Vector3.ZERO
	elif walk:
		target = wanted.normalized() * walk_speed(dribbling) if moving else Vector3.ZERO
	else:
		target = wanted * (calm_to if calm_to > 0.0 and dribbling and not sprint else top_speed(sprint, dribbling))
	_goal = target.length()
	var speed := Vector2(velocity.x, velocity.z).length()
	var grip := _grip(speed)
	# `face`: the body looks there instead of where he goes (jogging backward).
	var look := Vector3(face.x, 0.0, face.z)
	var free := not at_once and not in_a_slide
	if dribbling:
		spot.update(speed, free and moving and look.length() <= 0.1)
	else:
		# To where he goes or to where he looks; a ball that comes to him has its own way of turning (Reception).
		spot.update(speed, free and not keeps and turn_factor >= 1.0 and (moving or look.length() > 0.1), true)
	if spot.slow > 0.0 and look.length() <= 0.1 and not _goes_there(wanted, speed):
		target *= spot.goes(facing.signed_angle_to(wanted, Vector3.UP))
	_accelerate(target, grip, delta)
	_turn(delta, look if look.length() > 0.1 else wanted, dribbling, minf(grip, _grip_slide if in_a_slide else _grip_body))


## He already goes that way, backward or to the side: he turns round on his way and keeps his speed.
func _goes_there(wanted: Vector3, speed: float) -> bool:
	return speed > _keeps_from and velocity.normalized().dot(wanted.normalized()) > _keeps_within


## Moves the velocity toward the target. Along his run he speeds up at `acceleration` (less near his
## top speed: acceleration_fade) or brakes at `deceleration`; the part of the change that bends the run
## goes at turn_acceleration x `grip`.
func _accelerate(target: Vector3, grip: float, delta: float) -> void:
	var diff := target - velocity
	if diff.length() < 0.0001 or delta <= 0.0:
		velocity = target
		_push = Vector3.ZERO
		return
	var speed := velocity.length()
	var ahead := velocity / speed if speed > 0.1 else diff.normalized()
	var along := ahead * diff.dot(ahead)
	var across := diff - along
	var rate := brakes()
	if diff.dot(ahead) > 0.0:
		rate = _acceleration * _accel_mult * (1.0 - _fade * clampf(speed / maxf(0.1, target.length()), 0.0, 1.0))
	# Both parts together never push harder than a straight change would.
	var share := along.length() / maxf(0.0001, along.length() + across.length())
	var wanted := along.normalized() * rate * share + across.normalized() * _turn_acceleration * bend_factor * grip * (1.0 - share)
	_push = wanted if _push_seconds <= 0.0 else _push.lerp(wanted, 1.0 - exp(-delta / _push_seconds))
	var next := velocity + _push * delta
	if (target - next).dot(diff) <= 0.0:
		velocity = target
		_push = Vector3.ZERO
	else:
		velocity = next


## Turning grip at this speed: turn_grip_walk at walking pace, 1 at run speed, turn_grip_sprint
## at full sprint, linear in between. The body itself never turns with more than turn_grip_body.
func _grip(speed: float) -> float:
	var walk := _walk_speed * _run_mult
	var run := _run_speed * _run_mult
	var sprint := _sprint_speed * _sprint_mult
	if speed <= walk:
		return _grip_walk
	if speed <= run:
		return lerpf(_grip_walk, 1.0, (speed - walk) / maxf(0.01, run - walk))
	return lerpf(1.0, _grip_sprint, clampf((speed - run) / maxf(0.01, sprint - run), 0.0, 1.0))


func _turn(delta: float, wanted: Vector3, dribbling: bool, grip: float = 1.0) -> void:
	var old_yaw := atan2(facing.x, facing.z)
	if wanted.length() > 0.1:
		var target_yaw := atan2(wanted.x, wanted.z)
		var turn_speed := _dribble_turn_speed * _dribble_turn_mult if dribbling else _turn_speed * _turn_mult
		var max_turn := turn_speed * turn_factor * grip * delta
		var diff := wrapf(target_yaw - old_yaw, -PI, PI)
		if turn_factor < 1.0:
			# The last degrees come softly: small changes of mind do not shake the body.
			max_turn = minf(max_turn, absf(diff) * (1.0 - exp(-_turn_ease * delta)))
		var turns := clampf(diff, -max_turn, max_turn)
		if spot.on and delta > 0.0:
			turns = spot.step(spot.way(old_yaw, target_yaw), max_turn / delta, _dribble_turn_mult if dribbling else _turn_mult, delta)
		var new_yaw := old_yaw + turns
		facing = Vector3(sin(new_yaw), 0.0, cos(new_yaw))
	var turned := wrapf(atan2(facing.x, facing.z) - old_yaw, -PI, PI)
	turn_rate = turned / delta if delta > 0.0 else 0.0


func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
