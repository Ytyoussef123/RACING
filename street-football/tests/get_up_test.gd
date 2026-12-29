extends "res://tests/move_film.gd"
## Headless check of the way a player gets back up after a fall with the user's Mixamo "Standing Up 2" and "3" (GetUp): which falls
## play it and which keep the one made before; on every body nothing goes into the ground, nothing jumps, the hands that push him
## up and the foot that carries him stay where they are; his back leans as in the files, no more to the front; he is out of play
## as long as before and gets away as fast. Prints "GET UP TESTS DONE: N failure(s)".

const REAL := "man_0_real"
const BODIES: Array[String] = ["man_0", "man_1", "man_2", "body_0", "body_1", "body_2", "body_3"]
const FALL := 40
## From his hips to his neck, degrees to the front, in his files on the detailed player: moment of the file (s), lean.
const LEANS := {1.18: 100.0, 1.29: 81.0, 1.4: 61.0, 1.51: 43.0, 1.62: 34.0}
const LEAN_MOST := 3.0
## Meters: the lowest joint; a hand that pushes, over the ground; the way it may slide, all in all.
const LOW_LEAST := 0.025
const HAND_LEAST := 0.045
const HAND_SLIDES := 0.012
const FOOT_SLIDES := 0.03
## m/s in one picture, from the moment he lies until he is up: at most (13 in the fall made before).
const JOLT_MOST := 6.0

var _failures := 0


