extends "res://tests/test_room.gd"
## Headless check of the ball at his feet (stage 5 of the action plan): the same situation always gets the same touch, with a foot and a part of
## the shoe that suit it; the sole, the toe poke, the small taps, left and right in a tight place, both cuts, stop and go, the ball protected.
##   godot --headless --path . res://tests/touch_test.tscn [-- part=1/2]
## Prints "TOUCH TESTS DONE: N failure(s)".

## Of a hundred touches of a stick that goes here and there (touch_lab), how many must make sense, by the way the ball is sent (before stage 5:
## straight 97, across 44, back 29).
const SENSE := {"straight": [0.0, 25.0, 88.0], "across": [60.0, 120.0, 72.0], "back": [120.0, 181.0, 58.0]}
## Of a hundred touches going on with a defender at his side, with the far foot (before: 46).
const FAR_FOOT := 56.0
## The picture (after the 30 before it is kept) in which BallCases lets go of the stick, pushes it again, turns.
const LETS_GO := 70
const GOES_AGAIN := 89
const TURNS_AT := 70

var _failures := 0
var _lab: Node


func _ready() -> void:
	_list = BallCases.balls()
	_list.merge(SweepCases.sweep())
	_opt["body"] = "man_0"
	_opt["foot"] = "right"
	_opt["part"] = "0"
	set_process(false)
	_read_options()
	var only := int(str(_opt["part"]).get_slice("/", 0))
	_lab = preload("res://tests/touch_lab.gd").new()
	add_child(_lab)
	var all: Array[Callable] = [_same_again, _suits, _far_foot, _outside_keeps_his_speed, _sole, _passes_from_the_sole, _taps, _left_right, _pokes, _cuts, _stop_and_go, _protects]
	for k in range(all.size()):
		if only == 0 or k % int(str(_opt["part"]).get_slice("/", 1)) == only - 1:
			all[k].call()
	print("TOUCH TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test(what: String, good: bool) -> void:
	_failures += 0 if good else 1
	print("TEST %s %s" % ["PASS" if good else "FAIL", what])


## Plays a situation by the code of the game. One dictionary a picture: where he and the ball are, how fast, what his feet do; "touch": the ball has
## just been played, seen from the shoe that did it (touch_lab).
func _play_it(name: String, pictures: int = 0) -> Array[Dictionary]:
	_opt["who"] = SweepCases.about_sweep(name)
	var setup := _prepare(name)
	_ball.set_process(false)
	var a := _filmed._animator
	var ball := _ball.physics
	var out: Array[Dictionary] = []
	var legs: Array = _lab._legs(_filmed)
	for i in range(int(setup.get("skip", 0)) + (pictures if pictures > 0 else int(setup["frames"]))):
		var was := Steering.flat(ball.velocity)
		var at := ball.position
		var played := a.touch_time >= 0.0
		_step(setup["play"], i)
		var one := {"he": Steering.flat(_filmed.position), "goes": Steering.flat(_filmed.motion.velocity), "facing": _filmed.motion.facing, "ball": Steering.flat(ball.position),
			"rolls": Steering.flat(ball.velocity), "has": _ctx.possession.holder == _filmed, "foot": a.touch_side, "part": a._touches.part, "sole": a.sole_time >= 0.0,
			"poke": _filmed.handling.dribbling._pokes.left > 0.0, "down": a.model.limbs.foot_down.duplicate(), "touch": {}}
		if (one["rolls"] as Vector3).distance_to(was) > 0.45 and (played or a.touch_time >= 0.0):
			one["touch"] = _lab._look(_filmed, legs, at, was, one["rolls"], null)
		for p: Player in _cast.values():
			if p != _filmed:
				one["man"] = Steering.flat(p.position)
		legs = _lab._legs(_filmed)
		out.append(one)
	return out


func _touches(all: Array[Dictionary], from: int = 0) -> Array[Dictionary]:
	return all.slice(from).filter(func(one: Dictionary) -> bool: return not (one["touch"] as Dictionary).is_empty())


func _same_again() -> void:
	var feet: Array[Vector3] = [Vector3(-0.1, 0.0, 0.1), Vector3(0.1, 0.0, -0.3)]
	var carries: Array[float] = [1.0, 0.0]
	var seen := {}
	for k in range(3):
		var one := TouchChoice.new()
		for way in range(-180, 180, 30):
			one.choose(Vector3(0.05, 0.0, 0.5), Vector3.BACK.rotated(Vector3.UP, deg_to_rad(way)), Vector3.BACK, feet, carries, 0.15, 1.0)
			seen["%d %d %s" % [way, one.foot, one.part]] = true
	_test("the same situation gets the same touch", seen.size() == 12)


func _trials(how: Dictionary) -> Array[Dictionary]:
	_lab._opt.merge({"trials": "16", "seed": "3", "calm": "", "man": "man_0", "foot": "right", "rival": ""}, true)
	_lab._opt.merge(how, true)
	_lab._rng.seed = 3
	_lab.touches.clear()
	for t in range(16):
		_lab._trial()
	return _lab.touches


func _suits() -> void:
	for calm in ["1", ""]:
		var all := _trials({"calm": calm})
		for way: String in SENSE:
			var some := all.filter(func(t: Dictionary) -> bool: return absf(t["turns"]) >= SENSE[way][0] and absf(t["turns"]) < SENSE[way][1])
			var share := 100.0 * some.filter(func(t: Dictionary) -> bool: return t["sense"]).size() / maxf(1.0, some.size())
			_test("%s, %s: %.0f of 100 touches make sense (%d)" % ["calm" if calm == "1" else "running", way, share, some.size()], share >= SENSE[way][2])


func _far_foot() -> void:
	var all := _trials({"rival": "1", "calm": "1"}).duplicate()
	all.append_array(_trials({"rival": "1"}))
	var beside := all.filter(func(t: Dictionary) -> bool: return absf(t["rival"]) > 0.5 and absf(t["turns"]) < 60.0)
	var share := 100.0 * beside.filter(func(t: Dictionary) -> bool: return t["rival"] < 0.0).size() / maxf(1.0, beside.size())
	_test("a defender at his side: %.0f of 100 touches with the far foot (%d)" % [share, beside.size()], share >= FAR_FOOT)


## 45 degrees to his good foot's side on the run: with the outside of it, and he hardly slows down.
func _outside_keeps_his_speed() -> void:
	var all := _play_it("turn_ball_run_-45", 75)
	var least := 9.0
	for one in all.slice(TURNS_AT):
		least = minf(least, one["goes"].length())
	var first := _touches(all, TURNS_AT)
	_test("45 degrees to the right with the outside (%s), never slower than %.1f m/s" % [first[0]["part"] if not first.is_empty() else "-", least],
		not first.is_empty() and first[0]["part"] == TouchChoice.OUTSIDE and first[0]["foot"] > 0.0 and least > 3.2)


## He stands, his sole is on the ball; a soft push of the stick rolls it across under the sole.
func _sole() -> void:
	for name in ["halt_walk_0", "halt_run_0", "halt_sprint_0"]:
		var last: Dictionary = _play_it(name)[-1]
		_test(name + ": his sole rests on the ball, which lies still", last["has"] and last["sole"] and last["rolls"].length() < 0.05 and last["ball"].distance_to(last["he"]) < 0.75)
	for way in [90, -90]:
		var all := _play_it("roll_walk_%d" % way, 60)
		var there := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(way))
		var under := 0
		for one in all.slice(61, 61 + 18):
			under += 1 if one["sole"] else 0
		_test("roll_walk_%d: across under his sole (%d of 18 pictures), %.2f m on" % [way, under, all[-1]["ball"].dot(there)], under >= 14 and all[-1]["ball"].dot(there) > 0.6 and all[-1]["has"])


