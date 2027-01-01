extends Node
## Headless checks of the turns on the spot, with the ball and without (SpotTurn, BallRound, LegsApart), run by CI:
##   godot --headless --path street-football res://tests/spot_turn_test.tscn
## Prints one "TEST PASS" / "TEST FAIL" line per check, then "SPOT TURN TESTS DONE: N failure(s)".

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
## Seconds he stands, walks or jogs with the ball before the stick goes another way.
const BEFORE := 1.2

var _failures := 0


func _ready() -> void:
	_test_time()
	_test_softly()
	_test_sets_off_round()
	_test_at_a_run()
	_test_good_side()
	_test_ball_near()
	_test_kick_waits()
	_test_without_ball()
	_test_seconds()
	_test_look()
	print("SPOT TURN TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


## He has the ball and goes ahead with the stick pushed by `power` (0: stands), then the stick goes `degrees` to his left.
## What happens in the two seconds after: "yaw" (degrees turned), "speed" and "ball" (m from him) at each step.
func _turns(power: float, degrees: float, foot: String = "right", held := false, ball := true, looks := false) -> Dictionary:
	var team := Team.new()
	team.index = 0
	team.attack_sign = 1.0
	team.tuning = AiTuning.for_difficulty("normal")
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.team = team
	team.players.append(p)
	p.preferred_foot = foot
	if looks:
		p.use_model_body()
	p.reset_to(Vector3(-5.0, 0.0, 0.0), Vector3.RIGHT)
	var ctx := MatchContext.new()
	ctx.court = CourtData.load_court("cage_concrete")
	ctx.add_team(team)
	ctx.ball = BallPhysics.new()
	ctx.ball.place(Vector3(-4.5 if ball else 15.0, float(Config.get_value("ball", "radius", 0.11)), 0.0 if ball else 9.0))
	if ball:
		ctx.possession.take(p, ctx.ball)
	var out := {"yaw": [], "speed": [], "ball": [], "spin": [], "hips": [], "chest": [], "sole": 9.0, "foot": 0.0, "keeps": true}
	var from := 0.0
	var yaw := 0.0
	var was := Vector3.RIGHT
	for i in range(int((BEFORE + 2.0) / DT)):
		var intent := PlayerIntent.new()
		var after := i * DT >= BEFORE
		intent.move = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degrees)) if after else Vector3.RIGHT * power
		intent.pass_held = held and after
		p.intent = intent
		DribbleAssist.adjust(p, ctx)
		p.move(DT, ctx.court, ctx.possession.holder == p)
		p.handling.update(DT, p, ctx)
		ctx.ball.step(DT)
		if looks:
			p.update_look(DT)
		var turned := rad_to_deg(was.signed_angle_to(p.motion.facing, Vector3.UP))
		was = p.motion.facing
		if not after:
			continue
		yaw += turned
		out["yaw"].append(yaw)
		out["spin"].append(turned / DT)
		out["speed"].append(Steering.flat(p.motion.velocity).length())
		out["ball"].append(p.flat_distance_to(ctx.ball.position))
		out["keeps"] = out["keeps"] and (not ball or ctx.possession.holder == p)
		if looks:
			_look(p, ctx, out)
	p.free()
	return out


## Where his hips and his shoulders look, and how near a sole is to the top of the ball.
func _look(p: Player, ctx: MatchContext, out: Dictionary) -> void:
	var s: Skeleton3D = p._animator.model._skeleton
	var at := func(bone: String) -> Vector3: return s.global_transform * s.get_bone_global_pose(p._animator.model._bones[bone]).origin
	for part: Array in [["hips", "LeftUpLeg", "RightUpLeg"], ["chest", "LeftArm", "RightArm"]]:
		var across: Vector3 = at.call(part[1]) - at.call(part[2])
		out[part[0]].append(rad_to_deg(Vector3.RIGHT.signed_angle_to(across.cross(Vector3.UP).normalized(), Vector3.UP)))
	for i in range(2):
		var toes: Vector3 = at.call(["LeftToeBase", "RightToeBase"][i])
		var top := ctx.ball.position + Vector3.UP * float(Config.get_value("ball", "radius", 0.11))
		if toes.distance_to(top) < out["sole"] and toes.y > top.y:
			out["sole"] = toes.distance_to(top)
			out["foot"] = -1.0 if i == 0 else 1.0


## Seconds until he has turned `share` of `degrees`.
func _when(list: Array, degrees: float, share: float) -> float:
	for i in range(list.size()):
		if list[i] * signf(degrees) >= absf(degrees) * share:
			return (i + 1) * DT
	return 9.0


func _fastest(list: Array) -> float:
	var most := 0.0
	for x: float in list:
		most = maxf(most, absf(x))
	return most


func _test_time() -> void:
	for power: float in [0.0, 0.4]:
		var name := "standing" if power == 0.0 else "walking"
		for degrees: float in [90.0, -90.0]:
			var t := _when(_turns(power, degrees)["yaw"], degrees, 0.9)
			_check("%s, a quarter turn %s takes 0.26 to 0.45 s" % [name, "left" if degrees > 0.0 else "right"], t >= 0.26 and t <= 0.45, "%.2f" % t)
		var half := _when(_turns(power, -180.0)["yaw"], -180.0, 0.9)
		_check("%s, a half turn takes 0.42 to 0.75 s" % name, half >= 0.42 and half <= 0.75, "%.2f" % half)