func _ready() -> void:
	_opt["dump"] = "none"
	_opt["body"] = REAL
	for fall: String in ["duel", "belly", "back"]:
		for ball: String in ["left", "right"]:
			await _check("up_%s_%s_%s_stays" % [fall, "sprint" if ball == "left" else "stand", ball], REAL)
	for i in range(BODIES.size()):
		_opt["body"] = BODIES[i]
		await _check("up_%s_run_%s_stays" % [["duel", "back", "belly"][i % 3], ["left", "right"][i % 2]], BODIES[i])
	_opt["body"] = REAL
	var hurt := await _film("up_hurt_stand_left_stays")
	_test("hurt_as_before", not hurt["action"].any(func(clip: String) -> bool: return clip.ends_with(GetUp.UP)))
	await _check_getting_away()
	_check_turns()
	_test("no_fall_forgotten", GetUp._n("falls", []) == ["fall", "fall_light", "fall_back"])
	print("GET UP TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(name: String, body: String) -> void:
	var film := await _film(name)
	var clips: Array = film["action"]
	var label := "%s_%s" % [name.trim_prefix("up_").trim_suffix("_stays"), body]
	_test(label + "_is_his", str(clips[FALL + 1]).ends_with(GetUp.UP))
	if not str(clips[FALL + 1]).ends_with(GetUp.UP):
		return
	var which := str(clips[FALL + 1])
	var up := FALL
	while up < clips.size() and clips[up] == which:
		up += 1
	var low := INF
	var jolt := 0.0
	for f in range(FALL + 25, up + 40):
		for part: String in film["bones"]:
			if not part.ends_with("End"):
				low = minf(low, _place(film, part, f).y)
			if f > FALL + 40:
				var was := _place(film, part, f - 1)
				jolt = maxf(jolt, (_place(film, part, f) - 2.0 * was + _place(film, part, f - 2)).length() * 60.0)
	# The hands that push: from the moment they are down until the first one leaves.
	var setup: Dictionary = GetUp._setup(which)
	var from := FALL + 4
	var pushes := float(setup["hands"]) + 0.12
	while GetUp._moment(which, (from - FALL) / 60.0) < pushes:
		from += 1
	var slides := 0.0
	var hand := INF
	var foot := 0.0
	for f in range(from, up - 4):
		var before_leaving := GetUp._moment(which, (f - FALL) / 60.0) < pushes + 0.24
		for side: String in ["Left", "Right"]:
			if before_leaving:
				hand = minf(hand, _place(film, side + "Hand", f).y)
				slides = maxf(slides, (_place(film, side + "Hand", f) - _place(film, side + "Hand", from)).slide(Vector3.UP).length())
			var toes := _place(film, side + "ToeBase", f)
			var other := _place(film, ("Right" if side == "Left" else "Left") + "ToeBase", f)
			if toes.y < 0.033 and other.y > 0.07:
				foot += (toes - _place(film, side + "ToeBase", f - 1)).slide(Vector3.UP).length()
	var lean := -INF
	var other_lean := 0.0
	# When his own file begins in the movement (tools/players/get_up.py: lies).
	var begins := 0.95 if which.begins_with("fall_back") else 0.87
	for moment: float in LEANS:
		var f := FALL
		while f < up - 1 and GetUp._moment(which, (f - FALL) / 60.0) < begins + moment:
			f += 1
		var more := _lean(film, f) - float(LEANS[moment])
		lean = maxf(lean, more)
		other_lean = maxf(other_lean, absf(more))
	var faces := _across(film, up - 3).cross(Vector3.UP).normalized().dot(_facing(film, up - 3))
	print("GET UP %s: up after %.2f s, lowest %.3f m, jolt %.1f m/s, hands %.3f m over the ground, slide %.1f mm, foot %.0f mm, back %.1f degrees more to the front (%.1f at most)" % [
		label, (up - FALL) / 60.0, low, jolt, hand, slides * 1000.0, foot * 1000.0, lean, other_lean])
	_test(label + "_over_the_ground", low > LOW_LEAST)
	_test(label + "_no_jolt", jolt < JOLT_MOST)
	_test(label + "_palms_on_the_ground", hand > HAND_LEAST and hand < 0.13)
	_test(label + "_hands_stay", slides < HAND_SLIDES)
	_test(label + "_foot_stays", foot < FOOT_SLIDES)
	_test(label + "_looks_where_he_faces", faces > 0.85)
	if body == REAL:
		_test(label + "_back_not_more_to_the_front", lean < LEAN_MOST and other_lean < LEAN_MOST * 2.0)
	if name.contains("duel"):
		var to_ball := (Vector3(2.0, 0.0, 6.0 * (-1.0 if name.contains("left") else 1.0)) - _place(film, "Hips", up)).slide(Vector3.UP).normalized()
		_test(label + "_looks_toward_the_ball", _facing(film, up - 3).dot(to_ball) > 0.5)


## He is free as soon as before, and as far from there once he has run a second, whichever way he goes.
func _check_getting_away() -> void:
	var gone := {"": 0.0, "_old": 0.0}
	for old: String in gone:
		for way: String in ["ahead", "back", "left", "right"]:
			for ball: String in ["left", "right"]:
				var film := await _film("up_duel_run_%s_%s%s" % [ball, way, old])
				var to: Vector3 = {"ahead": Vector3.RIGHT, "back": Vector3.LEFT, "left": Vector3.FORWARD, "right": Vector3.BACK}[way]
				gone[old] += (_place(film, "Hips", 210) - _place(film, "Hips", FALL + 20)).dot(to) / 8.0
	print("GET UP a second after a duel he has made %.2f m, as before %.2f m" % [gone[""], gone["_old"]])
	_test("gets_away_as_before", absf(gone[""] - gone["_old"]) < 0.25)
	var animation := Config.get_section("animation")
	_test("out_of_play_as_long_as_before", is_equal_approx(float(animation["fall_light_up_seconds"]), float(animation["fall_light_seconds"])))


## In a team one fall in a few keeps the way made before; a player who falls comes up on either hip, by where the ball is.
func _check_turns() -> void:
	var p: Player = _cast.values()[0]
	(Config.get_section("animation")["get_up"] as Dictionary)["falls"] = ["fall", "fall_light", "fall_back"]
	p.team.falls = 0
	var his := 0
	for i in range(12):
		his += 0 if GetUp.clip(p, "fall_light", false).is_empty() else 1
	_test("one_in_a_few_as_before", his == 8)
	p.motion.facing = Vector3.RIGHT
	p.ball = _ctx.ball
	_ctx.ball.place(p.position + Vector3.BACK * 5.0)
	var one := GetUp.side(p)
	_ctx.ball.place(p.position + Vector3.FORWARD * 5.0)
	_test("either_side", one == -GetUp.side(p))


func _place(film: Dictionary, part: String, f: int) -> Vector3:
	var at: int = (film["bones"] as Array).find(part) * 7
	var row: Array = film["frames"][f]
	return Vector3(row[at], row[at + 1], row[at + 2])


func _facing(film: Dictionary, f: int) -> Vector3:
	return Vector3(film["facing"][f][0], 0.0, film["facing"][f][1])


func _across(film: Dictionary, f: int) -> Vector3:
	return (_place(film, "LeftUpLeg", f) - _place(film, "RightUpLeg", f)).slide(Vector3.UP)


func _lean(film: Dictionary, f: int) -> float:
	var line := _place(film, "Neck", f) - _place(film, "Hips", f)
	return rad_to_deg(atan2(line.dot(_facing(film, f)), line.y))


func _test(label: String, good: bool) -> void:
	print("TEST %s %s" % ["PASS" if good else "FAIL", label])
	if not good:
		_failures += 1
