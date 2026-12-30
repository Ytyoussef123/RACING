class_name NightMatch
extends Node3D
## The rainy night of a match (courts whose look is "night"). Look only: nothing of the play reads it.
## It has no sun and no real shadows: the light on the ground is one small picture made at the start
## (NightCourt), and the wet ground reads its reflections in a small picture of the scene seen from
## under it. On a slow phone it goes down to lighter steps by itself. Numbers: data/config/night.json.

## Seen by the camera under the ground: all but the ground, the rain and the marks.
const MIRROR_LAYER := 2

## The step the phone can hold, kept for the next matches.
static var _step: int = 0

var _ctx: MatchContext
var _ball: Node3D
var _court := NightCourt.new()
var _rain := NightRain.new()
var _mirror: SubViewport
var _eye: Camera3D
var _wait: float = 0.0
var _slow: float = 0.0


static func wanted(court: CourtData) -> bool:
	return court.text("look", "") == "night"


static func number(key: String, fallback: float) -> float:
	return float(Config.get_value("night", key, fallback))


static func tint(key: String, fallback: String) -> Color:
	return Color.html(str(Config.get_value("night", key, fallback)))


static func dust_color() -> Color:
	return tint("splash_dust", "#b9c6e860")


func build(ctx: MatchContext, court: Node3D, sun: DirectionalLight3D, world: WorldEnvironment, ball: Node3D) -> void:
	_ctx = ctx
	_ball = ball
	# The reflections follow the camera behind the pause menu too.
	process_mode = PROCESS_MODE_ALWAYS
	_build_mirror()
	_light(sun, world)
	var street := NightStreet.new()
	add_child(street)
	street.build(ctx.court)
	_court.dress(court, ctx.court, street.lamps, _mirror.get_texture())
	add_child(_rain)
	_rain.build(ctx, street.lamps)
	_mirrored(street)
	for node: Node in court.get_children():
		if not _court.is_ground(node):
			_mirrored(node)
	_mirrored(ball.get_node("Visual"))
	show_players()
	_wait = number("step_wait_seconds", 5.0)
	_apply_step(maxi(_step, 0 if Settings.shadows_on else 1))


## The players of now are in the reflections, and the clothes of the user's men get less light
## from around them than by day. Called again
## when somebody comes on.
func show_players() -> void:
	for p: Player in _ctx.all_players:
		var body := p.get_node("Body")
		_mirrored(body)
		# The wet ground needs no more of the user's men than their lightest copy.
		for copies: LighterCopy in body.find_children("*", "LighterCopy", true, false):
			copies.leave(MIRROR_LAYER)
		for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			var cloth := mesh.material_override as ShaderMaterial
			if cloth != null and cloth.get_shader_parameter("own_black") != null:
				cloth.set_shader_parameter("cloth_fill", number("cloth_fill", 0.15))


func _process(delta: float) -> void:
	_follow_camera()
	_watch(delta)


func _mirrored(top: Node) -> void:
	for node: Node in [top] + top.find_children("*", "VisualInstance3D", true, false):
		if node is VisualInstance3D:
			(node as VisualInstance3D).layers |= MIRROR_LAYER


func _build_mirror() -> void:
	_mirror = SubViewport.new()
	_mirror.world_3d = get_viewport().find_world_3d()
	_mirror.positional_shadow_atlas_size = 0
	_mirror.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_mirror)
	_eye = Camera3D.new()
	_eye.cull_mask = MIRROR_LAYER | LighterCopy.MIRROR_ONLY
	_eye.environment = _air(0.4, 0.9)
	_mirror.add_child(_eye)
	_eye.make_current()


## The same camera as the one of the match, under the ground. It is upside down so that right stays
## right: night_ground.gdshader reads its picture from bottom to top.
func _follow_camera() -> void:
	var view := get_viewport()
	var from := view.get_camera_3d()
	if from == null or not _mirror_on():
		return
	var t := from.global_transform
	var flip := Vector3(1.0, -1.0, 1.0)
	_eye.global_transform = Transform3D(Basis(t.basis.x * flip, -t.basis.y * flip, t.basis.z * flip), t.origin * flip)
	_eye.fov = from.fov
	var wide := Vector2i(Vector2(view.get("size")) * float(_steps()[_step]["reflection"]))
	if _mirror.size != wide:
		_mirror.size = wide


## Only the players and the ball have real light, without shadows.
func _light(sun: DirectionalLight3D, world: WorldEnvironment) -> void:
	var lamp := tint("lamp_color", "#eef0ff")
	var energy := number("lamp_energy", 0.95)
	# From the far lamps: a wet edge of light on hair and shoulders.
	sun.shadow_enabled = false
	sun.light_color = lamp
	sun.rotation_degrees = Vector3(-38.0, 160.0, 0.0)
	sun.light_energy = number("back_light", 3.4) * energy
	sun.light_specular = number("back_light_specular", 1.6)
	var front := DirectionalLight3D.new()
	front.light_color = lamp
	front.light_energy = number("front_light", 2.0) * energy
	front.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	add_child(front)
	# A light too is only seen by a camera that sees its layer.
	sun.layers |= MIRROR_LAYER
	front.layers |= MIRROR_LAYER
	var air := _air(0.35, number("ambient_energy", 0.55))
	air.tonemap_mode = Environment.TONE_MAPPER_ACES
	air.tonemap_exposure = number("exposure", 0.9)
	world.environment = air


func _air(white: float, energy: float) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = tint("sky", "#171e3a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = tint("night_color", "#222c4c").lerp(Color.WHITE, white)
	env.ambient_light_energy = energy
	return env


func _steps() -> Array:
	return Config.get_value("night", "steps", [{"reflection": 0.4, "drops": 900}])


func _mirror_on() -> bool:
	return float(_steps()[_step]["reflection"]) > 0.0


func _apply_step(step: int) -> void:
	_step = clampi(step, 0, _steps().size() - 1)
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _mirror_on() else SubViewport.UPDATE_DISABLED
	_court.show_mirror(_mirror_on())
	_rain.show_drops(int(_steps()[_step]["drops"]))
	_slow = 0.0


## Too few pictures a second for some time: one step lighter.
func _watch(delta: float) -> void:
	var limits: Array = Config.get_value("night", "step_down_fps", [48, 36])
	if _step >= limits.size() or _step >= _steps().size() - 1 or get_tree().paused:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_slow = _slow + delta if Engine.get_frames_per_second() < float(limits[_step]) else 0.0
	if _slow > number("step_down_seconds", 4.0):
		_apply_step(_step + 1)
