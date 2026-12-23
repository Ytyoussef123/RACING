class_name FootPlanter
extends RefCounted
## Keeps one foot still on the ground while the body moves over it (look only).
## The movements come from recordings played on the spot: the game moves the player. As soon as the
## recorded foot is down, its place in the world is kept; when it lifts, it goes back to the recorded
## place during its swing. Standing, a foot left too far from the body makes a small step.
## Lengths in meters. Numbers: data/config/animation.json (plant_*).

## Moved from the recorded place by this much, in the world (flat).
var offset: Vector3 = Vector3.ZERO
## Turned from the recorded direction by this much (radians around the vertical).
var twist: float = 0.0
## Height added while it steps.
var lift: float = 0.0
var planted: bool = false
## 1: its sole rests on the ground, 0: at its recorded height.
var press: float = 0.0
## A step in progress: seconds left (0: none).
var step_left: float = 0.0

var _spot: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _step_from: Vector3 = Vector3.ZERO
var _step_twist: float = 0.0


func reset() -> void:
	offset = Vector3.ZERO
	twist = 0.0
	lift = 0.0
	planted = false
	step_left = 0.0


## `at`: the recorded place of the foot in the world now. `height`: how high its sole is above the
## ground. `yaw`: where the body looks. `standing`: 1 standing still, 0 running. `other_steps`: the
## other foot is in the air for a step.
func update(delta: float, at: Vector3, height: float, yaw: float, standing: float, other_steps: bool) -> void:
	var flat := Vector3(at.x, 0.0, at.z)
	press = move_toward(press, 1.0 if planted else 0.0, delta * (_n("plant_press_rate", 14.0) if planted else _n("plant_lift_rate", 45.0)))
	if step_left > 0.0:
		_step(delta)
		return
	var down := height < (_n("plant_release_height", 0.075) if planted else _n("plant_height", 0.05))
	if not down:
		planted = false
	elif not planted:
		planted = true
		_spot = flat + offset
		_yaw = yaw + twist
	if planted:
		offset = _spot - flat
		twist = wrapf(_yaw - yaw, -PI, PI)
		var far := lerpf(_n("plant_drift_run", 0.42), _n("plant_drift_stand", 0.14), standing)
		var turned := deg_to_rad(lerpf(_n("plant_twist_run", 70.0), _n("plant_twist_stand", 32.0), standing))
		if offset.length() > _n("plant_drift_lost", 0.8):
			offset = offset.limit_length(_n("plant_drift_lost", 0.8))
			_start_step()
		elif (offset.length() > far or absf(twist) > turned) and (not other_steps or standing < 0.5):
			_start_step()
		return
	var fade := exp(-_n("plant_swing_rate", 14.0) * delta)
	offset *= fade
	twist *= fade


## Something else put the foot on the ground (KickStance, CutStance), `moved` from the recorded place
## `at`: it stays there when let go, until the body leaves it behind.
func hold(at: Vector3, moved: Vector3, yaw: float) -> void:
	offset = Vector3(moved.x, 0.0, moved.z)
	_spot = Vector3(at.x, 0.0, at.z) + offset
	_yaw = yaw
	twist = 0.0
	lift = 0.0
	step_left = 0.0
	press = 1.0
	planted = true


## The body has gone too far: the foot leaves the ground.
func let_go() -> void:
	if step_left <= 0.0:
		_start_step()


func _start_step() -> void:
	planted = false
	step_left = _n("plant_step_seconds", 0.2)
	_step_from = offset
	_step_twist = twist


func _step(delta: float) -> void:
	step_left = maxf(0.0, step_left - delta)
	var t := 1.0 - step_left / _n("plant_step_seconds", 0.2)
	# Up first, across, then down.
	var back := 1.0 - smoothstep(0.15, 0.85, t)
	offset = _step_from * back
	twist = _step_twist * back
	lift = sqrt(sin(t * PI)) * minf(_n("plant_step_lift", 0.07), 0.04 + _step_from.length() * 0.3)
	if step_left <= 0.0:
		lift = 0.0


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
