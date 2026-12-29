extends "res://tests/move_film.gd"
## move_film with the line of his back drawn on him: the joints from his hips to his head, seen through the body.
##   ... --fixed-fps 60 res://tests/back_film.tscn -- out=/tmp/f case=shot_power body=man_0_real views=right,back from=60 to=120 line=five
## line: three (the joints of the movements), five (the joints the skin bends at), none. aim_at=back: the camera looks at his
## back and goes with it (near=2.2 for his trunk alone). style=a, b, c or jog: only that hard shot (case=shot_power).

const THREE: Array[String] = ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]
const YELLOW := Color(1.0, 0.84, 0.05)

var _line: MeshInstance3D = null


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("style="):
			var shots: Dictionary = Config.get_value("animation", "hard_shots", {})
			var one := "kick_hard_" + arg.get_slice("=", 1)
			Config.get_section("animation")["hard_shots"] = {one: shots[one]}
	super()


func _aim(view: String) -> void:
	super(view)
	# Its trail is made for a match that goes on: here it would leave white discs.
	(_ball.get_node("Trail") as Node3D).visible = false
	var star: Player = _cast[str(_opt["who"]) if not str(_opt["who"]).is_empty() else MotionLabCases.about(str(_opt["case"]).get_slice(",", 0))]
	var at := places(star, str(_opt.get("line", "none")) == "five")
	if str(_opt.get("aim_at", "")) == "back" and view != "game":
		var middle: Vector3 = (at[0] + at[-2]) / 2.0
		var from: Vector3 = _camera.position - (_look + Vector3(0.0, 1.15, 0.0))
		_camera.look_at_from_position(middle + from, middle, Vector3.UP)
	if str(_opt.get("line", "none")) != "none":
		_draw_line(at)


## Where the joints of his back are (world), from the hips to the head.
static func places(p: Player, five: bool) -> PackedVector3Array:
	var model: ModelBody = p._animator.model
	var s: Skeleton3D = model._skeleton
	var out: PackedVector3Array = []
	if five and model.get("_five") != null:
		out.append((s.global_transform * s.get_bone_global_pose(model._bones["Hips"])).origin)
		for bone: int in model.get("_five")._helpers:
			out.append((s.global_transform * s.get_bone_global_pose(bone)).origin)
		out.append(s.global_transform * s.get_bone_global_pose(model._bones["Spine2"]) * model.get("_five").fifth())
		for key: String in ["Neck", "Head"]:
			out.append((s.global_transform * s.get_bone_global_pose(model._bones[key])).origin)
	else:
		for key in THREE:
			out.append((s.global_transform * s.get_bone_global_pose(model._bones[key])).origin)
	return out


func _draw_line(at: PackedVector3Array) -> void:
	if _line == null:
		_line = MeshInstance3D.new()
		_line.mesh = ImmediateMesh.new()
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = YELLOW
		paint.no_depth_test = true
		paint.render_priority = 100
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_line.material_override = paint
		_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_line.extra_cull_margin = 100.0
		get_tree().root.add_child(_line)
	var mesh: ImmediateMesh = _line.mesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var eye := _camera.global_position
	for i in range(at.size()):
		var to_eye := (eye - at[i]).normalized()
		if i > 0:
			var side := (at[i] - at[i - 1]).cross(to_eye).normalized() * 0.0055
			for corner: Vector3 in [at[i - 1] - side, at[i - 1] + side, at[i] + side, at[i - 1] - side, at[i] + side, at[i] - side]:
				mesh.surface_add_vertex(corner)
		var right := Vector3.UP.cross(to_eye).normalized() * 0.014
		var up := to_eye.cross(right)
		for k in range(16):
			var a := TAU * k / 16.0
			var b := TAU * (k + 1) / 16.0
			mesh.surface_add_vertex(at[i])
			mesh.surface_add_vertex(at[i] + right * cos(a) + up * sin(a))
			mesh.surface_add_vertex(at[i] + right * cos(b) + up * sin(b))
	mesh.surface_end()
