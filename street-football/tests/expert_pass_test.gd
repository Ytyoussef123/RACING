extends "res://tests/kick_film.gd"
## Headless check of the short pass and the through pass of the playmaker (ExpertPass, PassStep): only he has them and everybody
## else's passes are as before; the ball meets a man in his run and keeps away from an opponent near its way; a through pass finds
## a way beside the defenders, held too; and he plays all of them with the user's own movement, upright over the foot beside the
## ball, walking, running and out of a sprint, in every part of his stride, on either leg, without waiting for long.
## Prints "EXPERT PASS TESTS DONE: N failure(s)".

const EXPERT := "moussa_kandere"
## Cases of kick_film, each in four parts of his stride.
const MOVING: Array[String] = ["to_-10_run0.7_soft", "to_25_run0.7_soft", "to_-45_run0.7", "to_0_run1.0_through", "to_30_run1.0", "pass_sprint"]
const PRESSES: Array[int] = [66, 74, 82, 90]
const STANDING: Array[String] = ["to_0_soft", "to_40", "to_-40_soft"]
## Degrees to the front from his standing foot to his neck as the ball leaves; his hips to his neck; frames until it leaves;
## the farthest his foot may be from the ball (m).
const LINE_MOST := 5.0
const BACK_MOST := 17.0
## The same for his upper back when he runs (his file: 46 to 49).
const CHEST_MOST := 38.0
const FRAMES_MOST := 32
const MISS_MOST := 0.09
## A soft ball: his foot stays below that afterwards (m).
const SOFT_HIGH := 0.6

var _failures := 0
var _clip := ""
var _left := 0


func _ready() -> void:
	_dump = "none"
	_him = EXPERT
	await _open()
	_who()
	_others_as_before()
	_meets_the_run()
	_keeps_away()
	_through()
	for name in STANDING:
		await _movement(name, 70)
	for press in PRESSES:
		for name in MOVING:
			await _movement(name, press)
	print("EXPERT PASS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", name)
	else:
		_failures += 1
		print("TEST FAIL ", name, " ", detail)


func _man_called(id: String) -> Player:
	return _game.ctx.teams[0].players.filter(func(p: Player) -> bool: return p.profile.id == id)[0]


## Him with the ball at `at`, one mate, the opponents where they are said, everybody else far away.
func _set_up(who: Player, at: Vector3, mate_at: Vector3, runs: Vector3, foes: Array = []) -> Player:
	var ctx: MatchContext = _game.ctx
	for p in ctx.all_players:
		p.reset_to(Vector3(-20.0, 0.0, 12.0 if p.team.index == 0 else -12.0), Vector3.RIGHT)
	var mate: Player = ctx.teams[0].outfield().filter(func(p: Player) -> bool: return p != who)[0]
	who.reset_to(at, Vector3.RIGHT)
	mate.reset_to(mate_at, Vector3.RIGHT)
	mate.motion.velocity = runs
	for i in range(foes.size()):
		ctx.teams[1].outfield()[i].reset_to(foes[i], Vector3.LEFT)
	ctx.ball.place(at + Vector3(0.45, ctx.ball.radius, 0.0))
	ctx.possession.take(who, ctx.ball)
	return mate


func _who() -> void:
	var experts: Array[String] = []
	for id: String in Roster.player_ids():
		if Roster.player(id).special_skills.has(ExpertPass.SKILL):
			experts.append(id)
	_test("one_expert_only_the_first_man", experts == [EXPERT], str(experts))


func _others_as_before() -> void:
	var ctx: MatchContext = _game.ctx
	var other: Player = ctx.teams[0].outfield().filter(func(p: Player) -> bool: return p.profile.id != EXPERT)[0]
	var mate := _set_up(other, Vector3.ZERO, Vector3(7.0, 0.0, 3.0), Vector3(3.0, 0.0, -2.0), [Vector3(4.0, 0.0, 1.0)])
	_test("others_short_pass_as_before", PassTargeting.pass_velocity(other, mate, -1.0, ctx) == PassTargeting.pass_velocity(other, mate, -1.0))
	_test("others_held_through_pass_as_before", Kicks.through_lane(other, mate, ctx, 0.5).is_empty())
	_test("others_have_no_last_step", not ExpertPass.expert(other) and not SidePass.plays(other, Vector3.RIGHT, 9.0, 0.13))


## How near the ball passes to the place in front of a man who runs on.
func _meets_the_run() -> void:
	var ctx: MatchContext = _game.ctx
	var me := _man_called(EXPERT)
	var worst := 0.0
	var usual := 0.0
	for n in range(24):
		var to := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(-60.0 + 40.0 * (n % 4))) * (4.0 + 1.5 * (n % 6))
		var run := Vector3(3.8, 0.0, 0.0).rotated(Vector3.UP, TAU * n / 24.0)
		var mate := _set_up(me, Vector3(-4.0, 0.0, 0.0), Vector3(-4.0, 0.0, 0.0) + to, run)
		worst = maxf(worst, _misses(mate, PassTargeting.pass_velocity(me, mate, -1.0, ctx)))
		usual = maxf(usual, _misses(mate, PassTargeting.pass_velocity(me, mate, -1.0)))
	_test("the_short_ball_meets_him_in_his_run", worst < 0.75 and worst < usual * 0.5, "%.2f m at worst, the usual pass %.2f" % [worst, usual])


func _misses(mate: Player, kick: Vector3) -> float:
	var ball: BallPhysics = _game.ctx.ball.copy()
	ball.kick(kick, 0.0)
	var him := Steering.flat(mate.position)
	var near := INF
	for i in range(120):
		ball.step(DT)
		him += Steering.flat(mate.motion.velocity) * DT
		near = minf(near, Steering.flat(ball.position - him).length())
	return near


