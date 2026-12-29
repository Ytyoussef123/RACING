class_name MoveFilmCases
extends MotionLabCases
## More situations for tests/move_film.gd: how he moves without the ball, each pace alone, starts and stops.
## "free": nobody has the ball, it lies far away.

static var MORE: Dictionary = {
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
	for arms: String in ["up", "clap", "pat", "open"]:
		all["arms_" + arms] = {"play": "_arms", "act": arms, "frames": 140, "skip": 10, "free": true, "cast": {"A": _at(TEO, 0.0, 0.0), "B": _at(YANIS, 0.75, 0.0, Vector3.LEFT)}}
	return all


## His arms alone, as after a goal (GoalCelebration).
func _arms(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].gesture = act if i > 20 and i < 100 else ""
	cast["A"].gesture_at = cast["B"].shoulder_toward(cast["A"].position)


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
			a.stumble_down()
		else:
			a.fall(act[0] != "back", side, 1.3 if act[0] == "hurt" else 0.0)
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
