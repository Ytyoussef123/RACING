class_name Glide
extends RefCounted
## A gap that closes softly (look only): it starts with the speed it already had, slows down and
## stops without a jolt. What moved goes on moving before it changes its way, as a body does.
## The gap is a length (m) or a turn (radians around its axis).

var gap: Vector3 = Vector3.ZERO
var speed: Vector3 = Vector3.ZERO
## Seconds to close the gap, to stop the speed, and since the start.
var seconds: float = 0.1
var _stop: float = 0.1
var _time: float = 1.0


## `slow`: the most it slows down, per second: a fast one needs longer to stop (never longer than `new_seconds`).
## `far`: the most the speed may carry it away before it stops.
func start(new_gap: Vector3, new_speed: Vector3, new_seconds: float, slow: float, far: float = INF) -> void:
	gap = new_gap
	seconds = maxf(0.02, new_seconds)
	_stop = clampf(2.0 * new_speed.length() / maxf(0.01, slow), minf(0.05, seconds), seconds)
	speed = new_speed
	# At its farthest, a speed alone is a fifth of the way it would have gone.
	_stop = clampf(5.0 * far / maxf(0.01, speed.length()), 0.02, _stop)
	_time = 0.0


func stop() -> void:
	_time = seconds


func playing() -> bool:
	return _time < seconds


## 1 at the start, 0 when the gap is closed.
func left() -> float:
	return _close(minf(1.0, _time / seconds))


## What is left of the gap, `delta` seconds later.
func step(delta: float) -> Vector3:
	_time += delta
	return value()


## Time goes on by `delta`: what is left of the join (1 to 0).
func pass_time(delta: float) -> float:
	_time += delta
	return left()


## Seconds of its first speed that count until now: it slows down and stands still at the end.
func drift() -> float:
	var s := minf(1.0, _time / seconds)
	return seconds * (s - s * s + s * s * s / 3.0)


func value() -> Vector3:
	if _time >= seconds:
		return Vector3.ZERO
	return gap * left() + speed * _stop * _slow(minf(1.0, _time / _stop))


## How fast the gap is changing now.
func pace(delta: float) -> Vector3:
	if _time >= seconds or _time <= 0.0:
		return Vector3.ZERO if _time > 0.0 else speed
	var now := value()
	_time -= delta
	var before := value() if _time > 0.0 else gap
	_time += delta
	return (now - before) / maxf(0.0001, delta)


## From 1 to 0, starting and ending still.
static func _close(s: float) -> float:
	return 1.0 - s * s * s * (10.0 - 15.0 * s + 6.0 * s * s)


## From 0 to 0, starting at speed 1, ending still.
static func _slow(s: float) -> float:
	return s - s * s * s * (6.0 - 8.0 * s + 3.0 * s * s)
