class_name KneeEase
extends RefCounted
## The last word on the knees (look only): no knee changes its speed in one picture faster than a person's can.
## A leg almost straight folds a lot for a few centimeters (12 cm are 50 degrees), so a foot that leaves the
## ground or changes its goal would snap it. The ankle stays on its line from the hip and comes a little later.
## A foot that carries him, and one that is on the ball, keep their place better; the leg that kicks is free. After PoseCarry.
## Numbers: data/config/animation.json (knee_*).

var _bend: Array[float] = [-1.0, -1.0]
var _speed: Array[float] = [0.0, 0.0]


func reset() -> void:
	_bend.fill(-1.0)


## `legs`: thigh, shin and foot bones of each leg. `keeps`: 0 the left foot, 1 the right one: its place matters now.
## `kicks`: the leg that kicks (0, 1, or -1).
func finish(delta: float, skeleton: Skeleton3D, legs: Array, hinges: Array[Vector3], keeps: Array[bool], kicks: int) -> void:
	if delta <= 0.0:
		return
	for i in range(legs.size()):
		var leg: Array = legs[i]
		var hip := skeleton.get_bone_global_pose(leg[0]).origin
		var knee := skeleton.get_bone_global_pose(leg[1]).origin
		var foot := skeleton.get_bone_global_pose(leg[2])
		var upper := hip.distance_to(knee)
		var lower := knee.distance_to(foot.origin)
		var bend := (knee - hip).angle_to(foot.origin - knee)
		if _bend[i] >= 0.0 and i != kicks:
			var most := deg_to_rad(_n("knee_change_kept", 1800.0) if keeps[i] else _n("knee_change", 1100.0))
			var speed := clampf((bend - _bend[i]) / delta, _speed[i] - most, _speed[i] + most)
			var shown := clampf(_bend[i] + speed * delta, 0.0, deg_to_rad(150.0))
			if absf(shown - bend) > 0.01:
				var long := sqrt(upper * upper + lower * lower + 2.0 * upper * lower * cos(shown))
				foot.origin = hip + (foot.origin - hip).normalized() * long
				PoseCarry._stand(skeleton, leg, foot, hinges[i])
				bend = shown
		_speed[i] = (bend - _bend[i]) / delta if _bend[i] >= 0.0 else 0.0
		_bend[i] = bend


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
