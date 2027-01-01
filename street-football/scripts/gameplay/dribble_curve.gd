class_name DribbleCurve
extends RefCounted
## How fast he bends his run, and the way his next touch is played because of it (Dribbling).

## Bending his run: how fast the way he wants turns (radians per second), and that way at the last picture.
var _curve: float = 0.0
var _dir_was: Vector3 = Vector3.ZERO
## Seconds since the last flick of the stick.
var _steady: float = 0.0


## How fast he bends his run. A flick of the stick is a new way, not a bend: he has to bend for a moment before it counts.
func _follow_curve(dir: Vector3, delta: float) -> void:
	var turned := _dir_was.signed_angle_to(dir, Vector3.UP) if _dir_was != Vector3.ZERO else 0.0
	_dir_was = dir
	_steady = _steady + delta if absf(turned) < deg_to_rad(_cfg("dribble_curve_flick_speed", 260.0)) * delta else 0.0
	var share := smoothstep(0.1, _cfg("dribble_curve_steady", 0.3), _steady)
	_curve = lerpf(_curve, turned / maxf(delta, 0.001) * share, 1.0 - exp(-_cfg("dribble_curve_rate", 12.0) * delta)) if _steady > 0.0 else 0.0


## `dir` as it will be a moment later when he bends his run: the ball is pushed into the bend, not straight out of it.
## Sprinting he plays it far ahead and runs onto it.
func _into_curve(dir: Vector3, mode: Dribbling.Mode) -> Vector3:
	if mode == Dribbling.Mode.SPRINT or mode == Dribbling.Mode.KNOCK_ON:
		return dir
	var most := deg_to_rad(_cfg("dribble_curve_most_degrees", 25.0))
	return dir.rotated(Vector3.UP, clampf(_curve * _cfg("dribble_curve_seconds", 0.18), -most, most))


static func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
