class_name BallApart
extends RefCounted
## His foot does not go into the ball (look only): it plays it with the skin of the shoe, and a leg that passes by goes round it.
## The last word on his legs, after every other stage: the foot is moved out of the ball by as much as it is in it, the leg
## follows, and it comes back softly to its own way. A leg that passes begins before it meets the ball (where both will be is
## seen apart_ahead seconds before), so that nothing starts at once. A foot that carries him stays where it stands (the ball is
## drawn beside it then: BallRoom).
## Numbers: data/config/animation.json (apart_*).

var _s: Skeleton3D
var _shape: BodyShape
## What is added to each foot (world).
var _off: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Where the middle of each foot (before that) and the ball were at the last picture.
var _was: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _ball_was: Vector3 = Vector3.INF


func setup(clips: ClipBlender, shape: BodyShape) -> void:
	_s = clips.skeleton
	_shape = shape


func reset() -> void:
	_off.fill(Vector3.ZERO)
	_was.fill(Vector3.INF)
	_ball_was = Vector3.INF


## `ball`: the middle of the ball as it is drawn (world; INF: none), `round`: its radius. `stands`: that foot carries him.
## `plays`: the foot that plays the ball now (0 left, 1 right, -1 none). `floor`: the height of the ground (world).
func finish(delta: float, ball: Vector3, round: float, legs: Array, hinges: Array[Vector3], stands: Array[bool], plays: int, floor: float) -> void:
	if delta <= 0.0:
		return
	var back := exp(-_apart_back_rate * delta)
	var rolls := Vector3.ZERO if ball == Vector3.INF or _ball_was == Vector3.INF else ((ball - _ball_was) / delta).limit_length(25.0)
	_ball_was = ball
	for i in range(2):
		var off := _off[i] * back
		if off.length() < 0.001:
			off = Vector3.ZERO
		var middle := _s.global_transform * _s.get_bone_global_pose(legs[i][2]).origin
		var goes := Vector3.ZERO if _was[i] == Vector3.INF else ((middle - _was[i]) / delta).limit_length(20.0)
		_was[i] = middle
		if ball != Vector3.INF and not stands[i] and middle.distance_to(ball) < 1.0:
			var parts := _shape.leg(i)
			if i != plays:
				# Where they will be: the nearer in time, the more of the way out it is already.
				for look in range(LOOKS, 0, -1):
					var soon := _out_of(parts, ball + (rolls - goes) * _apart_ahead * look / LOOKS, round, off, floor) - off
					off += soon * (1.0 - float(look) / (LOOKS + 1))
			off = _out_of(parts, ball, round, off, floor)
			if i != plays:
				# Not thrown aside: what is left, the drawn ball gives way (BallRoom).
				off = _off[i].move_toward(off, _apart_fastest * delta)
		_off[i] = off
		if off != Vector3.ZERO:
			var foot := _s.get_bone_global_pose(legs[i][2])
			foot.origin += _s.global_basis.inverse() * off
			PoseCarry._stand(_s, legs[i], foot, hinges[i])


## `off` and what the foot needs besides to be out of the ball.
func _out_of(parts: Array, ball: Vector3, round: float, off: Vector3, floor: float) -> Vector3:
	var low := INF
	for k in range(2):
		low = minf(low, minf((parts[k][0] as Vector3).y - parts[k][2], (parts[k][1] as Vector3).y - parts[k][3]))
	for again in range(_TRIES):
		var most := Vector3.ZERO
		for k in range(3):
			var part: Array = parts[k]
			# The knee stays: a shin moves less the nearer to it.
			var top: float = 0.25 if k == 2 else 1.0
			var out := BodyShape.out([part[0] + off, part[1] + off * top, part[2], part[3]], ball, round - _apart_touch)
			if out.length() > most.length():
				most = out
		if most == Vector3.ZERO:
			break
		var goes := -most
		if low + off.y + goes.y < floor:
			# Not into the ground: along it.
			var flat := goes.slide(Vector3.UP)
			goes = flat.normalized() * minf(goes.length_squared() / maxf(0.01, flat.length()), goes.length() * 2.0) if flat.length() > 0.001 else Vector3.ZERO
		off += goes
	return off.limit_length(_apart_most)


const _TRIES := 5
const LOOKS := 3

static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return float(_numbers.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _apart_ahead: float = _n("apart_ahead", 0.07)
var _apart_back_rate: float = _n("apart_back_rate", 14.0)
var _apart_fastest: float = _n("apart_fastest", 6.0)
var _apart_most: float = _n("apart_most", 0.2)
var _apart_touch: float = _n("apart_touch", 0.004)
