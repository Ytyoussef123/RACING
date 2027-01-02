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
## Turning back the way he came: the user's own movements.
var back: TurnBack = TurnBack.new()

var _push: Vector3 = Vector3.ZERO
var _last: Vector3 = Vector3.ZERO
var _spot: Vector3 = Vector3.ZERO
var _rest: float = 0.0
## The cut waits for the touch that turns the ball: the leg that plays it lands, then he pushes off it.
var _after_touch: bool = false
var _holding: bool = false
var _kept: bool = false
## How much he turns back on himself (0: to the side, 1: where he came from), and when the outside foot lands.
var _back: float = 0.0
var _lands: float = 0.1


func update(delta: float, a: PlayerAnimator, model: ModelBody, facing: Vector3, velocity: Vector3) -> void:
	if delta <= 0.0:
		return
	var limbs := model.limbs
	var place := model.place()
	_push = _push.lerp((velocity - _last) / delta, 1.0 - exp(-_cut_push_smoothing * delta))
	_last = velocity
	_rest = maxf(0.0, _rest - delta)
	# With the ball he runs on until he has caught it: the cut goes with the touch that turns it.
	if _rest > 0.0 or not a.action.is_empty() or not _turning_hard(a.wanted, velocity):
		_after_touch = false
	elif a.ball_meets < _cut_before_touch or _after_touch:
		_after_touch = not _leg_is_free(a, velocity)
		if not _after_touch:
			_start(a, limbs, place, velocity)
			if TurnBack.wants(a, velocity):
				back.start(a, model, facing, velocity)
	back.update(delta, a, model, facing, velocity)
	amount = 0.0
	limbs.crouch = 0.0
	if a.action != "cut":
		_holding = false
		return
	amount = RigPose.envelope(clampf(a.action_time / a.action_duration, 0.0, 1.0), 0.18, 0.5)
	if TurnBack.playing(a):
		# The recording leans and stands by itself.
		_holding = false
		lean_forward = 0.0
		lean_side = 0.0
		return
	limbs.crouch = _cut_crouch * amount * (1.0 - _back)
	var most := lerpf(_cut_lean_max, _cut_lean_max_back, _back)
	var lean := minf(rad_to_deg(atan(_push.length() / 9.81)) * lerpf(_cut_lean_share, _cut_lean_share_back, _back), most)
	var way := _push.normalized()
	lean_forward = lean * way.dot(facing)
	lean_side = lean * way.dot(Vector3(facing.z, 0.0, -facing.x))
	_stand(a, limbs, place)


func _turning_hard(wanted: Vector3, velocity: Vector3) -> bool:
	return wanted.length() > 0.3 and velocity.length() > _cut_min_speed \
		and rad_to_deg(velocity.angle_to(wanted)) > _cut_min_degrees


## To which side he turns (+1 right): the foot of that side plays the ball, the other one stands.
static func _side(a: PlayerAnimator, way: Vector3) -> float:
	return 1.0 if a.wanted.dot(Vector3(-way.z, 0.0, way.x)) >= 0.0 else -1.0


## The leg he would push off with is well on its way to the ball: it plays it first, lands, and then he pushes.
func _leg_is_free(a: PlayerAnimator, velocity: Vector3) -> bool:
	return a.touch_time < a.touch_lead * _cut_takes_over or a.touch_time >= a.touch_lead or a.touch_side == _side(a, velocity)


