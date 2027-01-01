class_name Posture
extends RefCounted
## How the user's own men hold themselves (look only): the recorded movements come from people with a
## round back and bent knees. The back is one line that leans less, the head does not fall back, and
## standing still they are tall. Angles against the resting body. Numbers: data/config/animation.json
## (posture_*). Used by LimbPlacer.

## 0..1: how much he stands tall now (still, no movement being played).
var tall: float = 0.0

## 0..1: the movement played leans as a person does, it is left as it is ("own_lean" of body.json).
var own: float = 0.0

## 0..1: he opens his chest and lifts his head all the same (KickShape: the passes of an expert on the run). The user: "the back you
## make it a little bit inclined to the front... You should not."
var opens: float = 0.0

## 0..1: he is on his feet however much his hips lean, and his back leans to the front no further than posture_low_most (a hard turn, TurnBack:
## its recording bowed 39 degrees as he pushed off).
var low: float = 0.0

var _upright: Array[Basis] = []
var _forward: Vector3 = Vector3.BACK
var _weight: float = 1.0


## `trunk`: hips, spine bones, neck, head.
func setup(skeleton: Skeleton3D, trunk: Array[int]) -> void:
	for bone in trunk:
		_upright.append(skeleton.get_bone_global_rest(bone).basis.orthonormalized().inverse())


## Every frame first: where he faces. Lying, sliding or falling he is left as recorded.
func begin(hips: Basis) -> void:
	var body := hips * _upright[0]
	_forward = (body * Vector3.BACK).slide(Vector3.UP).normalized()
	var tilt := rad_to_deg((body * Vector3.UP).angle_to(Vector3.UP))
	_weight = 0.0 if _forward == Vector3.ZERO else maxf(low, 1.0 - smoothstep(_posture_free_from, _posture_free_to, tilt))


## The turn of trunk bone `k` (1: lowest of the spine), straightened. `turned`: in the skeleton's space.
func straighten(k: int, turned: Basis) -> Basis:
	if _weight <= 0.0:
		return turned
	var up := turned * _upright[k] * Vector3.UP
	var lean := rad_to_deg(atan2(up.dot(_forward), up.y))
	var wanted := lean
	if k == _upright.size() - 1:
		wanted = maxf(lean, -_posture_head_back_max)
		if opens > 0.0 and lean > 0.0:
			wanted = lean * lerpf(1.0, _posture_open_head, opens)
	elif lean > 0.0:
		wanted = lean * lerpf(_posture_lean_share, 1.0, own * (1.0 - opens))
		if low > 0.0:
			wanted = lerpf(wanted, minf(wanted, _posture_low_most), low)
	elif k == _upright.size() - 2:
		wanted = maxf(lean, -_posture_neck_back_max)
	var weight := _weight * (1.0 - smoothstep(60.0, 90.0, absf(lean)))
	return Basis(Vector3.UP.cross(_forward), deg_to_rad((wanted - lean) * weight)) * turned


## How far the hips move when he stands tall. `reach`: from hip to ankle, each leg; `length`: of a leg;
## `resting`: how far ahead of the hip the ankle is on the resting body.
func stand(reach: Array[Vector3], length: float, resting: float) -> Vector3:
	var ahead := ((reach[0] + reach[1]) * 0.5).dot(_forward) - resting
	var move := _forward * clampf(ahead, -length * 0.12, length * 0.12) * _posture_over_feet
	var up := INF
	for leg in reach:
		var flat := (leg - move).slide(Vector3.UP).length()
		var full := length * _posture_leg_stretch
		up = minf(up, sqrt(maxf(0.0, full * full - flat * flat)) + leg.y)
	return (move + Vector3.UP * maxf(0.0, up)) * tall


## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _posture_low_most: float = _n("posture_low_most", 14.0)
var _posture_free_from: float = _n("posture_free_from", 28.0)
var _posture_free_to: float = _n("posture_free_to", 50.0)
var _posture_head_back_max: float = _n("posture_head_back_max", 20.0)
var _posture_lean_share: float = _n("posture_lean_share", 0.5)
var _posture_leg_stretch: float = _n("posture_leg_stretch", 0.994)
var _posture_open_head: float = _n("posture_open_head", 0.75)
var _posture_neck_back_max: float = _n("posture_neck_back_max", 10.0)
var _posture_over_feet: float = _n("posture_over_feet", 0.8)
