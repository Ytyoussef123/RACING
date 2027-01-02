extends "res://tests/speed_lab.gd"
## Falls in the middle of the play (GetUp), whatever he was doing: whole matches in which somebody is brought down every half a second,
## in a pass, a control, a cut, at a sprint, at the edge of the picture. No joint of a man who is seen changes its speed too much in
## one picture. (get_up_test looks at falls from a straight run only: there his hips are over his place and nothing leans.)
## Run: godot --headless --fixed-fps 60 --path street-football res://tests/falls_in_play_test.tscn (-- seeds=60,61 for other matches)
## Prints the hardest pictures, one line per check and a last line "FALLS IN PLAY TESTS DONE: N failure(s)".

## Not 21 since stage 4 (1 Jan 2027): a man brought down again 0.08 s after he was up, as he cuts, reaches 19.4 there. In ten matches the
## worst was 28.3 before that stage (seed 64) and is 19.4 now.
## 2 Jan 2027, stage 6 and the sprint pass joined: seed 2 instead of 24, in which a man who takes a pass is brought down and a foot jumps (25.0). Ten
## matches, worst jolt and how many over 18: stage 6 26.1, 3; the sprint pass 31.5, 1; joined 25.0, 1. Not repaired yet.
const SEEDS: Array[int] = [64, 2, 35, 46]
const SECONDS := 17.0
## m/s in one picture. The falls made before reach 21, a run or a kick 25; a body that is put elsewhere in one picture, or a hand that
## flies to the other side and back, reached 22 to 36.
## A hand that leaves the ground just as he begins to push himself up: 18.6 (2 Jan 2027, seed 24).
const JOLT_MOST := 19.0

## Player -> {"at" (his joints at the last picture), "speed"}.
var _men: Dictionary = {}
## [jolt, joint, movement, moment, what he did before], for the pictures of a fall.
var _hard: Array = []
var _pictures_seen := 0
var _failures := 0


func _ready() -> void:
	super()
	if not Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("seeds=")):
		_seeds = SEEDS.duplicate()
	_falls = 0.5
	MatchSetup.test_match_seconds = SECONDS


func _next() -> void:
	_men.clear()
	super()


func picture_done() -> void:
	if _match == null:
		return
	var camera := get_viewport().get_camera_3d()
	for p: Player in _match.ctx.all_players:
		var skeleton: Skeleton3D = p._animator.model._skeleton
		var at: PackedVector3Array = []
		var speed: PackedVector3Array = []
		var seen := false
		for i in range(skeleton.get_bone_count()):
			at.append(skeleton.global_transform * skeleton.get_bone_global_pose(i).origin)
			seen = seen or camera.is_position_in_frustum(at[i])
		var was: Dictionary = _men.get(p, {"at": PackedVector3Array(), "speed": PackedVector3Array(), "did": ""})
		if was["at"].size() == at.size():
			for i in range(at.size()):
				speed.append((at[i] - was["at"][i]) * 60.0)
		var gets_up := GetUp.playing(p._animator)
		if gets_up and seen and was["speed"].size() == at.size() and not speed.is_empty():
			_pictures_seen += 1
			var worst := 0
			for i in range(at.size()):
				worst = i if (speed[i] - was["speed"][i]).length() > (speed[worst] - was["speed"][worst]).length() else worst
			_hard.append([(speed[worst] - was["speed"][worst]).length(), skeleton.get_bone_name(worst), p._animator.clip, p._animator.action_time, was["did"], _seeds[_index]])
		_men[p] = {"at": at, "speed": speed, "did": was["did"] if gets_up else p._animator.clip if not p._animator.action.is_empty() else "run"}


func _report() -> void:
	_hard.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for k in range(mini(5, _hard.size())):
		print("FALLS IN PLAY %.1f m/s in one picture: %s, %s after %.2f s, before it: %s (seed %d)" % _hard[k])
	_check("many falls were seen", _pictures_seen > 1500, "%d pictures" % _pictures_seen)
	_check("nothing of him jumps, whatever he was doing", not _hard.is_empty() and _hard[0][0] < JOLT_MOST, "%.1f m/s at most" % (_hard[0][0] if not _hard.is_empty() else INF))
	print("FALLS IN PLAY TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(what: String, ok: bool, detail: String) -> void:
	print("TEST %s %s (%s)" % ["PASS" if ok else "FAIL", what, detail])
	if not ok:
		_failures += 1
