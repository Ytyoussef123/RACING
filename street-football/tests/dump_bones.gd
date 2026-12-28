class_name DumpBones
extends RefCounted
## For the films' dumps (kick_film, volley_film): bones=all writes every bone of his body (tools/motion_lab/shape.py
## needs them), man=man_1 plays the case with that body. bones=pose writes the pose itself and what plays, for the page of the
## movement editor (tools/movement_editor/record.py). edits=<file.json>: the corrections to try instead of the game's own.

const FEW: Array[String] = ["Hips", "Spine2", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
	"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]


static func write(row: Dictionary, p: Player) -> void:
	if OS.get_cmdline_user_args().has("bones=pose"):
		row["pose"] = pose(p)
		row["names"] = names(p)
		return
	var s := ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D
	var every := OS.get_cmdline_user_args().has("bones=all")
	for i in range(s.get_bone_count()):
		var bone := ModelLibrary.short(s.get_bone_name(i))
		if every or FEW.has(bone):
			var at := s.global_transform * s.get_bone_global_pose(i)
			var q := at.basis.orthonormalized().get_rotation_quaternion()
			row[bone] = [at.origin.x, at.origin.y, at.origin.z, q.x, q.y, q.z, q.w]


## Where his skeleton is, how each posed bone is turned (from its parent), and which movements he plays (HandEdits.playing).
static func pose(p: Player) -> Dictionary:
	var model := p._animator.model
	var s := model._skeleton
	var at := s.global_transform
	var q := at.basis.get_rotation_quaternion()
	var hips := s.get_bone_pose_position(model._bones["Hips"])
	var bones := []
	for i in model._blender.active:
		var turn := s.get_bone_pose_rotation(i)
		bones.append([turn.x, turn.y, turn.z, turn.w])
	return {"at": [at.origin.x, at.origin.y, at.origin.z], "turn": [q.x, q.y, q.z, q.w], "scale": at.basis.get_scale().y,
		"hips": [hips.x, hips.y, hips.z], "bones": bones, "plays": model.edits.playing.duplicate(true), "clip": p._animator.clip if not p._animator.action.is_empty() else "",
		"down": [model.limbs.foot_down[0], model.limbs.foot_down[1]], "ball_foot": [model.limbs.foot_side, model.limbs.foot_weight]}


## The names of the posed bones, in the order of pose().
static func names(p: Player) -> Array:
	var model := p._animator.model
	return model._blender.active.map(func(i: int) -> String: return ModelLibrary.short(model._skeleton.get_bone_name(i)))


static func dress(p: Player) -> void:
	HandEdits.recording = OS.get_cmdline_user_args().has("bones=pose")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("edits="):
			HandEdits.read(JSON.parse_string(FileAccess.get_file_as_string(arg.get_slice("=", 1))))
		if arg.begins_with("man=") and p.get_meta("man", "") != arg:
			p.set_meta("man", arg)
			p._animator.model._model.free()
			p.use_model_body("res://assets/art/players/bodies/%s.glb" % arg.get_slice("=", 1))
