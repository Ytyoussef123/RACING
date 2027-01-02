extends "res://tests/slide_film.gd"
## Headless check of the user's slide tackle (SlideTackle): it plays on the run and with either leg, the one made before
## stays from slow; the body is the one of his file and the back never leans more to the front than there; his foot is on the
## ball when it leaves; nothing goes into the ground, nothing jumps; he slides as far, wins the same balls and is free as
## soon as with the slide made before. Prints "SLIDE TACKLE TESTS DONE: N failure(s)".

## Situation, the moment of the stride TACKLE is pressed (frames), what becomes of it, how far his foot may be from the
## ball's skin when it leaves (m, from the middle of his shoe, whose own skin is 0.07 out: beside the ball, not in it; it
## rolls away from him when he comes from behind).
const TACKLES := [
	["left", 45, "won", 0.085], ["left", 57, "won", 0.085], ["left", 51, "missed", 0.0],
	["right", 51, "won", 0.085], ["right", 63, "won", 0.085], ["right", 45, "foul", 0.0],
	["beside_left", 54, "won", 0.085], ["beside_right", 60, "won", 0.085],
	["front", 54, "won", 0.115], ["behind", 45, "won", 0.115], ["behind", 57, "won", 0.15],
]
## A ball so far to one side (m) is taken with the other leg (seen a picture after he chose, and it rolls).
const ASIDE := 0.2
## Degrees: his trunk and upper arms from the recording; from hips to neck to the front (in his file 34 as he gets up).
const BODY_MOST := 14.0
const BACK_MOST := 35.0
## Meters over the ground at least (every joint), m/s in one picture at most, pictures until he is up again at most.
const LOW_LEAST := 0.02
## 17 until 2027-01-02: the man with the ball plays it at other moments, so the same tackles begin at another moment of the stride (17.1).
const JOLT_MOST := 17.5
const UP_MOST := 85
const PARTS: Array[String] = ["Hips", "Spine2", "Neck", "Head", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase",
	"LeftForeArm", "RightForeArm", "LeftHand", "RightHand"]

var _failures := 0
var _checked := 0
## The slides that began just as the one before did, for the same tackle; the legs he has stretched.
var _alike := 0
var _legs := {}


