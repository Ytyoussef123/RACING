class_name DumpBones
extends RefCounted
## For the films' dumps (kick_film, volley_film): bones=all writes every bone of his body (tools/motion_lab/shape.py
## needs them), man=man_1 plays the case with that body.

const FEW: Array[String] = ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
	"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]


static func write(row: Dictionary, p: Player) -> void:
	var s := ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D
	var every := OS.get_cmdline_user_args().has("bones=all")
	for i in range(s.get_bone_count()):
		var bone := ModelLibrary.short(s.get_bone_name(i))
		if every or FEW.has(bone):
			var at := s.global_transform * s.get_bone_global_pose(i)
			var q := at.basis.orthonormalized().get_rotation_quaternion()
			row[bone] = [at.origin.x, at.origin.y, at.origin.z, q.x, q.y, q.z, q.w]


static func dress(p: Player) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("man=") and p.get_meta("man", "") != arg:
			p.set_meta("man", arg)
			p._animator.model._model.free()
			p.use_model_body("res://assets/art/players/bodies/%s.glb" % arg.get_slice("=", 1))
