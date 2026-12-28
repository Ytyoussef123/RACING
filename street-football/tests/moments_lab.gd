extends "res://tests/smooth_test.gd"
## The measures of smooth_test for the same situation begun at 20 moments of his stride, not one: a single moment can
## be lucky or unlucky. Tool, not in CI:
##   godot --headless --path . res://tests/moments_lab.tscn -- what=turn,turn_back_run
## Prints "MOMENTS <situation> jolt middle / 90 % / worst, knee ..., head ...".

const MOMENTS := 20


func _ready() -> void:
	_opt["dump"] = "none"
	_opt["body"] = "man_2"
	for name: String in str(_opt.get("what", "turn,turn_back_run,cut_defender,dribble_weave")).split(","):
		var all := [[], [], []]
		for wait in range(MOMENTS):
			_opt["wait"] = str(wait)
			var one := _measure(await _film(name))
			for k in range(3):
				all[k].append(one[k])
		var text := []
		for k in range(3):
			all[k].sort()
			text.append("%s %.0f / %.0f / %.0f" % [["jolt m/s", "knee deg/s", "head deg/s"][k], all[k][MOMENTS / 2], all[k][MOMENTS * 9 / 10], all[k][-1]])
		print("MOMENTS %s: %s" % [name, ", ".join(text)])
	get_tree().quit()


## [largest change of speed of a foot or a knee beside the hips (m/s in one picture), of a knee's bend, of the head's turn].
func _measure(record: Dictionary) -> Array:
	var bones: Array = record["bones"]
	var frames: Array = record["frames"]
	var hips := bones.find("Hips")
	var jolt := 0.0
	var snap := 0.0
	for side: String in ["Left", "Right"]:
		var thigh := bones.find(side + "UpLeg")
		var knee := bones.find(side + "Leg")
		var foot := bones.find(side + "Foot")
		for part: int in [knee, foot]:
			for i in range(2, frames.size()):
				var now := _at_bone(frames[i], part) - _at_bone(frames[i], hips)
				var before := _at_bone(frames[i - 1], part) - _at_bone(frames[i - 1], hips)
				var first := _at_bone(frames[i - 2], part) - _at_bone(frames[i - 2], hips)
				jolt = maxf(jolt, (now - before * 2.0 + first).length() * 60.0)
		var bends := frames.map(func(frame: Array) -> float: return rad_to_deg((_at_bone(frame, knee) - _at_bone(frame, thigh)).angle_to(_at_bone(frame, foot) - _at_bone(frame, knee))))
		for i in range(2, bends.size()):
			snap = maxf(snap, absf(bends[i] - bends[i - 1] * 2.0 + bends[i - 2]) * 60.0)
	var turn := 0.0
	var head := bones.find("Head")
	for i in range(1, frames.size()):
		turn = maxf(turn, rad_to_deg(_turn_of(frames[i], head).angle_to(_turn_of(frames[i - 1], head))) * 60.0)
	return [jolt, snap, turn]
