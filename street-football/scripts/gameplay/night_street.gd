class_name NightStreet
extends Node3D
## The lamps around the court at night, the small lamps on the houses and the neon signs, with their
## light in the wet air. A few draw calls: solid parts in a CourtBatch, all the glows in one MultiMesh.

const GLOW := preload("res://assets/shaders/night_glow.gdshader")
const HALO := 0
const CONE := 1
## The first sign of signs.png, after the halo and the cone (night_glow.gdshader).
const SIGN := 2

## Where the floodlights hang.
var lamps: Array[Vector3] = []
## [middle, size, kind, light]
var _glows: Array[Array] = []


func build(court: CourtData) -> void:
	var lamp := NightMatch.tint("lamp_color", "#eef0ff")
	var steel := _plain(Color(0.012, 0.016, 0.03))
	var bright := _plain(lamp * 2.5)
	var batch := CourtBatch.new()
	var high := NightMatch.number("lamp_height", 8.5)
	for place: Array in Config.get_value("night", "lamp_places", []):
		var at := Vector3(float(place[0]) * court.growth.x, high, float(place[1]) * court.growth.y)
		lamps.append(at)
		if at.z > 0.0:
			# Behind the camera: only its light is seen.
			continue
		batch.box(Vector3(0.14, high, 0.14), at + Vector3.DOWN * high * 0.5, steel, false)
		for i in range(-1, 2):
			batch.box(Vector3(0.5, 0.34, 0.12), at + Vector3(i * 0.6, 0.0, 0.1), bright, false)
		_glows.append([at + Vector3.BACK * 0.3, Vector2.ONE * 6.5, HALO, _light(lamp, 0.75)])
	var houses_z := -court.half_width - CourtMaterials.number("street_gap", 7.0)
	_lanterns(batch, bright, houses_z, court.half_length + CourtMaterials.number("street_overhang", 24.0))
	_signs(batch, steel, houses_z, court.growth.x)
	batch.commit(self)
	_show_glows()


func _lanterns(batch: CourtBatch, bright: Material, houses_z: float, reach: float) -> void:
	var color := NightMatch.tint("lantern_color", "#ffeecb")
	var spacing := NightMatch.number("lantern_spacing", 6.0)
	# In the middle of each light drawn on the bricks (night_wall.gdshader).
	var x := (floorf(-reach / spacing) + 0.5) * spacing
	while x < reach:
		var at := Vector3(x, NightMatch.number("lantern_height", 3.35), houses_z + 0.25)
		batch.box(Vector3(0.34, 0.14, 0.3), at, bright, false)
		_glows.append([at, Vector2.ONE * 2.6, HALO, _light(color, 0.55)])
		_glows.append([at + Vector3(0.0, -1.7, 0.35), Vector2(3.6, 3.4), CONE, _light(color, 0.42)])
		x += spacing


func _signs(batch: CourtBatch, board: Material, houses_z: float, apart: float) -> void:
	var size := NightMatch.number("sign_size", 2.6)
	for one: Array in Config.get_value("night", "signs", []):
		var at := Vector3(float(one[0]) * apart, float(one[1]), houses_z + 0.3)
		var color := Color.html(str(one[3]))
		batch.box(Vector3(size, size, 0.2), at, board, false)
		_glows.append([at + Vector3.BACK * 0.14, Vector2.ONE * size, SIGN + int(one[2]), _light(color, 2.4)])
		_glows.append([at + Vector3.BACK * 0.4, Vector2.ONE * size * 2.6, HALO, _light(color, 0.22)])


func _show_glows() -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	var quad := QuadMesh.new()
	many.mesh = quad
	many.instance_count = _glows.size()
	for i in range(_glows.size()):
		var size: Vector2 = _glows[i][1]
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size.x, size.y, 1.0)), _glows[i][0]))
		many.set_instance_custom_data(i, Color(float(_glows[i][2]), 0.0, 0.0))
		many.set_instance_color(i, _glows[i][3])
	var mat := ShaderMaterial.new()
	mat.shader = GLOW
	mat.set_shader_parameter("signs", load(CourtMaterials.FOLDER + "signs.png"))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Lights are added as linear numbers.
static func _light(color: Color, power: float) -> Color:
	return color.srgb_to_linear() * power


static func _plain(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color, 1.0)
	return mat
