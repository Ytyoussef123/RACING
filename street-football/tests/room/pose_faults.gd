class_name PoseFaults
extends RefCounted
## What is not good enough in a take of the test room (RoomTape): measured the same way for every movement, with one limit for each thing.
## Each fault: {"kind", "much" (how much, in its own unit), "limit", "at" (the picture)}.

const DT := RoomTape.DT
## Kind -> the limit, and its unit. A picture is 1/60 s.
##   jolt_*   the speed of that part changes by this much in one picture, seen from his hips (the hips: in the world), m/s
##   slides   a foot that stands goes this far along the ground (m)
##   sinks    a sole goes this deep into the ground (m)
##   folds    a knee bends this much (degrees); forward: his trunk leans this far to the front over six pictures (degrees)
##   through  his ankles come this near to each other (m)
##   floats   no foot on the ground for this long (s)
##   falls    he stands still with his weight this far outside his feet for a third of a second (m)
##   tips     on his feet, his balance point (his weight and what pulls it: a start, a turn, a stop) is this far outside them for 0.15 s (m)
##   misses   when he kicks, the ball is this far from his foot (m)
const LIMITS := {"jolt_foot": 8.0, "jolt_hand": 6.0, "jolt_head": 2.0, "jolt_hips": 1.5, "slides": 0.05, "sinks": 0.03, "folds": 150.0, "forward": 28.0,
	"through": 0.07, "floats": 0.34, "falls": 0.15, "tips": 0.25, "misses": 0.16}
## Lying or falling he may do what a man on his feet may not.
const LOW := ["fall", "tackle", "dive", "tackled", "stumble", "celebrate", "scoop", "warm", "get"]
const FROM := 3


static func of(tape: RoomTape) -> Array[Dictionary]:
	var worst := worst_of(tape)
	var faults: Array[Dictionary] = []
	for kind: String in LIMITS:
		var much: float = worst[kind][0]
		if much < float(LIMITS[kind]) if kind == "through" else much > float(LIMITS[kind]):
			faults.append({"kind": kind, "much": snappedf(much, 0.001), "limit": LIMITS[kind], "at": worst[kind][1]})
	return faults


## Kind -> [the worst of it, the picture], a fault or not.
static func worst_of(tape: RoomTape) -> Dictionary:
	var worst := {}
	for kind: String in LIMITS:
		worst[kind] = [INF if kind == "through" else 0.0, 0]
	_jolts(tape, worst)
	_feet(tape, worst)
	_poses(tape, worst)
	_kicks(tape, worst)
	return worst


static func _note(worst: Dictionary, kind: String, much: float, at: int) -> void:
	if much < worst[kind][0] if kind == "through" else much > worst[kind][0]:
		worst[kind] = [much, at]


static func _joint(tape: RoomTape, i: int, name: String) -> Vector3:
	return tape.facts[i]["joints"][RoomTape.JOINTS.find(name)]


static func _jolts(tape: RoomTape, worst: Dictionary) -> void:
	for part: Array in [["LeftFoot", "jolt_foot"], ["RightFoot", "jolt_foot"], ["LeftHand", "jolt_hand"], ["RightHand", "jolt_hand"], ["Head", "jolt_head"], ["Hips", "jolt_hips"]]:
		var k := RoomTape.JOINTS.find(part[0])
		for i in range(FROM, tape.size() - 1):
			var goes: Array[Vector3] = []
			for j in range(i - 1, i + 2):
				var joints: Array = tape.facts[j]["joints"]
				goes.append((joints[k] as Vector3) - (joints[0] if k != 0 else Vector3.ZERO))
			var change := (goes[2] - goes[1] * 2.0 + goes[0]).length() / DT
			if str(part[1]) == "jolt_foot" and _strikes(tape, i):
				# The foot that hits the ball or the ground is stopped by it.
				continue
			_note(worst, part[1], change, i)


