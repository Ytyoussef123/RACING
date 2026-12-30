extends "res://tests/expert_pass_test.gd"
## Headless check of the back-heel of the playmaker (BackHeel): asked by sliding the finger to a side of PASS, only his, and an
## ordinary pass when nobody is behind him; who gets it; he runs on without turning, the ball goes back to that man; he plays it with
## the heel, upright over the foot beside the ball, with either leg, standing, walking and running, and neither foot goes through the
## ball or the other leg. Prints "BACK HEEL TESTS DONE: N failure(s)".

const HEELS: Array[String] = ["to_180_run0.7_heel", "to_180_run1.0_heel", "to_150_run0.7_heel", "to_-140_run0.7_heel"]
const HEEL_PRESSES: Array[int] = [68, 76, 84]
## The ankle is that far in front of the ball's middle, as his heel meets it, at least and at most (m).
const HEEL_AHEAD: Array[float] = [0.08, 0.26]
const HEEL_FRAMES_MOST := 34
const INSIDE_MOST := 0.03


func _ready() -> void:
	_dump = "none"
	_him = EXPERT
	await _open()
	_finger()
	_who_gets_it()
	for name: String in ["to_180_heel", "to_180_held_heel", "to_180_run0.4_heel"]:
		await _heel(name, 70, 0.0)
	for press in HEEL_PRESSES:
		for name in HEELS:
			await _heel(name, press, 0.0)
	for leg in [-1.0, 1.0]:
		await _heel("to_180_run0.7_heel", 72, leg)
	print("BACK HEEL TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## The real button: what each slide on PASS asks for.
func _finger() -> void:
	var touch: TouchControls = _game._touch
	var input := HumanInput.new(touch)
	var button: ActionButton = touch._buttons["pass"]
	var got := {}
	for slide: Array in [["none", Vector2.ZERO], ["left", Vector2(-1.0, 0.1)], ["right", Vector2(1.0, -0.1)], ["up", Vector2(0.1, -1.0)], ["down", Vector2(0.0, 1.0)]]:
		button.press(5, button.center)
		button.drag(button.center + (slide[1] as Vector2) * button.radius)
		var intent := input.read(true)
		got[slide[0]] = "%s%s%s%s" % ["held " if intent.pass_held else "", "heel " if intent.pass_heel else "", "air " if intent.pass_lofted else "", "off" if intent.kick_cancel else ""]
		button.release()
		input.read(true)
	_test("slides_on_pass", got == {"none": "held ", "left": "held heel ", "right": "held heel ", "up": "held air ", "down": "off"}, str(got))


func _who_gets_it() -> void:
	var ctx: MatchContext = _game.ctx
	var me := _man_called(EXPERT)
	var mate := _set_up(me, Vector3.ZERO, Vector3(-5.0, 0.0, 1.0), Vector3(2.0, 0.0, 0.0))
	_test("the_man_behind_him", BackHeel.plan(me, ctx).get("mate") == mate)
	me.intent = PlayerIntent.new()
	me.intent.pass_heel = true
	_test("only_he_has_it", BackHeel.asked(me) and not BackHeel.asked(mate))
	# Held: the man the line shows gets it, also when another one becomes a little better before the finger lifts.
	var other: Player = ctx.teams[0].outfield().filter(func(p: Player) -> bool: return p != me and p != mate)[0]
	mate = _set_up(me, Vector3.ZERO, Vector3(-5.0, 0.0, 1.0), Vector3.ZERO)
	other.reset_to(Vector3(-6.5, 0.0, -2.0), Vector3.RIGHT)
	me.intent = PlayerIntent.new()
	me.intent.pass_heel = true
	me.intent.pass_held = true
	me.intent.aim = Vector3.RIGHT
	for i in range(3):
		me.handling.update(DT, me, ctx)
	var shown: Player = me.handling.asked_pass(me).get("mate")
	var worse := mate if shown != mate else other
	shown.reset_to(Vector3(-7.0, 0.0, -2.5 if shown == other else 2.5), Vector3.RIGHT)
	worse.reset_to(Vector3(-5.0, 0.0, 0.0), Vector3.RIGHT)
	var best: Player = BackHeel.plan(me, ctx).get("mate")
	me.handling.update(DT, me, ctx)
	me.intent.pass_held = false
	me.handling.update(DT, me, ctx)
	_test("the_man_the_line_shows", best == worse and me.handling.asked_pass(me).get("kind") == BackHeel.KIND and me.handling.asked_pass(me).get("mate") == shown)
	me.handling.reset()
	mate = _set_up(me, Vector3.ZERO, Vector3(5.0, 0.0, 1.0), Vector3.ZERO)
	for p: Player in ctx.teams[0].players:
		if p != me and p != mate:
			p.reset_to(Vector3(8.0, 0.0, 10.0), Vector3.RIGHT)
	me.intent = PlayerIntent.new()
	me.intent.pass_heel = true
	_test("nobody_behind_him", BackHeel.plan(me, ctx).is_empty())
	# Then it is an ordinary pass: held, slid, let go.
	me.intent.pass_held = true
	me.intent.aim = Vector3.RIGHT
	for i in range(3):
		me.handling.update(DT, me, ctx)
	me.intent.pass_held = false
	me.handling.update(DT, me, ctx)
	_test("then_an_ordinary_pass", me.handling.asked_pass(me).get("kind") == "pass", str(me.handling.asked_pass(me)))
	me.handling.reset()


func _heel(name: String, press: int, leg: float) -> void:
	_press = press
	_foot = leg
	_rows.clear()
	await _film(name)
	_foot = 0.0
	var what := "%s_%d%s" % [name, press, "" if leg == 0.0 else "_left" if leg < 0.0 else "_right"]
	var by_frame := {}
	for r: Dictionary in _rows:
		by_frame[int(r["frame"])] = r
	if not by_frame.has(-1):
		_test(what, false, "nothing played")
		return
	var hit: Dictionary = by_frame[-1]
	var kicks := "Right" if float(hit["side"]) > 0.0 else "Left"
	var stands := "Left" if kicks == "Right" else "Right"
	_test(what + "_is_the_back_heel", hit["clip"] == SidePass.CLIP and (leg == 0.0 or float(hit["side"]) == leg), str(hit["clip"], hit["side"]))
	_test(what + "_leaves_soon", _left <= HEEL_FRAMES_MOST, "%d frames" % _left)
	var line := 0.0
	for f in range(-1, 7):
		var r: Dictionary = by_frame[f]
		var foot := (_at(r, stands + "Foot") + _at(r, stands + "ToeBase")) * 0.5
		var leans := _leans(Vector3(foot.x, 0.0, foot.z), _at(r, "Neck"))
		line = leans if absf(leans) > absf(line) else line
	_test(what + "_upright", absf(line) <= 8.0, "foot to neck %.1f degrees" % line)
	var ball := _ball(hit)
	var ahead := _at(hit, kicks + "Foot").x - ball.x
	_test(what + "_with_the_heel", ahead >= HEEL_AHEAD[0] and ahead <= HEEL_AHEAD[1] and _at(hit, kicks + "ToeBase").x > ball.x + 0.2, "ankle %.2f m in front of the ball" % ahead)
	var went := _ball(by_frame[20]) - ball
	_test(what + "_goes_back", went.x < -1.0, str(went))
	var inside := 0.0
	var where := ""
	for f in range(-12, 9):
		for foot in [kicks, stands]:
			if foot == kicks and f >= -2 and f <= 3:
				continue
			var deep := 0.145 - _to_foot(by_frame[f], foot)
			if deep > inside:
				inside = deep
				where = "%s foot, frame %d, kicks %s" % [foot, f, kicks]
	_test(what + "_no_foot_in_the_ball", inside <= INSIDE_MOST, "%.0f cm, %s" % [inside * 100.0, where])
	var was := Vector2(by_frame[-20]["place"][0], by_frame[-20]["place"][1])
	var now := Vector2(by_frame[20]["place"][0], by_frame[20]["place"][1])
	if "run0.7" in name or "run1.0" in name:
		_test(what + "_he_runs_on", now.x - was.x > 1.5 and absf(now.y - was.y) < 0.4, str(now - was))


func _ball(row: Dictionary) -> Vector3:
	return Vector3(row["ball"][0], row["ball"][1], row["ball"][2])


## From the middle of the ball to the line from his heel to the end of his toes (m).
func _to_foot(row: Dictionary, side: String) -> float:
	var ankle := _at(row, side + "Foot")
	var toe := _at(row, side + "ToeBase")
	var along := Vector3(toe.x - ankle.x, 0.0, toe.z - ankle.z).normalized()
	var ball := _ball(row)
	return ball.distance_to(Geometry3D.get_closest_point_to_segment(ball, ankle - along * 0.06 + Vector3.DOWN * 0.03, toe + along * 0.06))