## A pass while his sole is on the ball: that foot leaves it at once and swings (his body once froze until the ball had gone).
func _passes_from_the_sole() -> void:
	for way in [0, 180]:
		var all := _play_it("rest_pass_walk_%d" % way, 40)
		var rests: Vector3 = _lab._legs(_filmed)[1][0][0]
		for i in range(70, 81):
			_step("_ball_rest_pass", i)
		var goes: Vector3 = _lab._legs(_filmed)[1][0][0]
		_test("rest_pass_walk_%d: his foot is %.2f m away from there 10 pictures after the button" % [way, rests.distance_to(goes)], all[-1]["sole"] and rests.distance_to(goes) > 0.3)


func _taps() -> void:
	var taps := _touches(_play_it("taps_walk_0"), 40)
	var turns := 0
	var good := 0
	for k in range(taps.size()):
		turns += 1 if k > 0 and taps[k]["touch"]["foot"] != taps[k - 1]["touch"]["foot"] else 0
		good += 1 if taps[k]["touch"]["part"] == TouchChoice.INSIDE else 0
	_test("taps: %d, %d from foot to foot, %d with the inside" % [taps.size(), turns, good], taps.size() >= 4 and turns >= taps.size() - 2 and good >= taps.size() - 1)


func _left_right() -> void:
	for name in ["tight_walk_0", "tight_run_0"]:
		var all := _play_it(name)
		var touches := _touches(all, 40)
		var turns := 0
		var stands := 0
		for k in range(touches.size()):
			turns += 1 if k > 0 and touches[k]["foot"] != touches[k - 1]["foot"] else 0
			stands += 1 if touches[k]["touch"]["carries"] else 0
		_test("%s: %d touches, %d with the other foot than before, %d with a foot that stands" % [name, touches.size(), turns, stands], touches.size() >= 4 and turns == touches.size() - 1 and stands == 0)
		# He is in front of him and does not come for it: the normal touch is in time.
		_test(name + ": no poke", all.filter(func(one: Dictionary) -> bool: return one["poke"]).is_empty())


