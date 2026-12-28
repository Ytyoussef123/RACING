class_name SnowCourt
extends RefCounted
## Dresses the court of CourtBuilder for the snow: trodden snow with blue lines, wooden boards, snow caught
## in the fence. Numbers: data/config/snow.json.

const GROUND := preload("res://assets/shaders/snow_ground.gdshader")
const WIRE := preload("res://assets/shaders/snow_wire.gdshader")
## What lies lower than this is ground or paint on it.
const FLAT_BELOW := 0.05
## Height of the snow caught in the fence (meters).
const CAUGHT := 1.35


static func dress(court: Node3D, data: CourtData, sun: DirectionalLight3D) -> void:
	for node: Node in court.get_children():
		var part := node as MeshInstance3D
		if part == null or part.is_queued_for_deletion():
			continue
		var day := part.material_override as StandardMaterial3D
		var box := part.get_aabb()
		if box.end.y < FLAT_BELOW:
			part.material_override = _snow(day, data, box.size.x < data.length + 1.0, sun)
		elif day.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			part.material_override = _wire(day)
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif day.albedo_color.is_equal_approx(data.color("walls", Color.WHITE)):
			day.albedo_texture = load(CourtMaterials.FOLDER + "planks.png")
			# Long boards: the texture of the bricks repeats much sooner.
			day.uv1_scale = Vector3(0.3, 1.0, 1.0)
		elif day.albedo_color.is_equal_approx(data.color("fence", Color.BLACK)):
			# The long shadows of the posts would look like lines of the pitch.
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _snow(day: StandardMaterial3D, data: CourtData, on_pitch: bool, sun: DirectionalLight3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GROUND
	var is_line := day.albedo_color.is_equal_approx(data.color("lines", Color.WHITE))
	var way := -sun.global_transform.basis.z
	mat.set_shader_parameter("tint", Color.WHITE if is_line else day.albedo_color)
	mat.set_shader_parameter("is_line", is_line)
	mat.set_shader_parameter("trodden", on_pitch)
	mat.set_shader_parameter("court_map", load(CourtMaterials.FOLDER + "snow_court.png"))
	mat.set_shader_parameter("field_map", load(CourtMaterials.FOLDER + "snow_field.png"))
	mat.set_shader_parameter("court_size", Vector2(data.length, data.width))
	mat.set_shader_parameter("fresh", SnowMatch.tint("fresh", "#bdb7ba"))
	mat.set_shader_parameter("packed", SnowMatch.tint("packed", "#a9b0c8"))
	mat.set_shader_parameter("relief", SnowMatch.number("relief", 0.75))
	mat.set_shader_parameter("line_color", SnowMatch.tint("line_color", "#1f3fd0"))
	mat.set_shader_parameter("sun_way", Vector2(way.x, way.z))
	mat.set_shader_parameter("trees", SnowMatch.number("trees_shade", 0.8))
	mat.set_shader_parameter("shade_color", SnowMatch.tint("shade_color", "#9fb0e2"))
	return mat


static func _wire(day: StandardMaterial3D) -> ShaderMaterial:
	var fence := day.albedo_texture.resource_path.get_file() == "fence.png"
	var mat := ShaderMaterial.new()
	mat.shader = WIRE
	mat.set_shader_parameter("tint", day.albedo_color)
	mat.set_shader_parameter("albedo_map", day.albedo_texture)
	mat.set_shader_parameter("field_map", load(CourtMaterials.FOLDER + "snow_field.png"))
	mat.set_shader_parameter("light", SnowMatch.tint("wire_light" if fence else "net_light", "#9aa3c8"))
	mat.set_shader_parameter("snow_light", SnowMatch.tint("ridge_high", "#e9dedf"))
	mat.set_shader_parameter("caught", CAUGHT if fence else 0.0)
	return mat
