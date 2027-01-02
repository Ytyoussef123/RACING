extends "res://tests/test_room.gd"
## Headless check of the passes of stage 6 of the action plan (PassWays): with the outside of the foot, hard and flat with the laces, with a man on
## him, and no two alike.
##   godot --headless --path . res://tests/pass_kinds_test.tscn
## Prints "PASS KINDS TESTS DONE: N failure(s)".

## The picture in which PassCases presses the button.
const PRESSES := 65
## A hard flat pass rises no higher than this (m, its middle) on its way.
const FLAT := 0.3
## A man on him takes no more than this (s) off the time he needs for a pass.
const LATER := 0.034
## Ten passes alike: his foot comes up to places at least so far apart (m), and never so far apart that one of them looks wrong.
const DIFFERENT := 0.03

var _failures := 0
var _slowest := 0.0


func _ready() -> void:
	_list = PassCases.passes()
	_opt["body"] = "man_0"
	_opt["foot"] = "right"
	set_process(false)
	_read_options()
	_outside_arrives()
	_outside_reads_nothing()
	_driven()
	_pressed()
	_no_two_alike()
	print("PASS KINDS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test(what: String, good: bool) -> void:
	_failures += 0 if good else 1
	print("TEST %s %s" % ["PASS" if good else "FAIL", what])


## Plays a situation to its end: when the ball leaves (`lead`, s after the press; -1: never), with which movement, foot and part, how high the ball
## goes, where his kicking foot comes up to, and whether teammate B gets it. `far`: B stands so far away instead (m).
func _pass_it(name: String, far: float = 0.0, way: float = 0.0, wait: int = 0) -> Dictionary:
	var presses := PRESSES + wait
	_opt["who"] = SweepCases.about_sweep(name)
	var setup := _prepare(name)
	_ball.set_process(false)
	var mate: Player = _cast["B"]
	var out := {"lead": -1.0, "clip": "", "foot": 0.0, "high": 0.0, "up": 0.0, "gets": false, "faces": 0.0, "turns": 0.0, "pace": 0.0}
	var ball := _ball.physics
	var a := _filmed._animator
	var looked := Vector3.ZERO
	for i in range(int(setup.get("skip", 0)) + int(setup["frames"]) + 40):
		if i == presses and far > 0.0:
			mate.position = Steering.flat(_filmed.position) + _filmed.motion.facing.rotated(Vector3.UP, deg_to_rad(way)) * far
			mate.motion.facing = Steering.flat(_filmed.position - mate.position).normalized()
		if i == presses:
			looked = _filmed.motion.facing
		var kicks := _ctx.possession.kick_count
		_step(setup["play"], i)
		if i < presses:
			continue
		if out["lead"] < 0.0 and _ctx.possession.holder == null and _ctx.possession.kick_count > kicks and _ctx.possession.last_kicker == _filmed:
			out["lead"] = float(i - presses) / 60.0
			out["clip"] = a.clip
			out["foot"] = a.side
			out["pace"] = Steering.flat(ball.velocity).length()
			out["turns"] = rad_to_deg(looked.angle_to(_filmed.motion.facing))
		if out["lead"] >= 0.0 and not out["gets"]:
			out["high"] = maxf(out["high"], ball.position.y)
			out["gets"] = _ctx.possession.holder == mate
		if out["lead"] >= 0.0 and float(i - presses) / 60.0 < float(out["lead"]) + 0.4:
			out["up"] = maxf(out["up"], _foot(out["foot"]).y)
	return out


## The ball of that foot (+1 right).
func _foot(side: float) -> Vector3:
	return (_filmed.shape().leg(0 if side < 0.0 else 1)[1] as Array)[0]


## A teammate 4 to 12 m away gets it as often as with the inside of the foot.
func _outside_arrives() -> void:
	var gets := 0
	var usual := 0
	var all := 0
	var numbers: Dictionary = Config.get_value("passes", "outside", {})
	var from: float = numbers["from"]
	for pace: String in ["walk", "run"]:
		for far: float in [4.0, 6.0, 8.0, 10.0, 12.0]:
			for way: float in [-35.0, -55.0, -72.0]:
				var r := _pass_it("outside_%s_-40" % pace, far, way)
				if r["clip"] != PassWays.OUTSIDE:
					continue
				all += 1
				gets += 1 if r["gets"] else 0
				# The same one, never with the outside.
				numbers["from"] = 999.0
				usual += 1 if _pass_it("outside_%s_-40" % pace, far, way)["gets"] else 0
				numbers["from"] = from
	_test("with the outside of his foot: %d of %d arrive, with its inside %d" % [gets, all, usual], all >= 20 and gets >= usual - 1)


## Nobody reads it: he does not turn to where it goes.
func _outside_reads_nothing() -> void:
	for way: int in [-40, -65]:
		var r := _pass_it("outside_run_%d" % way)
		_test("outside, %d degrees: he goes on looking ahead (%.0f degrees turned), ball away after %.2f s" % [way, r["turns"], r["lead"]], r["clip"] == PassWays.OUTSIDE and r["turns"] < 12.0)


func _driven() -> void:
	for pace: String in SweepCases.PACES:
		for way: int in [0, 25, -25]:
			var r := _pass_it("driven_%s_%d" % [pace, way])
			_test("driven %s %d: %s at %.1f m/s, %.2f m high, %s" % [pace, way, r["clip"], r["pace"], r["high"], "his teammate has it" if r["gets"] else "nobody has it"],
				# At a sprint he takes a step into it with the inside of his foot (PassStep).
				(r["clip"] == PassWays.DRIVEN or pace == "sprint") and r["high"] < FLAT and r["gets"])


## With a man on him he plays it as soon, with the foot away from him unless he stands on that one.
func _pressed() -> void:
	for pace: String in ["walk", "run"]:
		for side: int in [70, -70]:
			var far := 0
			var usual := 0
			var later := 0.0
			for wait in range(0, 30, 3):
				_list["now"] = _list["pressed_%s_%d" % [pace, side]].duplicate(true)
				_list["now"]["act"][2] = str(wait)
				var r := _pass_it("now", 0.0, 0.0, wait)
				far += 1 if r["foot"] == (1.0 if side > 0 else -1.0) else 0
				later = maxf(later, r["lead"])
				_list["now"]["play"] = "_kind_alone"
				_list["now"]["cast"].erase("D")
				r = _pass_it("now", 0.0, 0.0, wait)
				usual += 1 if r["foot"] == (1.0 if side > 0 else -1.0) else 0
				_slowest = maxf(_slowest, r["lead"])
			_test("a man at his %s, %s: that foot %d of 10 times (%d with nobody), after %.2f s at most (nobody near: %.2f)" % ["left" if side > 0 else "right", pace, far, usual, later, _slowest],
				(far >= 4 if side < 0 else far >= usual) and later <= _slowest + LATER)


## Ten times the same pass: several swings, the eye tells them apart.
func _no_two_alike() -> void:
	var ups: Array[float] = []
	for k in range(10):
		_list["ten"] = _list["same_walk_0"].duplicate(true)
		_list["ten"]["act"][2] = str(k)
		ups.append(_pass_it("ten")["up"])
	ups.sort()
	var kinds := 1
	var last := ups[0]
	for up in ups:
		if up - last > DIFFERENT:
			kinds += 1
			last = up
	_test("the same pass ten times: %d different swings, his foot up to %.2f to %.2f m" % [kinds, ups[0], ups[-1]], kinds >= 2)
	var clips := {}
	for k in range(4):
		clips[_pass_it("far_walk_%d" % k)["clip"]] = true
	_test("the long ball: %d movements (%s)" % [clips.size(), " ".join(clips.keys())], clips.size() >= 2)
