class_name PoseCarry
extends RefCounted
## Joins one movement to the next (look only). A new movement, or a new touch of the ball, starts from
## the pose the body is really in: the gap between that pose and the new movement is kept, and
## fades within carry_seconds. Without it a movement that interrupts another makes a leg jump.
## A foot that stands on the ground stays there. Works on the finished pose, after LimbPlacer. Numbers: data/config/animation.json (carry_*).

## The pose shown last (turns of the bones, place of the hips).
var _shown: Dictionary = {}
var _hips: Vector3 = Vector3.ZERO
var _gaps: Dictionary = {}
var _hips_gap: Vector3 = Vector3.ZERO
var _left: float = 0.0
var _seconds: float = 0.1
var _serial: int = 0


func reset() -> void:
	_shown.clear()
	_left = 0.0


## `serial` changes when another movement starts; its foot meets the ball `lead` seconds later
## (0: no ball; below 0: takes that many seconds to join it).
## `standing`: the legs (thigh, shin, foot) whose foot is on the ground.
func finish(delta: float, skeleton: Skeleton3D, bones: Array[int], hips: int, serial: int, lead: float, standing: Array) -> void:
	if serial != _serial:
		_serial = serial
		if not _shown.is_empty():
			_start(skeleton, bones, hips, lead)
	if _left > 0.0:
		_left = maxf(0.0, _left - delta)
		var feet: Array = standing.map(func(leg: Array) -> Transform3D: return skeleton.get_bone_global_pose(leg[2]))
		var part := smoothstep(0.0, 1.0, _left / _seconds)
		for bone in bones:
			skeleton.set_bone_pose_rotation(bone, Quaternion.IDENTITY.slerp(_gaps[bone], part) * skeleton.get_bone_pose_rotation(bone))
		skeleton.set_bone_pose_position(hips, skeleton.get_bone_pose_position(hips) + _hips_gap * part)
		for i in range(standing.size()):
			_stand(skeleton, standing[i], feet[i])
	for bone in bones:
		_shown[bone] = skeleton.get_bone_pose_rotation(bone)
	_hips = skeleton.get_bone_pose_position(hips)


## Bends the leg so that its foot is where it stood.
static func _stand(skeleton: Skeleton3D, leg: Array, foot: Transform3D) -> void:
	var thigh := skeleton.get_bone_global_pose(leg[0])
	var shin := skeleton.get_bone_global_pose(leg[1])
	var ankle := skeleton.get_bone_global_pose(leg[2]).origin
	var turns := LimbSolver.solve(thigh.origin, shin.origin, ankle, foot.origin, 0.999)
	var above := skeleton.get_bone_global_pose(skeleton.get_bone_parent(leg[0])).basis
	var new_thigh := (turns[0] as Basis) * thigh.basis
	var new_shin := (turns[1] as Basis) * shin.basis
	for step: Array in [[leg[0], above, new_thigh], [leg[1], new_thigh, new_shin], [leg[2], new_shin, foot.basis]]:
		skeleton.set_bone_pose_rotation(step[0], ((step[1] as Basis).inverse() * (step[2] as Basis)).get_rotation_quaternion())


func _start(skeleton: Skeleton3D, bones: Array[int], hips: int, lead: float) -> void:
	_seconds = _n("carry_seconds", 0.16)
	if lead < 0.0:
		_seconds = -lead
	elif lead > 0.0:
		# The foot has to be free when it meets the ball.
		_seconds = clampf(lead * _n("carry_lead_share", 0.8), _n("carry_seconds_min", 0.06), _seconds)
	_left = _seconds
	for bone in bones:
		var gap: Quaternion = (_shown[bone] as Quaternion) * skeleton.get_bone_pose_rotation(bone).inverse()
		_gaps[bone] = gap if gap.w >= 0.0 else -gap
	_hips_gap = _hips - skeleton.get_bone_pose_position(hips)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