func _pokes() -> void:
	for name in ["poke_run_80", "poke_run_-80", "poke_walk_100", "poke_walk_-100"]:
		var all := _play_it(name)
		_test(name + ": he pokes it away with his toes and keeps it", all.any(func(one: Dictionary) -> bool: return one["poke"]) and all[-1]["has"])


## Inside and outside of the foot, to both sides (at a sprint the sole on top of it when it lies as far as his leg goes); soon after it the leg he pushes off with stands.
func _cuts() -> void:
	for pace in ["run", "sprint"]:
		for way in [90, -90]:
			var all := _play_it("turn_ball_%s_%d" % [pace, way], 75)
			# At a sprint his foot may be on it just as he turns: the next one is the cut, he has to catch the ball first.
			var first := _touches(all, TURNS_AT + (4 if pace == "sprint" else 0))
			var at := all.find(first[0]) if not first.is_empty() else 0
			var outside := 1 if way > 0 else 0
			var lands := 0
			while lands < 20 and not all[mini(at + lands, all.size() - 1)]["down"][outside]:
				lands += 1
			var part: String = first[0]["part"] if not first.is_empty() else "-"
			_test("a cut at a %s to the %s: %s, %.2f s after the stick, he stands on the outside leg %.2f s later" % [pace, "left" if way > 0 else "right", part, (at - TURNS_AT) * DT, lands * DT],
				(part in [TouchChoice.INSIDE, TouchChoice.OUTSIDE] or pace == "sprint" and part == TouchChoice.SOLE) and (at - TURNS_AT) * DT < (0.25 if pace == "run" else 0.55) and lands * DT < 0.25 and all[-1]["has"])


## He lets go of the stick and pushes it again: his foot is on the ball at once, and he is away.
func _stop_and_go() -> void:
	for pace in ["walk", "run", "sprint"]:
		var all := _play_it("go_again_%s_0" % pace, 90)
		var first := _touches(all, GOES_AGAIN)
		var touch := (all.find(first[0]) - GOES_AGAIN) * DT if not first.is_empty() else 9.0
		var least := INF
		for one in all.slice(LETS_GO):
			least = minf(least, (one["ball"] - one["he"]).dot(Vector3.RIGHT))
		var away: Dictionary = all[GOES_AGAIN + 24]
		_test("stop and go from a %s: the ball after %.2f s, %.1f m/s after 0.4 s, never nearer than %.2f m in front of him" % [pace, touch, away["goes"].length(), least],
			touch < 0.3 and away["goes"].length() > 2.8 and least > 0.2)


## A man comes up to him from every side and goes round him: the ball is always on the other side of him.
func _protects() -> void:
	for side in [0, 90, -90, 180]:
		var all := _play_it("shield_walk_%d" % side)
		var near := 0
		var far := 0
		for one in all.slice(110):
			if one["man"].distance_to(one["he"]) < 1.3:
				near += 1
				far += 1 if (one["ball"] - one["he"]).dot(one["man"] - one["he"]) < 0.0 else 0
		# From the front he has to bring it round him first.
		_test("a man from %d degrees: the ball on the far side in %d of %d pictures" % [side, far, near], near > 20 and far >= near * (0.95 if side != 0 else 0.85) and all[-1]["has"])


func _new_cases() -> MoveFilmCases:
	return BallCases.new()
