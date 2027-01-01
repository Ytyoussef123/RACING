extends "res://tests/test_room.gd"
## Headless check of the test room and its marks: every recorded movement of the game opens there and is seen in it, the marks say what is
## measured (a foot that stands is green, one that is pushed is red), the balance point of a man who stands is over his feet, and the
## line of the ball is the way it then goes. Prints "ROOM TESTS DONE: N failure(s)".

## The line of the ball and its real way are never farther apart (m).
const LINE_MOST := 0.05
## Pictures the line is checked over.
const LINE_LONG := 60

var _failures := 0


func _ready() -> void:
	_list = RoomList.everything()
	_opt["body"] = "man_0"
	_opt["marks"] = "all"
	set_process(false)
	_read_options()
	add_child(_marks)
	_camera = Camera3D.new()
	add_child(_camera)
	_marks.choose(["all"])
	_soles_tell()
	_balance_tells()
	_line_tells()
	_every_movement()
	print("ROOM TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test(what: String, good: bool) -> void:
	_failures += 0 if good else 1
	print("TEST %s %s" % ["PASS" if good else "FAIL", what])


## The marks against the ball of the foot measured as in feet_test; then a man who stands and is pushed along the ground by hand.
func _soles_tell() -> void:
	for name: String in ["walk", "run", "sprint", "steps_side", "run_turns", "start_stop"]:
		open(name)
		var agree := 0
		var all := 0
		var red := 0
		for foot in range(2):
			for i in range(2, tape.size() - 3):
				var near := range(i - 1, i + 2).all(func(k: int) -> bool: return (tape.facts[k]["soles"][foot][1] as Vector3).y < 0.02)
				if not near:
					continue
				var a: Vector3 = tape.facts[i]["soles"][foot][1]
				var b: Vector3 = tape.facts[i - 1]["soles"][foot][1]
				var measured := Vector2(a.x - b.x, a.z - b.z).length() / RoomTape.DT
				var state: int = tape.feet[i][foot]["state"]
				if state == SoleMarks.LANDS or state == SoleMarks.AIR:
					continue
				all += 1
				red += 1 if state == SoleMarks.SLIDES_NOW else 0
				agree += 1 if measured < SoleMarks.SLIDES and state == SoleMarks.STANDS or measured > SoleMarks.SLIDES * 0.8 else 0
		print("ROOM feet %s: %d of %d pictures agree, %d red" % [name, agree, all, red])
		_test("marks_agree_" + name, all >= 10 and agree >= all * 0.98)
	for pushed: float in [0.0, 1.0]:
		open("stand")
		for i in range(tape.size()):
			for foot: Array in tape.facts[i]["soles"]:
				for k in range(3):
					foot[k] += Vector3.RIGHT * pushed * i * DT
		tape.finish()
		var red := 0
		for i in range(20, 60):
			red += 1 if tape.feet[i][0]["state"] == SoleMarks.SLIDES_NOW else 0
		_test("marks_%s" % ["green_when_he_stands" if pushed == 0.0 else "red_when_he_is_pushed"], red == 0 if pushed == 0.0 else red == 40)


## A man who stands still has his weight over his feet; in a sprint it runs ahead of the foot that pushes.
func _balance_tells() -> void:
	for body: String in ["man_0", "man_1", "man_2", "body_0"]:
		_opt["body"] = body
		open("stand")
		var worst := 0.0
		var high := 0.0
		for i in range(20, 60):
			worst = maxf(worst, tape.outside(i))
			high = (tape.facts[i]["weight"] as Vector3).y / tape.man.height
		print("ROOM balance %s: %.3f m outside his feet at most, %.2f of his height up" % [body, worst, high])
		_test("balance_over_his_feet_" + body, worst < 0.02 and high > 0.5 and high < 0.62)
	_opt["body"] = "man_0"
	# His weight on a circle of 4 m at 5 m/s is pulled to its middle by 6.25 m/s2, and presses that much outside the circle.
	open("stand")
	var high := 1.0
	for i in range(tape.size()):
		var turned := i * DT * 5.0 / 4.0
		tape.facts[i]["weight"] = Vector3(cos(turned) * 4.0, tape.floor_at + high, sin(turned) * 4.0)
	tape.finish()
	var pull: Vector3 = tape.facts[40]["pull"]
	var middle: Vector3 = -(tape.facts[40]["weight"] as Vector3).normalized()
	print("ROOM circle: pulled by %.2f m/s2" % pull.length())
	_test("what_pulls_him_in_a_turn", absf(pull.length() - 6.25) < 0.15 and pull.angle_to(Vector3(middle.x, 0.0, middle.z)) < 0.03)
	var out := (tape.facts[40]["balance"] as Vector3).distance_to(Vector3(tape.facts[40]["weight"].x, tape.floor_at, tape.facts[40]["weight"].z))
	_test("where_he_presses_then", absf(out - 6.25 / 9.81 * high) < 0.02)


## The line drawn ahead of a free ball against where it then goes, until somebody touches it.
func _line_tells() -> void:
	for name: String in ["pass", "pass_long", "shot_power", "shot_curl", "x_shot_left", "chip"]:
		open(name)
		var worst := 0.0
		var lines := 0
		for i in range(0, tape.size() - 2, 5):
			if tape.facts[i]["held"]:
				continue
			var places: Array[Vector3] = tape.ball_way(i, LINE_LONG)[0]
			var far := 0.0
			for k in range(1, places.size()):
				if i + k >= tape.size() or tape.facts[i + k]["held"] or _touched(i + k):
					break
				var apart := places[k].distance_to(tape.facts[i + k]["ball"])
				if apart > LINE_MOST and far <= LINE_MOST and OS.get_cmdline_user_args().has("tell"):
					print("  from %d, at %d: %.3f m, %s then %s, spin %.2f" % [i, i + k, apart, tape.facts[i + k - 1]["ball_goes"], tape.facts[i + k]["ball_goes"], tape.facts[i]["spin"]])
				far = maxf(far, apart)
			lines += 1
			worst = maxf(worst, far)
		print("ROOM line %s: %d lines, %.3f m apart at most" % [name, lines, worst])
		_test("line_is_its_way_" + name, lines > 3 and worst < LINE_MOST)


## Somebody played it at that picture: its speed changed by more than the air, the ground or a wall do. At the feet of a man who
## dribbles, his foot can also brake it (Dribbling._check_friction): one picture foreseen from the one before says so.
func _touched(i: int) -> bool:
	if float(tape.facts[i]["slows"]) > 0.0 and (tape.ball_way(i - 1, 1)[0][1] as Vector3).distance_to(tape.facts[i]["ball"]) > 0.0004:
		return true
	var was: Vector3 = tape.facts[i - 1]["ball_goes"]
	var now: Vector3 = tape.facts[i]["ball_goes"]
	return str(tape.facts[i]["hit"]).is_empty() and was.distance_to(now) > 0.6


## Each recording of body.json has its situation, and it is the one shown in it.
func _every_movement() -> void:
	var missing: Array[String] = []
	for clip in RoomList.movements():
		var name := RoomList.of(clip)
		if not _list.has(name):
			missing.append(clip + " (no situation)")
			continue
		open(name)
		look(tape.size() / 2, "right")
		var seen := RoomList.STRIDES.has(clip)
		for change in tape.watch.changes:
			seen = seen or change["to"] == clip
		if not seen:
			missing.append(clip)
	print("ROOM movements: %d, not seen: %s" % [RoomList.movements().size(), missing])
	_test("every_movement_opens", missing.is_empty())
