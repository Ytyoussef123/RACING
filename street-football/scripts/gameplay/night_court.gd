class_name NightCourt
extends RefCounted
## Dresses the court of CourtBuilder for the night: wet ground (night_ground.gdshader), walls and
## houses with lit windows (night_wall), fence and nets (night_wire). Numbers: data/config/night.json.

const GROUND := preload("res://assets/shaders/night_ground.gdshader")
const WALL := preload("res://assets/shaders/night_wall.gdshader")
const WIRE := preload("res://assets/shaders/night_wire.gdshader")
## Ground covered by the picture of the light (meters, times CourtData.growth), and its size.
const LIGHT_AREA := Vector2(100.0, 80.0)
const LIGHT_PIXELS := Vector2i(100, 80)
## What lies lower than this is ground or paint on it.
const FLAT_BELOW := 0.05

var _grounds: Dictionary = {}


func dress(court: Node3D, data: CourtData, lamps: Array[Vector3], mirror: Texture2D) -> void:
	var light := _light_picture(data, lamps)
	for node: Node in court.get_children():
		var part := node as MeshInstance3D
		if part == null or part.is_queued_for_deletion():
			continue
		var day := part.material_override as StandardMaterial3D
		var mat := ShaderMaterial.new()
		if part.get_aabb().end.y < FLAT_BELOW:
			_grounds[part] = mat
			_wet(mat, day, light, LIGHT_AREA * data.growth, mirror)
		elif day.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			mat.shader = WIRE
			mat.set_shader_parameter("light", NightMatch.tint("lamp_color", "#eef0ff") * NightMatch.number("wall_light", 0.62))
		else:
			_wall(mat, day)
		mat.set_shader_parameter("tint", day.albedo_color)
		if day.albedo_texture != null:
			mat.set_shader_parameter("albedo_map", day.albedo_texture)
		part.material_override = mat
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func is_ground(part: Node) -> bool:
	return _grounds.has(part)


func show_mirror(on: bool) -> void:
	for mat: ShaderMaterial in _grounds.values():
		mat.set_shader_parameter("mirror_on", on)


func _wet(mat: ShaderMaterial, day: StandardMaterial3D, light: Texture2D, light_area: Vector2, mirror: Texture2D) -> void:
	mat.shader = GROUND
	mat.set_shader_parameter("slope_map", load(CourtMaterials.FOLDER + "ground_normal.png"))
	mat.set_shader_parameter("puddles", load(CourtMaterials.FOLDER + "puddles.png"))
	mat.set_shader_parameter("light_map", light)
	mat.set_shader_parameter("light_size", light_area)
	mat.set_shader_parameter("mirror", mirror)
	mat.set_shader_parameter("sky", NightMatch.tint("sky", "#171e3a"))
	mat.set_shader_parameter("wet", NightMatch.number("wet", 0.9))
	mat.set_shader_parameter("worn", day.detail_enabled)
	mat.set_shader_parameter("wear_map", day.detail_albedo)


func _wall(mat: ShaderMaterial, day: StandardMaterial3D) -> void:
	var house := day.albedo_texture != null and day.albedo_texture.resource_path.get_file() == "facade.png"
	mat.shader = WALL
	mat.set_shader_parameter("facade", house)
	mat.set_shader_parameter("night", NightMatch.tint("night_color", "#222c4c"))
	mat.set_shader_parameter("night_energy", NightMatch.number("night_energy", 0.4))
	mat.set_shader_parameter("lamp", NightMatch.tint("lamp_color", "#eef0ff"))
	mat.set_shader_parameter("flood", NightMatch.number("house_light", 0.18) if house else NightMatch.number("wall_light", 0.62))
	mat.set_shader_parameter("lantern", NightMatch.tint("lantern_color", "#ffeecb"))
	mat.set_shader_parameter("lantern_spacing", NightMatch.number("lantern_spacing", 6.0))
	mat.set_shader_parameter("lantern_height", NightMatch.number("lantern_height", 3.35))
	mat.set_shader_parameter("windows_lit", NightMatch.number("windows_lit", 0.6))
	var windows: Array = Config.get_value("night", "window_colors", ["#ffedbd", "#fff4da", "#9fd8ff"])
	for i in range(3):
		mat.set_shader_parameter("window_" + "abc"[i], Color.html(str(windows[i])))


## The light of all the lamps on the ground, computed once instead of on every point of every picture.
func _light_picture(data: CourtData, lamps: Array[Vector3]) -> ImageTexture:
	var image := Image.create(LIGHT_PIXELS.x, LIGHT_PIXELS.y, false, Image.FORMAT_RGBAH)
	var lamp := NightMatch.tint("lamp_color", "#eef0ff").srgb_to_linear() * NightMatch.number("lamp_energy", 0.95) * NightMatch.number("lamp_ground", 1.65)
	var night := NightMatch.tint("night_color", "#222c4c").srgb_to_linear() * NightMatch.number("night_energy", 0.4)
	var lantern := NightMatch.tint("lantern_color", "#ffeecb").srgb_to_linear() * 0.7
	var spacing := NightMatch.number("lantern_spacing", 6.0)
	var reach := NightMatch.number("lamp_reach", 6.5)
	var houses_z := -data.half_width - CourtMaterials.number("street_gap", 7.0)
	for y in range(LIGHT_PIXELS.y):
		for x in range(LIGHT_PIXELS.x):
			var at := ((Vector2(x, y) + Vector2.ONE * 0.5) / Vector2(LIGHT_PIXELS) - Vector2.ONE * 0.5) * LIGHT_AREA * data.growth
			var sum := 0.0
			for place in lamps:
				# The lamps are turned a little toward the court.
				var far := ((at - Vector2(place.x, place.z * 0.62)) / data.growth).length_squared() / (reach * reach)
				sum += 1.0 / (1.0 + far + far * far * 0.6)
			var street := exp(-absf(at.y - houses_z) * 0.45) * (0.4 + 0.6 * pow(sin(PI * at.x / spacing), 2.0))
			image.set_pixel(x, y, lamp * sum + night + lantern * street)
	return ImageTexture.create_from_image(image)
