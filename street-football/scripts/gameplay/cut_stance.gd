class_name CutStance
extends RefCounted
## A sharp change of direction at speed (look only): he sets the outside foot down ahead of him, sinks
## on it with his arms out, leans the way he wants to go, and pushes off. The recorded movement "cut"
## does the body; this finds when it starts, where the foot stands and how much he leans.
## Numbers: data/config/animation.json (cut_*).

## Degrees, + forward and + to his left; how much they count (0..1).
var lean_forward: float = 0.0
var lean_side: float = 0.0
var amount: float = 0.0

var _push: Vector3 = Vector3.ZERO
var _last: Vector3 = Vector3.ZERO
var _spot: Vector3 = Vector3.ZERO
var _rest: float = 0.0
var _holding: bool = false
var _kept: bool = false


func update(delta: float, a: PlayerAnimator, limbs: LimbPlacer, place: Vector3, facing: Vector3, velocity: Vector3) -> void:
	if delta <= 0.0:
		return
	_push = _push.lerp((velocity - _last) / delta, 1.0 - exp(-_n("cut_push_smoothing", 14.0) * delta))
	_last = velocity
	_rest = maxf(0.0, _rest - delta)
	if _rest <= 0.0 and a.action.is_empty() and _turning_hard(a.wanted, velocity):
		_start(a, limbs, place, velocity)
	amount = 0.0
	limbs.crouch = 0.0
	if a.action != "cut":
		_holding = false
		return
	amount = RigPose.envelope(clampf(a.action_time / a.action_duration, 0.0, 1.0), 0.18, 0.5)
	limbs.crouch = _n("cut_crouch", 0.09) * amount
	var lean := minf(rad_to_deg(atan(_push.length() / 9.81)) * _n("cut_lean_share", 0.35), _n("cut_lean_max", 16.0))
	var way := _push.normalized()
	lean_forward = lean * way.dot(facing)
	lean_side = lean * way.dot(Vector3(facing.z, 0.0, -facing.x))
	_stand(a, limbs, place)


func _turning_hard(wanted: Vector3, velocity: Vector3) -> bool:
	return wanted.length() > 0.3 and velocity.length() > _n("cut_min_speed", 3.0) \
		and rad_to_deg(velocity.angle_to(wanted)) > _n("cut_min_degrees", 50.0)


func _start(a: PlayerAnimator, limbs: LimbPlacer, place: Vector3, velocity: Vector3) -> void:
	_rest = _n("cut_rest_seconds", 0.7)
	var way := velocity.normalized()
	var right := Vector3(-way.z, 0.0, way.x)
	var side := 1.0 if a.wanted.dot(right) >= 0.0 else -1.0
	a.play("cut", side)
	# The other foot plays the ball.
	a.touch_side = side
	var body := place + velocity * _n("cut_plant_seconds", 0.1)
	_spot = body + (way * _n("cut_plant_ahead", 0.4) - right * side * _n("cut_plant_out", 0.24)).limit_length(_n("cut_plant_reach", 0.46))
	# That foot already stands near there: it stays where it is.
	var outside := 0 if side > 0.0 else 1
	var gap := Vector2(limbs.foot_at[outside].x - _spot.x, limbs.foot_at[outside].z - _spot.z).length()
	if limbs.foot_down[outside] and gap < _n("cut_plant_keep", 0.4):
		_kept = true
		_spot = Vector3(limbs.foot_at[outside].x, 0.0, limbs.foot_at[outside].z)
	_holding = true
	_kept = false


## The outside foot goes to its place, holds while the body passes over it, and lets go.
func _stand(a: PlayerAnimator, limbs: LimbPlacer, place: Vector3) -> void:
	if not _holding:
		return
	var away := Vector2(_spot.x - place.x, _spot.z - place.z).length()
	var landed := a.action_time >= _n("cut_plant_seconds", 0.1)
	var w := 1.0 if _kept or landed else smoothstep(0.0, _n("cut_plant_seconds", 0.1), a.action_time)
	# Then FootPlanter lifts it when the body has gone too far.
	if landed and (away > _n("cut_plant_reach", 0.46) + 0.1 or a.action_time > a.action_duration * 0.55):
		w = 0.0
	limbs.foot_side = a.side
	limbs.stand_goal = _spot
	limbs.stand_weight = w
	if landed and w <= 0.01:
		_holding = false


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
