class_name StepGlide
extends RefCounted
## Shows something moving smoothly between two steps of the game (look only). The game moves things 60
## times a second, the screen draws at its own rhythm: without this, some pictures would show two
## steps at once and others none. What is drawn is at most one step behind the game.

## Longer moves than this in one step are jumps (kick-off, restart): shown at once (m).
const JUMP := 1.5

var _from: Vector3 = Vector3.ZERO
var _from_yaw: float = 0.0


## At the start of a step, before anything moves.
func begin(at: Vector3, yaw: float = 0.0) -> void:
	_from = at
	_from_yaw = yaw


## Where to draw it, `now` being its place after the step; part: 0 at the start of the step, 1 after it.
func place(now: Vector3, part: float) -> Vector3:
	if part >= 1.0 or _from.distance_to(now) > JUMP:
		return now
	return _from.lerp(now, part)


func yaw(now: float, part: float) -> float:
	return now if part >= 1.0 else lerp_angle(_from_yaw, now, part)
