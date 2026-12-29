extends Node
## Headless checks of the long pass of an expert (LongPass, Kicks.lofted), run by CI:
##   godot --headless --path street-football res://tests/long_pass_test.tscn
## User, 2026-12-29: only the first man he made becomes an expert, everybody else keeps today's long pass.
## Prints "TEST PASS" / "TEST FAIL" lines, then "LONG PASS TESTS DONE: N failure(s)".

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const EXPERT := "moussa_kandere"
const OTHERS: Array[String] = ["leon_achterbosch", "ilyes_benzerrak", "arjun_malhovar"]
const KICKS := 60

var _failures := 0
var _ctx: MatchContext
var _kicker: Player
var _team: Team
var _other: Team


func _ready() -> void:
	_test_who()
	_test_precision()
	_test_bar_picks_the_man()
	_test_short_ones_as_before()
	_test_others_as_before()
	_test_over_an_opponent()
	_test_stays_in()
	_test_soft()
	print("LONG PASS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


func _place(who: String, at: Vector3, mates: Array = [], foes: Array = [], seed_: int = 5) -> void:
	for node in get_children():
		node.free()
	_team = Team.new()
	_team.index = 0
	_team.attack_sign = 1.0
	_other = Team.new()
	_other.index = 1
	_other.attack_sign = -1.0
	for team: Team in [_team, _other]:
		team.tuning = AiTuning.for_difficulty("normal")
	_team.opponent = _other
	_other.opponent = _team
	_kicker = _spawn(_team, at)
	_kicker.profile = Roster.player(who)
	for m: Vector3 in mates:
		_spawn(_team, m)
	for f: Vector3 in foes:
		_spawn(_other, f)
	_ctx = MatchContext.new()
	_ctx.court = CourtData.load_court("cage_concrete", "medium")
	_ctx.rng.seed = seed_
	_ctx.ball = BallPhysics.new()
	_ctx.ball.place(at + Vector3(0.4, float(Config.get_value("ball", "radius", 0.11)), 0.0))
	_ctx.add_team(_team)
	_ctx.add_team(_other)
	_ctx.possession.take(_kicker, _ctx.ball)


func _spawn(team: Team, at: Vector3) -> Player:
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.team = team
	team.players.append(p)
	p.reset_to(at, Vector3.RIGHT)
	return p


## Kicks now: where it comes down, its highest point, the seconds in the air.
func _kick(aim: Vector3, power: float) -> Dictionary:
	Kicks.lofted(_kicker.handling, _kicker, _ctx, aim, power, false)
	var top := 0.0
	var t := 0.0
	while t < 5.0:
		var falling := _ctx.ball.velocity.y < 0.0
		_ctx.ball.step(DT)
		t += DT
		top = maxf(top, _ctx.ball.position.y)
		if falling and _ctx.ball.velocity.y >= 0.0:
			break
	return {"at": Steering.flat(_ctx.ball.position), "top": top, "time": t}


func _test_who() -> void:
	var experts: Array[String] = []
	for id: String in Roster.player_ids():
		if Roster.player(id).special_skills.has(LongPass.SKILL):
			experts.append(id)
	_check("one expert only, the first man", experts == [EXPERT], str(experts))


## A teammate runs across, 30 m away: how far from him the ball comes down.
func _misses(who: String) -> Array[float]:
	var out: Array[float] = []
	for i in range(KICKS):
		var run := Vector3(1.0, 0.0, -4.0)
		_place(who, Vector3(-15.0, 0.0, 6.0), [Vector3(13.0, 0.0, 0.0)], [], i + 1)
		var mate := _team.players[1]
		mate.motion.velocity = run
		var aim := Steering.flat(mate.position - _kicker.position).normalized()
		var power := LongPass.power_for(29.0) if LongPass.expert(_kicker) else LoftedKick.power_for(29.0)
		var ball := _kick(aim, power)
		out.append((mate.position + run * float(ball["time"])).distance_to(ball["at"]))
	out.sort()
	return out


func _test_precision() -> void:
	var his := _misses(EXPERT)
	var usual := _misses("arjun_malhovar")
	print("LONG PASS 29 m to a man who runs: his %.1f m (worst %.1f), another man's %.1f m (worst %.1f)" % [
		his[KICKS / 2], his[-1], usual[KICKS / 2], usual[-1]])
	_check("his ball comes down at the feet of a man who runs, 29 m away", his[KICKS / 2] < 0.8 and his[-1] < 1.6, "%.2f, worst %.2f" % [his[KICKS / 2], his[-1]])


## Two teammates on the same side: a shorter bar for the near one, a longer one for the far one.
func _test_bar_picks_the_man() -> void:
	var near := Vector3(5.0, 0.0, 3.0)
	var far := Vector3(18.0, 0.0, -2.0)
	var got := []
	for power: float in [0.55, 0.62, 0.85, 1.0]:
		_place(EXPERT, Vector3(-16.0, 0.0, 0.0), [near, far])
		got.append(_team.players.find(Kicks.lofted_plan(_kicker, _ctx, Vector3.RIGHT, power, false)["target"]))
	_check("the bar picks the man: the near one, then the far one", got == [1, 1, 2, 2], str(got))


func _test_short_ones_as_before() -> void:
	var same := true
	for power: float in [0.05, 0.2, 0.4]:
		var plans: Array[Dictionary] = []
		for who: String in [EXPERT, "arjun_malhovar"]:
			_place(who, Vector3(-10.0, 0.0, 0.0), [Vector3(1.0, 0.0, 2.0)])
			plans.append(Kicks.lofted_plan(_kicker, _ctx, Vector3.RIGHT, power, false))
		same = same and not plans[0].has("apex") and is_equal_approx(plans[0]["distance"], plans[1]["distance"])
	_check("his short balls in the air are as before", same)


func _test_others_as_before() -> void:
	var same := true
	for who in OTHERS:
		for power: float in [0.6, 0.8, 1.0]:
			_place(who, Vector3(-16.0, 0.0, 0.0), [Vector3(8.0, 0.0, 3.0)])
			var plan := Kicks.lofted_plan(_kicker, _ctx, Vector3.RIGHT, power, false)
			same = same and not plan.has("apex") and is_equal_approx(plan["distance"], LoftedKick.distance_for(power))
	_check("everybody else keeps the long pass he had", same)


func _test_over_an_opponent() -> void:
	var there := Vector3(12.0, 0.0, 0.0)
	_place(EXPERT, Vector3(-14.0, 0.0, 0.0), [there])
	var free := _kick(Vector3.RIGHT, LongPass.power_for(26.0))
	_place(EXPERT, Vector3(-14.0, 0.0, 0.0), [there], [Vector3(-10.0, 0.0, 0.2)])
	var over := _kick(Vector3.RIGHT, LongPass.power_for(26.0))
	_check("low and quick when nobody stands there, higher over an opponent", free["top"] < 3.6 and over["top"] > free["top"] + 0.4,
		"%.1f m, over him %.1f m" % [free["top"], over["top"]])
	_check("quicker than the usual ball", free["time"] < LoftedKick.flight_time(26.0) - 0.05, "%.2f s, usual %.2f s" % [free["time"], LoftedKick.flight_time(26.0)])


func _test_stays_in() -> void:
	var out := 0
	for i in range(24):
		_place(EXPERT, Vector3(5.0, 0.0, 6.0))
		var at: Vector3 = _kick(Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 24.0), 1.0)["at"]
		out += int(absf(at.x) > _ctx.court.half_length or absf(at.z) > _ctx.court.half_width)
	_check("a full bar into the open: it comes down on the pitch", out == 0, "%d of 24 out" % out)


func _test_soft() -> void:
	_place(EXPERT, Vector3(-14.0, 0.0, 0.0), [Vector3(12.0, 0.0, 0.0)])
	_ctx.possession.kicked(_kicker, _team.players[1], _ctx.ball, "pass")
	var his := LongPass.softer(_ctx)
	_ctx.possession.kicked(_team.players[1], _kicker, _ctx.ball, "pass")
	_check("his ball is easier to control, nobody else's", his > 0.1 and LongPass.softer(_ctx) == 0.0)
