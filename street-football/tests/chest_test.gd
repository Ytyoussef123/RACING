extends "res://tests/chest_film.gd"
## Headless check of the control with the chest (ChestTouch, the user's Mixamo "Receive"): which balls it plays for and which
## keep the raised foot or the ground control; the ball lies on his chest and goes down with it, falls past his knees and
## stays a step in front of him; his back leans as in the file, no more to the front; a kick asked meanwhile waits for the
## ball to be low; a heavy touch bounces off him.
## Prints "CHEST TESTS DONE: N failure(s)".

const CHEST: Array[String] = ["front", "right30", "right80", "left80", "stays_front", "back_to_goal", "walk", "over_front", "over_right", "over_left", "cross_goal"]
const OTHERS := {"chip": "receive_air", "sprint": "receive_air", "behind": "receive_air", "over_wide": "receive_air", "run_front": "receive"}
## From his hips to his neck, degrees to the front, in the file: pictures after the ball meets his chest, lean.
const LEANS := {-8: -4.0, -4: -13.0, 0: -16.0, 4: -10.0, 8: -2.0, 12: 2.0, 16: 5.0, 20: 6.0, 24: 6.0}
const LEAN_MOST := 4.5
## The skin in the middle of his chest beside the bone Spine2 in his file (m, for a man of 1.831), and the ball as it is drawn.
const BREAST := Vector3(0.0, 0.045, 0.205)
const TALL := 1.831
const BALL := 0.122
const BALL_LIFT := 0.022
## Meters: the ball from where it lies on his chest while it goes down with it; from the bones of his legs while it falls;
## in front of him when it is down (at least, at most).
const ON_CHEST_MOST := 0.075
const LEGS_LEAST := 0.15
const DOWN_LEAST := 0.35
const DOWN_MOST := 1.1

var _failures := 0


func _ready() -> void:
	_dump = "none"
	_ring = false
	_to = 0.8
	await _open()
	for name in CHEST:
		await _check_chest(name)
	for name: String in OTHERS:
		var rows := await _rows_of(name)
		_test("%s_keeps_%s" % [name, OTHERS[name]], str(rows.get(0, {}).get("action", "")) == OTHERS[name])
	_asks = 6
	for name: String in ["right30", "over_front"]:
		await _rows_of(name)
		print("CHEST %s, a pass asked at 0.10 s: it leaves at %.2f s, %.2f m high" % [name, _kicked.x, _kicked.y])
		_test(name + "_kick_waits_for_the_ball", _kicked.x < 0.65 and _kicked.y < 0.35)
	_asks = -1
	_clean = false
	for name: String in ["front", "over_right"]:
		var rows := await _rows_of(name)
		var away := _ball_at(rows[24]) - _place(rows[24])
		_test(name + "_heavy_touch_bounces_off", not bool(rows[12]["has"]) and Vector2(away.x, away.z).length() > 0.9)
	print("CHEST TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Picture after the ball -> his bones, the ball and what he does.
func _rows_of(name: String) -> Dictionary:
	_kicked = Vector3.INF
	var contact := await _receive(name, -1)
	_kicked = Vector3.INF
	_rows.clear()
	var rows := {}
	if contact >= 0:
		await _receive(name, contact)
		for row: Dictionary in _rows:
			rows[int(row["frame"])] = row
	return rows


func _check_chest(name: String) -> void:
	var rows := await _rows_of(name)
	_test(name + "_on_his_chest", str(rows.get(0, {}).get("action", "")) == ChestTouch.ACTION)
	if rows.is_empty():
		return
	var tall := _tall()
	var side := float(rows[0]["side"])
	var off := 0.0
	for f in range(0, 5):
		off = maxf(off, _ball_at(rows[f]).distance_to(_on_chest(rows[f], tall)))
	var legs := INF
	for f in range(6, 22):
		legs = minf(legs, _from_legs(rows[f]))
	var lean := -INF
	var other := 0.0
	for f: int in LEANS:
		var more := _lean(rows[f]) - float(LEANS[f])
		lean = maxf(lean, more)
		other = maxf(other, absf(more))
	var down := 6
	while down < 40 and _ball_at(rows[down]).y > 0.16:
		down += 1
	var way := _ball_at(rows[down]) - _place(rows[down])
	var ahead := Vector2(way.x, way.z).length()
	print("CHEST %s (side %d): ball %.1f cm from its place on his chest, %.2f m high; %.0f cm from the bones of his legs; back %.0f degrees more to the front than the file at most (%.0f either way); down after %d pictures, %.2f m from him"
		% [name, int(side), off * 100.0, _ball_at(rows[0]).y, legs * 100.0, lean, other, down, ahead])
	_test(name + "_goes_down_with_his_chest", off < ON_CHEST_MOST and _ball_at(rows[4]).y < _ball_at(rows[0]).y - 0.05)
	_test(name + "_falls_past_his_knees", legs > LEGS_LEAST)
	_test(name + "_back_as_in_the_file", lean < LEAN_MOST)
	_test(name + "_down_in_front_of_him", down < 30 and ahead > DOWN_LEAST and ahead < DOWN_MOST and bool(rows[down]["has"]))


## Where the middle of the ball is when it lies on his chest.
func _on_chest(row: Dictionary, tall: float) -> Vector3:
	var turn := Basis(Quaternion(row["Spine2"][3], row["Spine2"][4], row["Spine2"][5], row["Spine2"][6]))
	return _joint(row, "Spine2") + turn * (BREAST * tall / TALL + Vector3.BACK * BALL) + Vector3.DOWN * BALL_LIFT


func _tall() -> float:
	for p: Player in _game.ctx.teams[0].outfield():
		if p.selected:
			return p.height
	return TALL


func _from_legs(row: Dictionary) -> float:
	var ball := _ball_at(row)
	var near := INF
	for leg: String in ["Left", "Right"]:
		for part: Array in [["UpLeg", "Leg"], ["Leg", "Foot"]]:
			near = minf(near, ball.distance_to(Geometry3D.get_closest_point_to_segment(ball, _joint(row, leg + part[0]), _joint(row, leg + part[1]))))
	return near


## Degrees from upright to the front (the way his shoulders face), from his hips to his neck.
func _lean(row: Dictionary) -> float:
	var across := _joint(row, "LeftArm") - _joint(row, "RightArm")
	var front := across.cross(Vector3.UP)
	front = Vector3(front.x, 0.0, front.z).normalized()
	var line := _joint(row, "Neck") - _joint(row, "Hips")
	return rad_to_deg(atan2(line.dot(front), line.y))


func _joint(row: Dictionary, bone: String) -> Vector3:
	return Vector3(row[bone][0], row[bone][1], row[bone][2])


func _ball_at(row: Dictionary) -> Vector3:
	return Vector3(row["ball"][0], row["ball"][1], row["ball"][2])


func _place(row: Dictionary) -> Vector3:
	return Vector3(row["place"][0], 0.0, row["place"][1])


func _test(name: String, passed: bool) -> void:
	print("TEST %s %s" % ["PASS" if passed else "FAIL", name])
	if not passed:
		_failures += 1
