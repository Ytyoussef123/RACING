extends "res://tests/move_film.gd"
## Headless check that nothing on a body changes its speed at once: plays runs, touches, passes, crosses and turns of
## the motion lab, reads every bone 60 times a second, and compares the largest changes with the limits below. The limits
## are a little over what the movements do now; a movement joined badly goes far beyond (before 2026-12-27: 18 to 40).
## 2026-12-28, calmer speeds: over 16 moments of the stride of every situation the knees are as smooth as before
## (1342 degrees/s on average, 1376 before; at worst 2962, 3505 before); two limits were raised a little.
## tools/motion_lab/joints.py says more about one situation. Prints "SMOOTH TESTS DONE: N failure(s)".

## Situation: most a foot or a knee may change its speed beside the hips in one picture (m/s), most a knee may
## change how fast it bends (degrees/s in one picture).
const LIMITS := {
	"walk": [8.0, 1000.0], "run": [9.0, 1300.0], "sprint": [11.0, 1700.0], "start_stop": [14.0, 2500.0],
	"pass": [13.0, 2600.0], "pass_run": [14.0, 2100.0], "pass_long_run": [16.0, 2800.0], "cross_run": [15.0, 2200.0],
	"cross_run_right": [15.0, 2200.0], "cut_defender": [16.0, 2700.0], "dribble_weave": [18.0, 2500.0],
	"dribble": [19.0, 2900.0], "feint": [16.0, 2300.0], "turn": [16.0, 3300.0], "turn_back_run": [16.0, 2700.0],
}
## A head turns no faster than this (degrees/s) in them (a body that turns back turns at 720), a knee never folds the wrong way.
const HEAD_MOST := 850.0
## With the ball somebody carries him: most pictures in a row with both feet more than 4 cm off the ground (a plain run
## has 9). Before 2026-12-27: 22 dribbling, 20 in a weave, 29 before a defender.
const AIR_MOST := {"run": 13, "dribble": 18, "dribble_weave": 20, "cut_defender": 22, "turn": 18}
## A foot is on the ground with its ball (the joint) under this (m).
const ON_GROUND := 0.07

## The middle of a ball in his hands is no farther than this from the nearer wrist (m): the ball as it is drawn (0.132) and
## the thickness of a palm on its skin, the palm 0.08 past the wrist; a low throw lets it roll off his fingers past his leg.
const HELD_MOST := 0.26

var _failures := 0


