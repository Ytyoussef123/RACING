class_name SnowMatch
extends Node3D
## The snow of a match (courts whose look is "snow"): a mountain pitch in a low winter sun. Look only:
## nothing of the play reads it. On a slow phone it goes down to lighter steps by itself.
## Numbers: data/config/snow.json.

## The step the phone can hold, kept for the next matches.
static var _step: int = 0

var _air := SnowAir.new()
var _wait: float = 0.0
var _slow: float = 0.0


static func wanted(court: CourtData) -> bool:
	return court.text("look", "") == "snow"


static func value(key: String, fallback: Variant) -> Variant:
	return Config.get_value("snow", key, fallback)


static func number(key: String, fallback: float) -> float:
	return float(value(key, fallback))


static func tint(key: String, fallback: String) -> Color:
	return Color.html(str(value(key, fallback)))


static func dust_color() -> Color:
	return tint("dust", "#e6ecffb0")


func build(ctx: MatchContext, court: Node3D, sun: DirectionalLight3D, world: WorldEnvironment) -> void:
	_light(sun, world)
	var around := SnowScene.new()
	add_child(around)
	around.build(ctx.court)
	SnowCourt.dress(court, ctx.court, sun)
	add_child(_air)
	_air.build(ctx)
	_wait = number("step_wait_seconds", 5.0)
	_apply_step(_step)


func _process(delta: float) -> void:
	_watch(delta)


## Real light and real shadows, as on the day courts, from a sun close to the mountains.
func _light(sun: DirectionalLight3D, world: WorldEnvironment) -> void:
	sun.rotation_degrees = Vector3(number("sun_pitch_degrees", -21.0), number("sun_yaw_degrees", -62.0), 0.0)
	sun.light_color = tint("sun_color", "#ffd3ad")
	sun.light_energy = number("sun_energy", 1.32)
	var env := Environment.new()
	# One color: the camera of a match never shows the sky, only the picture of the menus does.
	env.background_mode = Environment.BG_COLOR
	env.background_color = tint("sky", "#b4cdf6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = tint("ambient_color", "#bcc6ea")
	env.ambient_light_energy = number("ambient_energy", 0.82)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = number("exposure", 0.62)
	world.environment = env


func _steps() -> Array:
	return value("steps", [{"flakes": 800, "prints": 420}])


func _apply_step(step: int) -> void:
	_step = clampi(step, 0, _steps().size() - 1)
	_air.show_flakes(int(_steps()[_step]["flakes"]))
	_air.keep_prints(int(_steps()[_step]["prints"]))
	_slow = 0.0


## Too few pictures a second for some time: one step lighter.
func _watch(delta: float) -> void:
	var limits: Array = value("step_down_fps", [48, 36])
	if _step >= limits.size() or _step >= _steps().size() - 1 or get_tree().paused:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_slow = _slow + delta if Engine.get_frames_per_second() < float(limits[_step]) else 0.0
	if _slow > number("step_down_seconds", 4.0):
		_apply_step(_step + 1)
