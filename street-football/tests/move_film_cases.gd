class_name MoveFilmCases
extends MotionLabCases
## More situations for tests/move_film.gd: how he moves without the ball, each pace alone, starts and stops.
## "free": nobody has the ball, it lies far away.

static var MORE: Dictionary = {
	"x_step_over": {"play": "_xs", "xmove": "step_over", "frames": 110, "skip": 30, "cast": {"A": _at(TEO, -4.0, 0.0), "D": _at(DEFENDER, 1.4, 0.0, Vector3.LEFT)}},
	"x_elastico": {"play": "_xs", "xmove": "elastico", "frames": 110, "skip": 30, "cast": {"A": _at(TEO, -4.0, 0.0), "D": _at(DEFENDER, 1.4, 0.0, Vector3.LEFT)}},
	"x_rainbow": {"play": "_xs", "xmove": "rainbow", "frames": 110, "skip": 30, "cast": {"A": _at(TEO, -4.0, 0.0), "D": _at(DEFENDER, 1.4, 0.0, Vector3.LEFT)}},
	"x_nutmeg": {"play": "_xs", "xmove": "nutmeg", "frames": 110, "skip": 30, "cast": {"A": _at(TEO, -4.0, 0.0), "D": _at(DEFENDER, 1.4, 0.0, Vector3.LEFT)}},
	"x_drag_back": {"play": "_xs", "xmove": "drag_back", "frames": 110, "skip": 30, "cast": {"A": _at(TEO, -4.0, 0.0), "D": _at(DEFENDER, 1.4, 0.0, Vector3.LEFT)}},
	"x_heel_flick": {"play": "_xs", "xmove": "heel_flick", "frames": 110, "skip": 30, "cast": {"A": _at(TEO, -4.0, 0.0), "B": _at(YANIS, -7.0, 0.5), "D": _at(DEFENDER, 1.4, 0.0, Vector3.LEFT)}},
	"x_dodge": {"play": "_xs", "xmove": "dodge_right", "frames": 110, "skip": 30, "cast": {"A": _at(TEO, -4.0, 0.0), "D": _at(DEFENDER, 1.4, 0.0, Vector3.LEFT)}},
	"x_shot_soft": {"play": "_x_soft", "frames": 110, "skip": 10, "cast": {"A": _at(TEO, 6.0, 1.0), "K": _at(KEEPER, 20.2, 0.0, Vector3.LEFT)}},
	"x_shot_low": {"play": "_x_low", "frames": 120, "skip": 10, "cast": {"A": _at(TEO, 6.0, 1.0), "K": _at(KEEPER, 20.2, 0.0, Vector3.LEFT)}},
	"x_shot_left": {"play": "_x_left", "frames": 140, "skip": 10, "cast": {"A": _at(TEO, 6.0, 1.0), "K": _at(KEEPER, 20.2, 0.0, Vector3.LEFT)}},
	"x_shot_stand": {"play": "_x_stand", "frames": 140, "skip": 10, "cast": {"A": _at(TEO, 10.0, 1.0), "K": _at(KEEPER, 20.2, 0.0, Vector3.LEFT)}},
	"x_shot_sprint": {"play": "_x_sprint", "frames": 140, "skip": 10, "cast": {"A": _at(TEO, 2.0, 1.0), "K": _at(KEEPER, 20.2, 0.0, Vector3.LEFT)}},
	"x_pass_sprint": {"play": "_x_pass_sprint", "frames": 130, "skip": 10, "cast": {"A": _at(TEO, -10.0, 0.0), "B": _at(YANIS, 3.0, -5.0, Vector3.BACK)}},
	"x_pass_walk": {"play": "_x_pass_walk", "frames": 130, "skip": 10, "cast": {"A": _at(TEO, -5.0, 0.0), "B": _at(YANIS, 3.0, -5.0, Vector3.BACK)}},
	"x_pass_turn": {"play": "_x_pass_turn", "frames": 130, "skip": 10, "cast": {"A": _at(TEO, -5.0, 0.0), "B": _at(YANIS, -5.0, -7.0, Vector3.BACK)}},
	"x_pass_side": {"play": "_x_pass_side", "frames": 130, "skip": 10, "cast": {"A": _at(TEO, 0.0, 0.0), "B": _at(YANIS, 6.0, -5.0, Vector3.LEFT)}},
	"x_pass_press": {"play": "_x_pass_press", "frames": 130, "skip": 10, "cast": {"A": _at(TEO, -5.0, 0.0), "B": _at(YANIS, 3.0, -6.0, Vector3.BACK), "D": _at(DEFENDER, 1.5, 0.3, Vector3.LEFT)}},
	"x_pass_back": {"play": "_x_pass_back", "frames": 130, "skip": 10, "cast": {"A": _at(TEO, -3.0, 0.0), "B": _at(YANIS, -10.0, 1.0)}},
	"x_recv_sprint": {"play": "_x_recv_sprint", "frames": 140, "skip": 40, "cast": {"A": _at(TEO, -8.0, 3.0), "B": _at(YANIS, -6.0, -2.5)}},
	"x_recv_back": {"play": "_x_recv_back", "frames": 150, "skip": 30, "cast": {"A": _at(TEO, -6.0, 0.0), "B": _at(YANIS, 2.0, 0.5, Vector3.LEFT), "D": _at(DEFENDER, 2.9, 0.5, Vector3.LEFT)}},
	"x_sprint_stop": {"play": "_x_sprint_stop", "frames": 120, "skip": 50, "free": true, "cast": {"A": _at(TEO, -12.0, 0.0)}},
	"x_sprint_stop_ball": {"play": "_x_sprint_stop", "frames": 120, "skip": 50, "cast": {"A": _at(TEO, -12.0, 0.0)}},
	"x_turn45": {"play": "_x_turn", "xdeg": 45, "frames": 100, "skip": 40, "cast": {"A": _at(TEO, -8.0, 0.0)}},
	"x_turn45_free": {"play": "_x_turn", "xdeg": 45, "frames": 100, "skip": 40, "free": true, "cast": {"A": _at(TEO, -8.0, 0.0)}},
	"x_turn90_free": {"play": "_x_turn", "xdeg": 90, "frames": 100, "skip": 40, "free": true, "cast": {"A": _at(TEO, -8.0, 0.0)}},
	"x_turn180_free": {"play": "_x_turn", "xdeg": 180, "frames": 110, "skip": 40, "free": true, "cast": {"A": _at(TEO, -8.0, 0.0)}},
	"x_turn90_sprint": {"play": "_x_turn", "xdeg": 90, "xsprint": true, "frames": 110, "skip": 40, "cast": {"A": _at(TEO, -10.0, 0.0)}},
	"x_turn180_sprint": {"play": "_x_turn", "xdeg": 180, "xsprint": true, "frames": 120, "skip": 40, "cast": {"A": _at(TEO, -10.0, 0.0)}},
	"x_circle360": {"play": "_x_360", "frames": 130, "skip": 40, "cast": {"A": _at(TEO, 0.0, 0.0)}},
	"walk": {"play": "_pace", "frames": 200, "skip": 40, "free": true, "pace": 1, "cast": {"A": _at(TEO, -6.0, 0.0)}},
	"run": {"play": "_pace", "frames": 200, "skip": 60, "free": true, "pace": 0, "cast": {"A": _at(TEO, -14.0, 0.0)}},
	"sprint": {"play": "_pace", "frames": 160, "skip": 60, "free": true, "pace": 2, "cast": {"A": _at(TEO, -16.0, 0.0)}},
	"stand": {"play": "_stand", "frames": 200, "skip": 20, "free": true, "cast": {"A": _at(TEO, 0.0, 0.0)}},
	"start_stop": {"play": "_start_stop", "frames": 330, "skip": 20, "free": true, "cast": {"A": _at(TEO, -12.0, 0.0)}},
	"run_turns": {"play": "_run_turns", "frames": 240, "skip": 20, "free": true, "cast": {"A": _at(TEO, -6.0, 0.0)}},
	"weave": {"play": "_weave", "frames": 260, "skip": 20, "free": true, "cast": {"A": _at(TEO, -12.0, 0.0)}},
	"steps_side": {"play": "_side_steps", "frames": 220, "skip": 10, "free": true, "cast": {"A": _at(TEO, 0.0, 0.0)}},
	"backward": {"play": "_backward", "frames": 200, "skip": 10, "free": true, "cast": {"A": _at(TEO, 4.0, 0.0)}},
	"keeper_throw": {"play": "_keeper_throw", "frames": 160, "skip": 10, "cast": {"A": _at(KEEPER, 18.5, 0.0, Vector3.LEFT), "B": {"team": 1, "who": YANIS["who"], "number": 7, "at": Vector3(9.0, 0.0, 3.0), "facing": Vector3.LEFT}}},
	"keeper_throw_low": {"play": "_keeper_throw", "frames": 160, "skip": 10, "cast": {"A": _at(KEEPER, 18.5, 0.0, Vector3.LEFT), "B": {"team": 1, "who": YANIS["who"], "number": 7, "at": Vector3(13.5, 0.0, 2.0), "facing": Vector3.LEFT}}},
	"keeper_kick": {"play": "_keeper_kick", "frames": 160, "skip": 10, "cast": {"A": _at(KEEPER, 18.5, 0.0, Vector3.LEFT), "B": {"team": 1, "who": YANIS["who"], "number": 7, "at": Vector3(9.0, 0.0, 3.0), "facing": Vector3.LEFT}}},
	"dribble_walk": {"play": "_dribble_walk", "frames": 200, "skip": 20, "cast": {"A": _at(TEO, -6.0, 0.0)}},
	"dribble_sprint": {"play": "_dribble_sprint", "frames": 170, "skip": 60, "cast": {"A": _at(TEO, -14.0, 0.0)}},
	"dribble_weave": {"play": "_weave", "frames": 260, "skip": 20, "cast": {"A": _at(TEO, -12.0, 0.0)}},
	"dribble_weave_walk": {"play": "_weave_walk", "frames": 260, "skip": 20, "cast": {"A": _at(TEO, -6.0, 0.0)}},
	"dribble_weave_sprint": {"play": "_weave_sprint", "frames": 230, "skip": 20, "cast": {"A": _at(TEO, -16.0, 0.0)}},
	"dribble_weave_tight": {"play": "_weave_tight", "frames": 260, "skip": 20, "cast": {"A": _at(TEO, -12.0, 0.0)}},
	"dribble_circle": {"play": "_circle", "frames": 260, "skip": 20, "cast": {"A": _at(TEO, 0.0, 0.0)}},
}


