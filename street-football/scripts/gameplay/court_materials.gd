class_name CourtMaterials
extends RefCounted
## The materials of a court: its colors (data/courts) over the game's own textures
## (assets/art/courts, drawn by tools/generate_textures.py). Numbers: data/config/court_look.json.

const FOLDER := "res://assets/art/courts/"


## A color over a texture ("" = flat color). normal: a normal map of the folder, or "".
static func solid(color: Color, texture: String = "", normal: String = "", roughness: float = 0.9) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if not texture.is_empty():
		mat.albedo_texture = load(FOLDER + texture)
	if not normal.is_empty():
		mat.normal_enabled = true
		mat.normal_texture = load(FOLDER + normal)
		mat.normal_scale = number("ground_normal_scale", 0.55)
	return mat


static func ground(color: Color) -> StandardMaterial3D:
	return solid(color, "ground.png", "ground_normal.png", 0.93)


## Wire mesh with holes (fence, goal net).
static func mesh_wire(color: Color, texture: String) -> StandardMaterial3D:
	var mat := solid(color, texture, "", 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func number(key: String, fallback: float) -> float:
	return float(Config.get_value("court_look", key, fallback))


static func meters(key: String, fallback: float) -> Vector2:
	return Vector2.ONE * number(key, fallback)


static func tint(key: String, fallback: String) -> Color:
	return Color.html(str(Config.get_value("court_look", key, fallback)))
