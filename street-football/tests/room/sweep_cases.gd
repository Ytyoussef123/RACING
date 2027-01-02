class_name SweepCases
extends RoomList
## Every movement at every pace and in every direction (tests/sweep.gd): "<what>_<pace>_<degrees, + to his left>".
##   go       he stands, sets off that way at that pace, and stops
##   turn     he goes straight on, then that way; turn_ball: the same with the ball
##   look     he goes that way and looks ahead (side steps, backward, diagonals); here sprint is his run
##   away     he goes back, looking ahead, then turns and runs on the same way; curve: he runs round in a circle (+: to his left), its width
##            by the degrees (45: wide, 90, 135: tight); circle: round on himself as he stands (walk), walks (run) or jogs (sprint)
##   tired    he sets off and runs on, out of breath (Stamina)
##   pass, long, through   at that pace he plays it that way
##   receive  at that pace he gets a ball that comes from there
##   shot_<type>, skill_<which>   at that pace
## Then the situations with an opponent, and each recorded movement alone.

const PACES: Array[String] = ["walk", "run", "sprint"]
const WAYS: Array[int] = [0, 45, 90, 135, 180, -135, -90, -45]
const SHOTS := {"soft": ["", 8], "hard": ["", 40], "low": ["low", 30], "curl": ["curl", 32], "chip": ["chip", 20]}
const SKILLS: Array[String] = ["step_over", "step_over_right", "elastico", "elastico_right", "rainbow", "nutmeg", "drag_back", "heel_flick", "dodge_right", "dodge_left"]
const DUELS: Array[String] = ["tackle_won", "tackle_missed", "tackle_slide", "foul_behind", "shoulder_won", "shoulder_lost", "face_to_face", "side_by_side", "jockey", "save",
	"roulette", "keeper_throw", "keeper_throw_low", "keeper_kick", "volley", "cross_run", "cross_run_right", "cross_stand", "control_turn", "stand", "walk_stop", "weave", "dribble_weave",
	"dribble_weave_sprint", "dribble_circle", "x_circle360"]
## Where he starts so that he is in the middle of the court when it happens.
const STARTS := {"stand": 0.0, "walk": -2.0, "run": -6.0, "sprint": -9.0}


static func sweep() -> Dictionary:
	var all := RoomList.everything()
	var out := {}
	for pace in PACES:
		for way in WAYS:
			for what: String in ["go", "turn", "turn_ball", "look", "pass", "long", "through", "receive"]:
				if what in ["turn", "turn_ball"] and way == 0:
					continue
				out["%s_%s_%d" % [what, pace, way]] = _one(what, pace, way)
		out["tired_%s_0" % pace] = _one("tired", pace, 0)
		for side: int in [1, -1]:
			out["away_%s_%d" % [pace, 180 * side]] = _one("away", pace, 180 * side)
			out["circle_%s_%d" % [pace, 180 * side]] = _one("circle", pace, 180 * side)
			for way: int in [45, 90, 135]:
				out["curve_%s_%d" % [pace, way * side]] = _one("curve", pace, way * side)
		for shot: String in SHOTS:
			out["shot_%s_%s" % [shot, pace]] = _one("shot", pace, 0, shot)
		for skill in SKILLS:
			out["skill_%s_%s" % [skill, pace]] = all["t_%s_%s" % [skill, pace]]
	for name in DUELS:
		if all.has(name):
			out[name] = all[name]
	for clip in movements():
		if all.has("only_" + clip):
			out["only_" + clip] = all["only_" + clip]
	return out


static func _one(what: String, pace: String, way: int, shot: String = "") -> Dictionary:
	var x: float = STARTS["stand" if what in ["go", "look", "away", "curve", "circle", "tired"] else pace]
	var cast := {"A": MotionLabCases._at(TEO, x, 0.0)}
	var there := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(way))
	if what in ["pass", "long", "through"]:
		var far := there * (9.0 if what != "long" else 15.0)
		cast["B"] = MotionLabCases._at(YANIS, clampf(far.x + 1.0, -17.0, 17.0), clampf(far.z, -9.0, 9.0), -there)
	elif what == "receive":
		# B is the one it is about: the ball comes to him from there.
		var from := there * 9.0
		cast["B"] = MotionLabCases._at(YANIS, x, 0.0)
		cast["A"] = MotionLabCases._at(TEO, clampf(from.x, -17.0, 17.0), clampf(from.z, -9.0, 9.0), -there)
	elif what == "shot":
		cast["A"] = MotionLabCases._at(TEO, x + 6.0, 1.0)
		cast["K"] = MotionLabCases._at(KEEPER, 20.2, 0.0, Vector3.LEFT)
	return {"play": "_sweep_" + what.trim_suffix("_ball"), "act": [pace, way, shot], "frames": {"receive": 130, "go": 135, "curve": 180}.get(what, 120), "skip": 30,
		"free": what in ["go", "turn", "look", "away", "curve", "circle", "tired"], "cast": cast}


