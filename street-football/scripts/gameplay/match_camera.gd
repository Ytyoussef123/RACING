class_name MatchCamera
extends Camera3D
## TV-style camera, low angle above the near long side, following the ball smoothly, with a short shake
## on big moments (goal, post). Three views (Close, Normal, Wide) picked in Settings.
## Numbers: data/config/camera.json (presets) and animation.json.

var _focus: Vector3 = Vector3.ZERO
var _shake_strength: float = 0.0
var _shake_left: float = 0.0
var _shake_duration: float = 0.0
var _pitch: float
var _distance: float
var _follow_speed: float
var _look_ahead: float
var _z_follow: float
var _x_margin: float
## Nearer on the scorer while a goal is celebrated (match.gd), and how much it is there (0..1).
var close_up: bool = false
var _near: float = 0.0


func _ready() -> void:
	_follow_speed = _cfg("follow_speed", 4.0)
	_look_ahead = _cfg("look_ahead_seconds", 0.25)
	_x_margin = _cfg("x_limit_margin", 6.0)
	apply_preset(Settings.camera_view)


## Uses one of the views of camera.json -> presets: "close", "normal" or "wide".
func apply_preset(preset_name: String) -> void:
	var view := MatchCamera.preset(preset_name)
	fov = float(view.get("fov", 32.0))
	_pitch = deg_to_rad(float(view.get("pitch_degrees", 29.0)))
	_distance = float(view.get("distance", 27.0))
	_z_follow = float(view.get("z_follow_factor", 0.45))


## The numbers of a view; an unknown name gives the default view.
static func preset(preset_name: String) -> Dictionary:
	var presets: Dictionary = Config.get_value("camera", "presets", {})
	if presets.has(preset_name):
		return presets[preset_name]
	return presets.get(str(Config.get_value("camera", "default_preset", "normal")), {})


func snap_to(ball_position: Vector3, court: CourtData) -> void:
	_near = 0.0
	_focus = _target_for(ball_position, Vector3.ZERO, court)
	_place(0.0)


func follow(delta: float, ball_position: Vector3, ball_velocity: Vector3, court: CourtData) -> void:
	_near = move_toward(_near, 1.0 if close_up else 0.0, delta / maxf(0.05, _cfg("close_up_seconds", 1.3)))
	var target := _target_for(ball_position, ball_velocity, court)
	_focus = _focus.lerp(target, 1.0 - exp(-_follow_speed * delta))
	_place(delta)


func _target_for(ball_position: Vector3, ball_velocity: Vector3, court: CourtData) -> Vector3:
	var target := ball_position + Vector3(ball_velocity.x, 0.0, ball_velocity.z) * _look_ahead
	var max_x := maxf(0.0, court.half_length - _x_margin)
	return Vector3(clampf(target.x, -max_x, max_x), 0.0, target.z * lerpf(_z_follow, _cfg("close_up_z_follow", 0.85), smoothstep(0.0, 1.0, _near)))


## Shakes the camera for `seconds`, fading out (look only).
func shake(strength: float, seconds: float) -> void:
	if strength >= _shake_strength * (_shake_left / maxf(0.01, _shake_duration)):
		_shake_strength = strength
		_shake_left = seconds
		_shake_duration = seconds


func _place(delta: float) -> void:
	var offset := Vector3(0.0, sin(_pitch), cos(_pitch)) * _distance * lerpf(1.0, _cfg("close_up_distance", 0.62), smoothstep(0.0, 1.0, _near))
	var jitter := Vector3.ZERO
	if _shake_left > 0.0:
		_shake_left = maxf(0.0, _shake_left - delta)
		var amount := _shake_strength * (_shake_left / maxf(0.01, _shake_duration))
		jitter = Vector3(randf_range(-amount, amount), randf_range(-amount, amount), 0.0)
	look_at_from_position(_focus + offset + jitter, _focus + jitter, Vector3.UP)


func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("camera", key, fallback))
