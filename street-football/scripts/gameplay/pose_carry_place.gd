class_name PoseCarryPlace
extends RefCounted
## One place of the body (the hips, an ankle; for ModelDriver, the way he faces) that PoseCarry joins from one movement to the next (look only).

var glide: Glide = Glide.new()
## The most it slows down (m/s2), the most its speed carries it (m), the fastest that counts (m/s). Below 0: carry_*_foot.
var slow: float = -1.0
var reach: float = -1.0
var fastest: float = -1.0
## A gap began at this picture.
var just_started: bool = false

var _asked: Vector3 = Vector3.ZERO
var _asked_speed: Vector3 = Vector3.ZERO
var _shown: Vector3 = Vector3.ZERO
var _shown_speed: Vector3 = Vector3.ZERO
var _last: Vector3 = Vector3.ZERO
var _known: int = 0
## The join that began at the last picture: the speed the place had, its seconds (0: none).
var _from_speed: Vector3 = Vector3.ZERO
var _seconds: float = 0.0


func reset() -> void:
	glide.stop()
	_known = 0
	_seconds = 0.0


## What it is measured from has turned at once and the place itself has not moved: what it knows is turned back by `by`.
func turn_back(by: Quaternion) -> void:
	_asked = by * _asked
	_asked_speed = by * _asked_speed
	_shown = by * _shown
	_shown_speed = by * _shown_speed
	_from_speed = by * _from_speed
	glide.gap = by * glide.gap
	glide.speed = by * glide.speed


func playing() -> bool:
	return glide.playing()


## Where it was shown at the last picture, and how fast it went.
func shown() -> Vector3:
	return _shown


func speed() -> Vector3:
	return _shown_speed


## It was put somewhere else after this, and is drawn there.
func drawn(at: Vector3, delta: float) -> void:
	_shown_speed = (at - _last) / delta
	_shown = at


## `asked`: where the movement puts it now. What to add to it, so that it leaves its way softly when a
## movement `starts` or it jumps. A gap longer than `far` is not joined.
func follow(delta: float, asked: Vector3, starts: bool, seconds: float, far: float) -> Vector3:
	just_started = false
	var goes := (asked - _asked) / delta if _known > 0 else Vector3.ZERO
	var out := Vector3.ZERO
	if _seconds > 0.0:
		glide.start(glide.gap, _from_speed - goes, _seconds, _slow(), reach if reach > 0.0 else _carry_far_foot)
		_seconds = 0.0
	if _known > 1 and starts:
		_from_speed = _shown_speed.limit_length(fastest if fastest > 0.0 else _carry_fastest_foot)
		var gap := _shown + _from_speed * delta - asked
		if gap.length() < far:
			glide.start(gap, Vector3.ZERO, seconds, _slow())
			_seconds = seconds
			just_started = true
			out = gap
		else:
			glide.stop()
			_seconds = 0.0
	elif glide.playing():
		out = glide.step(delta)
	_asked_speed = goes
	_asked = asked
	var now := asked + out
	_shown_speed = (now - _shown) / delta if _known > 0 else Vector3.ZERO
	_last = _shown if _known > 0 else now
	_shown = now
	_known = mini(_known + 1, 3)
	return out


## Whether the speed asked for changes by more than `most` (m/s) in this picture. The picture after a
## start tells the speed of the new way: it is not a jump.
func jumps(delta: float, asked: Vector3, most: float) -> bool:
	return _known > 1 and _seconds <= 0.0 and ((asked - _asked) / delta - _asked_speed).length() > most


func _slow() -> float:
	return slow if slow > 0.0 else _carry_slow_foot


## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _carry_far_foot: float = _n("carry_far_foot", 0.1)
var _carry_fastest_foot: float = _n("carry_fastest_foot", 24.0)
var _carry_slow_foot: float = _n("carry_slow_foot", 200.0)
