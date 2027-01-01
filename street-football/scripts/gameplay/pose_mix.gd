class_name PoseMix
extends RefCounted
## The sheet on which the layers of ModelBody write one after the other: one turn for each bone and the height of the hips. Mixes recorded movements
## into it, and the coded pose (RigPose).


## The jointed body's pose (RigPose): each joint angle turns the matching bone from its T-pose.
func _coded_pose(b: ModelBody, p: RigPose) -> void:
	var v := p.v
	var root := Basis.from_euler(Vector3(v[RigPose.ROOT_X], 0.0, v[RigPose.ROOT_Z]))
	var hips := root * Basis.from_euler(Vector3(0.0, v[RigPose.HIPS_Y], v[RigPose.HIPS_Z]))
	var spine := hips * Basis.from_euler(Vector3(v[RigPose.SPINE_X], v[RigPose.SPINE_Y], v[RigPose.SPINE_Z]))
	var driven := {
		b._bones["Hips"]: hips, b._bones["Spine"]: spine,
		b._bones["Neck"]: spine * Basis.from_euler(Vector3(v[RigPose.NECK_X], 0.0, 0.0)),
	}
	for limb in [["Left", RigPose.THIGH_L_X, RigPose.THIGH_L_Z, RigPose.KNEE_L, RigPose.ARM_L_X, RigPose.ARM_L_Z, RigPose.ELBOW_L, -1.0],
			["Right", RigPose.THIGH_R_X, RigPose.THIGH_R_Z, RigPose.KNEE_R, RigPose.ARM_R_X, RigPose.ARM_R_Z, RigPose.ELBOW_R, 1.0]]:
		var thigh: Basis = hips * Basis.from_euler(Vector3(v[limb[1]], 0.0, v[limb[2]]))
		driven[b._bones[limb[0] + "UpLeg"]] = thigh
		driven[b._bones[limb[0] + "Leg"]] = thigh * Basis.from_euler(Vector3(v[limb[3]], 0.0, 0.0))
		# The model's arms are level in its T-pose: ours hang down at zero.
		var down := Basis.from_euler(Vector3(0.0, 0.0, float(limb[7]) * PI * 0.5))
		var arm: Basis = spine * Basis.from_euler(Vector3(v[limb[4]], 0.0, v[limb[5]]))
		driven[b._bones[limb[0] + "Arm"]] = arm * down
		driven[b._bones[limb[0] + "ForeArm"]] = arm * Basis.from_euler(Vector3(v[limb[6]], 0.0, 0.0)) * down
	var globals := {}
	for i in b._blender.active:
		var parent_basis: Basis = globals.get(b._blender.parents[i], Basis.IDENTITY)
		var global_basis: Basis = (driven[i] as Basis) * b._blender.rest_global[i] if driven.has(i) else parent_basis * b._blender.rest_local[i]
		globals[i] = global_basis
		b._locals[i] = (parent_basis.inverse() * global_basis).get_rotation_quaternion()
	b._hips_at = _coded_hips(b, p)


func _coded_hips(b: ModelBody, p: RigPose) -> Vector3:
	return b._skeleton.get_bone_rest(b._bones["Hips"]).origin + Vector3(0.0, p.v[RigPose.ROOT_Y], p.v[RigPose.ROOT_FWD]) / b._unit


## Where the recording is, `time` seconds after the action began: "clock" gives [seconds, moment of the recording].
static func _clock_at(clock: Array, time: float) -> float:
	for i in range(1, clock.size()):
		if time < float(clock[i][0]):
			return remap(time, float(clock[i - 1][0]), float(clock[i][0]), float(clock[i - 1][1]), float(clock[i][1]))
	return float(clock[-1][1])


## Mixes the clip `key` at `at` seconds into the pose, with weight w.
func _mix(b: ModelBody, key: String, at: float, w: float, mirror: bool, below: float = 1.0, upright: bool = false) -> void:
	var anim: Animation = b.recordings._clips[key]
	b._hips_at.y = b._blender.blend(b._locals, anim, clampf(at, 0.0, anim.length), w, mirror, b._hips_at.y,
		float((b.recordings._setups[key] as Dictionary)["hips_ratio"]), below, upright)


## The same for one of the user's own passes: between the two whose ways are nearest to `degrees`.
## `legs`: the share of it the hips and the legs take.
func _mix_side(b: ModelBody, kind: String, at: float, degrees: float, w: float, mirror: bool, legs: float = 1.0) -> void:
	var before := b._locals.duplicate()
	var before_y := b._hips_at.y
	var two := SidePass.between(degrees)
	_mix(b, SidePass.clip(kind, two[0]), at, 1.0, mirror)
	if float(two[2]) > 0.01:
		_mix(b, SidePass.clip(kind, two[1]), at, two[2], mirror)
	if w < 1.0 or legs < 1.0:
		var chest := _chest_turn(b, before).slerp(_chest_turn(b, b._locals), w)
		var line := _back_line(b, before).slerp(_back_line(b, b._locals), w)
		for bone in b._blender.active:
			b._locals[bone] = (before[bone] as Quaternion).slerp(b._locals[bone], w * legs if b._blender.is_below(bone) else w)
		b._hips_at.y = lerpf(before_y, b._hips_at.y, w * legs)
		# His hips run on before his chest has done: the chest keeps its own way, and his back the line it has in the movement.
		# Going with the hips, he bowed to the front.
		_turn_back(b, chest * _chest_turn(b, b._locals).inverse(), 1.0 / 3.0)
		for again in range(3):
			_turn_back(b, Quaternion(_back_line(b, b._locals), line), 0.5)


## Turns his back and all above it (in the skeleton's space): each of its joints by that share of `turn`.
func _turn_back(b: ModelBody, turn: Quaternion, share: float) -> void:
	var part := Quaternion.IDENTITY.slerp(turn if turn.w >= 0.0 else -turn, share)
	var above: Quaternion = b._locals[int(b._bones["Hips"])]
	for key: String in ["Spine", "Spine1", "Spine2"]:
		if b._bones.has(key):
			var bone := int(b._bones[key])
			b._locals[bone] = (above.inverse() * part * above * b._locals[bone]).normalized()
			above = above * b._locals[bone]


## From his hips to his neck in the pose `locals` (skeleton's space, length 1).
func _back_line(b: ModelBody, locals: Array[Quaternion]) -> Vector3:
	var turn := locals[int(b._bones["Hips"])]
	var line := Vector3.ZERO
	for key: String in ["Spine", "Spine1", "Spine2", "Neck"]:
		if b._bones.has(key):
			line += turn * b._skeleton.get_bone_rest(int(b._bones[key])).origin
			turn = turn * locals[int(b._bones[key])]
	return line.normalized()


## How his chest is turned in the pose `locals`, in the skeleton's space.
func _chest_turn(b: ModelBody, locals: Array[Quaternion]) -> Quaternion:
	var turn := locals[int(b._bones["Hips"])]
	for key: String in ["Spine", "Spine1", "Spine2"]:
		if b._bones.has(key):
			turn = turn * locals[int(b._bones[key])]
	return turn
