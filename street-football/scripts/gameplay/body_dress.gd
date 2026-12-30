class_name BodyDress
extends RefCounted
## Dresses a human body (ModelBody): one material per player (assets/shaders/footballer.gdshader)
## with his skin, hair, beard, kit, number and boots, and the mesh of his hair style.
## Bodies, hair styles and patterns: data/config/body.json (human_*, kit_patterns).

const SHADER := preload("res://assets/shaders/footballer.gdshader")
## The one of a photographed man (man_N.glb), who brings his own pictures.
const PHOTO_SHADER := preload("res://assets/shaders/footballer_photo.gdshader")
const TEXTURES := {
	"head_marks": preload("res://assets/art/players/bodies/head_marks.png"),
	"eye_map": preload("res://assets/art/players/bodies/eye.png"),
	"digits": preload("res://assets/art/players/bodies/digits.png"),
	"kit_folds": preload("res://assets/art/players/bodies/kit_folds.png"),
	"hair_map": preload("res://assets/art/players/bodies/hair.png"),
	"cloth_folds": preload("res://assets/art/players/bodies/cloth_folds.png"),
}

## The photographed skin of each body (body_N.glb): its head, its arms and legs.
const HEADS: Array[Texture2D] = [
	preload("res://assets/art/players/bodies/head_0.png"), preload("res://assets/art/players/bodies/head_1.png"),
	preload("res://assets/art/players/bodies/head_2.png"), preload("res://assets/art/players/bodies/head_3.png"),
]
const SKINS: Array[Texture2D] = [
	preload("res://assets/art/players/bodies/skin_light.png"), preload("res://assets/art/players/bodies/skin_dark.png"),
]

## Shader numbers of the cloth, hair and skin: key in body.json, fallback.
const CLOTH := {"fold_slope": ["cloth_fold_slope", 0.75], "fold_shade": ["cloth_fold_shade", 0.3], "sheen": ["cloth_sheen", 0.5],
	"cloth_white": ["cloth_white", 0.8], "hair_tiles": ["hair_tiles", 9.0], "hair_slope": ["hair_slope", 0.8],
	"skin_glow": ["skin_glow", 0.35], "skin_light": ["skin_light", 0.6], "cloth_light": ["cloth_light", 0.85], "glove_thick": ["glove_thick", 0.005],
	"shade_fill": ["shade_fill", 0.15], "cloth_soft": ["cloth_soft", 0.35], "cloth_fuzz": ["cloth_fuzz", 0.35],
	"cloth_fill": ["cloth_fill", 0.6],
	"cloth_hollow": ["cloth_hollow", 0.6], "cloth_top": ["cloth_top", 0.7], "live_slope": ["cloth_live_slope", 0.5],
	"live_shade": ["cloth_live_shade", 0.6], "cloth_grain": ["cloth_grain", 0.12], "hair_shine": ["hair_shine", 0.35],
	"blink_period": ["blink_period", 3.7], "blink_seconds": ["blink_seconds", 0.16]}

## Shader numbers of a photographed man in his own clothes: key in body.json (and in own_looks, for one man), fallback.
const OWN := {"own_light": 1.0, "own_white": 0.72, "own_black": 0.1, "own_shine": 0.5, "own_shade": 0.25, "sharp": -0.7,
	"shade_fill": 0.15, "black_fill": 0.0}

## On a court whose light swallows black clothes they are not darker than this (Match, snow.json own_black).
static var darkest: float = 0.0

var _material: ShaderMaterial
var _photo: bool = false
var _sway: ClothSway = ClothSway.new()
## Null for a body without the usual bones.
var _folds: ClothFolds = ClothFolds.new()
var _hair_meshes: Array[MeshInstance3D] = []


## The body scene for a player: chosen by his id among the bodies made for his skin tone.
static func body_scene(player_id: String, skin: Color) -> String:
	var dark := skin.get_luminance() < float(_cfg("human_dark_luminance", 0.2))
	var list: Array = _cfg("human_bodies_dark" if dark else "human_bodies_light", [])
	if list.is_empty():
		return ""
	return str(list[absi(hash(player_id)) % list.size()])


## The man the user made for this player (his id) or this role in his team ("" = none).
static func home_man(who: String) -> String:
	return str((_cfg("home_men", {}) as Dictionary).get(who, ""))


## His full model, with every point of the file the user made (real_men), if the user plays with it.
static func real_man(player_id: String) -> String:
	return str((_cfg("real_men", {}) as Dictionary).get(player_id, "")) if Settings.real_bodies else ""


