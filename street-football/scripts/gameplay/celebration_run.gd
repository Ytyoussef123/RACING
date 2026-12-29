class_name CelebrationRun
extends RefCounted
## The way a teammate runs to those who celebrate: one curve from where he is and how he runs now, that brings him to his place at
## the right moment, at the speed and in the direction with which his movement begins. It can go by a point (behind the scorer).

var seconds: float
var _points: Array[Vector3] = []
var _speeds: Array[Vector3] = []
var _times: Array[float] = []


## `by`: the points he goes by. `arrives`: his speed when he is there (m/s, world).
func _init(from: Vector3, speed: Vector3, by: Array[Vector3], to: Vector3, arrives: Vector3, takes: float) -> void:
	seconds = maxf(0.05, takes)
	_points = [from]
	_points.append_array(by)
	_points.append(to)
	var whole := length(_points)
	var gone := 0.0
	for i in range(_points.size()):
		if i > 0:
			gone += _points[i].distance_to(_points[i - 1])
		_times.append(seconds * gone / maxf(0.01, whole))
		if i == 0:
			_speeds.append(speed)
		elif i == _points.size() - 1:
			_speeds.append(arrives)
		else:
			_speeds.append((_points[i + 1] - _points[i - 1]).normalized() * whole / seconds)


static func length(points: Array[Vector3]) -> float:
	var sum := 0.0
	for i in range(1, points.size()):
		sum += points[i].distance_to(points[i - 1])
	return sum


## His highest speed on the way (m/s).
func fastest() -> float:
	var most := 0.0
	var before := at(0.0)
	for i in range(1, 25):
		var now := at(seconds * i / 24.0)
		most = maxf(most, now.distance_to(before) * 24.0 / seconds)
		before = now
	return most


## Where he is `t` seconds after he left. After the end he goes straight on.
func at(t: float) -> Vector3:
	if t > seconds:
		return _points[-1] + _speeds[-1] * (t - seconds)
	var i := 0
	while i < _times.size() - 2 and t > _times[i + 1]:
		i += 1
	var long := maxf(0.001, _times[i + 1] - _times[i])
	var u := clampf((t - _times[i]) / long, 0.0, 1.0)
	return _points[i] * (2.0 * u * u * u - 3.0 * u * u + 1.0) + _speeds[i] * long * (u * u * u - 2.0 * u * u + u) \
		+ _points[i + 1] * (3.0 * u * u - 2.0 * u * u * u) + _speeds[i + 1] * long * (u * u * u - u * u)