static func every() -> Dictionary:
	var all := ALL.duplicate()
	all.merge(MORE)
	# "act_<movement>": he stands, then plays that movement alone.
	for movement: String in ["throw", "throw_far", "catch", "scoop", "kick_long", "stumble", "drag_back", "receive_air", "fall_light",
			"fall", "fall_back", "tackled", "tackle_stand", "tackle", "shoulder", "place", "dive", "celebrate_jump", "celebrate_knees"]:
		all["act_" + movement] = {"play": "_act", "act": movement, "frames": 170, "skip": 10, "free": true, "cast": {"A": _at(TEO, 0.0, 0.0)}}
	# "warm_<movement>": what he does before the kick-off (WarmUp), alone. "cut_warm_<movement>": the match begins in the middle of it and he runs.
	for movement: String in WarmUp.ACTIONS:
		all[movement] = {"play": "_warm", "act": movement, "frames": 350, "skip": 20, "free": true, "cast": {"A": _at(TEO, 0.0, 0.0)}}
		all["cut_" + movement] = {"play": "_warm_cut", "act": movement, "frames": 260, "skip": 20, "free": true, "cast": {"A": _at(TEO, 0.0, 0.0)}}
	# "up_<fall>_<pace>_<side of the ball>_<what he does once he is up>": a fall and how he gets up (GetUp); "..._old": as before it.
	for fall: String in ["duel", "belly", "back", "hurt"]:
		for speed: String in ["stand", "run", "sprint"]:
			for ball: String in ["left", "right"]:
				for after: String in ["stays", "ahead", "back", "left", "right"]:
					for old: String in ["", "_old"]:
						all["_".join(["up", fall, speed, ball, after]) + old] = {"play": "_fall", "act": [fall, speed, ball, after, old],
							"frames": 230, "skip": 30, "free": true, "cast": {"A": _at(TEO, -8.0, 0.0)}}
	# "spot_<from>_<degrees, + to his left>_<how he goes on>[_free]": he stands, walks or jogs with the ball ("free": without it), and the
	# stick is pushed another way at picture 60 of the film.
	for from: String in ["stand", "walk", "jog"]:
		for degrees: int in [45, 90, 135, 180, -45, -90, -135, -180]:
			for goes: String in ["walk", "run", "sprint"]:
				for free: String in ["", "_free"]:
					all["spot_%s_%d_%s%s" % [from, degrees, goes, free]] = {"play": "_on_the_spot", "act": [from, degrees, goes], "frames": 200, "skip": 40,
						"free": not free.is_empty(), "cast": {"A": _at(TEO, 0.0 if from == "stand" else -3.0 if from == "walk" else -6.0, 0.0)}}
	for which: String in ["step_over", "elastico", "rainbow", "nutmeg", "drag_back", "heel_flick", "dodge_right", "dodge_left", "step_over_right", "elastico_right"]:
		for pace: String in ["walk", "run", "sprint", "stand"]:
			all["t_%s_%s" % [which, pace]] = {"play": "_xs", "xmove": which, "xpace": pace, "frames": 150, "skip": 30, "cast": {"A": _at(TEO, {"walk": -1.8, "run": -4.0, "sprint": -6.0, "stand": 0.0}[pace], 0.0), "B": _at(YANIS, -9.0, 0.5)}}
			if which in ["rainbow", "nutmeg"]:
				all["t_%s_%s" % [which, pace]]["cast"]["D"] = _at(DEFENDER, 2.3 if which == "rainbow" else {"walk": 1.1, "run": 0.9, "sprint": 1.1, "stand": 1.3}[pace], 0.0, Vector3.LEFT)
	for arms: String in ["up", "clap", "pat", "open"]:
		all["arms_" + arms] = {"play": "_arms", "act": arms, "frames": 140, "skip": 10, "free": true, "cast": {"A": _at(TEO, 0.0, 0.0), "B": _at(YANIS, 0.75, 0.0, Vector3.LEFT)}}
	return all