## The body of a player of My Crew: his full model, his own man, or the one the others share.
static func crew_man(player_id: String) -> String:
	var own := real_man(player_id)
	if own.is_empty():
		own = home_man(player_id)
	return own if not own.is_empty() else str(_cfg("home_body", ""))


static func is_photo(body: String) -> bool:
	return body.get_file().begins_with("man_")


## The skin of a photographed man: the tone he was made with, hardly lighter or darker per player.
static func photo_skin(player_id: String) -> Color:
	var tone := Color.html(str(_cfg("photo_skin", "#5e3a22")))
	var most := float(_cfg("photo_skin_spread", 0.08))
	var light := 1.0 + most * (float(absi(hash(player_id + "skin")) % 201) / 100.0 - 1.0)
	return Color(tone.r * light, tone.g * light, tone.b * light)


## The darkest skins are lifted a little: in the shade the face would be a black shape without relief.
static func lit_skin(skin: Color) -> Color:
	var low := float(_cfg("skin_lift_below", 0.3))
	var lift := maxf(0.0, low - skin.get_luminance()) * float(_cfg("skin_lift", 0.9))
	# The lightest ones would burn out in the sun.
	var calm := 1.0 - maxf(0.0, skin.get_luminance() - float(_cfg("skin_calm_above", 0.45))) * float(_cfg("skin_calm", 0.6))
	# The warm sun turns them yellow.
	var rosy := 1.0 - maxf(0.0, skin.get_luminance() - float(_cfg("skin_calm_above", 0.45))) * float(_cfg("skin_rosy", 0.35))
	return Color((skin.r + lift) * calm, (skin.g + lift * 0.74) * calm * rosy, (skin.b + lift * 0.55) * calm, skin.a)


## Black hair keeps a little light, or its shape is lost.
static func lit_hair(hair: Color) -> Color:
	var lift := maxf(0.0, float(_cfg("hair_lift_below", 0.2)) - hair.get_luminance()) * float(_cfg("hair_lift", 0.6))
	return Color(hair.r + lift, hair.g + lift * 0.92, hair.b + lift * 0.86, hair.a)


## His own face, on the head he shares with others: jaw, cheeks, nose, chin (meters, + out).
static func face_shape(player_id: String) -> Vector4:
	var most: Array = _cfg("face_shape_max", [0.004, 0.003, 0.0035, 0.004])
	var out := Vector4.ZERO
	for i in range(4):
		out[i] = (float(absi(hash("%s face %d" % [player_id, i])) % 201) / 100.0 - 1.0) * float(most[i])
	return out


## `strength` (his attribute, 0..99): how far his clothes stand out (meters).
static func build_of(strength: float) -> float:
	var range_m: Array = _cfg("build_range", [-0.004, 0.012])
	return lerpf(float(range_m[0]), float(range_m[1]), clampf((strength - 50.0) / 45.0, 0.0, 1.0))


func set_build(strength: float) -> void:
	_material.set_shader_parameter("build", build_of(strength))


## How much lighter than dark brown his eyes are, per color.
static func eye_tint(player_id: String, skin: Color) -> Vector3:
	var eyes: Array = _cfg("human_eyes", ["#ffffff"])
	var eye := Color.html(str(eyes[absi(hash(player_id + "eyes")) % eyes.size()]))
	if eye == Color.WHITE or skin.get_luminance() < float(_cfg("human_light_eyes_above", 0.6)):
		return Vector3.ONE * float(_cfg("human_eyes_dark", 2.2))
	return Vector3(eye.r, eye.g, eye.b) * float(_cfg("human_eyes_light", 4.0))