## No step at full speed at once, no dead stop.
func _test_softly() -> void:
	var spin: Array = _turns(0.0, 90.0)["spin"]
	var most := _fastest(spin)
	_check("he never whips round", most < 420.0, "%.0f degrees/s" % most)
	_check("the turn gathers speed", absf(spin[1]) < most * 0.5, "%.0f of %.0f" % [spin[1], most])
	var hardest := 0.0
	for i in range(1, spin.size()):
		hardest = maxf(hardest, absf(spin[i] - spin[i - 1]))
	_check("and dies softly", hardest < most * 0.3, "%.0f of %.0f in one step" % [hardest, most])


func _test_sets_off_round() -> void:
	for degrees: float in [90.0, 180.0, -135.0]:
		var r := _turns(0.0, degrees)
		var early := 0.0
		for i in range(r["yaw"].size()):
			if absf(degrees) - absf(r["yaw"][i]) > 60.0:
				early = maxf(early, r["speed"][i])
		_check("%.0f degrees: he does not run sideways or backward under his body" % degrees, early < 1.1, "%.1f m/s" % early)
		_check("%.0f degrees: he is on his way soon" % degrees, r["speed"][int(0.95 / DT)] > 3.0, "%.1f m/s after 0.95 s" % r["speed"][int(0.95 / DT)])


## At a run he goes the new way as quickly as before.
func _test_at_a_run() -> void:
	var r := _turns(1.0, 90.0)
	var slowest := 9.0
	for i in range(int(0.5 / DT)):
		slowest = minf(slowest, r["speed"][i])
	_check("at a run a quarter turn does not stop him", slowest > 2.0, "%.1f m/s" % slowest)
	_check("and his body comes round in less than 0.4 s", _when(r["yaw"], 90.0, 0.9) < 0.4, "%.2f" % _when(r["yaw"], 90.0, 0.9))


func _test_good_side() -> void:
	_check("right-footed he turns right round to his right", _turns(0.0, 180.0, "right")["yaw"][30] < -60.0)
	_check("left-footed to his left", _turns(0.0, 180.0, "left")["yaw"][30] > 60.0)


func _test_ball_near() -> void:
	for power: float in [0.0, 0.4, 1.0]:
		for degrees: float in [45.0, 90.0, 135.0, 180.0, -90.0, -135.0]:
			var r := _turns(power, degrees)
			_check("the ball comes round with him (%.1f, %.0f)" % [power, degrees], _fastest(r["ball"]) < 0.95 and r["keeps"], "%.2f m" % _fastest(r["ball"]))


## A kick must not wait for a calm turn.
func _test_kick_waits() -> void:
	var t := _when(_turns(0.0, 90.0, "right", true)["yaw"], 90.0, 0.9)
	_check("with a pass held he turns as quickly as before", t < 0.26, "%.2f" % t)


func _test_without_ball() -> void:
	for degrees in [90.0, -90.0]:
		var quarter := _when(_turns(0.0, degrees, "right", false, false)["yaw"], degrees, 0.9)
		_check("without the ball a quarter turn takes 0.25 to 0.45 s (%d)" % int(degrees), quarter >= 0.25 and quarter <= 0.45, "%.2f" % quarter)
	# Right-footed, he goes round to his right.
	var r := _turns(0.0, 180.0, "right", false, false)
	var first := _when(r["yaw"], -90.0, 1.0)
	var half := _when(r["yaw"], -180.0, 0.97)
	_check("without the ball half a turn takes 0.6 to 0.85 s, the first half of it less than the rest", half >= 0.6 and half <= 0.85 and first < half - first, "%.2f, the first quarter %.2f" % [half, first])
	_check("without the ball he does not run backward under his body", _fastest_before(r, 110.0) < 1.1, "%.1f m/s" % _fastest_before(r, 110.0))
	_check("without the ball he is on his way soon", r["speed"][int(1.0 / DT)] > 2.5, "%.1f m/s after 1 s" % r["speed"][int(1.0 / DT)])
	_check("running, without the ball, a quarter turn is not slower", _when(_turns(1.0, 90.0, "right", false, false)["yaw"], 90.0, 0.9) < 0.42)


## The fastest he goes before he has turned this far.
func _fastest_before(r: Dictionary, degrees: float) -> float:
	var most := 0.0
	for i in range(r["yaw"].size()):
		if absf(r["yaw"][i]) > degrees:
			break
		most = maxf(most, r["speed"][i])
	return most


func _test_seconds() -> void:
	var spot := SpotTurn.new()
	spot.update(0.0, true)
	for degrees: float in [30.0, 90.0, 180.0]:
		var left := deg_to_rad(degrees)
		var steps := 0
		while left > 0.001 and steps < 300:
			left -= spot.step(left, 9.0, 1.0, DT)
			steps += 1
		_check("it knows how long %.0f degrees take" % degrees, absf(steps * DT - spot.seconds(deg_to_rad(degrees))) < 0.06, "%.2f, said %.2f" % [steps * DT, spot.seconds(deg_to_rad(degrees))])


## What is seen: shoulders first, then hips; the sole on the ball in a half turn, with his good foot.
func _test_look() -> void:
	var quarter := _turns(0.0, 90.0, "right", false, true, true)
	var i := int(0.12 / DT)
	_check("his shoulders lead his hips", quarter["chest"][i] > quarter["hips"][i] + 4.0, "%.0f, hips %.0f" % [quarter["chest"][i], quarter["hips"][i]])
	for foot: String in ["right", "left"]:
		var half := _turns(0.0, 180.0, foot, false, true, true)
		_check("a half turn: his %s sole rolls the ball back" % foot, half["sole"] < 0.12 and half["foot"] == (1.0 if foot == "right" else -1.0), "%.2f m, foot %d" % [half["sole"], half["foot"]])
