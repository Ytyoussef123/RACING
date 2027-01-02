class_name PassCases
extends BallCases
## Situations of passes and receiving (stage 6 of the plan), for the test room, the sweep and pass_kinds_test: "<what>_<pace>_<degrees, + to his left>".
##   outside  he plays it to the side of his better foot, a defender in front of him
##   driven   a hard ball to a teammate far away
##   pressed  a man runs beside him, on that side (first number), as he plays it straight on
##   same     the same pass once more, with another number of kicks before it
##   far      a long ball in the air
##   first    a ball comes to him as he runs, he plays it on to that side the first time he touches it (about B)

static func passes() -> Dictionary:
	var out := {}
	for pace in PACES:
		for way: int in [-40, -65]:
			out["outside_%s_%d" % [pace, way]] = _one_pass("outside", pace, way, 7.5)
			out["outside_%s_%d" % [pace, way]]["cast"]["D"] = MotionLabCases._at(MotionLabCases.DEFENDER, 0.0, 0.0, Vector3.LEFT)
		for way: int in [0, 25, -25]:
			out["driven_%s_%d" % [pace, way]] = _one_pass("driven", pace, way, 15.0)
		for side: int in [70, -70]:
			out["pressed_%s_%d" % [pace, side]] = _one_pass("pressed", pace, 0, 7.0)
			out["pressed_%s_%d" % [pace, side]]["act"][1] = side
			out["pressed_%s_%d" % [pace, side]]["cast"]["D"] = MotionLabCases._at(MotionLabCases.DEFENDER, 0.0, 0.0)
		for k in range(4):
			out["same_%s_%d" % [pace, k]] = _one_pass("same", pace, 20, 5.0 + 4.0 * (k % 2))
			out["same_%s_%d" % [pace, k]]["act"][2] = str(k)
			out["far_%s_%d" % [pace, k]] = _one_pass("far", pace, 15, 17.0 + 5.0 * (k % 2))
			out["far_%s_%d" % [pace, k]]["act"][2] = str(k)
		for way: int in [60, -60]:
			var x: float = STARTS[pace]
			var there := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(way))
			var from := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(-way * 0.5))
			out["first_%s_%d" % [pace, way]] = {"play": "_kind_first", "act": [pace, way, ""], "frames": 130, "skip": 30, "cast": {
				"B": MotionLabCases._at(TEO, x, 0.0), "A": MotionLabCases._at(JAYLEN, x + 2.0 + from.x * 9.0, from.z * 9.0, -from),
				"C": MotionLabCases._at(YANIS, x + 5.0 + there.x * 8.0, there.z * 8.0, -there)}}
	return out


static func _one_pass(what: String, pace: String, way: int, far: float) -> Dictionary:
	var x: float = STARTS[pace]
	var there := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(way))
	var at := Vector3(x + (0.0 if pace == "walk" else 4.0), 0.0, 0.0) + there * far
	return {"play": "_kind_" + what, "act": [pace, way, ""], "frames": 130, "skip": 30,
		"cast": {"A": MotionLabCases._at(TEO, x, 0.0), "B": MotionLabCases._at(YANIS, clampf(at.x, -17.0, 17.0), clampf(at.z, -9.0, 9.0), -there)}}


func _kind_outside(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_sends(cast, ctx)
	cast["A"].intent.pass_pressed = i == 65
	# He goes back in front of him.
	cast["D"].position = Steering.flat(cast["A"].position) + Vector3.RIGHT * 2.2 + Vector3.FORWARD * 0.4
	cast["D"].motion.velocity = cast["A"].motion.velocity
	cast["D"].motion.facing = Vector3.LEFT


func _kind_driven(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_sends(cast, ctx)
	cast["A"].intent.pass_pressed = i == 65


func _kind_pressed(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_sends(cast, ctx)
	cast["A"].intent.pass_pressed = i == 65 + int(act[2])
	var side := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(float(act[1])))
	cast["D"].position = Steering.flat(cast["A"].position) + side * 1.25
	cast["D"].motion.velocity = cast["A"].motion.velocity
	cast["D"].motion.facing = Vector3.RIGHT


func _kind_first(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var b: Player = cast["B"]
	_sweep_receive(cast, ctx, i)
	if ctx.possession.pass_target == b and ctx.possession.holder == null:
		var left := FirstTouch.seconds_to_foot(b, ctx)
		b.intent.aim = Steering.flat(cast["C"].position - b.position).normalized()
		b.intent.pass_pressed = left > 0.2 and left <= 0.2 + 1.0 / 60.0
	_receive(cast["C"], ctx, Vector3.ZERO)


## The same with nobody near.
func _kind_alone(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_sends(cast, ctx)
	cast["A"].intent.pass_pressed = i == 65 + int(act[2])


func _kind_same(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_sends(cast, ctx)
	if i == 60:
		ctx.possession.kick_count = 7 + int(act[2])
	cast["A"].intent.pass_pressed = i == 65


func _kind_far(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_kind_same(cast, ctx, i)
	cast["A"].intent.pass_lofted = i == 65
