class_name MotionLabCases
extends RefCounted
## The situations of the motion lab (motion_lab.gd): who is there, how long it lasts, and what each
## player wants on every frame (his PlayerIntent, like a controller). A has the ball at the start,
## B is his teammate, D the defender, K the keeper. Frames are 1/60 s; "skip" frames are not kept.
## "want": the event it must end with ("!" = must not happen), otherwise it is played again.

const TEO := {"team": 0, "who": "teo_varmanetti", "number": 7}
const YANIS := {"team": 0, "who": "yanis_belkaroun", "number": 8}
const JAYLEN := {"team": 0, "who": "jaylen_marchbanks", "number": 10}
const DEFENDER := {"team": 1, "who": "amara_sekoubra", "number": 4}
const KEEPER := {"team": 1, "who": "mateo_quillabamba", "number": 1, "keeper": true}

static var ALL: Dictionary = {
	"dribble": {"play": "_dribble", "frames": 210, "skip": 20, "cast": {"A": _at(TEO, -6.0, 0.0)}},
	"turn": {"play": "_turn", "frames": 190, "skip": 10, "cast": {"A": _at(TEO, -4.0, 0.0)}},
	"cut": {"play": "_cut", "frames": 120, "skip": 30, "cast": {"A": _at(TEO, -6.0, 0.0)}},
	"cut_back": {"play": "_cut_back", "frames": 140, "skip": 30, "cast": {"A": _at(TEO, -6.0, 0.0)}},
	"turn_back_run": {"play": "_turn_back_run", "frames": 140, "skip": 30, "cast": {"A": _at(TEO, -4.0, 0.0)}},
	"cut_defender": {"play": "_cut_defender", "frames": 130, "skip": 20, "cast": {"A": _at(JAYLEN, -5.0, 0.0), "D": _at(DEFENDER, 1.6, 0.2, Vector3.LEFT)}},
	"pass": {"play": "_pass", "frames": 160, "cast": {"A": _at(TEO, -4.0, 0.0), "B": _at(YANIS, 5.0, -1.5, Vector3.LEFT)}},
	"pass_run": {"play": "_pass_run", "frames": 130, "skip": 10, "cast": {"A": _at(TEO, -6.0, 0.0), "B": _at(YANIS, 1.0, -6.0, Vector3.BACK)}},
	"pass_first": {"play": "_pass_first", "frames": 160, "skip": 20, "cast": {"A": _at(TEO, -5.0, 0.0), "B": _at(YANIS, 0.5, 0.5, Vector3.LEFT)}},
	"control_run": {"play": "_control_run", "frames": 130, "skip": 40, "cast": {"A": _at(TEO, -6.0, 3.0), "B": _at(YANIS, -3.0, -2.5)}},
	"control_side": {"play": "_control_side", "frames": 130, "skip": 40, "cast": {"A": _at(TEO, -5.0, 0.0), "B": _at(YANIS, 3.0, 0.0, Vector3.LEFT)}},
	"control_front": {"play": "_control_front", "frames": 130, "skip": 40, "cast": {"A": _at(TEO, 5.1, 3.2, Vector3(-5.1, 0.0, -3.2).normalized()), "B": _at(YANIS, 0.0, 0.0, Vector3(5.1, 0.0, 3.2).normalized())}},
	"control_turn": {"play": "_control_turn", "frames": 150, "skip": 30, "cast": {"A": _at(TEO, -6.0, 0.0), "B": _at(YANIS, 2.0, 1.0)}},
	"pass_long": {"play": "_pass_long", "frames": 230, "cast": {"A": _at(TEO, -8.0, 0.0), "B": _at(YANIS, 8.0, -1.0, Vector3.LEFT)}},
	"pass_long_run": {"play": "_cross_run", "frames": 230, "skip": 20, "cast": {"A": _at(TEO, -12.0, 1.0), "B": _at(YANIS, 3.0, -1.0)}},
	"cross_stand": {"play": "_cross_stand", "frames": 230, "cast": {"A": _at(TEO, 13.0, -7.0), "B": _at(YANIS, 13.0, 3.0, Vector3.FORWARD)}},
	"cross_run": {"play": "_cross_run", "frames": 230, "skip": 20, "cast": {"A": _at(TEO, 3.0, -7.0), "B": _at(YANIS, 8.0, 2.0)}},
	"cross_run_right": {"play": "_cross_run", "frames": 230, "skip": 20, "cast": {"A": _at(TEO, 3.0, 7.0), "B": _at(YANIS, 8.0, -2.0)}},
	"shot_power": {"play": "_shot_power", "frames": 150, "skip": 10, "cast": {"A": _at(TEO, 6.0, 1.0), "K": _at(KEEPER, 20.2, 0.0, Vector3.LEFT)}},
	"shot_curl": {"play": "_shot_curl", "frames": 150, "skip": 10, "cast": {"A": _at(TEO, 7.0, -4.0), "K": _at(KEEPER, 20.2, 0.0, Vector3.LEFT)}},
	"chip": {"play": "_chip", "frames": 170, "skip": 10, "cast": {"A": _at(TEO, 8.0, 0.0), "K": _at(KEEPER, 16.5, 0.3, Vector3.LEFT)}},
	"save": {"play": "_save", "frames": 190, "skip": 10, "want": "save", "cast": {"A": _at(YANIS, 7.0, 0.0), "K": _at(KEEPER, 20.2, 0.0, Vector3.LEFT)}},
	"feint": {"play": "_feint", "frames": 130, "skip": 10, "want": "skillSKILL_STEP_OVER", "cast": {"A": _at(YANIS, -4.0, 0.0), "D": _at(DEFENDER, 1.4, 0.0, Vector3.LEFT)}},
	"roulette": {"play": "_roulette", "frames": 130, "skip": 10, "want": "skillSKILL_ROULETTE", "cast": {"A": _at(JAYLEN, -4.0, 0.0), "D": _at(DEFENDER, 1.6, 0.0, Vector3.LEFT)}},
	"tackle_won": {"play": "_tackle_stand", "frames": 150, "skip": 10, "want": "tackle_won", "cast": {"A": _at(TEO, -4.0, 0.0), "D": _at(DEFENDER, 1.0, 0.35, Vector3.LEFT)}},
	"tackle_missed": {"play": "_tackle_stand", "frames": 150, "skip": 10, "want": "!tackle_won", "cast": {"A": _at(TEO, -4.0, 0.0), "D": _at(DEFENDER, 1.0, 0.35, Vector3.LEFT)}},
	"tackle_slide": {"play": "_tackle_slide", "frames": 170, "skip": 10, "want": "tackle_won", "cast": {"A": _at(TEO, -5.0, 0.0), "D": _at(DEFENDER, 1.0, 4.2, Vector3.FORWARD)}},
	"foul_behind": {"play": "_foul_behind", "frames": 480, "skip": 10, "want": "foul", "cast": {"A": _at(TEO, -5.0, 0.0), "D": _at(DEFENDER, -7.4, 0.5)}},
	"foul_front": {"play": "_foul_front", "frames": 330, "skip": 10, "want": "foul", "cast": {"A": _at(TEO, -5.0, 0.0), "D": _at(DEFENDER, 2.5, 0.2, Vector3.LEFT)}},
	"shoulder_won": {"play": "_shoulder", "frames": 160, "skip": 20, "want": "shoulder_won", "cast": {"A": _at(TEO, -6.0, 0.0), "D": _at(DEFENDER, -6.3, 1.5)}},
	"shoulder_lost": {"play": "_shoulder", "frames": 160, "skip": 20, "want": "!shoulder_won", "cast": {"A": _at(TEO, -6.0, 0.0), "D": _at(DEFENDER, -6.3, 1.5)}},
	"face_to_face": {"play": "_face", "frames": 240, "skip": 20, "cast": {"A": _at(TEO, -5.0, 0.0), "D": _at(DEFENDER, 1.5, 0.3, Vector3.LEFT)}},
	"side_by_side": {"play": "_beside", "frames": 200, "skip": 20, "cast": {"A": _at(TEO, -8.0, 0.0), "D": _at(DEFENDER, -8.2, 1.1)}},
	"celebrate": {"play": "_celebrate", "frames": 210, "skip": 10, "cast": {"A": _at(TEO, 0.0, 0.0), "B": _at(YANIS, -1.0, -3.0), "C": _at(JAYLEN, -1.0, 3.0)}},
	"head": {"play": "_head", "frames": 330, "skip": 20, "cast": {"A": _at(TEO, -9.0, 0.0), "B": _at(YANIS, -7.0, -6.0), "D": _at(DEFENDER, 6.0, 3.0, Vector3.LEFT)}},
	"jockey": {"play": "_jockey", "frames": 210, "skip": 20, "cast": {"A": _at(TEO, -6.0, 0.0), "D": _at(DEFENDER, -3.6, 0.0, Vector3.LEFT)}},
}


