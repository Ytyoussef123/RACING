class_name BodyShape
extends RefCounted
## The shape of a body for the ball (look only): round-ended pieces around his bones (from, to, radius at each end), as they are
## in this picture. The shoes were measured on the bodies' own points (heel, middle, toes). Used so that the ball is never drawn
## inside a player: BallApart moves his foot, Ball._clear the ball.
## Numbers: data/config/animation.json (shape_*), for a man of 1.75 m.

## Meters of the world for one of the measures below: his size.
var size: float = 1.0
## Middles of the heel, of the ball of the foot (both turn with the foot) and of the toes (with the toes), in the bone's own space.
var _heel: Array[Vector3] = []
var _ball: Array[Vector3] = []
var _tip: Array[Vector3] = []

var _s: Skeleton3D
var _legs: Array = []
var _arms: Array = []
var _hips: int
var _neck: int
var _head: int
var _palm: float


func setup(clips: ClipBlender, legs: Array) -> void:
	_s = clips.skeleton
	_legs = legs
	var b := clips.bones
	_hips = b["Hips"]
	_neck = b["Neck"]
	_head = b.get("Head", _neck)
	_arms.clear()
	for side: String in ["Left", "Right"]:
		_arms.append([b[side + "Arm"], b[side + "ForeArm"], b.get(side + "Hand", b[side + "ForeArm"])])
	var unit := maxf(0.0001, _s.global_basis.get_scale().y)
	size = _s.get_bone_rest(legs[0][2]).origin.length() * unit / _n("shape_shin", 0.42)
	_palm = _n("shape_palm", 0.08) * size / unit
	_heel.clear()
	_ball.clear()
	_tip.clear()
	for leg: Array in legs:
		var foot := _s.get_bone_global_rest(leg[2])
		var toes := _s.get_bone_global_rest(leg[3])
		# The bones differ a little from one body to another; the sole is on the ground.
		var ground := _s.get_bone_global_rest(leg[3]).origin.y - _n("shape_toe_height", 0.027) * size / unit
		var at := func(ahead: float, radius: float) -> Vector3:
			return Vector3(foot.origin.x, ground + radius * size / unit, foot.origin.z + ahead * size / unit)
		_heel.append(foot.affine_inverse() * at.call(_n("shape_heel_ahead", -0.03), _n("shape_heel", 0.04)))
		_ball.append(foot.affine_inverse() * at.call(_n("shape_ball_ahead", 0.12), _n("shape_ball", 0.045)))
		_tip.append(toes.affine_inverse() * at.call(_n("shape_tip_ahead", 0.18), _n("shape_tip", 0.034)))


## The shoe and the shin of a leg (0 left, 1 right): [from, to, radius, radius], from the toes up.
func leg(i: int) -> Array:
	var to_world := _s.global_transform
	var foot := to_world * _s.get_bone_global_pose(_legs[i][2])
	var toes := to_world * _s.get_bone_global_pose(_legs[i][3])
	var knee := to_world * _s.get_bone_global_pose(_legs[i][1]).origin
	var middle := foot * _ball[i]
	return [
		[toes * _tip[i], middle, _shape_tip * size, _shape_ball * size],
		[middle, foot * _heel[i], _shape_ball * size, _shape_heel * size],
		[middle.lerp(foot.origin, 0.6), knee, _shape_ankle * size, _shape_knee * size],
	]


## The rest of him: thighs, trunk, head, and his arms and hands when `arms`.
func trunk(arms: bool) -> Array:
	var to_world := _s.global_transform
	var hips := to_world * _s.get_bone_global_pose(_hips).origin
	var neck := to_world * _s.get_bone_global_pose(_neck).origin
	var head := to_world * _s.get_bone_global_pose(_head)
	var up := (head.origin - neck).normalized() if _head != _neck else Vector3.UP
	var parts: Array = [[hips, hips.lerp(neck, 0.8), _shape_belly * size, _shape_chest * size],
		[neck, head.origin + up * 0.1 * size, 0.06 * size, _shape_head * size]]
	for i in range(2):
		parts.append([to_world * _s.get_bone_global_pose(_legs[i][1]).origin, to_world * _s.get_bone_global_pose(_legs[i][0]).origin,
			_shape_over_knee * size, _shape_thigh * size])
		if arms:
			var hand := to_world * _s.get_bone_global_pose(_arms[i][2])
			var elbow := to_world * _s.get_bone_global_pose(_arms[i][1]).origin
			parts.append([to_world * _s.get_bone_global_pose(_arms[i][0]).origin, elbow, 0.055 * size, 0.045 * size])
			parts.append([elbow, hand.origin, 0.045 * size, 0.033 * size])
			parts.append([hand.origin, hand * (Vector3.UP * _palm * 1.6), 0.03 * size, 0.022 * size])
	return parts


## How a ball at `ball` (radius `round`) gets out of `part`: the way the ball goes, as long as it is deep (m); zero: they are apart.
static func out(part: Array, ball: Vector3, round: float) -> Vector3:
	var a: Vector3 = part[0]
	var along: Vector3 = part[1] - a
	var share := clampf((ball - a).dot(along) / maxf(0.000001, along.length_squared()), 0.0, 1.0)
	var away := ball - (a + along * share)
	var deep: float = round + lerpf(part[2], part[3], share) - away.length()
	if deep <= 0.0:
		return Vector3.ZERO
	return (away / away.length() if away.length() > 0.001 else Vector3.UP) * deep


static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return float(_numbers.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _shape_ankle: float = _n("shape_ankle", 0.047)
var _shape_ball: float = _n("shape_ball", 0.045)
var _shape_belly: float = _n("shape_belly", 0.14)
var _shape_chest: float = _n("shape_chest", 0.13)
var _shape_head: float = _n("shape_head", 0.105)
var _shape_heel: float = _n("shape_heel", 0.04)
var _shape_knee: float = _n("shape_knee", 0.07)
var _shape_over_knee: float = _n("shape_over_knee", 0.075)
var _shape_thigh: float = _n("shape_thigh", 0.095)
var _shape_tip: float = _n("shape_tip", 0.034)
