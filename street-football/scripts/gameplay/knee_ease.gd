class_name KneeEase
extends RefCounted
## The last word on the knees (look only): no knee changes its speed in one picture faster than a person's can.
## A leg almost straight folds a lot for a few centimeters (12 cm are 50 degrees), so a foot that leaves the
## ground or changes its goal would snap it. The ankle stays on its line from the hip and comes a little later.
## A foot that carries him, and one that is on the ball, keep their place better; the leg that kicks is free. After PoseCarry.
## The foot itself does not change its speed beside the hip faster than a leg can throw it either.
## Numbers: data/config/animation.json (knee_*, foot_*).

var _bend: Array[float] = [-1.0, -1.0]
var _speed: Array[float] = [0.0, 0.0]
## Each ankle from its hip in the world (m), and how fast it went (m/s).
var _reach: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _goes: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _seen: int = 0
## The pictures so far; in which one each leg was put elsewhere (drawn), and where.
var _pictures: int = 0
var _put: Array[int] = [-9, -9]
var _drawn: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func reset() -> void:
	_bend.fill(-1.0)
	_seen = 0


## That leg has been put elsewhere after this (OneFootDown): the next movement begins from where it is drawn.
func drawn(skeleton: Skeleton3D, leg: Array, i: int, delta: float) -> void:
	var hip := skeleton.get_bone_global_pose(leg[0]).origin
	var knee := skeleton.get_bone_global_pose(leg[1]).origin
	var foot := skeleton.get_bone_global_pose(leg[2]).origin
	var reach := skeleton.global_basis * (foot - hip)
	var bend := (knee - hip).angle_to(foot - knee)
	if _put[i] == _pictures - 1:
		_goes[i] = (reach - _drawn[i]) / delta
		_speed[i] = (bend - _bend[i]) / delta
	_reach[i] = reach
	_drawn[i] = reach
	_bend[i] = bend
	_put[i] = _pictures


## `legs`: thigh, shin and foot bones of each leg. `keeps`: 0 the left foot, 1 the right one: its place matters now.
## `kicks`: the leg that kicks (0, 1, or -1).
func finish(delta: float, skeleton: Skeleton3D, legs: Array, hinges: Array[Vector3], keeps: Array[bool], kicks: int) -> void:
	if delta <= 0.0:
		return
	_pictures += 1
	_throw(delta, skeleton, legs, hinges, keeps, kicks)
	for i in range(legs.size()):
		var leg: Array = legs[i]
		var hip := skeleton.get_bone_global_pose(leg[0]).origin
		var knee := skeleton.get_bone_global_pose(leg[1]).origin
		var foot := skeleton.get_bone_global_pose(leg[2])
		var upper := hip.distance_to(knee)
		var lower := knee.distance_to(foot.origin)
		var bend := (knee - hip).angle_to(foot.origin - knee)
		if _bend[i] >= 0.0 and i != kicks:
			var most := deg_to_rad(_knee_change_kept if keeps[i] else _knee_change)
			var speed := clampf((bend - _bend[i]) / delta, _speed[i] - most, _speed[i] + most)
			var shown := clampf(_bend[i] + speed * delta, 0.0, deg_to_rad(150.0))
			if absf(shown - bend) > 0.01:
				var long := sqrt(upper * upper + lower * lower + 2.0 * upper * lower * cos(shown))
				foot.origin = hip + (foot.origin - hip).normalized() * long
				PoseCarry._stand(skeleton, leg, foot, hinges[i])
				bend = shown
		_speed[i] = (bend - _bend[i]) / delta if _bend[i] >= 0.0 else 0.0
		_bend[i] = bend


## A foot in the air (`keeps` false) comes where it is asked a little later rather than being thrown there.
func _throw(delta: float, skeleton: Skeleton3D, legs: Array, hinges: Array[Vector3], keeps: Array[bool], kicks: int) -> void:
	var to_world := skeleton.global_basis
	for i in range(legs.size()):
		var leg: Array = legs[i]
		var hip := skeleton.get_bone_global_pose(leg[0]).origin
		var foot := skeleton.get_bone_global_pose(leg[2])
		var reach := to_world * (foot.origin - hip)
		var goes := (reach - _reach[i]) / delta if _seen > 0 else Vector3.ZERO
		if _seen > 1 and i != kicks:
			var most := _foot_change_kept if keeps[i] else _foot_change
			var change := goes - _goes[i]
			if change.length() > most:
				goes = _goes[i] + change.limit_length(most)
				reach = _reach[i] + goes * delta
				foot.origin = hip + to_world.inverse() * reach
				PoseCarry._stand(skeleton, leg, foot, hinges[i])
				reach = to_world * (skeleton.get_bone_global_pose(leg[2]).origin - hip)
				goes = (reach - _reach[i]) / delta
		_goes[i] = goes
		_reach[i] = reach
	_seen = mini(_seen + 1, 2)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _foot_change: float = _n("foot_change", 9.0)
var _foot_change_kept: float = _n("foot_change_kept", 13.0)
var _knee_change: float = _n("knee_change", 1100.0)
var _knee_change_kept: float = _n("knee_change_kept", 1800.0)
