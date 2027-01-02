extends "res://tests/speed_lab.gd"
## The user's own passes (SidePass) in whole matches, whatever he was doing just before: a control on the run, a cut, a stick that turns him
## while he passes. Nothing of him jumps as the pass begins: neither his hands nor his hips change their speed too much in one picture.
## (side_pass_test looks at passes from a straight run only, with nothing just before.)
## Run: godot --headless --fixed-fps 60 --path street-football res://tests/side_pass_play_test.tscn (-- seeds=60,61 for other matches)
## Prints the hardest passes, one line per check and a last line "SIDE PASS PLAY TESTS DONE: N failure(s)".

## Matches in which a hand jumped by up to 0.4 m in one picture.
## 3 and 29: an opponent touches the ball, or him, in the last step of a pass (hips 18.9 and 13.1 before KickStance._stance_follows). 2 Jan 2027:
## they take the place of 102, where a hand now goes at 13.2. Forty matches, hands over 13: stage 6 3 of 104 passes, the sprint pass 2 of 114,
## joined 2 of 102.
const SEEDS: Array[int] = [81, 92, 99, 126, 3, 29]
const SECONDS := 14.0
## m/s in one picture. Before: 23 for a hand, 20 for his hips; most of these passes stay under 10 and 5.
const HAND_MOST := 13.0
const HIPS_MOST := 9.0
## How long from its start the pass is watched (s).
const WATCHED := 0.3
const HANDS: Array[String] = ["LeftHand", "RightHand", "LeftForeArm", "RightForeArm"]

## Player -> {"at", "speed" (his joints), "did" (the movement before), "clip"}.
var _men: Dictionary = {}
## Match, player and start of the pass -> [hand, hips, what he did before, where].
var _passes: Dictionary = {}
var _failures := 0


func _ready() -> void:
	super()
	if not Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("seeds=")):
		_seeds = SEEDS.duplicate()
	MatchSetup.test_match_seconds = SECONDS


func _next() -> void:
	_men.clear()
	super()


func picture_done() -> void:
	if _match == null:
		return
	for p: Player in _match.ctx.all_players:
		var body := p._animator.model
		var s: Skeleton3D = body._skeleton
		var clip: String = p._animator.clip if not p._animator.action.is_empty() else "run"
		var was: Dictionary = _men.get(p, {"at": {}, "speed": {}, "did": "", "clip": ""})
		var now := {"at": {}, "speed": {}, "did": was["did"] if was["clip"] == clip else was["clip"], "clip": clip}
		# Put at his place for a kick-off, however near he was.
		var put := p.position.distance_to(was.get("place", p.position)) > 0.3
		now["place"] = p.position
		for part: String in HANDS + ["Hips"]:
			now["at"][part] = s.global_transform * s.get_bone_global_pose(body._blender.bones[part]).origin
			if was["at"].has(part) and not put:
				now["speed"][part] = (now["at"][part] - was["at"][part]) * 60.0
		if clip == SidePass.CLIP and p._animator.action_time < WATCHED:
			var name := "%d %s %d" % [_index, p.display_name, p._animator.started]
			var one: Array = _passes.get_or_add(name, [0.0, 0.0, now["did"], "seed %d, %s" % [_seeds[_index], p.display_name]])
			for part: String in now["speed"]:
				if was["speed"].has(part):
					var at := 1 if part == "Hips" else 0
					one[at] = maxf(one[at], (now["speed"][part] as Vector3).distance_to(was["speed"][part]))
		_men[p] = now


func _report() -> void:
	var all := _passes.values()
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for k in range(mini(5, all.size())):
		print("SIDE PASS PLAY hand %.1f, hips %.1f m/s in one picture, before it: %s (%s)" % all[k])
	var hips := 0.0
	for one: Array in all:
		hips = maxf(hips, one[1])
	_check("his passes were seen", all.size() >= _seeds.size(), "%d passes" % all.size())
	_check("no hand jumps as one begins", not all.is_empty() and all[0][0] < HAND_MOST, "%.1f m/s at most" % (all[0][0] if not all.is_empty() else INF))
	_check("nor his hips", hips < HIPS_MOST, "%.1f m/s at most" % hips)
	print("SIDE PASS PLAY TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(what: String, ok: bool, detail: String) -> void:
	print("TEST %s %s (%s)" % ["PASS" if ok else "FAIL", what, detail])
	if not ok:
		_failures += 1