static func about_sweep(name: String) -> String:
	return "B" if name.begins_with("receive") or name.begins_with("first_") else MotionLabCases.about(name) if not name.begins_with("shot") and not name.begins_with("skill") else "A"


func _paced(p: Player) -> void:
	p.intent.walk = act[0] == "walk"
	p.intent.sprint = act[0] == "sprint"


func _way() -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(float(act[1])))


func _sweep_go(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	_paced(cast["A"])
	cast["A"].intent.move = _way() if i > 40 and i < 100 else Vector3.ZERO


func _sweep_turn(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	_paced(cast["A"])
	cast["A"].intent.move = Vector3.RIGHT if i < 70 else _way()


func _sweep_look(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = _way() * {"walk": 0.35, "run": 0.7, "sprint": 1.0}[act[0]] if i > 35 and i < 115 else Vector3.ZERO
	cast["A"].intent.face = Vector3.RIGHT


func _sweep_tired(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	_paced(cast["A"])
	cast["A"].energy = 0.0
	cast["A"].intent.move = Vector3.RIGHT if i > 35 else Vector3.ZERO


func _sweep_away(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	a.intent.move = Vector3.LEFT * {"walk": 0.35, "run": 0.7, "sprint": 1.0}[act[0]] if i > 35 else Vector3.ZERO
	a.intent.sprint = act[0] == "sprint" and i > 90
	# A little to one side, so that he knows which way round.
	a.intent.face = Vector3.RIGHT if i < 90 else Vector3.ZERO
	if i >= 90 and i < 96:
		a.intent.move = a.intent.move.rotated(Vector3.UP, 0.1 * signf(act[1]))


func _sweep_curve(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	_paced(cast["A"])
	# A whole circle in 5, 2.5 or 1.7 seconds.
	cast["A"].intent.move = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(act[1]) * 1.6 * maxf(0.0, i - 70) / 60.0) if i > 35 else Vector3.ZERO


func _sweep_circle(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	a.intent.walk = act[0] == "run"
	var goes: float = {"walk": 0.0, "run": 1.0, "sprint": 0.6}[act[0]]
	var spins := Vector3.RIGHT.rotated(Vector3.UP, signf(act[1]) * TAU * clampf((i - 70) / 66.0, 0.0, 1.0))
	a.intent.move = spins * goes if i > 35 else Vector3.ZERO
	a.intent.face = spins


func _sweep_pass(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_sends(cast, ctx)
	cast["A"].intent.pass_pressed = i == 65


func _sweep_long(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_sends(cast, ctx)
	cast["A"].intent.pass_pressed = i == 65
	cast["A"].intent.pass_lofted = i == 65


func _sweep_through(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_sends(cast, ctx)
	cast["A"].intent.through_pressed = i == 65


func _sends(cast: Dictionary, ctx: MatchContext) -> void:
	var a: Player = cast["A"]
	_paced(a)
	a.intent.move = Vector3.RIGHT
	a.intent.aim = Steering.flat(cast["B"].position - a.position).normalized()
	_receive(cast["B"], ctx, Vector3.ZERO)


func _sweep_receive(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var b: Player = cast["B"]
	var a: Player = cast["A"]
	a.intent.aim = Steering.flat(b.position + b.motion.velocity * 0.7 - a.position).normalized()
	a.intent.pass_pressed = i == 34
	_paced(b)
	b.intent.move = Vector3.RIGHT
	if ctx.possession.pass_target == b:
		b.intent = ReceiveAssist.apply(b, b.intent, ctx)


func _sweep_shot(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var shot: Array = SHOTS[act[2]]
	_shoot(cast, ctx, i, str(shot[0]), int(shot[1]), Vector3(1.0, 0.0, 0.1))
	_paced(cast["A"])