func _ready() -> void:
	_opt["dump"] = "none"
	_opt["body"] = "man_2"
	for name: String in LIMITS:
		_check(name, await _film(name))
	# The same turns begun at other moments of his stride: the knees never snap.
	for name: String in ["cut_defender", "turn_back_run", "turn"]:
		for wait in [6, 15, 21]:
			_opt["wait"] = str(wait)
			_check_knees("%s_later_%d" % [name, wait], await _film(name))
	_opt["wait"] = "0"
	for name: String in ["keeper_throw", "keeper_throw_low", "keeper_kick"]:
		_check_held(name, await _film(name))
	print("SMOOTH TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## The ball a keeper holds stays on his hands until it leaves them: with the one that throws it, or falling to his foot
## (2026-12-27: it stayed at his waist and ran after the hand, up to 45 cm away).
func _check_held(name: String, record: Dictionary) -> void:
	var bones: Array = record["bones"]
	var frames: Array = record["frames"]
	var most := 0.0
	var held := 0
	for i in range(30, frames.size()):
		var at: Array = record["ball"][i]
		var before: Array = record["ball"][i - 1]
		if int(record["held"][i]) == 0:
			break
		# The hand opens at the last picture before the ball leaves it (or falls to his foot).
		if int(record["held"][i + 1]) == 0:
			break
		if str(record["action"][i]).begins_with("kick") and (float(at[1]) < float(before[1]) - 0.0001 or float(record["ball"][i + 1][1]) < float(at[1]) - 0.0001):
			break
		held += 1
		var ball := Vector3(at[0], at[1], at[2])
		most = maxf(most, minf(ball.distance_to(_at_bone(frames[i], bones.find("LeftHand"))), ball.distance_to(_at_bone(frames[i], bones.find("RightHand")))))
	print("SMOOTH %s: ball at most %.0f cm from a wrist, held %d pictures" % [name, most * 100.0, held])
	_test(name + "_ball_in_hand", held > 10 and most < HELD_MOST)


func _check_knees(name: String, record: Dictionary) -> void:
	var bones: Array = record["bones"]
	var most := 0.0
	var where := ""
	for side: String in ["Left", "Right"]:
		var bends: Array[float] = []
		for frame: Array in record["frames"]:
			var knee := _at_bone(frame, bones.find(side + "Leg"))
			bends.append(rad_to_deg((knee - _at_bone(frame, bones.find(side + "UpLeg"))).angle_to(_at_bone(frame, bones.find(side + "Foot")) - knee)))
		for i in range(2, bends.size()):
			if absf(bends[i] - 2.0 * bends[i - 1] + bends[i - 2]) * 60.0 > most:
				most = absf(bends[i] - 2.0 * bends[i - 1] + bends[i - 2]) * 60.0
				where = "%s, picture %d" % [side, i]
	print("SMOOTH %s: knee %.0f degrees/s (%s)" % [name, most, where])
	_test(name + "_knees_flow", most < 3000.0)


func _check(name: String, record: Dictionary) -> void:
	var bones: Array = record["bones"]
	var frames: Array = record["frames"]
	var hips := bones.find("Hips")
	var jolt := 0.0
	var snap := 0.0
	var wrong := 0
	for side: String in ["Left", "Right"]:
		var thigh := bones.find(side + "UpLeg")
		var knee := bones.find(side + "Leg")
		var foot := bones.find(side + "Foot")
		for part: int in [knee, foot]:
			var before := Vector3.INF
			for i in range(1, frames.size()):
				var speed := ((_at_bone(frames[i], part) - _at_bone(frames[i], hips)) - (_at_bone(frames[i - 1], part) - _at_bone(frames[i - 1], hips))) * 60.0
				if before != Vector3.INF:
					jolt = maxf(jolt, speed.distance_to(before))
				before = speed
		var last := INF
		var last_speed := INF
		for frame: Array in frames:
			var down := _at_bone(frame, knee) - _at_bone(frame, thigh)
			var on := _at_bone(frame, foot) - _at_bone(frame, knee)
			var bend := rad_to_deg(down.angle_to(on))
			if bend > 8.0 and down.cross(on).dot(_left_of(frame, hips)) < -0.02:
				wrong += 1
			if last != INF:
				var bend_speed := (bend - last) * 60.0
				if last_speed != INF:
					snap = maxf(snap, absf(bend_speed - last_speed))
				last_speed = bend_speed
			last = bend
	var turn := 0.0
	var head := bones.find("Head")
	for i in range(1, frames.size()):
		turn = maxf(turn, rad_to_deg(_turn_of(frames[i], head).angle_to(_turn_of(frames[i - 1], head))) * 60.0)
	print("SMOOTH %s: jolt %.1f m/s, knee %.0f degrees/s, head %.0f degrees/s, knee the wrong way %d" % [name, jolt, snap, turn, wrong])
	_test(name + "_no_jolt", jolt < LIMITS[name][0])
	_test(name + "_knees_flow", snap < LIMITS[name][1])
	_test(name + "_head_turns_like_a_person", turn < HEAD_MOST)
	_test(name + "_knees_fold_one_way", wrong == 0)
	if AIR_MOST.has(name):
		var air := _longest_air(frames, bones.find("LeftToeBase"), bones.find("RightToeBase"))
		print("SMOOTH %s: both feet in the air for %d pictures at most" % [name, air])
		_test(name + "_a_foot_carries_him", air <= AIR_MOST[name])


func _longest_air(frames: Array, left: int, right: int) -> int:
	var most := 0
	var now := 0
	for frame: Array in frames:
		now = now + 1 if minf(_at_bone(frame, left).y, _at_bone(frame, right).y) > ON_GROUND else 0
		most = maxi(most, now)
	return most


func _at_bone(frame: Array, bone: int) -> Vector3:
	return Vector3(frame[bone * 7], frame[bone * 7 + 1], frame[bone * 7 + 2])


func _turn_of(frame: Array, bone: int) -> Quaternion:
	return Quaternion(frame[bone * 7 + 3], frame[bone * 7 + 4], frame[bone * 7 + 5], frame[bone * 7 + 6]).normalized()


## The left of his hips (the axis his knees turn around).
func _left_of(frame: Array, hips: int) -> Vector3:
	return _turn_of(frame, hips) * Vector3.RIGHT


func _test(label: String, good: bool) -> void:
	_failures += 0 if good else 1
	print("TEST %s %s" % ["PASS" if good else "FAIL", label])
