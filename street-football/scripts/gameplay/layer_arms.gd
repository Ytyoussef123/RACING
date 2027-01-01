class_name LayerArms
extends RefCounted
## Layer 3, the upper body: the coded arms (against an opponent, for a goal, for his balance, in a kick) over the recorded ones, his back shared
## over its three levels, his shoulders where they hang.

var _back: Array[Quaternion] = []


## The coded arms over the recorded ones: between him and an opponent, for a goal, for his balance, in a kick.
func _arms_over(b: ModelBody) -> void:
	b._waist = b._most.z
	if b.brace > 0.01:
		for part: String in ["Arm", "ForeArm"]:
			var bone := int(b._bones[("Left" if b.brace_side < 0.0 else "Right") + part])
			b._locals[bone] = b._locals[bone].slerp(b._coded[bone], b.brace)
	if b.cheer > 0.01:
		for part: String in ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]:
			b._locals[int(b._bones[part])] = b._locals[int(b._bones[part])].slerp(b._coded[int(b._bones[part])], b.cheer)
	for i in range(2):
		if b.balance[i] > 0.0:
			for part: String in ["Arm", "ForeArm"]:
				var bone := int(b._bones[("Left" if i == 0 else "Right") + part])
				b._locals[bone] = b._locals[bone].slerp(b._coded[bone], b.balance[i])
	if b.open > 0.0:
		for part: String in ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]:
			b._locals[int(b._bones[part])] = b._locals[int(b._bones[part])].slerp(b._coded[int(b._bones[part])], b.open)


## His back shared over its three levels, his shoulders where they hang, then the bones are written.
func _write(b: ModelBody) -> void:
	b._blender.share_spine(b._locals, deg_to_rad(float(ModelBody._cfg("spine_uneven_degrees", 9.0))), b._most)
	if b.limbs.posture != null:
		b.limbs.posture.own = b._own_lean
		b._blender.slope_shoulders(b._locals, deg_to_rad(float(ModelBody._cfg("photo_shoulder_slope_degrees", 0.0))), deg_to_rad(float(ModelBody._cfg("photo_shoulder_back_degrees", 0.0))))
		b._blender.carry_shoulders(b._locals, float(ModelBody._cfg("shoulder_carry", 0.0)), float(ModelBody._cfg("shoulder_hang_degrees", 15.0)), float(ModelBody._cfg("shoulder_free_degrees", 35.0)), float(ModelBody._cfg("shoulder_most_degrees", 38.0)), float(ModelBody._cfg("shoulder_farthest_degrees", 45.0)))
	else:
		b._blender.slope_shoulders(b._locals, deg_to_rad(float(ModelBody._cfg("model_shoulder_slope_degrees", 11.0))))
	for i in b._blender.active:
		b._skeleton.set_bone_pose_rotation(i, b._locals[i])


## Holding himself straight, looking and joining movements bend one level of the back more than the others: shared again
## at the end, the chest where it is. Nor is his chest turned further from his hips than a back goes: joining a shot to his
## run, the hips were late and the waist wrung; they go with the chest.
func _share_back(b: ModelBody) -> void:
	var back: Array[int] = [b._bones["Spine"], b._bones.get("Spine1", -1), b._bones.get("Spine2", -1), b._bones["Hips"], b._bones["LeftUpLeg"], b._bones["RightUpLeg"]]
	if back[1] < 0 or back[2] < 0:
		return
	_back.resize(b._skeleton.get_bone_count())
	for bone in back:
		_back[bone] = b._skeleton.get_bone_pose_rotation(bone)
	b._blender.share_spine(_back, deg_to_rad(float(ModelBody._cfg("spine_uneven_degrees", 9.0))), Vector4(9.0, 9.0, maxf(b._waist, deg_to_rad(float(ModelBody._cfg("spine_late_turn_degrees", 50.0)))), 9.0))
	for bone in back:
		b._skeleton.set_bone_pose_rotation(bone, _back[bone])
