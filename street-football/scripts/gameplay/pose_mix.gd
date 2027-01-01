class_name PoseMix
extends RefCounted
## The sheet on which the layers of ModelBody write one after the other: one turn for each bone and the height of the hips. Mixes recorded movements
## into it, and the coded pose (RigPose).


## Which angles of the coded pose turn each bone (its place in `_driven`; -1: none, it goes with its parent), and the turns of this picture.
const DRIVES: Array[String] = ["Hips", "Spine", "Neck", "LeftUpLeg", "LeftLeg", "LeftArm", "LeftForeArm", "RightUpLeg", "RightLeg", "RightArm", "RightForeArm"]
var _slots: PackedInt32Array = []
var _driven: Array[Basis] = []
var _globals: Array[Basis] = []


## The jointed body's pose (RigPose): each joint angle turns the matching bone from its T-pose.
func _coded_pose(b: ModelBody, p: RigPose) -> void:
	var blender := b._blender
	if _slots.is_empty():
		_know_bones(b)
	var v := p.v
	var root := Basis.from_euler(Vector3(v[RigPose.ROOT_X], 0.0, v[RigPose.ROOT_Z]))
	var hips := root * Basis.from_euler(Vector3(0.0, v[RigPose.HIPS_Y], v[RigPose.HIPS_Z]))
	var spine := hips * Basis.from_euler(Vector3(v[RigPose.SPINE_X], v[RigPose.SPINE_Y], v[RigPose.SPINE_Z]))
	_driven[0] = hips
	_driven[1] = spine
	_driven[2] = spine * Basis.from_euler(Vector3(v[RigPose.NECK_X], 0.0, 0.0))
	_coded_limbs(v, hips, spine, 3, RigPose.THIGH_L_X, RigPose.ARM_L_X, -1.0)
	_coded_limbs(v, hips, spine, 7, RigPose.THIGH_R_X, RigPose.ARM_R_X, 1.0)
	var parents := blender.parents
	var rest_global := blender.rest_global
	var rest_local := blender.rest_local
	var locals := b._locals
	for i in blender.active:
		var parent_basis := _globals[parents[i]] if parents[i] >= 0 else Basis.IDENTITY
		var slot := _slots[i]
		var global_basis := _driven[slot] * rest_global[i] if slot >= 0 else parent_basis * rest_local[i]
		_globals[i] = global_basis
		locals[i] = (parent_basis.inverse() * global_basis).get_rotation_quaternion()
	b._hips_at = _coded_hips(b, p)


## The leg and the arm of one side, into `_driven` from place `to` on. Their angles follow each other in RigPose: thigh X, Z, knee; arm X, Z, elbow.
func _coded_limbs(v: PackedFloat32Array, hips: Basis, spine: Basis, to: int, leg: int, arm: int, side: float) -> void:
	var thigh := hips * Basis.from_euler(Vector3(v[leg], 0.0, v[leg + 1]))
	_driven[to] = thigh
	_driven[to + 1] = thigh * Basis.from_euler(Vector3(v[leg + 2], 0.0, 0.0))
	# The model's arms are level in its T-pose: ours hang down at zero.
	var down := Basis.from_euler(Vector3(0.0, 0.0, side * PI * 0.5))
	var upper := spine * Basis.from_euler(Vector3(v[arm], 0.0, v[arm + 1]))
	_driven[to + 2] = upper * down
	_driven[to + 3] = upper * Basis.from_euler(Vector3(v[arm + 2], 0.0, 0.0)) * down


func _know_bones(b: ModelBody) -> void:
	_driven.resize(DRIVES.size())
	_globals.resize(b._blender.parents.size())
	_globals.fill(Basis.IDENTITY)
	_slots.resize(b._blender.parents.size())
	_slots.fill(-1)
	for slot in range(DRIVES.size()):
		_slots[int(b._bones[DRIVES[slot]])] = slot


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
