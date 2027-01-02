class_name BallCases
extends SweepCases
## Situations of the ball at his feet (stage 5 of the plan), for the test room, the sweep and touch_test: "<what>_<pace>_<degrees, + to his left>".
##   halt      he goes that way with the ball and lets go of the stick
##   taps      he stands with the ball, a defender in front of him
##   roll      he stands with the ball and wants to go that way, slowly
##   tight     he goes slowly with the ball, a defender goes back in front of him, close
##   poke      he goes with the ball, a defender runs at it from that side and would be there first
##   shield    he stands with the ball, a man comes up to him from that side and goes round him
##   rest_pass he stands with his sole on the ball and passes it that way
##   burst     he stands with his sole on the ball and bursts away
##   go_again  he goes with the ball, lets go for a moment, and bursts away


static func balls() -> Dictionary:
	var out := {}
	for pace in PACES:
		out["halt_%s_0" % pace] = _ball("halt", pace, 0)
		out["go_again_%s_0" % pace] = _ball("go_again", pace, 0)
	for way: int in [90, -90, 180]:
		out["roll_walk_%d" % way] = _ball("roll", "walk", way)
	for side: int in [1, -1]:
		out["poke_walk_%d" % (side * 100)] = poke("walk", side * 100, 1.8)
		out["poke_run_%d" % (side * 80)] = poke("run", side * 80, 2.2)
	for side: int in [0, 90, -90, 180]:
		out["shield_walk_%d" % side] = _ball("shield", "walk", side)
		out["shield_walk_%d" % side]["cast"]["D"] = MotionLabCases._at(MotionLabCases.DEFENDER, 2.6 * cos(deg_to_rad(side)), -2.6 * sin(deg_to_rad(side)), Vector3.LEFT)
	for way: int in [0, 45, -90, 180]:
		out["rest_pass_walk_%d" % way] = _ball("rest_pass", "walk", way)
		var far := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(way)) * 8.0
		out["rest_pass_walk_%d" % way]["cast"]["B"] = MotionLabCases._at(YANIS, far.x, far.z, -far)
	for way: int in [0, 45, -45]:
		out["burst_sprint_%d" % way] = _ball("burst", "walk", way)
	for pace: String in ["walk", "run"]:
		out["tight_%s_0" % pace] = _ball("tight", pace, 0)
		out["tight_%s_0" % pace]["cast"]["D"] = MotionLabCases._at(MotionLabCases.DEFENDER, 0.0, 0.0, Vector3.LEFT)
	out["taps_walk_0"] = _ball("taps", "walk", 0)
	out["taps_walk_0"]["cast"]["D"] = MotionLabCases._at(MotionLabCases.DEFENDER, 1.9, -1.2, Vector3.LEFT)
	return out


static func poke(pace: String, side: int, far: float) -> Dictionary:
	var out := _ball("poke", pace, side)
	out["act"][2] = str(far)
	out["cast"]["D"] = MotionLabCases._at(MotionLabCases.DEFENDER, 0.0, 0.0, Vector3.LEFT)
	return out


static func _ball(what: String, pace: String, way: int) -> Dictionary:
	return {"play": "_ball_" + what, "act": [pace, way, ""], "frames": 150, "skip": 30, "cast": {"A": MotionLabCases._at(TEO, 0.0 if what in ["taps", "roll", "burst", "shield", "rest_pass"] else STARTS[pace], 0.0)}}


func _ball_halt(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	_paced(cast["A"])
	cast["A"].intent.move = Vector3.RIGHT if i < 70 else Vector3.ZERO


func _ball_taps(_cast: Dictionary, _ctx: MatchContext, _i: int) -> void:
	pass


func _ball_roll(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	_paced(cast["A"])
	cast["A"].intent.move = _way() if i > 60 else Vector3.ZERO


func _ball_burst(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = _way() if i > 70 else Vector3.ZERO
	cast["A"].intent.sprint = i > 70


func _ball_go_again(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	_paced(cast["A"])
	cast["A"].intent.move = Vector3.RIGHT if i < 70 or i > 88 else Vector3.ZERO
	cast["A"].intent.sprint = i > 88 or act[0] == "sprint"
	cast["A"].intent.walk = act[0] == "walk" and i <= 88


## The defender waits ahead and to one side, and sets off so that he meets the ball between two touches.
func _ball_poke(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_paced(cast["A"])
	cast["A"].intent.move = Vector3.RIGHT
	var d: Player = cast["D"]
	if i < 60:
		var side := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(float(act[1])))
		d.position = Steering.flat(cast["A"].position) + Vector3.RIGHT * (Steering.flat(cast["A"].motion.velocity).length() * 0.5) + side * float(act[2])
		d.motion.facing = -side
		return
	var to := Steering.flat(ctx.ball.position + ctx.ball.velocity * 0.2 - d.position)
	d.intent.move = to.normalized()
	d.intent.sprint = true


func _ball_tight(cast: Dictionary, _ctx: MatchContext, _i: int) -> void:
	_paced(cast["A"])
	cast["A"].intent.calm = true
	cast["A"].intent.move = Vector3.RIGHT
	cast["D"].position = Steering.flat(cast["A"].position) + Vector3.RIGHT * 1.7
	cast["D"].motion.facing = Vector3.LEFT


func _ball_shield(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = Vector3.ZERO
	var d: Player = cast["D"]
	var to := Steering.flat(cast["A"].position - d.position)
	d.intent.walk = true
	d.intent.face = to
	if i > 60:
		# He comes, and then he looks for the ball round the man.
		var ball := Steering.flat(ctx.ball.position - d.position)
		d.intent.move = to.normalized() * clampf((to.length() - 0.95) * 3.0, -1.0, 1.0) + to.normalized().cross(Vector3.UP) * signf(ball.cross(to).y) * (0.5 if i > 110 and to.length() < 1.3 else 0.0)


func _ball_rest_pass(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_sends(cast, ctx)
	cast["A"].intent.move = Vector3.ZERO
	cast["A"].intent.pass_pressed = i == 70
