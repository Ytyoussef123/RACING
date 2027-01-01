class_name ArmLimits
extends RefCounted
## What no arm does: how far the upper arm, the elbow and the wrist go (JointLimits).

static var _numbers: Dictionary = {}


func _arm(j: JointLimits, i: int) -> void:
	var arm: Array = j._arms[i]
	# An arm goes behind the plane of his shoulders only so far.
	var hangs := j._own(arm[0]) * (JointLimits.RIGHT if i == 0 else -JointLimits.RIGHT)
	var chest := j._turn(j._s.get_bone_parent(arm[0])) * (j._above[arm[0]] as Quaternion).inverse()
	var trunk := j._turn(j._s.get_bone_parent(j._s.get_bone_parent(arm[0]))) * j._trunk_rest
	var points := trunk.inverse() * (chest * hangs)
	var behind := asin(clampf(-points.z, -1.0, 1.0))
	var may := JointLimits._soft(behind, j._limit_arm_behind)
	if behind > 0.0 and absf(behind - may) > 0.001:
		var side_way := Vector3(points.x, points.y, 0.0).normalized()
		var to := trunk * (side_way * cos(may) + Vector3.FORWARD * sin(may))
		j._give(arm[0], Quaternion((chest * hangs).normalized(), to.normalized()) * j._turn(arm[0]), j._turn(j._s.get_bone_parent(arm[0])))
	# Nor across his chest: further, the shoulder of the shirt stands up in a corner.
	var out := JointLimits.RIGHT if i == 0 else -JointLimits.RIGHT
	points = trunk.inverse() * (j._turn(arm[0]) * (j._rest[arm[0]] as Quaternion).inverse() * out)
	var across := asin(clampf(-points.dot(out), -1.0, 1.0))
	may = JointLimits._soft(across, j._limit_arm_across)
	if across > 0.0 and absf(across - may) > 0.001:
		var ahead_way := points.slide(JointLimits.RIGHT).normalized()
		var to := trunk * (ahead_way * cos(may) - out * sin(may))
		j._give(arm[0], Quaternion((trunk * points).normalized(), to.normalized()) * j._turn(arm[0]), j._turn(j._s.get_bone_parent(arm[0])))
	var at := j._s.get_bone_global_pose(arm[0]).origin
	var elbow := j._s.get_bone_global_pose(arm[1]).origin
	var upper := j._turn(arm[0]) * (j._rest[arm[0]] as Quaternion).inverse()
	var fore := j._turn(arm[1])
	var long := (elbow - at).normalized()
	var lower := fore * (j._rest[arm[1]] as Quaternion).inverse() * (JointLimits.RIGHT if i == 0 else -JointLimits.RIGHT)
	var fold := lower.slide(long)
	var ahead := (upper * JointLimits.AHEAD).slide(long).normalized()
	if fold.length() > 0.1:
		# Bent the wrong way: the upper arm rolls until the elbow is behind the fold.
		var off := ahead.signed_angle_to(fold.normalized(), long)
		var most := j._limit_elbow_side
		var by := (off - clampf(off, -most, most)) * smoothstep(0.1, 0.35, fold.length())
		if absf(by) > 0.0001:
			var above := j._turn(j._s.get_bone_parent(arm[0]))
			var turned := Quaternion(long, by) * upper * (j._rest[arm[0]] as Quaternion)
			j._give(arm[0], turned, above)
			j._give(arm[1], fore, turned)
	# Folded until the forearm meets the upper arm, no further: the sleeve came through it.
	var folds := long.angle_to(lower)
	var free := j._limit_elbow_free
	var over := maxf(0.0, folds - free)
	if over > 0.001:
		var room := j._limit_elbow_fold - free
		var back := over - room * (1.0 - exp(-over / room))
		var axis := lower.cross(long).normalized()
		j._give(arm[1], Quaternion(axis, back) * j._turn(arm[1]), j._turn(arm[0]))
	if int(arm[2]) >= 0:
		# A palm turns with the whole forearm, not at the wrist: the forearm rolls with it for its share.
		var around := JointLimits._twist(j._own(arm[2]), JointLimits.RIGHT)
		var shared := around - JointLimits._soft(around * _limit_wrist_share, j._limit_wrist_own)
		if absf(shared) > 0.001:
			var by := Quaternion(JointLimits.RIGHT, shared)
			var own_fore := j._own(arm[1])
			var own_hand := j._own(arm[2])
			j._put(arm[1], own_fore * by)
			j._put(arm[2], by.inverse() * own_hand)
		var hand := JointLimits._angle(j._own(arm[2]))
		var bend := Vector3(0.0, hand.y, hand.z)
		var most := j._limit_wrist
		var twist := JointLimits._soft(hand.x, j._limit_wrist_turn)
		if bend.length() > most * 0.7 or absf(twist - hand.x) > 0.0001:
			if bend.length() > 0.001:
				bend *= JointLimits._soft(bend.length(), most) / bend.length()
			j._put(arm[2], JointLimits._quat(Vector3(twist, bend.y, bend.z)))


## A turn from the standing body held within what a neck does (radians each way: down and up, left and right, to a shoulder).
func _held(turn: Quaternion, down: float, left: float, side: float) -> Quaternion:
	var v := JointLimits._angle(turn)
	return JointLimits._quat(Vector3(JointLimits._soft(v.x, down), JointLimits._soft(v.y, left), JointLimits._soft(v.z, side)))


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return float(_numbers.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _limit_wrist_share: float = _n("limit_wrist_share", 0.35)