func _keeps_away() -> void:
	var ctx: MatchContext = _game.ctx
	var me := _man_called(EXPERT)
	var better := 0
	var cases := 0
	for side in [-1.0, 1.0]:
		for off in [0.7, 1.0, 1.3]:
			for far in [6.0, 8.0, 10.0]:
				var mate := _set_up(me, Vector3(-4.0, 0.0, 0.0), Vector3(-4.0 + far, 0.0, 0.0), Vector3(0.0, 0.0, 3.0 * side), [Vector3(-4.0 + far * 0.6, 0.0, off * side)])
				var usual := PassTargeting.pass_velocity(me, mate, -1.0)
				var his := PassTargeting.pass_velocity(me, mate, -1.0, ctx)
				cases += 1
				better += int(_margin(me, his, far) >= _margin(me, usual, far) - 0.01)
	_test("it_keeps_away_from_an_opponent", better == cases, "%d of %d" % [better, cases])


func _margin(me: Player, kick: Vector3, far: float) -> float:
	var ball: BallPhysics = _game.ctx.ball
	var rolls := ThroughLane.clear(Steering.flat(ball.position), kick.normalized(), far, kick.length(), me.team, ball, 0.0, 0.0, -INF, 0.8)
	return -9.0 if rolls.is_empty() else float(rolls[0])


func _through() -> void:
	var ctx: MatchContext = _game.ctx
	var me := _man_called(EXPERT)
	var mate := _set_up(me, Vector3(-6.0, 0.0, 0.0), Vector3(0.0, 0.0, 4.0), Vector3(3.5, 0.0, 0.0), [Vector3(1.0, 0.0, 1.0), Vector3(5.0, 0.0, 6.5)])
	for power: float in [Kicks.AUTO, 0.3, 0.7]:
		var lane := Kicks.through_lane(me, mate, ctx, power)
		_test("a_way_past_the_defenders_%s" % ("tap" if power < 0.0 else "held_%.1f" % power), not lane.is_empty() and float(lane["margin"]) > 0.0 and (lane["spot"] as Vector3).x > mate.position.x, str(lane))
	# Nothing open in front of him: to his feet, not to a defender.
	mate = _set_up(me, Vector3(-6.0, 0.0, 0.0), Vector3(0.0, 0.0, 0.0), Vector3.ZERO, [Vector3(3.0, 0.0, 0.0), Vector3(3.0, 0.0, 2.5), Vector3(3.0, 0.0, -2.5)])
	var feet := Kicks.through_lane(me, mate, ctx, Kicks.AUTO)
	_test("a_wall_of_defenders_to_his_feet", not feet.is_empty() and float(feet["margin"]) > 0.0 and (feet["spot"] as Vector3).x < 2.0, str(feet))


func _movement(name: String, press: int) -> void:
	_press = press
	_rows.clear()
	_clip = ""
	await _film(name)
	var what := "%s_%d" % [name, press]
	if _rows.is_empty():
		_test(what, false, "nothing played")
		return
	var hit: Dictionary = _rows.filter(func(r: Dictionary) -> bool: return r["frame"] == -1)[0]
	_test(what + "_is_his_own_pass", hit["clip"] == SidePass.CLIP, str(hit["clip"]))
	var stands := "Left" if float(hit["side"]) > 0.0 else "Right"
	var kicks := "Right" if stands == "Left" else "Left"
	var line := -90.0
	var back := -90.0
	var chest := -90.0
	for r: Dictionary in _rows:
		if int(r["frame"]) >= 0 and int(r["frame"]) <= 6:
			var foot := (_at(r, stands + "Foot") + _at(r, stands + "ToeBase")) * 0.5
			line = maxf(line, _leans(Vector3(foot.x, 0.0, foot.z), _at(r, "Neck")))
			back = maxf(back, _leans(_at(r, "Hips"), _at(r, "Neck")))
			chest = maxf(chest, _leans(_at(r, "Spine2"), _at(r, "Neck")))
	_test(what + "_upright_over_his_foot", line <= LINE_MOST and back <= BACK_MOST, "foot to neck %.1f, hips to neck %.1f degrees" % [line, back])
	if name in MOVING:
		_test(what + "_his_chest_is_open", chest <= CHEST_MOST, "upper back %.1f degrees" % chest)
	var ball := Vector3(hit["ball"][0], hit["ball"][1], hit["ball"][2])
	# Anywhere along his foot, from the ankle to the ball of his toes.
	var miss := Geometry3D.get_closest_point_to_segment(ball, _at(hit, kicks + "Foot"), _at(hit, kicks + "ToeBase")).distance_to(ball) - 0.11
	_test(what + "_his_foot_is_at_the_ball", miss <= MISS_MOST, "%.2f m" % miss)
	_test(what + "_leaves_soon", _left <= FRAMES_MOST, "%d frames" % _left)
	if "soft" in name:
		var high := 0.0
		for r: Dictionary in _rows:
			if int(r["frame"]) in range(0, 24):
				high = maxf(high, _at(r, kicks + "Foot").y)
		_test(what + "_his_leg_stays_low", high <= SOFT_HIGH, "%.2f m" % high)


## Degrees to the front (he runs to the right of the pitch).
func _leans(low: Vector3, high: Vector3) -> float:
	return rad_to_deg(atan2(high.x - low.x, high.y - low.y))


func _at(row: Dictionary, bone: String) -> Vector3:
	return Vector3(row[bone][0], row[bone][1], row[bone][2])


func _play(name: String, contact: int) -> int:
	var at := await super._play(name, contact)
	_left = at - _press - int(_case(name).get("hold", 0))
	return at