static func _strikes(tape: RoomTape, i: int) -> bool:
	for j in range(maxi(1, i - 1), mini(tape.size(), i + 2)):
		var was: Vector3 = tape.facts[j - 1]["ball_goes"]
		if was.distance_to(tape.facts[j]["ball_goes"]) > 4.0:
			return true
	return false


static func _feet(tape: RoomTape, worst: Dictionary) -> void:
	var air := 0
	# What a foot had slid already while he was lying or falling.
	var before: Array[float] = [0.0, 0.0]
	for i in range(FROM, tape.size()):
		var down := false
		for foot in range(2):
			var mark: Dictionary = tape.feet[i][foot]
			down = down or mark["state"] != SoleMarks.AIR
			if _is_low(tape, i) or mark["state"] == SoleMarks.AIR:
				before[foot] = float(mark["drift"])
			_note(worst, "slides", float(mark["drift"]) - before[foot], i)
			for at: Vector3 in tape.facts[i]["soles"][foot]:
				_note(worst, "sinks", tape.floor_at - at.y, i)
		air = 0 if down or _is_low(tape, i) else air + 1
		_note(worst, "floats", air * DT, i)


static func _is_low(tape: RoomTape, i: int) -> bool:
	var act := str(tape.facts[i]["act"])
	return LOW.any(func(start: String) -> bool: return act.begins_with(start)) or str(tape.facts[i]["move"]) == "down"


static func _poses(tape: RoomTape, worst: Dictionary) -> void:
	var out := 0
	var leans: Array[float] = []
	var tips: Array[float] = []
	for i in range(FROM, tape.size()):
		for side: String in ["Left", "Right"]:
			var knee := _joint(tape, i, side + "Leg")
			_note(worst, "folds", 180.0 - rad_to_deg((_joint(tape, i, side + "UpLeg") - knee).angle_to(_joint(tape, i, side + "Foot") - knee)), i)
		if _is_low(tape, i):
			leans.clear()
			tips.clear()
			out = 0
			continue
		_note(worst, "through", _joint(tape, i, "LeftFoot").distance_to(_joint(tape, i, "RightFoot")), i)
		var trunk := _joint(tape, i, "Neck") - _joint(tape, i, "Hips")
		leans.append(rad_to_deg(atan2(trunk.dot(tape.facts[i]["facing"]), trunk.y)))
		if leans.size() > 6:
			leans.pop_front()
			_note(worst, "forward", leans.min(), i)
		if tape.tips(i) != INF:
			tips.append(tape.tips(i))
			if tips.size() > 9:
				tips.pop_front()
				_note(worst, "tips", tips.min(), i)
		var still := (tape.facts[i]["speed"] as Vector3).length() < 0.3 and str(tape.facts[i]["act"]).is_empty()
		out = out + 1 if still and tape.outside(i) > float(LIMITS["falls"]) else 0
		if out >= 20:
			_note(worst, "falls", minf(1.0, tape.outside(i)), i)


## The ball leaves his foot, not the air beside it.
static func _kicks(tape: RoomTape, worst: Dictionary) -> void:
	for i in range(FROM, tape.size() - 1):
		var goes: Vector3 = tape.facts[i]["ball_goes"]
		if goes.distance_to(tape.facts[i - 1]["ball_goes"]) < 4.0 or goes.length() < 4.0 or not str(tape.facts[i]["hit"]).is_empty() or str(tape.facts[i]["act"]).is_empty():
			continue
		var near := INF
		var ball: Vector3 = tape.facts[i - 1]["drawn"]
		for side: String in ["Left", "Right"]:
			for j in [i - 1, i]:
				near = minf(near, Geometry3D.get_closest_point_to_segment(ball, _joint(tape, j, side + "Foot"), _joint(tape, j, side + "ToeBase")).distance_to(ball))
		if near < 1.2:
			_note(worst, "misses", near - tape.ball.physics.radius, i)
