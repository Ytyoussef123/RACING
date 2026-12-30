class_name BackJoints
extends RefCounted
## Bends the back at five places on a smooth line instead of three (look only). The movements keep their three joints
## (Spine, Spine1, Spine2), so every recording and every Mixamo file plays as it is; the skin follows four helper bones
## ("mixamorig_Back1Half" to "Back4Half", tools/players/back_joints.py), then the chest (Spine2) above the fifth joint.
## The turns of the three joints are handed out over the five (data/config/back.json "past"). The chest stays where the
## movement puts it: shoulders, arms, neck and head do not move. Last of all, once the pose is finished (ModelBody).

const NAMES: Array[String] = ["mixamorig_Back1Half", "mixamorig_Back2Half", "mixamorig_Back3Half", "mixamorig_Back4Half"]

var _skeleton: Skeleton3D
var _spine: PackedInt32Array = []
## Everything below is seen from the hips' bone, standing.
var _under: Array[Quaternion] = []
var _steps: Array[Vector3] = []
var _helpers: PackedInt32Array = []
var _turned: Array[Quaternion] = []
var _places: Array[Vector3] = []
## Per helper: how much of itself, of Spine, of Spine1 and of Spine2 its turn is made of, and its part of what the chest is off.
var _past: Array[Vector4] = []
var _part: PackedFloat32Array = []
var _chest: Vector3 = Vector3.ZERO
## The chest in this picture: its turn from the standing one, and where its bone (Spine2) is (ShoulderJoints).
var chest_turn: Quaternion = Quaternion.IDENTITY
var chest_place: Vector3 = Vector3.ZERO


## False for a body whose skin follows the three joints.
func setup(clips: ClipBlender) -> bool:
	_skeleton = clips.skeleton
	if not clips.bones.has("Spine1") or not clips.bones.has("Spine2"):
		return false
	var hips := _skeleton.get_bone_global_rest(clips.bones["Hips"]).orthonormalized().affine_inverse()
	for key: String in ["Spine", "Spine1", "Spine2"]:
		var rest := _skeleton.get_bone_global_rest(clips.bones[key])
		_spine.append(clips.bones[key])
		_under.append((hips.basis * rest.basis.orthonormalized()).get_rotation_quaternion().inverse())
		_steps.append(_skeleton.get_bone_rest(clips.bones[key]).origin)
	var rows: Array = Config.get_value("back", "past", [])
	for k in range(NAMES.size()):
		var bone := _skeleton.find_bone(NAMES[k])
		if bone < 0 or k >= rows.size():
			return false
		var row: Array = rows[k]
		_helpers.append(bone)
		_turned.append(_skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
		_places.append(_skeleton.get_bone_rest(bone).origin)
		_past.append(Vector4(float(row[0]) - float(row[1]), float(row[1]) - float(row[2]), float(row[2]), 1.0 - float(row[0])))
		_part.append((float(row[0]) + float(row[1]) + float(row[2])) / 3.0)
	# The fifth joint is where the chest begins: no bone of its own.
	var last: Array = Config.get_value("back", "joints", [])[4]
	var neck := _skeleton.get_bone_global_rest(clips.bones["Neck"]).origin
	_places.append(hips * (_skeleton.get_bone_global_rest(clips.bones["Hips"]).origin.lerp(neck, float(last[0])) + Vector3(0.0, 0.0, float(last[1]))))
	_chest = (_skeleton.get_bone_global_rest(clips.bones["Spine2"]).affine_inverse() * hips.affine_inverse()) * _places[4]
	# From the third joint to the fifth place, on the standing chest.
	_steps.append(_places[4] - hips * _skeleton.get_bone_global_rest(clips.bones["Spine2"]).origin)
	return true


## Where the fifth joint is, seen from the bone of the chest (Spine2).
func fifth() -> Vector3:
	return _chest


func finish() -> void:
	var turn := _skeleton.get_bone_pose_rotation(_spine[0])
	var a := turn * _under[0]
	var chest := _steps[0] + turn * _steps[1]
	turn = turn * _skeleton.get_bone_pose_rotation(_spine[1])
	var b := turn * _under[1]
	chest += turn * _steps[2]
	var c := turn * _skeleton.get_bone_pose_rotation(_spine[2]) * _under[2]
	# The same turn has two writings: the ones next to each other are mixed.
	if a.w < 0.0:
		a = -a
	if b.dot(a) < 0.0:
		b = -b
	if c.dot(b) < 0.0:
		c = -c
	chest_turn = c
	chest_place = chest
	var turns: Array[Quaternion] = []
	var at: Vector3 = _places[0]
	var places: Array[Vector3] = [at]
	for k in range(4):
		var p := _past[k]
		var q := Quaternion(a.x * p.x + b.x * p.y + c.x * p.z, a.y * p.x + b.y * p.y + c.y * p.z,
			a.z * p.x + b.z * p.y + c.z * p.z, p.w + a.w * p.x + b.w * p.y + c.w * p.z).normalized()
		turns.append(q)
		at += q * (_places[k + 1] - _places[k])
		places.append(at)
	# The chest is where the three joints put it: what the five are off is taken up little by little on the way.
	var off := chest + c * _steps[3] - at
	for k in range(4):
		_skeleton.set_bone_pose_rotation(_helpers[k], turns[k] * _turned[k])
		_skeleton.set_bone_pose_position(_helpers[k], places[k] + off * _part[k])