## `body`: the scene they come from (body_scene).
func wear(meshes: Array[MeshInstance3D], body: String) -> void:
	_photo = is_photo(body)
	var bones := meshes[0].get_node_or_null(meshes[0].skeleton) as Skeleton3D if not meshes.is_empty() else null
	if bones == null or not _folds.setup(bones):
		_folds = null
	var which := clampi(body.get_basename().right(1).to_int(), 0, HEADS.size() - 1)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	if _photo:
		_material.shader = _closed_shader() if (_cfg("closed_bodies", []) as Array).has(body.get_file().get_basename()) else PHOTO_SHADER
	for key: String in CLOTH:
		_material.set_shader_parameter(key, float(_cfg(CLOTH[key][0], CLOTH[key][1])))
	for key: String in TEXTURES:
		_material.set_shader_parameter(key, TEXTURES[key])
	var hems: Dictionary = _cfg("cloth_hem", {})
	_material.set_shader_parameter("hem", float(hems.get(body.get_file().get_basename(), hems.get("", 0.622))))
	if _photo:
		var own := (_cfg("photo_own", []) as Array).has(body.get_file().get_basename())
		_material.set_shader_parameter("own_outfit", own)
		var looks: Dictionary = (_cfg("own_looks", {}) as Dictionary).get(body.get_file().get_basename(), {})
		for key: String in OWN:
			_material.set_shader_parameter(key, float(looks.get(key, _cfg(key, OWN[key]))))
		if own:
			_material.set_shader_parameter("own_black", maxf(darkest, float(looks.get("own_black", _cfg("own_black", 0.1)))))
		for map: String in ["photo", "relief"] if own else ["photo", "kit", "relief"]:
			_material.set_shader_parameter(map + "_map", load("%s_%s.png" % [body.get_basename(), map]))
		var tone: Array = _cfg("photo_tone", [0.356, 0.253, 0.186])
		_material.set_shader_parameter("photo_tone", Vector3(tone[0], tone[1], tone[2]))
		_material.set_shader_parameter("photo_contrast", float(_cfg("photo_contrast", 1.45)))
		_material.set_shader_parameter("photo_gain", float(_cfg("photo_gain", 1.75)))
	else:
		_material.set_shader_parameter("head_skin", HEADS[which])
		_material.set_shader_parameter("body_skin", SKINS[which / 2])
		_material.set_shader_parameter("cloth_black", maxf(darkest, float(_cfg("cloth_black", 0.11))))
	for mesh in meshes:
		mesh.material_override = _material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mesh.name.begins_with("hair_"):
			_hair_meshes.append(mesh)


static var _closed: Shader = null


## The shader of the photographed men without the triangles that look away from the camera: a full model is closed
## everywhere, so nobody sees its inside, and half of its triangles need not be drawn (body.json closed_bodies).
static func _closed_shader() -> Shader:
	if _closed == null:
		_closed = Shader.new()
		_closed.code = PHOTO_SHADER.code.replace("cull_disabled", "cull_back")
	return _closed


func set_look(player_id: String, skin: Color, hair: Color, style: String, boots: Color) -> void:
	_material.set_shader_parameter("skin_color", lit_skin(photo_skin(player_id) if _photo else skin))
	_material.set_shader_parameter("hair_color", lit_hair(hair))
	_material.set_shader_parameter("face_shape", face_shape(player_id))
	_material.set_shader_parameter("boots_color", boots)
	_material.set_shader_parameter("hair_stretch", float(_cfg("hair_stretch_long", 0.3)) if style == "long" else 1.0)
	var scalps: Dictionary = _cfg("human_scalp", {})
	_material.set_shader_parameter("scalp", float(scalps.get(style, 0.9)))
	var beards: Array = _cfg("human_beards", [0.0])
	_material.set_shader_parameter("beard", float(beards[absi(hash(player_id + "beard")) % beards.size()]))
	_material.set_shader_parameter("eye_tint", eye_tint(player_id, skin))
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


## Every frame: his clothes follow his run and what his body does. `body`: how the model is turned in the world.
func blow(delta: float, velocity: Vector3, body: Basis) -> void:
	_sway.update(delta, velocity)
	var away := body.orthonormalized().inverse() * _sway.away
	_material.set_shader_parameter("flutter", _sway.flutter)
	if _folds == null:
		_material.set_shader_parameter("sway", away)
		return
	_folds.update(delta, velocity.length())
	_material.set_shader_parameter("sway", away + _folds.shirt)
	_material.set_shader_parameter("hang_left", away * 0.6 + _folds.left)
	_material.set_shader_parameter("hang_right", away * 0.6 + _folds.right)
	_material.set_shader_parameter("cloth_arms", _folds.arms)
	_material.set_shader_parameter("cloth_legs", _folds.legs)
	_material.set_shader_parameter("cloth_trunk", _folds.trunk)
	_material.set_shader_parameter("cloth_thigh_left", _folds.thigh_left)
	_material.set_shader_parameter("cloth_thigh_right", _folds.thigh_right)


static func _cfg(key: String, fallback: Variant) -> Variant:
	return Config.get_value("body", key, fallback)