func _start(a: PlayerAnimator, limbs: LimbPlacer, place: Vector3, velocity: Vector3) -> void:
	_rest = _cut_rest_seconds
	var way := velocity.normalized()
	var right := Vector3(-way.z, 0.0, way.x)
	var side := _side(a, way)
	# The outside foot has just played the ball: it lands where it is, and he pushes off it there.
	var played := a.touch_time >= a.touch_lead and a.touch_side != side
	if not a.play("cut", side):
		return
	# The other foot plays the ball.
	a._touches.again(a)
	# Turning back, that foot lands later and farther ahead: he is still stopping, and pushes off it.
	_back = clampf(-a.wanted.normalized().dot(way), 0.0, 1.0)
	_lands = lerpf(_cut_plant_seconds, _cut_plant_seconds_back, _back)
	# From where that foot is: high behind him, it needs a moment more to come down in front of him.
	var outside := 0 if side > 0.0 else 1
	var to_go := limbs.foot_at[outside].distance_to(place + way * (velocity.length() * _lands + _cut_plant_ahead))
	_lands = clampf(to_go / _cut_foot_speed, _lands, maxf(_lands, _cut_plant_seconds_most))
	a.joins(-_lands)
	var braked := minf(velocity.length() * 0.5, _cut_braking * _lands * 0.5) * _back
	var body := place + way * (velocity.length() - braked) * _lands
	_spot = body + (way * lerpf(_cut_plant_ahead, _cut_plant_ahead_back, _back)
		- right * side * _cut_plant_out * (1.0 - _back * 0.5)).limit_length(_reach())
	if played and _back < 0.5:
		_lands = _cut_lands_after_ball
		_spot = Vector3(limbs.foot_at[outside].x, 0.0, limbs.foot_at[outside].z) + way * velocity.length() * _lands * 0.5
		a.joins(-_lands)
		# The same leg plays and stands: it has done with the ball.
		a.touch_time = -1.0
		_kept = true
		_holding = true
		return
	# That foot already stands near there: it stays where it is.
	_kept = false
	var gap := Vector2(limbs.foot_at[outside].x - _spot.x, limbs.foot_at[outside].z - _spot.z).length()
	if limbs.foot_down[outside] and gap < _cut_plant_keep:
		_kept = true
		_spot = Vector3(limbs.foot_at[outside].x, 0.0, limbs.foot_at[outside].z)
	_holding = true


## The outside foot goes to its place, holds while the body passes over it, and lets go.
func _stand(a: PlayerAnimator, limbs: LimbPlacer, place: Vector3) -> void:
	if not _holding:
		return
	var away := Vector2(_spot.x - place.x, _spot.z - place.z).length()
	var landed := a.action_time >= _lands
	var w := 1.0 if _kept or landed else smoothstep(0.0, _lands, a.action_time)
	# Then FootPlanter lifts it when the body has gone too far.
	if landed and (away > _reach() + 0.1 or a.action_time > a.action_duration * _cut_plant_until):
		w = 0.0
	limbs.foot_side = a.side
	limbs.stand_goal = _spot
	limbs.stand_weight = w
	limbs.stand_leaves = _cut_leaves
	if landed and w <= 0.01:
		_holding = false


func _reach() -> float:
	return lerpf(_cut_plant_reach, _cut_plant_reach_back, _back)


## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _cut_before_touch: float = _n("cut_before_touch", 0.2)
var _cut_braking: float = _n("cut_braking", 20.0)
var _cut_crouch: float = _n("cut_crouch", 0.09)
var _cut_foot_speed: float = _n("cut_foot_speed", 5.5)
var _cut_lean_max: float = _n("cut_lean_max", 16.0)
var _cut_lean_max_back: float = _n("cut_lean_max_back", 20.0)
var _cut_lean_share: float = _n("cut_lean_share", 0.35)
var _cut_lean_share_back: float = _n("cut_lean_share_back", 0.4)
var _cut_leaves: float = _n("cut_leaves", 0.2)
var _cut_min_degrees: float = _n("cut_min_degrees", 50.0)
var _cut_min_speed: float = _n("cut_min_speed", 3.0)
var _cut_plant_ahead: float = _n("cut_plant_ahead", 0.4)
var _cut_plant_ahead_back: float = _n("cut_plant_ahead_back", 0.6)
var _cut_plant_keep: float = _n("cut_plant_keep", 0.4)
var _cut_plant_out: float = _n("cut_plant_out", 0.24)
var _cut_plant_reach: float = _n("cut_plant_reach", 0.46)
var _cut_plant_reach_back: float = _n("cut_plant_reach_back", 0.62)
var _cut_plant_seconds: float = _n("cut_plant_seconds", 0.1)
var _cut_plant_seconds_back: float = _n("cut_plant_seconds_back", 0.17)
var _cut_plant_seconds_most: float = _n("cut_plant_seconds_most", 0.19)
var _cut_plant_until: float = _n("cut_plant_until", 0.5)
var _cut_push_smoothing: float = _n("cut_push_smoothing", 14.0)
var _cut_lands_after_ball: float = _n("cut_lands_after_ball", 0.07)
var _cut_takes_over: float = _n("cut_takes_over", 0.3)
var _cut_rest_seconds: float = _n("cut_rest_seconds", 0.7)
