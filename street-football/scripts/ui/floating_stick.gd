class_name FloatingStick
extends RefCounted
## Floating joystick: it appears where the thumb lands inside its zone.
## Two quick taps close together are a double tap (shoulder charge on defense); a quick swipe and
## release is a flick (skill move with the ball). Pushed to the edge, back toward the middle and to
## the edge again quickly, in about the same direction, is a double pull (knock-on with the ball).
## The ring lights up when the stick is pushed far enough to run (walk below walk_threshold).
## TouchControls feeds it fingers (with the time in seconds) and draws it.
## Sizes and tap timings are set by TouchControls from controls.json.

var zone: Rect2 = Rect2()
var radius: float = 100.0
var dead_zone: float = 0.12
var rest_position: Vector2 = Vector2.ZERO
var double_tap_seconds: float = 0.3
var tap_max_seconds: float = 0.25
var double_tap_distance: float = 150.0
var flick_max_seconds: float = 0.22
## Minimum swipe length for a flick, as a fraction of the radius.
var flick_min_fraction: float = 0.55
## Index of the finger using the stick, -1 when free.
var finger: int = -1
## Under this stick value (after the dead zone) the player walks; beyond it he runs.
var walk_threshold: float = 0.6
## Double pull: out beyond pull_out, back under pull_in, out again, all within double_pull_seconds.
var pull_out: float = 0.9
var pull_in: float = 0.6
var double_pull_seconds: float = 0.5
var double_pull_max_degrees: float = 45.0
## The same with the thumb lifted between the two: back at the edge within this many seconds of the lift.
var lifted_pull_seconds: float = 0.3
## Ring colors: run zone, and knock-on mode (knock_on_active is set from the input).
var run_color: Color = Color(1.0, 0.82, 0.23)
var knock_on_color: Color = Color(1.0, 0.48, 0.1)
var knock_on_active: bool = false

var _base: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO
var _down_time: float = 0.0
var _last_tap_time: float = -100.0
var _last_tap_pos: Vector2 = Vector2.ZERO
var _double_tap: bool = false
var _flick: Vector2 = Vector2.ZERO
## Double pull tracking: 0 = nothing, 1 = pushed out, 2 = back in after a push.
var _pull_stage: int = 0
var _pull_time: float = 0.0
var _pull_dir: Vector2 = Vector2.ZERO
var _double_pull: Vector2 = Vector2.ZERO
## When and which way the thumb was lifted with the stick pushed, and the pull that followed at once.
var _lift_time: float = -100.0
var _lift_dir: Vector2 = Vector2.ZERO
var _lifted_pull: Vector2 = Vector2.ZERO


func begin(index: int, pos: Vector2, now: float) -> void:
	if now - _last_tap_time <= double_tap_seconds and pos.distance_to(_last_tap_pos) <= double_tap_distance:
		_double_tap = true
		_last_tap_time = -100.0
	finger = index
	_base = pos
	_knob = pos
	_down_time = now
	_pull_stage = 0


## Thumb moved; `now` (seconds) lets quick pulls be measured.
func drag(pos: Vector2, now: float = -1.0) -> void:
	_knob = _base + (pos - _base).limit_length(radius)
	if now >= 0.0:
		_track_pulls(now)


## Out, back in, out again within double_pull_seconds of the first push, same direction.
func _track_pulls(now: float) -> void:
	var v := value()
	var strength := v.length()
	if _pull_stage > 0 and now - _pull_time > double_pull_seconds:
		_pull_stage = 0
	match _pull_stage:
		0:
			if strength >= pull_out:
				if now - _lift_time <= lifted_pull_seconds and v.normalized().dot(_lift_dir) >= cos(deg_to_rad(double_pull_max_degrees)):
					_lifted_pull = v.normalized()
				_lift_time = -100.0
				_start_pull(now, v)
		1:
			if strength <= pull_in:
				_pull_stage = 2
		2:
			if strength >= pull_out:
				if v.normalized().dot(_pull_dir) >= cos(deg_to_rad(double_pull_max_degrees)):
					_double_pull = v.normalized()
					_pull_stage = 0
				else:
					_start_pull(now, v)


func _start_pull(now: float, v: Vector2) -> void:
	_pull_stage = 1
	_pull_time = now
	_pull_dir = v.normalized()


## Finger lifted. A short touch that barely moved counts as a tap.
func end(now: float) -> void:
	var swipe := _knob - _base
	if finger >= 0 and now - _down_time <= tap_max_seconds and swipe.length() < radius * 0.5:
		_last_tap_time = now
		_last_tap_pos = _base
	elif finger >= 0 and now - _down_time <= flick_max_seconds and swipe.length() >= radius * flick_min_fraction:
		_flick = swipe.normalized()
	elif finger >= 0 and value().length() >= walk_threshold:
		_lift_time = now
		_lift_dir = swipe.normalized()
	finger = -1


## Finger lost without a real lift (app paused...): never counts as a tap.
func cancel() -> void:
	finger = -1
	_pull_stage = 0


## Direction of the last flick (screen axes), once; ZERO when there was none.
func consume_flick() -> Vector2:
	var flick := _flick
	_flick = Vector2.ZERO
	return flick


## Direction of the last double pull (screen axes), once; ZERO when there was none. `lifted`: also with the thumb lifted between.
func consume_double_pull(lifted: bool = false) -> Vector2:
	var pull := _double_pull if _double_pull != Vector2.ZERO or not lifted else _lifted_pull
	_double_pull = Vector2.ZERO
	_lifted_pull = Vector2.ZERO
	return pull


## True once after a double tap.
func consume_double_tap() -> bool:
	var tapped := _double_tap
	_double_tap = false
	return tapped


## Stick value, length 0..1, after the dead zone. Screen axes (y points down).
func value() -> Vector2:
	if finger < 0 or radius <= 0.0:
		return Vector2.ZERO
	var v := (_knob - _base) / radius
	var length := v.length()
	if length < dead_zone:
		return Vector2.ZERO
	return v / length * ((length - dead_zone) / (1.0 - dead_zone))


## Where it is drawn: under the thumb, or at its resting place.
func place() -> Vector2:
	return _base if finger >= 0 else rest_position


func knob() -> Vector2:
	return _knob if finger >= 0 else rest_position


## Its ring: how far it is pushed, and the knock-on mode.
func ring_color() -> Color:
	if finger < 0:
		return UiTheme.color("hud_line_strong")
	if knock_on_active:
		return knock_on_color
	return run_color if value().length() >= walk_threshold else Color(UiTheme.color("hud_paper"), 0.7)


func render_base(canvas: CanvasItem) -> void:
	var base := place()
	HudDraw.disc(canvas, base, radius, UiTheme.color("hud_stick"))
	var ring := ring_color()
	HudDraw.ring(canvas, base, radius, ring, 6.0 if ring.a > 0.99 else 3.5)
	for i in range(4):
		var out := Vector2.RIGHT.rotated(TAU * i / 4.0)
		HudDraw.arrow_head(canvas, base + out * radius * 0.88, out, radius * 0.13, Color(UiTheme.color("hud_paper"), 0.55))


func render_knob(canvas: CanvasItem) -> void:
	HudDraw.disc(canvas, knob(), radius * 0.44, Color(UiTheme.color("hud_paper"), 0.9 if finger >= 0 else 0.75))
	HudDraw.ring(canvas, knob(), radius * 0.34, UiTheme.color("hud_soft_shadow"), 3.0)