func _ready() -> void:
	_dump = "none"
	_slide["stick"] = 1.0
	await _open()
	for one: Array in TACKLES:
		await _check(one)
	_slide["want"] = "none"
	_press = 45
	for pace: float in [1.0, 2.0, 3.4]:
		_slide["pace"] = pace
		_rows.clear()
		await _slide_film("alone")
		var his: bool = _rows.any(func(row: Dictionary) -> bool: return row["clip"] == SlideTackle.CLIP)
		_test("at_%.1f_%s" % [pace, "his" if pace > 2.5 else "the_one_before"], his == (pace > 2.5))
	await _check_turning_back()
	await _check_after_a_kick()
	_check_getting_up()
	_test("every_tackle_checked", _checked == TACKLES.size() and _alike >= 6)
	_test("both_legs", _legs.size() == 2)
	print("SLIDE TACKLE TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Its rows by picture (0: TACKLE).
func _by_picture() -> Dictionary:
	var rows := {}
	for row: Dictionary in _rows:
		rows[int(row["frame"])] = row
	return rows


func _check(one: Array) -> void:
	var name := "%s_%d_%s" % [one[0], one[1], one[2]]
	_slide["want"] = one[2]
	_press = one[1]
	_rows.clear()
	var number := await _slide_film(one[0])
	var rows := _by_picture()
	# The same tackle with the movement made before.
	_rows.clear()
	_slide["old"] = 1.0
	await _run(one[0], number, true)
	_slide["old"] = 0.0
	var before := _by_picture()
	var foot := 0.0
	var low := INF
	var jolt := 0.0
	var where := ""
	var back := -90.0
	var off := 0.0
	var up := -1
	var same := 0.0
	var side: float = rows[1]["side"]
	var legs := "Right" if side > 0.0 else "Left"
	var to_right: float = rows[0]["ball"][2] - rows[0]["place"][1]
	# The carrier's feet are not always at the same moment of his run: only the same tackle is compared.
	var alike := absf(float(rows[0]["ball"][2]) - float(before[0]["ball"][2])) + absf(float(rows[0]["place"][0]) - float(before[0]["place"][0])) < 0.0001
	for f in range(2, 100):
		for part in PARTS:
			low = minf(low, _at(rows[f], part).y)
			var now := _beside(rows[f], part) - _beside(rows[f - 1], part)
			var jump := now.distance_to(_beside(rows[f - 1], part) - _beside(rows[f - 2], part)) * 60.0
			if jump > jolt:
				jolt = jump
				where = "%s, picture %d" % [part, f]
		if rows[f]["clip"] == SlideTackle.CLIP:
			var line := _at(rows[f], "Neck") - _at(rows[f], "Hips")
			back = maxf(back, rad_to_deg(atan2(line.x, line.y)))
			if f in [14, 26, 38, 54]:
				off = maxf(off, _from_file(rows[f]))
		# Back on his feet: he may set off at once, low on his legs, after the ball he won.
		if up < 0 and f > 40 and _at(rows[f], "Hips").y > (0.85 if rows[f]["clip"] == SlideTackle.CLIP else 0.78):
			up = f
		if f < 48 and alike:
			same = maxf(same, Vector2(rows[f]["place"][0] - before[f]["place"][0], rows[f]["place"][1] - before[f]["place"][1]).length())
		if rows[f]["took"] >= 0.0 and rows[f - 1]["took"] < 0.0:
			var ball := Vector3(rows[f]["ball"][0], rows[f]["ball"][1], rows[f]["ball"][2])
			var ankle := _at(rows[f], legs + "Foot")
			var toes := _at(rows[f], legs + "ToeBase")
			foot = Geometry3D.get_closest_point_to_segment(ball, ankle, toes + (toes - ankle) * 0.35).distance_to(ball) - 0.11
	print("SLIDE TACKLE %s: %s leg, foot %.0f cm from the ball, body %.0f degrees from the file, back %.0f to the front, lowest %.3f m, jolt %.1f m/s (%s), up after %d pictures, %s" % [
		name, legs.to_lower(), foot * 100.0, off, back, low, jolt, where, up, "%.1f mm from the way of the one before" % (same * 1000.0) if alike else "another start"])
	_test(name + "_is_his", rows[2]["clip"] == SlideTackle.CLIP and before[2]["clip"] != SlideTackle.CLIP)
	_test(name + "_leg", absf(to_right) < ASIDE or side == -signf(to_right))
	_test(name + "_foot_on_the_ball", foot <= float(one[3]))
	_test(name + "_body_of_the_file", off < BODY_MOST)
	_test(name + "_back_not_more_to_the_front", back < BACK_MOST)
	_test(name + "_over_the_ground", low > LOW_LEAST)
	_test(name + "_no_jolt", jolt < JOLT_MOST)
	_test(name + "_up_again", up > 0 and up <= UP_MOST)
	_test(name + "_slides_as_before", same < 0.005)
	_checked += 1
	_alike += 1 if alike else 0
	_legs[side] = true


## The stick goes back as soon as he is free: he does not spin on his knee, he turns once he is on his feet.
func _check_turning_back() -> void:
	_slide["pace"] = 6.5
	_slide["stick"] = -1.0
	_rows.clear()
	await _slide_film("alone")
	_slide["stick"] = 1.0
	var rows := _by_picture()
	var dragged := 0.0
	var low := INF
	var turned := -1
	for f in range(48, 100):
		for part: String in ["LeftToeBase", "RightToeBase", "LeftLeg", "RightLeg"]:
			var at := _at(rows[f], part)
			low = minf(low, at.y)
			if part.ends_with("ToeBase") and at.y < 0.045 and _at(rows[f - 1], part).y < 0.045:
				dragged += (at - _at(rows[f - 1], part)).slide(Vector3.UP).length()
		var across := _at(rows[f], "RightUpLeg") - _at(rows[f], "LeftUpLeg")
		if turned < 0 and across.z < -0.1:
			turned = f
	print("SLIDE TACKLE turning back: feet dragged %.2f m, lowest %.3f m, turned after %d pictures" % [dragged, low, turned])
	_test("turning_back_feet_stay", dragged < 0.12)
	_test("turning_back_over_the_ground", low > LOW_LEAST)
	_test("turning_back_on_his_feet", turned > 60 and turned < 85)


## TACKLE some pictures after a kick on the run whose body stays far behind its place for a while (hard_travel: the shot at a jog, a small chip): it is
## joined as any other, it does not jump there.
func _check_after_a_kick() -> void:
	for wait: int in [16, 24, 28]:
		var ctx: MatchContext = _game.ctx
		for p in ctx.all_players:
			p.reset_to(Vector3(-18.0 + p.slot_index, 0.0, 11.0 if p.team.index == 0 else -11.0), Vector3.RIGHT)
		var a := _his_man()
		var b: Player = ctx.teams[0].outfield().filter(func(p: Player) -> bool: return p != a)[0]
		a.reset_to(Vector3(-4.0, 0.0, 0.0), Vector3.RIGHT)
		b.reset_to(Vector3(9.0, 0.0, 0.0), Vector3.LEFT)
		ctx.ball.place(a.position + Vector3.RIGHT * 0.48 + Vector3.UP * ctx.ball.radius)
		ctx.possession.take(a, ctx.ball)
		ctx.teams[0].hard_shots.clear()
		_rows.clear()
		var kicks := ctx.possession.kick_count
		var left := -1
		var played := ""
		for i in range(170):
			a.intent = PlayerIntent.new()
			a.intent.move = Vector3.RIGHT
			a.intent.aim = Vector3.RIGHT
			a.intent.shoot_held = i >= 40 and i < 74
			a.intent.sprint = left >= 0
			a.intent.tackle_pressed = left >= 0 and i == left + wait
			a.intent.tackle_slide = true
			DribbleAssist.adjust(a, ctx)
			a.move(DT, ctx.court, ctx.possession.holder == a)
			a.handling.update(DT, a, ctx)
			_game._ball.simulate(DT, ctx.court)
			ctx.events.clear()
			a.update_look(DT)
			if left < 0 and ctx.possession.kick_count > kicks:
				left = i
				played = a.movement_shown()
			if left >= 0:
				_rows.append(_joints("kick", a, i - left))
		var rows := _by_picture()
		var jolt := 0.0
		for f in range(wait, wait + 20):
			for part in PARTS:
				jolt = maxf(jolt, (_at(rows[f], part) - _at(rows[f - 1], part) * 2.0 + _at(rows[f - 2], part)).length() * 60.0)
		print("SLIDE TACKLE %d pictures after %s: %s, jolt %.1f m/s" % [wait, played, a.movement_shown(), jolt])
		_test("after_a_shot_%d" % wait, played == "kick_hard_jog" and a.movement_shown() == SlideTackle.CLIP and jolt < JOLT_MOST)


## While he gets up (either slide) a pass is today's, one of the movements that start from his feet comes only once he stands.
func _check_getting_up() -> void:
	var a := _his_man()
	a.reset_to(Vector3(-4.0, 0.0, 0.0), Vector3.RIGHT)
	a.motion.velocity = Vector3.RIGHT * 1.0
	var aside := Vector3(0.7, 0.0, 0.7).normalized()
	_test("on_his_feet_a_side_pass", SidePass.plays(a, aside, 16.0, 0.3))
	for clip: String in [SlideTackle.CLIP, "tackle_run"]:
		a.animate("tackle_run", 1.0, 0.0, 0.0, clip)
		_test("getting_up_%s_no_side_pass" % clip, not SidePass.plays(a, aside, 16.0, 0.3))
		a.motion.velocity = Vector3.RIGHT * 3.0
		_test("getting_up_%s_no_chip" % clip, ChipPass.movement(a, "pass_long", Vector3.RIGHT, 9.0).is_empty())
		a.motion.velocity = Vector3.RIGHT * 1.0
	# A cross that would come on his chest: not while he lies or gets up (ChestBall).
	var ctx: MatchContext = _game.ctx
	a.motion.velocity = Vector3.ZERO
	for p in ctx.teams[1].outfield():
		p.reset_to(Vector3(-15.0, 0.0, -11.0), Vector3.LEFT)
	var b: Player = ctx.teams[0].outfield().filter(func(p: Player) -> bool: return p != a)[0]
	ctx.ball.place(Vector3(12.0, ctx.ball.radius, 0.0))
	ctx.possession.kicked(b, a, ctx.ball, "pass")
	ctx.ball.kick(LoftedKick.velocity(ctx.ball.position, a.position - ctx.ball.position, 16.0), 0.0)
	_test("getting_up_no_chest", ChestBall.spot(a, ctx).is_empty())
	a._animator.end_action()
	_test("on_his_feet_the_chest", not ChestBall.spot(a, ctx).is_empty())
	a.motion.velocity = Vector3.RIGHT * 3.0
	_test("on_his_feet_a_chip", ChipPass.movement(a, "pass_long", Vector3.RIGHT, 9.0) == ChipPass.AHEAD)


func _his_man() -> Player:
	for p: Player in _game.ctx.teams[0].outfield():
		if BodyDress.is_photo(p.wears.model_scene().get_file().get_basename()):
			return p
	return _game.ctx.teams[0].outfield()[0]


## How far his chest and upper arms are turned from the recording, seen from the hips (degrees, the most).
func _from_file(row: Dictionary) -> float:
	var setup: Dictionary = (Config.get_value("body", "model_clips", {}) as Dictionary)[SlideTackle.CLIP]
	var anim := ModelLibrary.animation_named(str(setup["scene"]), str(setup["anim"]))
	var body: ModelBody = null
	for p: Player in _game.ctx.teams[0].outfield():
		if p.selected:
			body = p._animator.model
	var blender: ClipBlender = body._blender
	var locals: Array[Quaternion] = []
	for i in range(body._skeleton.get_bone_count()):
		locals.append(body._skeleton.get_bone_rest(i).basis.get_rotation_quaternion())
	blender.blend(locals, anim, float(row["moment"]), 1.0, float(row["side"]) < 0.0, 0.0, 1.0)
	var most := 0.0
	for part: String in ["Spine2", "LeftArm", "RightArm"]:
		var turn := Quaternion.IDENTITY
		var bone: int = body._bones[part]
		while bone >= 0 and bone != int(body._bones["Hips"]):
			turn = locals[bone] * turn
			bone = blender.parents[bone]
		most = maxf(most, rad_to_deg((_turn(row, "Hips").inverse() * _turn(row, part)).angle_to(turn)))
	return most


func _at(row: Dictionary, bone: String) -> Vector3:
	return Vector3(row[bone][0], row[bone][1], row[bone][2])


func _beside(row: Dictionary, bone: String) -> Vector3:
	return _at(row, bone) - _at(row, "Hips") if bone != "Hips" else _at(row, bone)


func _turn(row: Dictionary, bone: String) -> Quaternion:
	return Quaternion(row[bone][3], row[bone][4], row[bone][5], row[bone][6]).normalized()


func _test(label: String, good: bool) -> void:
	if not good:
		_failures += 1
		print("TEST FAIL " + label)
