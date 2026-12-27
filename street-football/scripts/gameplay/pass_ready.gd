class_name PassReady
extends RefCounted
## Standing with the ball while PASS is held (look only): he gets ready as a person does, the standing foot
## steps beside the ball, the other one waits behind him on its toes, knees bent, arms a little open. When the finger
## lifts, the leg already comes from behind: the pass leaves as soon as before, with a real swing.
## He breathes and shifts his weight there, he does not freeze. Running, nothing changes: a held button never brakes him.
## The movements are "pass_ready" and "pass_long_ready" of body.json (tools/players/human_moves.py). Numbers: animation.json (ready_*).

const CLIP := "pass_ready"
const LONG := "pass_long_ready"

## How ready he is (0..1).
var amount: float = 0.0
## How much for a long ball: the leg waits farther behind (0..1).
var far: float = 0.0
var _time: float = 0.0


func update(delta: float, a: PlayerAnimator, place: Vector3) -> void:
	var stands := a.pass_held and a.has_ball and a.action.is_empty() and a.move < _n("ready_move_most", 0.25) and not a.keeper \
		and Vector2(a.ball_at.x - place.x, a.ball_at.z - place.z).length() < _n("ready_ball_near", 0.8)
	_time = 0.0 if amount <= 0.0 else _time + delta
	if not a.action.is_empty():
		# The pass has it now: what is left is only for a pass that is given up.
		amount = 0.0
		return
	far = move_toward(far, 1.0 if a.pass_long else 0.0, delta / _n("ready_long_seconds", 0.14)) if amount > 0.0 else 1.0 if a.pass_long else 0.0
	amount = move_toward(amount, 1.0 if stands else 0.0, delta / (_n("ready_seconds", 0.16) if stands else _n("ready_back_seconds", 0.25)))


## Seconds in the movement: there and back, slowly.
func clock(length: float) -> float:
	return length * 0.5 * (1.0 - cos(_time * TAU / _n("ready_sway_seconds", 2.6)))


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
