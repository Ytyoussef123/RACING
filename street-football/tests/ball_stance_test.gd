extends Node
## Headless checks of how he holds his body with the ball (BallStance), run by CI:
##   godot --headless --path street-football res://tests/ball_stance_test.tscn
## Prints one "TEST PASS" / "TEST FAIL" line per check, then "BALL STANCE TESTS DONE: N failure(s)".

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
## Seconds he goes straight on before the stick goes another way, and how long he is looked at after.
const BEFORE := 1.5
const AFTER := 1.2

var _failures := 0


func _ready() -> void:
	var numbers: Dictionary = Config.get_value("animation", "with_ball", {})
	var kept := numbers.duplicate()
	for man: String in ["man_0", "body_1"]:
		var label := "his man" if man == "man_0" else "an opponent"
		var now := {}
		var old := {}
		for degrees in [0.0, 90.0, -90.0, 150.0]:
			now[degrees] = _goes(man, degrees, false)
		now["sprint"] = _goes(man, 0.0, true)
		now["alone"] = _goes(man, 90.0, false, false)
		for off in ["crouch", "lean", "hips_over", "arms_weight", "wide"]:
			numbers[off] = 0.0
		for degrees in [0.0, 90.0, -90.0, 150.0]:
			old[degrees] = _goes(man, degrees, false)
		old["sprint"] = _goes(man, 0.0, true)
		old["alone"] = _goes(man, 90.0, false, false)
		for key: String in kept:
			numbers[key] = kept[key]
		print("STANCE %s: hips straight on %.2f (without %.2f), lowest in turns %.2f %.2f %.2f (without %.2f %.2f %.2f), aside %.0f %.0f, hand %.2f %.2f, to the front %.0f (without %.0f), jolt %.1f (without %.1f)" % [label,
			now[0.0]["hips"], old[0.0]["hips"], now[90.0]["low"], now[-90.0]["low"], now[150.0]["low"], old[90.0]["low"], old[-90.0]["low"], old[150.0]["low"],
			now[90.0]["aside"], now[-90.0]["aside"], now[90.0]["hand"], now[-90.0]["hand"], now[90.0]["front"], old[90.0]["front"], now[90.0]["jolt"], old[90.0]["jolt"]])
		_check(label + " goes on tall with the ball", old[0.0]["hips"] - now[0.0]["hips"] < 0.045)
		for degrees in [90.0, -90.0, 150.0]:
			_check("%s sinks on his knees in a turn of %d degrees" % [label, int(degrees)], now[0.0]["hips"] - now[degrees]["low"] > 0.11, str(now[0.0]["hips"] - now[degrees]["low"]))
			_check("%s does not bend his back to the front in it (%d)" % [label, int(degrees)], now[degrees]["front"] < old[degrees]["front"] + 3.0, "%s %s" % [now[degrees]["front"], old[degrees]["front"]])
			_check("%s has no jolt in it (%d)" % [label, int(degrees)], now[degrees]["jolt"] < maxf(4.0, old[degrees]["jolt"] * 1.35), "%s %s" % [now[degrees]["jolt"], old[degrees]["jolt"]])
		_check(label + " leans to the side he wants to go", now[90.0]["aside"] > 12.0 and now[-90.0]["aside"] < -12.0, "%s %s" % [now[90.0]["aside"], now[-90.0]["aside"]])
		_check(label + " opens the arm on the outside", now[90.0]["hand"] > old[90.0]["hand"] + 0.15 and now[-90.0]["hand"] > old[-90.0]["hand"] + 0.15, "%.2f %.2f (without %.2f %.2f)" % [now[90.0]["hand"], now[-90.0]["hand"], old[90.0]["hand"], old[-90.0]["hand"]])
		_check(label + " sprints as before", absf(now["sprint"]["hips"] - old["sprint"]["hips"]) < 0.02)
		_check(label + " without the ball is as before", absf(now["alone"]["low"] - old["alone"]["low"]) < 0.005)
	print("BALL STANCE TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


## He goes straight on with the ball, then the stick goes `degrees` to his left. Before: "hips" (mean height). After: "low" (lowest hips), "aside" (most his
## back leans to his left, or right for a turn there, degrees), "front" (most to the front), "hand" (highest hand from his shoulder, m), "jolt" (most his
## hips change their speed beside him in one picture, m/s).
func _goes(body: String, degrees: float, sprint: bool, ball := true) -> Dictionary:
	var team := Team.new()
	team.index = 0
	team.attack_sign = 1.0
	team.tuning = AiTuning.for_difficulty("normal")
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.team = team
	team.players.append(p)
	p.use_model_body("res://assets/art/players/bodies/%s.glb" % body)
	p.reset_to(Vector3(-7.0, 0.0, 0.0), Vector3.RIGHT)
	var ctx := MatchContext.new()
	ctx.court = CourtData.load_court("cage_concrete")
	ctx.add_team(team)
	ctx.ball = BallPhysics.new()
	ctx.ball.place(Vector3(-6.5 if ball else 15.0, float(Config.get_value("ball", "radius", 0.11)), 0.0 if ball else 9.0))
	if ball:
		ctx.possession.take(p, ctx.ball)
	var out := {"hips": 0.0, "low": INF, "aside": 0.0, "front": -90.0, "hand": -INF, "jolt": 0.0}
	var counted := 0
	var hips_was := Vector3.INF
	var went := Vector3.INF
	for i in range(int((BEFORE + AFTER) / DT)):
		var after := i * DT >= BEFORE
		var intent := PlayerIntent.new()
		intent.move = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degrees)) if after else Vector3.RIGHT
		intent.sprint = sprint
		p.intent = intent
		DribbleAssist.adjust(p, ctx)
		p.move(DT, ctx.court, ctx.possession.holder == p)
		p.handling.update(DT, p, ctx)
		ctx.ball.step(DT)
		p.update_look(DT)
		var s: Skeleton3D = p._animator.model._skeleton
		var at := func(bone: String) -> Vector3: return s.global_transform * s.get_bone_global_pose(p._animator.model._bones[bone]).origin
		var hips: Vector3 = at.call("Hips")
		var back: Vector3 = at.call("Neck") - hips
		var faces := Vector3(p._animator.model.way().z.x, 0.0, p._animator.model.way().z.z).normalized()
		var left := Vector3(faces.z, 0.0, -faces.x)
		var beside := hips - p.position
		if i > 30:
			if went != Vector3.INF:
				out["jolt"] = maxf(out["jolt"], ((beside - hips_was) / DT - went).length())
			went = (beside - hips_was) / DT
		hips_was = beside
		if not after:
			if i > 45:
				out["hips"] += hips.y
				counted += 1
			continue
		out["low"] = minf(out["low"], hips.y)
		out["front"] = maxf(out["front"], rad_to_deg(atan2(back.dot(faces), back.y)))
		var aside := rad_to_deg(atan2(back.dot(left), back.y))
		if absf(aside) > absf(out["aside"]) and signf(aside) == signf(degrees):
			out["aside"] = aside
		var outside := "RightHand" if degrees > 0.0 else "LeftHand"
		out["hand"] = maxf(out["hand"], (at.call(outside) - at.call("Neck")).y)
	out["hips"] /= maxi(1, counted)
	p.free()
	return out
