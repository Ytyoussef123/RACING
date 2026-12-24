class_name SeriesLabCases
extends MotionLabCases
## The series of the series lab (series_lab.gd): who is there, and what each player wants on every
## frame, step after step. The players only get orders (run there, pass now); the game does the rest.
## "steps": what must happen, in this order.

static var SERIES: Dictionary = {
	"series_cross": {"play": "_series_cross", "frames": 720, "skip": 20,
		"steps": ["pass", "control", "run", "cross", "control"],
		"cast": {"A": _at(TEO, -9.0, 1.0), "B": _at(YANIS, -2.5, -5.5), "C": _at(JAYLEN, -1.0, 4.0)}},
	"series_turn": {"play": "_series_turn", "frames": 720, "skip": 20,
		"steps": ["pass", "control", "turn", "through", "control", "shot", "goal"],
		"cast": {"A": _at(TEO, -12.0, 0.0), "B": _at(YANIS, -0.5, 1.0, Vector3.LEFT), "C": _at(JAYLEN, -1.0, -5.0),
			"K": _at(KEEPER, 20.2, 0.0, Vector3.LEFT)}},
	"series_roulette": {"play": "_series_roulette", "frames": 720, "skip": 20,
		"steps": ["run", "roulette", "long", "control"],
		"cast": {"A": _at(JAYLEN, -10.0, 1.0), "B": _at(YANIS, 2.0, -7.0), "D": _at(DEFENDER, -3.4, 1.0, Vector3.LEFT)}},
}

## [frame, step, who], as they happen.
var marks: Array = []
var _kicks := 0
var _took := -1
var _holder: Player = null
var _asked := false


func start(_ctx: MatchContext) -> void:
	marks = []
	_kicks = 0
	_took = -1
	_holder = null
	_asked = false


func _mark(i: int, step: String, cast: Dictionary, who: Player) -> void:
	marks.append([i, step, cast.find_key(who)])


## Notes the kicks (named by `names`, in order) and the controls; true when the ball changed feet.
func _follow(cast: Dictionary, ctx: MatchContext, i: int, names: Array) -> void:
	var possession := ctx.possession
	if i == 0:
		_kicks = possession.kick_count
		_holder = possession.holder
		_took = 0
	if possession.kick_count != _kicks:
		_kicks = possession.kick_count
		if possession.last_kick_kind in ["pass", "shot"]:
			var done := marks.filter(func(m: Array) -> bool: return names.has(m[1])).size()
			_mark(i, names[mini(done, names.size() - 1)], cast, possession.last_kicker)
		_holder = null
		_asked = false
	if GoalDetector.check(ctx.ball, ctx.court) != 0:
		if marks[-1][1] == "shot":
			_mark(i, "goal", cast, possession.last_kicker)
		ctx.ball.velocity *= 0.9
	if possession.holder != null and possession.holder != _holder:
		_holder = possession.holder
		_took = i
		_mark(i, "control", cast, _holder)


func _has(ctx: MatchContext, p: Player) -> bool:
	return ctx.possession.holder == p


## Runs toward a place and slows down there.
func _go(p: Player, x: float, z: float, sprint: bool = false) -> void:
	p.intent = Steering.seek(p, Vector3(x, 0.0, z), false)
	p.intent.sprint = sprint and p.intent.move.length() > 0.9


## Asks for a pass to `mate`, once.
func _give(p: Player, mate: Player, kind: String) -> void:
	p.intent.aim = Steering.flat(mate.position - p.position).normalized()
	if _asked:
		return
	_asked = true
	p.intent.pass_pressed = kind != "through"
	p.intent.pass_lofted = kind == "lofted"
	p.intent.through_pressed = kind == "through"
	if kind == "through":
		p.intent.through_to = mate


