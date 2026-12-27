class_name PoseCarry
extends RefCounted
## Joins one movement to the next (look only). A new movement, or a new touch of the ball, starts from
## the pose the body is really in: the gap between that pose and the new movement is kept, and
## fades within carry_seconds. Without it a movement that interrupts another makes a leg jump.
## The feet join in the world, not by the turns of the legs: a foot that stands on the ground stays there,
## and one that must stand elsewhere steps to its new place. Works on the finished pose, after LimbPlacer. Numbers: data/config/animation.json (carry_*).

## The pose shown last (turns of the bones, place of the hips).
var _shown: Dictionary = {}
var _hips: Vector3 = Vector3.ZERO
var _gaps: Dictionary = {}
var _hips_gap: Vector3 = Vector3.ZERO
## Each foot (ankle) shown last, in the world, and its gap: place, turn.
var _feet: Array[Transform3D] = []
var _feet_gaps: Array = []
## A foot that would jump inside a movement (its goal changed) goes there in carry_jump_seconds: gap, seconds left.
var _jump: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _jump_left: Array[float] = [0.0, 0.0]
## The leg that swings at the ball (0 left, 1 right, -1 none): it may go faster (carry_kick_speed).
var kicking: int = -1
## How much the knees are kept in front while the legs join a hard shot (0: as they are).
var knees_ahead: float = 0.0
var _hips_world: Vector3 = Vector3.ZERO
var _left: float = 0.0
var _seconds: float = 0.1
var _serial: int = 0
## How the body was turned in the world.
var _way: Basis = Basis.IDENTITY


func reset() -> void:
	_shown.clear()
	_jump_left = [0.0, 0.0]
	_feet.clear()
	_left = 0.0


## `serial` changes when another movement starts; its foot meets the ball `lead` seconds later
## (0: no ball; below 0: takes that many seconds to join it).
## `legs`: both legs (thigh, shin, foot).
func finish(delta: float, skeleton: Skeleton3D, bones: Array[int], hips: int, serial: int, lead: float, legs: Array) -> void:
	if serial != _serial:
		_serial = serial
		if not _shown.is_empty():
			var turned := skeleton.global_basis.orthonormalized().inverse() * _way
			if turned.get_rotation_quaternion().get_angle() > 0.5:
				# The player faces another way at once (Player.face_now): his body has not moved.
				_shown[hips] = turned.get_rotation_quaternion() * (_shown[hips] as Quaternion)
			_start(skeleton, bones, hips, lead, legs)
			# The gap already holds what was left of a jump.
			_jump_left = [0.0, 0.0]
	if _left > 0.0:
		_left = maxf(0.0, _left - delta)
		var to_world := skeleton.global_transform
		var feet: Array = legs.map(func(leg: Array) -> Transform3D: return to_world * skeleton.get_bone_global_pose(leg[2]))
		var part := smoothstep(0.0, 1.0, _left / _seconds)
		for bone in bones:
			skeleton.set_bone_pose_rotation(bone, Quaternion.IDENTITY.slerp(_gaps[bone], part) * skeleton.get_bone_pose_rotation(bone))
		skeleton.set_bone_pose_position(hips, skeleton.get_bone_pose_position(hips) + _hips_gap * part)
		for i in range(legs.size()):
			var foot: Transform3D = feet[i]
			var gap: Vector3 = _feet_gaps[i][0]
			foot.origin += gap * part
			# It steps over the ground, it does not slide on it.
			foot.origin.y += sqrt(maxf(0.0, sin(part * PI))) * minf(_n("carry_step_lift", 0.07), Vector2(gap.x, gap.z).length() * 0.7)
			foot.basis = Basis(Quaternion.IDENTITY.slerp(_feet_gaps[i][1], part)) * foot.basis
			_stand(skeleton, legs[i], to_world.affine_inverse() * foot, knees_ahead)
	_catch_jumps(delta, skeleton, hips, legs)
	for bone in bones:
		_shown[bone] = skeleton.get_bone_pose_rotation(bone)
	_hips = skeleton.get_bone_pose_position(hips)
	_way = skeleton.global_basis.orthonormalized()
	_feet.assign(legs.map(func(leg: Array) -> Transform3D: return skeleton.global_transform * skeleton.get_bone_global_pose(leg[2])))