## The player a situation is about: the one who tackles or defends, who receives, or who has the ball.
static func about(name: String) -> String:
	if name.begins_with("control_"):
		return "B"
	for start: String in ["tackle", "foul", "shoulder", "face", "side", "jockey"]:
		if name.begins_with(start):
			return "D"
	return "A"


static func _at(who: Dictionary, x: float, z: float, facing: Vector3 = Vector3.RIGHT) -> Dictionary:
	var placed := who.duplicate()
	placed["at"] = Vector3(x, 0.0, z)
	placed["facing"] = facing
	return placed


## Jogs with the ball while a teammate runs beside him, then gives it to him.
func _head(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	var b: Player = cast["B"]
	a.intent.move = Vector3.RIGHT
	a.intent.aim = Steering.flat(b.position - a.position).normalized()
	a.intent.pass_pressed = i == 230
	b.intent.move = Vector3.RIGHT
	if i > 230:
		_receive(b, ctx, Vector3.ZERO)
	cast["D"].intent.move = Vector3.LEFT if i < 60 else Vector3.ZERO


## Jogs, then sprints with the ball.
func _dribble(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = Vector3.RIGHT
	cast["A"].intent.sprint = i > 110


## Runs with the ball, cuts to the side, comes back, stops.
func _turn(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	var way := Vector3.RIGHT if i < 50 else Vector3.FORWARD if i < 85 else Vector3.LEFT if i < 140 else Vector3.ZERO
	cast["A"].intent.move = way


## At a sprint, cuts to his right.
func _cut(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = Vector3.RIGHT if i < 75 else Vector3.BACK
	cast["A"].intent.sprint = i < 75


## At a sprint, turns back the way he came.
func _cut_back(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = Vector3.RIGHT if i < 75 else Vector3.LEFT
	cast["A"].intent.sprint = i < 75


## Running, turns back the way he came.
func _turn_back_run(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = Vector3.RIGHT if i < 75 else Vector3.LEFT


## Runs at a defender and cuts across him.
func _cut_defender(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	var d: Player = cast["D"]
	var way := Vector3.RIGHT if i < 58 else Vector3(0.25, 0.0, -1.0).normalized() if i < 86 else Vector3(1.0, 0.0, -0.2).normalized()
	a.intent.move = way
	if i < 72:
		d.intent.face = Steering.flat(ctx.ball.position - d.position)
	else:
		d.intent.move = Steering.flat(ctx.ball.position - d.position).normalized() * 0.8


## After a goal: the three celebrations, side by side.
func _celebrate(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	var ways: Array = Config.get_value("animation", "celebrations", ["celebrate"])
	if i == 30:
		for k in cast.size():
			(cast.values()[k] as Player).animate(str(ways[k % ways.size()]))


func _pass(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_to_mate(cast, ctx, i, false)


func _pass_long(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_to_mate(cast, ctx, i, true)


## A stands on the wing with the ball, then crosses it to B in front of the goal.
func _cross_stand(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	var b: Player = cast["B"]
	a.intent.move = Steering.flat(b.position - a.position).normalized() * 0.3 if i < 12 else Vector3.ZERO
	a.intent.aim = Steering.flat(b.position - a.position).normalized()
	a.intent.pass_pressed = i == 50
	a.intent.pass_lofted = true
	if ctx.possession.pass_target == b:
		b.intent = ReceiveAssist.apply(b, b.intent, ctx)


## A runs down the wing and crosses without stopping; B comes in front of the goal.
func _cross_run(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	var b: Player = cast["B"]
	a.intent.move = Vector3.RIGHT if i < 170 else Vector3.ZERO
	a.intent.aim = Steering.flat(b.position - a.position).normalized()
	a.intent.pass_pressed = i == 90
	a.intent.pass_lofted = true
	b.intent.move = Vector3.RIGHT * 0.6
	if ctx.possession.pass_target == b:
		b.intent = ReceiveAssist.apply(b, b.intent, ctx)


## A passes to B, who comes to the ball and controls it.
func _to_mate(cast: Dictionary, ctx: MatchContext, i: int, lofted: bool) -> void:
	var a: Player = cast["A"]
	var b: Player = cast["B"]
	a.intent.move = Vector3.RIGHT * (0.6 if i < 40 else 0.0)
	a.intent.aim = Steering.flat(b.position - a.position).normalized()
	a.intent.pass_pressed = i == 34
	a.intent.pass_lofted = lofted
	if ctx.possession.pass_target == b:
		b.intent = ReceiveAssist.apply(b, b.intent, ctx)
	elif ctx.possession.holder == b:
		# A long ball controlled, he runs on with it.
		if not b.has_meta("took"):
			b.set_meta("took", i)
		b.intent.move = Vector3.LEFT if lofted and i - int(b.get_meta("took")) > 24 else Vector3.ZERO


## A runs with the ball and passes to B on his left without stopping.
func _pass_run(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	var b: Player = cast["B"]
	a.intent.move = Vector3.RIGHT
	a.intent.aim = Steering.flat(b.position - a.position).normalized()
	a.intent.pass_pressed = i == 50
	_receive(b, ctx, Vector3.ZERO)


## One-two: A passes, B gives it back first time.
func _pass_first(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	var b: Player = cast["B"]
	if i < 40:
		a.intent.aim = Steering.flat(b.position - a.position).normalized()
		a.intent.pass_pressed = i == 34
	else:
		_receive(a, ctx, Vector3.ZERO)
		if ctx.possession.pass_target != a and ctx.possession.holder != a:
			a.intent.move = Vector3(0.7, 0.0, 0.7)
	_receive(b, ctx, Vector3.ZERO)
	if ctx.possession.pass_target == b:
		b.intent.aim = Steering.flat(a.position - b.position).normalized()
		b.intent.pass_pressed = b.flat_distance_to(ctx.ball.position) < 3.5


## B runs upfield, takes the pass in his stride and goes on.
func _control_run(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_feed(cast, i)
	cast["B"].intent.move = Vector3.RIGHT
	_receive(cast["B"], ctx, Vector3.RIGHT)


## B waits for the pass and takes it to his side at once.
func _control_side(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_feed(cast, i)
	_receive(cast["B"], ctx, Vector3(-0.3, 0.0, 1.0).normalized())


## The ball comes from in front of him: he controls it and runs on at once, a little to his left.
func _control_front(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_feed(cast, i)
	# The passer goes on ahead, out of the picture.
	cast["A"].intent.move = Vector3.RIGHT if i > 60 else Vector3.ZERO
	cast["A"].intent.sprint = true
	_receive(cast["B"], ctx, Vector3.RIGHT)


func _feed(cast: Dictionary, i: int) -> void:
	cast["A"].intent.aim = Steering.flat(cast["B"].position - cast["A"].position).normalized()
	cast["A"].intent.pass_pressed = i == 34


## His back to the passer, he opens his body and goes on forward with the ball in one turn.
func _control_turn(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_feed(cast, i)
	_receive(cast["B"], ctx, Vector3.RIGHT if i > 0 else Vector3.ZERO)


## Goes to the pass aimed at him; once he has the ball, runs along `then`.
func _receive(p: Player, ctx: MatchContext, then: Vector3) -> void:
	if ctx.possession.pass_target == p:
		p.intent = ReceiveAssist.apply(p, p.intent, ctx)
	elif ctx.possession.holder == p:
		p.intent.move = then


func _shot_power(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_shoot(cast, ctx, i, "", 46, Vector3(1.0, 0.0, 0.12))


func _shot_curl(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_shoot(cast, ctx, i, "curl", 32, Vector3(1.0, 0.0, 0.25))


func _chip(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_shoot(cast, ctx, i, "chip", 24, Vector3.RIGHT, false)


func _save(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_shoot(cast, ctx, i, "", 28, Vector3(1.0, 0.0, 0.14))


## Runs at goal, holds SHOOT for `hold` frames, lets go.
func _shoot(cast: Dictionary, ctx: MatchContext, i: int, type: String, hold: int, way: Vector3, guarded: bool = true) -> void:
	var a: Player = cast["A"]
	a.intent.move = way.normalized() if i < 34 + hold else Vector3.ZERO
	a.intent.aim = way.normalized()
	a.intent.shoot_held = i >= 30 and i < 30 + hold
	a.intent.shot_type = type
	if guarded:
		cast["K"].intent = KeeperAI.intent_for(cast["K"], 1.0 / 60.0, ctx)
	else:
		cast["K"].intent.face = Steering.flat(ctx.ball.position - cast["K"].position)


## Runs at the defender, who waits, and goes past him with a skill move.
func _feint(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_skill(cast, ctx, i, Vector3(0.0, 0.0, -1.0))


func _roulette(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	var d: Player = cast["D"]
	a.intent.move = Vector3.RIGHT if i < 100 else Vector3(1.0, 0.0, 0.3).normalized()
	a.intent.skill = Vector3.LEFT if i == 52 else Vector3.ZERO
	d.intent.face = Steering.flat(ctx.ball.position - d.position)
	if i > 60:
		# He follows the ball, fooled by the first touch.
		d.intent.move = Steering.flat(ctx.ball.position - d.position).normalized() * (0.6 if i < 120 else 1.0)


func _skill(cast: Dictionary, ctx: MatchContext, i: int, flick: Vector3) -> void:
	var a: Player = cast["A"]
	var d: Player = cast["D"]
	var done := ctx.possession.last_kick_kind == "skill" or i > 66
	a.intent.move = Vector3.RIGHT if not done else Vector3(1.0, 0.0, -0.45).normalized()
	if ctx.possession.pass_target == a:
		a.intent = ReceiveAssist.apply(a, a.intent, ctx)
	a.intent.skill = flick if i == 62 else Vector3.ZERO
	if not done:
		d.intent.face = Steering.flat(ctx.ball.position - d.position)
	elif i > 75:
		d.intent.move = Steering.flat(ctx.ball.position - d.position).normalized()


## The defender steps in and sticks a foot out at the ball.
func _tackle_stand(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_tackle(cast, ctx, i, false, 1.25)


## Too late, he slides into the man: from behind, then from the front. Then he who was hit limps on.
func _foul_behind(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_foul(cast, ctx, i, 1.45)
	cast["A"].injury_left = maxf(cast["A"].injury_left, 1.0 if not ctx.foul.is_empty() else 0.0)


func _foul_front(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_foul(cast, ctx, i, 2.4)


func _foul(cast: Dictionary, ctx: MatchContext, _i: int, reach: float) -> void:
	var a: Player = cast["A"]
	var d: Player = cast["D"]
	a.intent.move = Vector3.RIGHT
	if not ctx.foul.is_empty():
		return
	d.intent.move = Steering.flat(a.position + a.motion.velocity * 0.2 - d.position).normalized()
	d.intent.sprint = true
	if d.ai.last_dive_kick != -7 and d.flat_distance_to(a.position) < reach:
		d.ai.last_dive_kick = -7
		d.intent.tackle_pressed = true
		d.intent.tackle_slide = true


## The carrier runs at the defender, who plays as the computer does (no tackle): they meet face to face.
func _face(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	var d: Player = cast["D"]
	a.intent.move = Vector3(1.0, 0.0, 0.0 if i < 130 else -0.7).normalized()
	d.intent = SupportAI._chase(d, 1.0 / 60.0, ctx)
	d.intent.tackle_pressed = false


## They run side by side for the same way, shoulder against shoulder.
func _beside(cast: Dictionary, ctx: MatchContext, _i: int) -> void:
	var a: Player = cast["A"]
	var d: Player = cast["D"]
	a.intent.move = Vector3.RIGHT
	d.intent.move = Steering.flat(ctx.ball.position + Vector3(0.4, 0.0, 0.0) - d.position).normalized()
	d.intent.sprint = true


func _tackle_slide(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_tackle(cast, ctx, i, true, 2.3)


func _tackle(cast: Dictionary, ctx: MatchContext, _i: int, slide: bool, reach: float) -> void:
	var a: Player = cast["A"]
	var d: Player = cast["D"]
	a.intent.move = Vector3.RIGHT
	var ahead := ctx.ball.position + Steering.flat(ctx.ball.velocity) * (0.35 if slide else 0.1)
	var to := Steering.flat(ahead - d.position)
	if ctx.possession.holder == d:
		d.intent.move = Vector3.LEFT * 0.7
	elif to.length() > 0.2:
		d.intent.move = to.normalized() * (1.0 if slide or ctx.possession.holder != a else 0.55)
		d.intent.sprint = slide and d.position.z > 3.0
	if d.ai.last_dive_kick != -7 and d.flat_distance_to(ctx.ball.position) < reach:
		d.ai.last_dive_kick = -7
		d.intent.tackle_pressed = true
		d.intent.tackle_slide = slide


## Side by side at a run, the defender puts his shoulder in.
func _shoulder(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	var d: Player = cast["D"]
	a.intent.move = Vector3.RIGHT
	if ctx.possession.holder == a:
		var beside := a.position + Vector3(0.1, 0.0, 0.85) + Steering.flat(a.motion.velocity) * 0.12
		var to := Steering.flat(beside - d.position)
		d.intent.move = to.limit_length(1.0) if i < 78 else Vector3.RIGHT
		d.intent.sprint = to.length() > 0.3
		d.intent.shoulder_pressed = i == 78
	elif i > 100:
		d.intent.move = Steering.flat(ctx.ball.position - d.position).limit_length(1.0)


## MATCH-UP held: the defender backs off in front of the carrier, who goes one way then the other.
func _jockey(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	var d: Player = cast["D"]
	var side := sin(i / 60.0 * 2.4) * 0.75
	a.intent.move = Vector3(1.0, 0.0, side).normalized() * 0.55
	a.intent.walk = true
	var held := PlayerIntent.new()
	held.match_up_held = true
	d.intent = MatchUpAssist.apply(d, held, ctx)
