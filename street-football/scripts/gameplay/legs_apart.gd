class_name LegsApart
extends RefCounted
## His legs do not pass through each other (look only). Mixed movements bring one shin 10 cm into the other for two or three
## pictures as they pass. The leg in the air goes round: turned out at the hip, and it begins before they meet (where both
## will be is seen `legs_ahead` seconds before), so that nothing starts at once.
## Numbers: data/config/animation.json (legs_*).

const LOOKS := 7

var _s: Skeleton3D
## Knees and ankles from his hips at the last picture, before this moved them.
var _was: Array[Vector3] = []
## Which side of the right leg the left one is on (+1 its own), and how far each leg goes out (m, below 0 inward): when a leg
## passes over to the other side of the other one, it goes round softly there too, it does not jump across.
var _side: float = 1.0
var _out: Array[float] = [0.0, 0.0]


func setup(clips: ClipBlender) -> void:
	_s = clips.skeleton


func reset() -> void:
	_was.clear()
	_side = 1.0
	_out = [0.0, 0.0]


## `legs`: both legs (thigh, shin, foot). `stands`: that foot carries him or plays the ball, it stays where it is.
func finish(delta: float, legs: Array, stands: Array[bool]) -> void:
	if delta <= 0.0:
		return
	var hip: Array[Vector3] = [_at(legs[0][0]), _at(legs[1][0])]
	var middle := (hip[0] + hip[1]) * 0.5
	var now: Array[Vector3] = [_at(legs[0][1]) - middle, _at(legs[0][2]) - middle, _at(legs[1][1]) - middle, _at(legs[1][2]) - middle]
	var speed: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	if _was.size() == 4:
		for k in range(4):
			speed[k] = ((now[k] - _was[k]) / delta).limit_length(12.0)
	_was = now
	var across := (hip[0] - hip[1]).slide(Vector3.UP).normalized()
	var most := 0.0
	var arm := 0.8
	var ahead := _legs_ahead
	var need := _legs_gap
	for look in range(LOOKS):
		var later := ahead * look / float(LOOKS)
		var p: Array[Vector3] = []
		for k in range(4):
			p.append(now[k] + speed[k] * later)
		var near := Geometry3D.get_closest_points_between_segments(p[0], p[1], p[2], p[3])
		var gap := near[0] - near[1]
		var aside := gap.dot(across)
		if look == 0 and absf(aside) > 0.03:
			_side = signf(aside)
		var along := gap - across * aside
		if along.length() >= need:
			continue
		var lack := (sqrt(need * need - along.length_squared()) - aside * _side) * (1.0 - smoothstep(0.0, 1.0, look / float(LOOKS)))
		if lack > most:
			most = lack
			arm = maxf(0.4, (near[0] + near[1]).length() * 0.5)
	most = minf(most, _legs_most)
	# The leg in the air goes; with both in the air the one that goes faster.
	var goes := -1
	if not stands[0] and not stands[1]:
		goes = 0 if speed[1].length() > speed[3].length() else 1
	elif not stands[0]:
		goes = 0
	elif not stands[1]:
		goes = 1
	for i in range(2):
		_out[i] = lerpf(_out[i], most * _side if i == goes else 0.0, 1.0 - exp(-_legs_rate * delta))
		if absf(_out[i]) < 0.002:
			continue
		var way := across * (1.0 if i == 0 else -1.0)
		var down := (_at(legs[i][2]) - hip[i]).normalized()
		var turn := Quaternion(down, (down + way.slide(down) * _out[i] / arm).normalized())
		var thigh: int = legs[i][0]
		var world := _s.global_basis.orthonormalized().get_rotation_quaternion()
		var above := _s.get_bone_global_pose(_s.get_bone_parent(thigh)).basis.get_rotation_quaternion()
		var pose := _s.get_bone_global_pose(thigh).basis.get_rotation_quaternion()
		_s.set_bone_pose_rotation(thigh, (above.inverse() * world.inverse() * turn * world * pose).normalized())


func _at(bone: int) -> Vector3:
	return _s.global_transform * _s.get_bone_global_pose(bone).origin


static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return float(_numbers.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _legs_ahead: float = _n("legs_ahead", 0.12)
var _legs_gap: float = _n("legs_gap", 0.095)
var _legs_most: float = _n("legs_most", 0.12)
var _legs_rate: float = _n("legs_rate", 25.0)