## No foot goes faster than carry_jump_speed beside the body: what is missing fades in a moment.
func _catch_jumps(delta: float, skeleton: Skeleton3D, hips: int, legs: Array) -> void:
	var to_world := skeleton.global_transform
	var body := to_world * skeleton.get_bone_global_pose(hips).origin
	var moved := body - _hips_world
	_hips_world = body
	if _feet.size() < legs.size() or moved.length() > 1.0:
		_jump_left = [0.0, 0.0]
		return
	for i in range(legs.size()):
		var seconds := _n("carry_kick_seconds", 0.05) if i == kicking else _n("carry_jump_seconds", 0.12)
		var foot := to_world * skeleton.get_bone_global_pose(legs[i][2])
		_jump_left[i] = maxf(0.0, _jump_left[i] - delta)
		var part := smoothstep(0.0, 1.0, minf(1.0, _jump_left[i] / seconds))
		var at := foot.origin + _jump[i] * part
		# A foot on the ground stays while the body goes on: it is not a jump.
		var step := at - _feet[i].origin
		var most := _n("carry_kick_speed", 30.0) if i == kicking else _n("carry_jump_speed", 16.0)
		# A kick has no time to begin its jump again.
		var on_way := i == kicking and _jump_left[i] > 0.0
		if not on_way and minf(step.length(), (step - moved).length()) > most * delta:
			_jump[i] = _feet[i].origin + moved * 0.5 - foot.origin
			_jump_left[i] = seconds
			at = foot.origin + _jump[i]
			part = 1.0
		if _jump_left[i] <= 0.0:
			continue
		at.y += sqrt(maxf(0.0, sin(part * PI))) * minf(_n("carry_step_lift", 0.07), Vector2(_jump[i].x, _jump[i].z).length() * 0.7)
		_stand(skeleton, legs[i], to_world.affine_inverse() * Transform3D(foot.basis, at), knees_ahead)


## Bends the leg so that its foot is where it stood.
static func _stand(skeleton: Skeleton3D, leg: Array, foot: Transform3D, ahead: float = 0.0) -> void:
	var thigh := skeleton.get_bone_global_pose(leg[0])
	var shin := skeleton.get_bone_global_pose(leg[1])
	var ankle := skeleton.get_bone_global_pose(leg[2]).origin
	var turns := LimbSolver.solve(thigh.origin, shin.origin, ankle, foot.origin, 0.999,
		Vector3.BACK * thigh.origin.distance_to(shin.origin) * ahead)
	var above := skeleton.get_bone_global_pose(skeleton.get_bone_parent(leg[0])).basis
	var new_thigh := (turns[0] as Basis) * thigh.basis
	var new_shin := (turns[1] as Basis) * shin.basis
	for step: Array in [[leg[0], above, new_thigh], [leg[1], new_thigh, new_shin], [leg[2], new_shin, foot.basis]]:
		skeleton.set_bone_pose_rotation(step[0], ((step[1] as Basis).inverse() * (step[2] as Basis)).get_rotation_quaternion())


func _start(skeleton: Skeleton3D, bones: Array[int], hips: int, lead: float, legs: Array) -> void:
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
	_feet_gaps.clear()
	for i in range(legs.size()):
		var now := skeleton.global_transform * skeleton.get_bone_global_pose(legs[i][2])
		var turn := _feet[i].basis.get_rotation_quaternion() * now.basis.get_rotation_quaternion().inverse()
		# Moved to another place between two pictures (a restart): nothing to join.
		var gap := _feet[i].origin - now.origin
		_feet_gaps.append([gap if gap.length() < 1.6 else Vector3.ZERO, turn if turn.w >= 0.0 else -turn])


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