## His arms alone, as after a goal (GoalCelebration).
func _arms(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].gesture = act if i > 20 and i < 100 else ""
	cast["A"].gesture_at = cast["B"].look.shoulder_toward(cast["A"].position)


## He stands, walks or jogs, then the stick is pushed `act[1]` degrees to his left, at once, and held there.
func _on_the_spot(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	var turned := i >= 100
	a.intent.move = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(float(act[1]))) if turned else Vector3.ZERO if act[0] == "stand" else Vector3.RIGHT
	a.intent.walk = act[2 if turned else 0] == "walk"
	a.intent.sprint = turned and act[2] == "sprint"


## Set by move_film for _act, _arms, _fall and _on_the_spot.
var act: Variant = ""


func _act(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	if i == 25:
		cast["A"].animate(act)


func _warm(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	if i == 30:
		cast["A"].warm_up(act, 1.0, 0.0)


func _warm_cut(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_warm(cast, ctx, i)
	if i >= cut:
		if i == cut:
			cast["A"].end_warm_up()
		cast["A"].intent.move = Vector3.RIGHT


## When the match begins in _warm_cut (pictures).
var cut: int = 130


## He runs, falls at picture 70 (40 of the film), gets up, and goes where `after` says as soon as he may.
func _fall(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	var side := -1.0 if act[2] == "left" else 1.0
	if i == 0:
		(Config.get_section("animation")["get_up"] as Dictionary)["falls"] = [] if act[4] == "_old" else ["fall", "fall_light", "fall_back"]
		ctx.ball.place(Vector3(2.0, ctx.ball.radius, 6.0 * side))
	if i < 70:
		a.intent.move = Vector3.ZERO if act[1] == "stand" else Vector3.RIGHT
		a.intent.sprint = act[1] == "sprint"
	elif i == 70:
		if act[0] == "duel":
			a.falls.stumble_down()
		else:
			a.falls.fall(act[0] != "back", side, 1.3 if act[0] == "hurt" else 0.0)
	else:
		a.intent.move = {"stays": Vector3.ZERO, "ahead": Vector3.RIGHT, "back": Vector3.LEFT, "left": Vector3.FORWARD, "right": Vector3.BACK}[act[3]]


func _pace(cast: Dictionary, _ctx: MatchContext, _i: int) -> void:
	var a: Player = cast["A"]
	a.intent.move = Vector3.RIGHT
	a.intent.walk = pace == 1
	a.intent.sprint = pace == 2


## Set by move_film for _pace.
var pace: int = 0


## The keeper has the ball in his hands and throws it to B.
func _keeper_throw(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	a.intent.aim = Steering.flat(cast["B"].position - a.position).normalized()
	if i == 2:
		KeeperHands.take(a, ctx)
		ctx.possession.holder = a
	a.intent.pass_pressed = i == 50


## The same, kicked out long.
func _keeper_kick(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_keeper_throw(cast, ctx, i)
	cast["A"].intent.pass_pressed = false
	cast["A"].intent.through_pressed = i == 50


func _stand(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.face = Vector3.RIGHT if i < 90 else Vector3(0.6, 0.0, 0.8)


func _start_stop(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	a.intent.move = Vector3.RIGHT if (i > 40 and i < 110) or (i > 180 and i < 260) else Vector3.ZERO
	a.intent.sprint = i > 180


func _run_turns(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	var ways := [Vector3.RIGHT, Vector3(0.7, 0.0, 0.7), Vector3.FORWARD, Vector3.LEFT, Vector3(-0.7, 0.0, 0.7)]
	cast["A"].intent.move = ways[mini(ways.size() - 1, i / 52)]


## A long run that bends left and right without a stop.
func _weave(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = Vector3(1.0, 0.0, 0.9 * sin(i / 60.0 * 2.6)).normalized()


func _weave_walk(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_weave(cast, ctx, i)
	cast["A"].intent.walk = true


func _weave_sprint(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_weave(cast, ctx, i)
	cast["A"].intent.sprint = true


func _weave_tight(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = Vector3(1.0, 0.0, 1.5 * sin(i / 60.0 * 3.6)).normalized()


func _circle(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = Vector3.RIGHT.rotated(Vector3.UP, i / 60.0 * 2.2)


func _side_steps(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = (Vector3.FORWARD if (i / 70) % 2 == 0 else Vector3.BACK) * 0.6
	cast["A"].intent.face = Vector3.RIGHT


func _backward(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = Vector3.LEFT * (0.6 if i < 150 else 0.0)
	cast["A"].intent.face = Vector3.RIGHT


func _dribble_walk(cast: Dictionary, _ctx: MatchContext, _i: int) -> void:
	cast["A"].intent.move = Vector3.RIGHT
	cast["A"].intent.walk = true


func _dribble_sprint(cast: Dictionary, _ctx: MatchContext, _i: int) -> void:
	cast["A"].intent.move = Vector3.RIGHT
	cast["A"].intent.sprint = true


var xmove := ""
var xdeg := 90.0
var xsprint := false

## A trick asked as the thumb does (a flick of the stick, or SPRINT slid to a side), then the stick goes the way he comes out.
## xpace: walk, run, sprint or stand.
func _xs(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	var specials := {"elastico": "flip_flap", "rainbow": "rainbow", "nutmeg": "nutmeg", "heel_flick": "heel_flick"}
	if i == 0:
		a.profile = a.profile.copy() if a.profile.has_method("copy") else a.profile
		a.profile.skill_moves = 5
		var own: Array[String] = []
		if specials.has(xmove.trim_suffix("_right")):
			own.append(str(specials[xmove.trim_suffix("_right")]))
		a.profile.special_skills.assign(own)
	var side := Vector3(0, 0, -1) if not xmove.ends_with("right") else Vector3(0, 0, 1)
	var flick := Vector3.LEFT if xmove in ["drag_back", "heel_flick"] else Vector3.RIGHT if xmove in ["rainbow", "nutmeg"] else side
	var out := Vector3.LEFT if xmove == "drag_back" else Vector3.RIGHT if xmove in ["rainbow", "nutmeg", "heel_flick"] else (Vector3.RIGHT + side).normalized()
	a.intent.move = Vector3.RIGHT if i < 62 else Vector3.ZERO if i < 72 else out
	if xpace == "stand":
		a.intent.move = Vector3.ZERO if i < 72 or i > 110 else out
	a.intent.walk = xpace == "walk"
	a.intent.sprint = xpace == "sprint" and i < 62
	if ctx.possession.pass_target == a:
		a.intent = ReceiveAssist.apply(a, a.intent, ctx)
	if i == 62 or i == 63:
		if xmove.begins_with("dodge"):
			a.intent.skill_move = xmove if i == 62 else ""
		elif i == 62:
			a.intent.skill = flick


var xpace := "run"

func _x_soft(c: Dictionary, x: MatchContext, i: int) -> void:
	_shoot(c, x, i, "", 8, Vector3(1.0, 0.0, 0.12))
func _x_low(c: Dictionary, x: MatchContext, i: int) -> void:
	_shoot(c, x, i, "low", 30, Vector3(1.0, 0.0, 0.12))
func _x_left(c: Dictionary, x: MatchContext, i: int) -> void:
	_shoot(c, x, i, "", 40, Vector3(1.0, 0.0, 0.12))
	c["A"].intent.kick_foot = -1.0
func _x_stand(c: Dictionary, x: MatchContext, i: int) -> void:
	_shoot(c, x, i, "", 46, Vector3(1.0, 0.0, 0.0))
	c["A"].intent.move = Vector3.ZERO
func _x_sprint(c: Dictionary, x: MatchContext, i: int) -> void:
	_shoot(c, x, i, "", 46, Vector3(1.0, 0.0, 0.0))
	c["A"].intent.sprint = i < 30
func _xp(c: Dictionary, x: MatchContext, i: int, at: int) -> void:
	c["A"].intent.aim = Steering.flat(c["B"].position - c["A"].position).normalized()
	c["A"].intent.pass_pressed = i == at
	_receive(c["B"], x, Vector3.ZERO)
func _x_pass_sprint(c: Dictionary, x: MatchContext, i: int) -> void:
	c["A"].intent.move = Vector3.RIGHT
	c["A"].intent.sprint = true
	_xp(c, x, i, 70)
func _x_pass_walk(c: Dictionary, x: MatchContext, i: int) -> void:
	c["A"].intent.move = Vector3.RIGHT
	c["A"].intent.walk = true
	_xp(c, x, i, 60)
func _x_pass_turn(c: Dictionary, x: MatchContext, i: int) -> void:
	c["A"].intent.move = Vector3.RIGHT if i < 50 else Vector3(0.3, 0, -1).normalized()
	_xp(c, x, i, 58)
func _x_pass_back(c: Dictionary, x: MatchContext, i: int) -> void:
	c["A"].intent.move = Vector3.RIGHT
	_xp(c, x, i, 55)
func _x_pass_side(c: Dictionary, x: MatchContext, i: int) -> void:
	c["A"].intent.move = Vector3.FORWARD * 0.6
	c["A"].intent.face = Vector3.RIGHT
	_xp(c, x, i, 60)
func _x_pass_press(c: Dictionary, x: MatchContext, i: int) -> void:
	c["A"].intent.move = Vector3.RIGHT
	c["D"].intent.move = Steering.flat(c["A"].position - c["D"].position).limit_length(1.0)
	c["D"].intent.face = Vector3.LEFT
	_xp(c, x, i, 62)
func _x_recv_sprint(c: Dictionary, x: MatchContext, i: int) -> void:
	c["B"].intent.move = Vector3.RIGHT
	c["B"].intent.sprint = true
	c["A"].intent.aim = Vector3(8.0, 0, -5.5).normalized()
	c["A"].intent.pass_pressed = i == 50
	if x.possession.pass_target == c["B"]:
		c["B"].intent = ReceiveAssist.apply(c["B"], c["B"].intent, x)
func _x_recv_back(c: Dictionary, x: MatchContext, i: int) -> void:
	_feed(c, i)
	c["D"].intent.face = Vector3.LEFT
	c["D"].intent.move = Steering.flat(c["B"].position - c["D"].position).limit_length(0.35)
	_receive(c["B"], x, Vector3.LEFT * 0.0 if i < 110 else Vector3(0, 0, 1))
func _x_sprint_stop(c: Dictionary, _x: MatchContext, i: int) -> void:
	c["A"].intent.move = Vector3.RIGHT if i < 90 else Vector3.ZERO
	c["A"].intent.sprint = i < 90
func _x_turn(c: Dictionary, _x: MatchContext, i: int) -> void:
	c["A"].intent.move = Vector3.RIGHT if i < 80 else Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(xdeg))
	c["A"].intent.sprint = xsprint
func _x_360(c: Dictionary, _x: MatchContext, i: int) -> void:
	c["A"].intent.move = Vector3.RIGHT.rotated(Vector3.UP, clampf((i - 60) / 40.0, 0.0, 1.0) * TAU)
	c["A"].intent.walk = true
