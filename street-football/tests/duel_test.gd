extends "res://tests/team_ai_test.gd"
## Headless checks of the shoulder to shoulder duels (BodyDuel, Footing), run by CI:
##   godot --headless --path street-football res://tests/duel_test.tscn
## Prints "TEST PASS" / "TEST FAIL" lines, then "DUEL TESTS DONE: N failure(s)".

var _duel: BodyDuel
var _runner: Player
var _rival: Player


func _ready() -> void:
	_build()
	for team in _ctx.teams:
		team.keeper.is_keeper = true
	_runner = _home.players[2]
	_rival = _away.players[2]
	_test_side_by_side()
	_test_strength()
	_test_apart()
	_test_fall()
	_test_kick()
	_test_knock()
	_test_runs_beside()
	_test_control()
	print("DUEL TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## The runner has the ball and runs at the far goal; the rival is `aside` meters to his side, `behind` back.
func _setup(aside: float = 1.0, behind: float = 0.0) -> void:
	_place([[-17, 0], [-14, -9], [-10, 0], [-14, 9], [-15, 10]], [[17, 0], [14, 9], [0, 6], [14, -9], [15, -10]], _runner)
	_rival.reset_to(Vector3(-10.0 - behind, 0.0, aside), Vector3.RIGHT)
	_ctx.foul = {}
	_ctx.events.clear()
	_duel = BodyDuel.new()
	for p: Player in [_runner, _rival]:
		p.strength = 60.0
		p.balance = 60.0
		p.motion.velocity = Vector3.RIGHT * 5.0


## Both run on for `frames`; the rival runs at the runner's shoulder. Returns the events seen.
func _run(frames: int, until: String = "") -> Array[String]:
	var seen: Array[String] = []
	for i in range(frames):
		for p in _ctx.all_players:
			p.intent = PlayerIntent.new()
		_runner.intent.move = Vector3.RIGHT
		_runner.intent.sprint = true
		var beside := BodyDuel.beside(_rival, _runner)
		_rival.intent.move = Steering.flat(beside - _rival.position).normalized() if beside != Vector3.ZERO else Vector3.RIGHT
		_rival.intent.sprint = true
		_step()
		for e in _ctx.events:
			seen.append(str(e["kind"]))
		_ctx.events.clear()
		if not until.is_empty() and seen.has(until):
			break
	return seen


func _step() -> void:
	for p in _ctx.all_players:
		p.move(DT, _ctx.court, _ctx.possession.holder == p)
	PlayerCollisions.resolve(_ctx)
	_duel.update(_ctx, DT)
	for p in _ctx.all_players:
		p.handling.update(DT, p, _ctx)
	_ctx.ball.step(DT)


func _test_side_by_side() -> void:
	_setup()
	_run(25)
	_check("duel: running side by side they lean on each other", BodyDuel.side_by_side(_runner, _rival, _ctx) and _runner.footing.lean > 0.5
		and _rival.footing.lean > 0.5, "gap=%.2f lean=%.2f" % [_runner.flat_distance_to(_rival.position), _runner.footing.lean])
	_check("duel: both lose footing", _runner.footing.left < 1.0 and _rival.footing.left < 1.0)
	_check("duel: the bodies do not go into each other", _runner.flat_distance_to(_rival.position) > 0.65)


func _test_strength() -> void:
	var weak := 0.0
	var strong := 0.0
	for i in range(10):
		_setup()
		_rival.strength = 90.0
		_run(25)
		weak += _runner.footing.left
		_setup()
		_runner.strength = 90.0
		_run(25)
		strong += _runner.footing.left
	_check("duel: a strong player keeps his footing longer", strong > weak + 0.5, "%.2f / %.2f" % [strong / 10.0, weak / 10.0])


func _test_apart() -> void:
	_setup(0.1, 1.0)
	_check("duel: right behind him is not a duel", not BodyDuel.side_by_side(_runner, _rival, _ctx))
	_setup()
	_rival.motion.velocity = Vector3.LEFT * 5.0
	_check("duel: crossing him is not a duel", not BodyDuel.side_by_side(_runner, _rival, _ctx))
	_setup()
	_ctx.ball.position.x += 8.0
	_check("duel: far from the ball is not a duel", not BodyDuel.side_by_side(_runner, _rival, _ctx))


func _test_fall() -> void:
	var seen: Array[String] = []
	# A stagger is not always a fall: several duels.
	for i in range(20):
		_setup()
		_rival.strength = 95.0
		_runner.strength = 45.0
		seen = _run(120, "duel_fall")
		if _runner.is_down():
			break
	_check("duel: he staggers, then falls", seen.has("duel_stagger") and seen.has("duel_fall") and _runner.is_down(), str(seen))
	_check("duel: on the ground he has lost the ball, without a foul", _ctx.possession.holder != _runner and _ctx.foul.is_empty())
	var time := 0.0
	while _runner.is_down() and time < 6.0:
		_run(1)
		time += DT
	_check("duel: he is up again in about two seconds", time > 1.2 and time < 2.6, "%.2f s" % time)
	var from := _runner.position
	_run(60)
	_check("duel: then he runs", _runner.position.distance_to(from) > 2.0 and _runner.footing.left > 0.5)


func _test_kick() -> void:
	var falls := {0.0: 0, 1.0: 0}
	for left: float in falls:
		for i in range(40):
			_setup(0.95)
			_run(5)
			_runner.motion.velocity = Vector3.RIGHT * 6.5
			_runner.footing.left = left
			_runner.footing.safe_left = 0.0
			_ctx.possession.kicked(_runner, null, _ctx.ball, "shot")
			_ctx.ball.velocity = Vector3(15.0, 3.0, 0.0)
			_duel._watch_kicks(_ctx)
			if _runner.footing.fall_in >= 0.0:
				falls[left] += 1
	_check("kick: under pressure he may fall, more often when he has lost his footing", falls[1.0] > 2 and falls[0.0] > falls[1.0] + 5, str(falls))
	_setup(6.0)
	_runner.motion.velocity = Vector3.RIGHT * 6.5
	_ctx.possession.kicked(_runner, null, _ctx.ball, "shot")
	_duel._watch_kicks(_ctx)
	_check("kick: with nobody near he stays up", _runner.footing.fall_in < 0.0)


func _test_knock() -> void:
	_setup()
	_check("knock: fresh and slow, he stays up", not _runner.footing.knock(0.7, 2.0))
	_setup()
	_runner.motion.velocity = Vector3.RIGHT * 7.0
	_check("knock: a slide at a full sprint puts him down", BodyDuel.knock(_runner, _rival, 0.7, _ctx) and _runner.is_down())
	_setup()
	_check("knock: a keeper stays up", not BodyDuel.knock(_home.keeper, _rival, 5.0, _ctx) and not _home.keeper.is_down())


func _test_runs_beside() -> void:
	_setup(1.8, 0.8)
	var intent := SupportAI._chase(_rival, DT, _ctx)
	_check("chase: passed by the carrier, he runs at his shoulder", intent.sprint and intent.move.x > 0.3 and intent.move.z < 0.0, str(intent.move))
	_run(100)
	_check("chase: and gets there", _rival.footing.left < 1.0 or _runner.is_down(), "gap=%.2f" % _runner.flat_distance_to(_rival.position))


func _test_control() -> void:
	_setup()
	var human := HumanControl.new(_home)
	human.select(_runner)
	BodyDuel.bring_down(_runner, _rival, _ctx)
	_ctx.possession.take(_rival, _ctx.ball)
	human.update(DT, PlayerIntent.new(), _ctx)
	_check("control: his player on the ground, the person gets another one", human.controlled != _runner and not human.controlled.is_down())
