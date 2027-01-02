class_name FootHold
extends RefCounted
## A foot that carries him stays where it is (look only), at the end of the look: joining two movements, or a recording where
## both feet go at once, slid it over the court by up to 22 cm under his weight.
##  - a foot flat on the ground while the other is in the air is held where it stands, its leg follows;
##  - let go, it comes back to its own way: in the air as it leaves, or with a small step once the other foot carries him.
## Never the foot that kicks. Numbers: data/config/animation.json (hold_*).

var _s: Skeleton3D
var _held: Array[bool] = [false, false]
var _spot: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## What is added to each foot (world, flat), and what was left to take back when it was let go, for how long (0..1).
var _off: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _back: Array[float] = [1.0, 1.0]
var _steps: Array[bool] = [false, false]
var _was: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _down: Array[float] = [0.0, 0.0]
## How high the small step has each foot (m).
var _up: Array[float] = [0.0, 0.0]


func setup(clips: ClipBlender) -> void:
	_s = clips.skeleton


func reset() -> void:
	for i in range(2):
		_held[i] = false
		_off[i] = Vector3.ZERO
		_back[i] = 1.0
		_was[i] = Vector3.INF
		_down[i] = 0.0
		_up[i] = 0.0


## That foot has been put elsewhere after this (OneFootDown): what it was held at counts no more, or the next movement would begin from there.
func forget(i: int) -> void:
	_held[i] = false
	_up[i] = 0.0
	_off[i] = Vector3.ZERO
	_back[i] = 1.0


## `ground`: the height of the balls of his feet when he stands (world). `free`: a foot this must leave alone.
func finish(delta: float, ground: float, legs: Array, hinges: Array[Vector3], free: Array[bool]) -> void:
	if delta <= 0.0:
		return
	var high: Array[float] = [0.0, 0.0]
	for i in range(2):
		high[i] = _at(legs[i][3]).y - ground
	for i in range(2):
		var at := _at(legs[i][3])
		var flat := at.slide(Vector3.UP)
		var speed := 99.0 if _was[i] == Vector3.INF else _was[i].distance_to(flat) / delta
		_was[i] = flat
		var alone := high[1 - i] > _hold_other
		if free[i] or speed > _hold_lost:
			_let(i, false)
		elif _held[i]:
			var gone := _spot[i] - flat
			# How far the leg can still reach.
			var hip := _at(legs[i][0])
			var reach := (_at(legs[i][2]) + gone - hip).length() / maxf(0.01, _long(legs[i]))
			if high[i] > _hold_leaves or gone.length() > _hold_far or reach > _hold_reach:
				_let(i, false)
			elif not alone:
				_down[i] += delta
				if _down[i] > _hold_after:
					_let(i, gone.length() > _hold_steps)
			else:
				_down[i] = 0.0
			if _held[i]:
				_off[i] = gone
		elif high[i] < _hold_height and alone and speed < _hold_speed:
			_held[i] = true
			_down[i] = 0.0
			_spot[i] = flat + _off[i]
		if not _held[i]:
			_back[i] = minf(1.0, _back[i] + delta / _hold_back)
			_off[i] = _from[i] * (1.0 - smoothstep(0.0, 1.0, _back[i]))
		if _held[i]:
			# Held again in the middle of its small step (the other one has left the ground): it comes down there, it does not wait in the air.
			_up[i] = maxf(0.0, _up[i] - _hold_falls * delta)
		else:
			_up[i] = pow(sin(_back[i] * PI), 1.5) * minf(_hold_lift, _from[i].length() * 0.5) if _steps[i] and _back[i] < 1.0 else 0.0
		if _off[i].length() > 0.0005 or _up[i] > 0.0005:
			var foot := _s.get_bone_global_pose(legs[i][2])
			foot.origin += _s.global_basis.inverse() * (_off[i] + Vector3.UP * _up[i])
			PoseCarry._stand(_s, legs[i], foot, hinges[i])


func _let(i: int, steps: bool) -> void:
	if not _held[i]:
		return
	_held[i] = false
	_from[i] = _off[i]
	_back[i] = 0.0
	_steps[i] = steps


func _long(leg: Array) -> float:
	return _at(leg[0]).distance_to(_at(leg[1])) + _at(leg[1]).distance_to(_at(leg[2]))


func _at(bone: int) -> Vector3:
	return _s.global_transform * _s.get_bone_global_pose(bone).origin


static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return float(_numbers.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _hold_after: float = _n("hold_after", 0.03)
var _hold_back: float = _n("hold_back", 0.16)
var _hold_falls: float = _n("hold_falls", 0.8)
var _hold_far: float = _n("hold_far", 0.24)
var _hold_height: float = _n("hold_height", 0.012)
var _hold_leaves: float = _n("hold_leaves", 0.03)
var _hold_lift: float = _n("hold_lift", 0.06)
var _hold_lost: float = _n("hold_lost", 12.0)
var _hold_other: float = _n("hold_other", 0.03)
var _hold_reach: float = _n("hold_reach", 0.985)
var _hold_speed: float = _n("hold_speed", 5.0)
var _hold_steps: float = _n("hold_steps", 0.04)