## A passes to B on the wing, who controls, runs down the wing and crosses to C, who controls.
func _series_cross(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_follow(cast, ctx, i, ["pass", "cross"])
	var a: Player = cast["A"]
	var b: Player = cast["B"]
	var c: Player = cast["C"]
	if _has(ctx, a):
		a.intent.move = Vector3.RIGHT
		if i >= 50:
			_give(a, b, "ground")
	else:
		_go(a, 5.0, 0.0)
	if marks.size() < 2:
		b.intent.move = Vector3(1.0, 0.0, -0.15).normalized() * 0.6
		_receive(b, ctx, Vector3.RIGHT)
	elif _has(ctx, b):
		b.intent.move = Vector3(1.0, 0.0, clampf((-7.0 - b.position.z) * 0.1, -0.12, 0.12)).normalized()
		b.intent.sprint = i - _took > 35 and b.position.x < 9.5
		if i - _took == 35:
			_mark(i, "run", cast, b)
		if b.position.x > 11.0:
			_give(b, c, "lofted")
	else:
		_go(b, 17.0, -4.0)
	# He comes into the box when the ball does.
	if ctx.possession.pass_target == c:
		_receive(c, ctx, Vector3.RIGHT)
	elif _has(ctx, c):
		c.intent.move = Steering.flat(Vector3(21.0, 0.0, 0.0) - c.position).normalized() * (1.0 if i - _took > 12 else 0.0)
	else:
		_go(c, minf(12.0, maxf(b.position.x + 1.0, 1.0)), 3.0)


## A passes to B, who has his back to the goal, controls, turns and plays C in; C shoots.
func _series_turn(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_follow(cast, ctx, i, ["pass", "through", "shot"])
	var a: Player = cast["A"]
	var b: Player = cast["B"]
	var c: Player = cast["C"]
	cast["K"].intent = KeeperAI.intent_for(cast["K"], 1.0 / 60.0, ctx)
	if _has(ctx, a):
		a.intent.move = Vector3.RIGHT
		if i >= 50:
			_give(a, b, "ground")
	else:
		_go(a, -1.0, 4.5)
	if ctx.possession.pass_target == b:
		_receive(b, ctx, Vector3.ZERO)
	elif _has(ctx, b):
		b.intent.move = Vector3.RIGHT if i - _took > 14 else Vector3.ZERO
		if marks.size() == 2 and i - _took > 14 and b.motion.facing.x > 0.5:
			_mark(i, "turn", cast, b)
		if marks.size() == 3 and i - _took > 75:
			_give(b, c, "through")
	elif marks.size() > 3:
		_go(b, 10.0, 2.0)
	if ctx.possession.pass_target == c:
		c.intent = ReceiveAssist.run_onto(c, ctx)
	elif _has(ctx, c):
		var way := Vector3(20.5 - c.position.x, 0.0, 0.9 - c.position.z).normalized()
		c.intent.move = way
		c.intent.aim = way
		c.intent.shoot_held = i - _took >= 14 and i - _took < 48
	elif marks.size() > 4:
		c.intent.move = Vector3.RIGHT * 0.5
	elif marks.size() >= 2:
		c.intent.move = Vector3.RIGHT
		c.intent.sprint = marks.size() > 2


## A runs at D, goes past him with a roulette, and plays a long ball to B, who controls it.
func _series_roulette(cast: Dictionary, ctx: MatchContext, i: int) -> void:
	_follow(cast, ctx, i, ["long"])
	var a: Player = cast["A"]
	var b: Player = cast["B"]
	var d: Player = cast["D"]
	if i == 24:
		_mark(i, "run", cast, a)
	var turned := marks.size() > 1
	if _has(ctx, a):
		a.intent.move = Vector3.RIGHT
		if not turned and a.flat_distance_to(d.position) < 2.7:
			a.intent.skill = Vector3.LEFT
			_mark(i, "roulette", cast, a)
			_took = i
		elif turned and i - _took > 120:
			_give(a, b, "lofted")
	else:
		_go(a, 8.0, 2.0)
	if ctx.possession.pass_target == b or _has(ctx, b):
		_receive(b, ctx, Vector3.RIGHT if i - _took > 12 else Vector3.ZERO)
	else:
		_go(b, 12.0, -5.0)
	d.intent.face = Steering.flat(ctx.ball.position - d.position)
	if turned:
		d.intent.move = Steering.flat(ctx.ball.position - d.position).limit_length(1.0) * (0.6 if i - _took < 80 else 0.9)
