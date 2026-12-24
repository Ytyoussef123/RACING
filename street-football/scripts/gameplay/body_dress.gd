class_name BodyDress
extends RefCounted
## Dresses a human body (ModelBody): one material per player (assets/shaders/footballer.gdshader)
## with his skin, hair, beard, kit, number and boots, and the mesh of his hair style.
## Bodies, hair styles and patterns: data/config/body.json (human_*, kit_patterns).

const SHADER := preload("res://assets/shaders/footballer.gdshader")
const TEXTURES := {
	"skin_detail": preload("res://assets/art/players/bodies/skin_detail.png"),
	"skin_hair": preload("res://assets/art/players/bodies/skin_hair.png"),
	"digits": preload("res://assets/art/players/bodies/digits.png"),
	"cloth_map": preload("res://assets/art/players/bodies/cloth.png"),
	"hair_map": preload("res://assets/art/players/bodies/hair.png"),
}

## Shader numbers of the cloth, hair and skin: key in body.json, fallback.
const CLOTH := {"fold_slope": ["cloth_fold_slope", 0.9], "fold_shade": ["cloth_fold_shade", 0.3], "sheen": ["cloth_sheen", 0.5],
	"cloth_white": ["cloth_white", 0.8], "hair_tiles": ["hair_tiles", 9.0], "hair_slope": ["hair_slope", 0.8],
	"skin_glow": ["skin_glow", 0.35]}

var _material: ShaderMaterial
var _sway: ClothSway = ClothSway.new()
var _hair_meshes: Array[MeshInstance3D] = []


## The body scene for a player: chosen by his id among the bodies made for his skin tone.
static func body_scene(player_id: String, skin: Color) -> String:
	var dark := skin.get_luminance() < float(_cfg("human_dark_luminance", 0.2))
	var list: Array = _cfg("human_bodies_dark" if dark else "human_bodies_light", [])
	if list.is_empty():
		return ""
	return str(list[absi(hash(player_id)) % list.size()])


## The darkest skins are lifted a little: in the shade the face would be a black shape without relief.
static func lit_skin(skin: Color) -> Color:
	var low := float(_cfg("skin_lift_below", 0.3))
	var lift := maxf(0.0, low - skin.get_luminance()) * float(_cfg("skin_lift", 0.9))
	return Color(skin.r + lift, skin.g + lift * 0.74, skin.b + lift * 0.55, skin.a)


func wear(meshes: Array[MeshInstance3D]) -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	for key: String in CLOTH:
		_material.set_shader_parameter(key, float(_cfg(CLOTH[key][0], CLOTH[key][1])))
	for key: String in TEXTURES:
		_material.set_shader_parameter(key, TEXTURES[key])
	for mesh in meshes:
		mesh.material_override = _material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mesh.name.begins_with("hair_"):
			_hair_meshes.append(mesh)


func set_look(player_id: String, skin: Color, hair: Color, style: String, boots: Color) -> void:
	_material.set_shader_parameter("skin_color", lit_skin(skin))
	_material.set_shader_parameter("hair_color", hair)
	_material.set_shader_parameter("boots_color", boots)
	_material.set_shader_parameter("hair_stretch", float(_cfg("hair_stretch_long", 0.3)) if style == "long" else 1.0)
	var scalps: Dictionary = _cfg("human_scalp", {})
	_material.set_shader_parameter("scalp", float(scalps.get(style, 0.9)))
	var beards: Array = _cfg("human_beards", [0.0])
	_material.set_shader_parameter("beard", float(beards[absi(hash(player_id + "beard")) % beards.size()]))
	for mesh in _hair_meshes:
		mesh.visible = mesh.name == "hair_" + style


## kit: TeamData.kit_style().
func set_kit(kit: Dictionary, number: int, keeper: bool) -> void:
	for part: String in ["shirt", "trim", "shorts", "socks"]:
		_material.set_shader_parameter(part + "_color", kit.get(part, Color.WHITE))
	var patterns: Array = _cfg("kit_patterns", ["plain"])
	_material.set_shader_parameter("pattern", maxi(0, patterns.find(str(kit.get("pattern", "plain")))))
	_material.set_shader_parameter("number", number)
	_material.set_shader_parameter("gloves", keeper)
	_material.set_shader_parameter("glove_color", Color.html(str(_cfg("glove_color", "#f4f4f0"))))


## Every frame: his clothes follow his run. `body`: how the model is turned in the world.
func blow(delta: float, velocity: Vector3, body: Basis) -> void:
	_sway.update(delta, velocity)
	_material.set_shader_parameter("sway", body.orthonormalized().inverse() * _sway.away)
	_material.set_shader_parameter("flutter", _sway.flutter)


static func _cfg(key: String, fallback: Variant) -> Variant:
	return Config.get_value("body", key, fallback)
