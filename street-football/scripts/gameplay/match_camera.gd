class_name MatchCamera
extends Camera3D
## TV-style camera, low angle above the near long side, with a short shake on big moments (goal, post).
## It follows the ball calmly: the ball may move a little in the middle of the picture before the camera
## goes with it, and the camera itself starts and stops softly (glide). Three views (Close, Normal, Wide) picked in Settings.
## Numbers: data/config/camera.json (presets) and animation.json.

var _focus: Vector3 = Vector3.ZERO
var _shake_strength: float = 0.0
var _shake_left: float = 0.0
var _shake_duration: float = 0.0
var _pitch: float
var _view_fov: float = 32.0
var _distance: float
## How fast the followed point moves now, m/s.
var _glide: Vector3 = Vector3.ZERO
var _follow_seconds: float
var _free_room: float
var _look_ahead: float
var _z_follow: float
var _x_margin: float
## Down beside the scorer while a goal is celebrated (match.gd), or null.
var party: CelebrationCamera = null
## Nearer while they warm up before the kick-off (WarmUp), then back to its place; how much it is there (0..1).
var opening: bool = false
var _opens: float = 0.0


func _ready() -> void:
	_follow_seconds = _cfg("follow_seconds", 0.45)
	_look_ahead = _cfg("look_ahead_seconds", 0.25)
	_x_margin = _cfg("x_limit_margin", 6.0)
	apply_preset(Settings.camera_view)


## Uses one of the views of camera.json -> presets: "close", "normal" or "wide".
func apply_preset(preset_name: String) -> void:
	var view := MatchCamera.preset(preset_name)
	_view_fov = float(view.get("fov", 32.0))
	fov = _view_fov
	_pitch = deg_to_rad(float(view.get("pitch_degrees", 29.0)))
	_distance = float(view.get("distance", 27.0))
	_z_follow = float(view.get("z_follow_factor", 0.45))
	_free_room = _distance * _cfg("free_room_share", 0.075)


## The numbers of a view; an unknown name gives the default view.
static func preset(preset_name: String) -> Dictionary:
	var presets: Dictionary = Config.get_value("camera", "presets", {})
	if presets.has(preset_name):
		return presets[preset_name]
	return presets.get(str(Config.get_value("camera", "default_preset", "normal")), {})


func snap_to(ball_position: Vector3, court: CourtData) -> void:
	party = null
	_opens = 1.0 if opening else 0.0
	_glide = Vector3.ZERO
	_focus = _target_for(ball_position, Vector3.ZERO, court)
	_place(0.0)


## `part`: how far the picture is between two steps of the game (for the celebration's own camera).
func follow(delta: float, ball_position: Vector3, ball_velocity: Vector3, court: CourtData, part: float = 1.0) -> void:
	_opens = move_toward(_opens, 1.0 if opening else 0.0, delta / maxf(0.05, _cfg("opening_seconds", 1.3)))
	var target := _target_for(ball_position, ball_velocity, court)
	var moved := glide(_focus, _glide, target, _free_room, _follow_seconds, delta)
	_focus = moved[0]
	_glide = moved[1]
	_place(delta, part)


## One step of the followed point toward `target`: [where it is, how fast it goes]. It does not move for
## the first `room` meters, and it speeds up and slows down softly (about `seconds` to arrive).
static func glide(from: Vector3, speed: Vector3, target: Vector3, room: float, seconds: float, delta: float) -> Array:
	var gap := target - from
	gap *= maxf(0.0, 1.0 - room / maxf(0.001, gap.length()))
	# A spring that never swings past its goal, solved exactly: the same at 30 or 60 pictures a second.
	var pull := 2.0 / maxf(0.01, seconds)
	var fade := exp(-pull * delta)
	var carry := speed - gap * pull
	var left := (-gap + carry * delta) * fade
	return [from + gap + left, (carry - (-gap + carry * delta) * pull) * fade]


func _target_for(ball_position: Vector3, ball_velocity: Vector3, court: CourtData) -> Vector3:
	var target := ball_position + Vector3(ball_velocity.x, 0.0, ball_velocity.z) * _look_ahead
	var max_x := maxf(0.0, court.half_length - _x_margin)
	return Vector3(clampf(target.x, -max_x, max_x), 0.0, target.z * _z_follow)


## Shakes the camera for `seconds`, fading out (look only).
func shake(strength: float, seconds: float) -> void:
	if strength >= _shake_strength * (_shake_left / maxf(0.01, _shake_duration)):
		_shake_strength = strength
		_shake_left = seconds
		_shake_duration = seconds


func _place(delta: float, part: float = 1.0) -> void:
	var away := _distance * lerpf(1.0, _cfg("opening_distance", 0.62), smoothstep(0.0, 1.0, _opens))
	var eye := _focus + Vector3(0.0, sin(_pitch), cos(_pitch)) * away
	var look := _focus
	var jitter := Vector3.ZERO
	if _shake_left > 0.0:
		_shake_left = maxf(0.0, _shake_left - delta)
		var amount := _shake_strength * (_shake_left / maxf(0.01, _shake_duration))
		jitter = Vector3(randf_range(-amount, amount), randf_range(-amount, amount), 0.0)
	fov = _view_fov
	if party != null:
		var shown := party.follow(delta, part, eye, look, _view_fov)
		eye = shown[0]
		look = shown[1]
		fov = shown[2]
		# Near him the same shake would throw the picture about.
		jitter *= 1.0 - party.near
	look_at_from_position(eye + jitter, look + jitter, Vector3.UP)


func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("camera", key, fallback))
