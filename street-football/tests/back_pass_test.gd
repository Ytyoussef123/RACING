extends "res://tests/back_pass_lab.gd"
## Headless checks of the pass back to our own keeper, run by CI:
##   godot --headless --path street-football res://tests/back_pass_test.tscn
## With nobody near, no pass on the ground to him ends in our goal, whatever the thumb does with the
## stick after the pass; then the stick and the buttons are his again.
## Prints "TEST PASS" / "TEST FAIL" lines, then "BACK PASS TESTS DONE: N failure(s)".

var _failures := 0


func _ready() -> void:
	_open("concrete_kings", "cage_concrete")
	for name: String in CASES:
		if CASES[name].has("lofted") or CASES[name].has("computer"):
			continue
		_test_no_own_goal(name)
	_test_hard_ball()
	_test_stick_is_his_again()
	_test_pass_with_the_old_stick()
	print("BACK PASS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


func _test_no_own_goal(name: String) -> void:
	var runs := 0
	var own := 0
	var taken := 0
	for d: float in [11.0, 17.0]:
		for angle: float in [-40.0, 0.0, 40.0]:
			var end := play(spot_at(d, angle), CASES[name], runs + 1)
			runs += 1
			own += 1 if end == "own" else 0
			taken += 1 if end == "taken" else 0
	_check("back pass, %s: no own goal, the keeper has it" % name, own == 0 and taken == runs,
		"own=%d taken=%d of %d" % [own, taken, runs])


## A pass too fast to be controlled by anybody else stops at the keeper's feet.
func _test_hard_ball() -> void:
	var stopped := 0
	for speed: float in [22.0, 26.0, 30.0]:
		for off: float in [-0.6, 0.0, 0.6]:
			var passer := set_up(spot_at(9.0, 0.0), CASES["tap, stick let go"], 1)
			var ctx: MatchContext = _game.ctx
			var keeper: Player = passer.team.keeper
			ctx.ball.place(passer.position + Vector3(-1.0, ctx.ball.radius, off))
			ctx.possession.kicked(passer, keeper, ctx.ball, "pass")
			ctx.ball.kick(Vector3(-passer.team.attack_sign * speed, 0.0, 0.0), 0.0)
			var goals: int = _game.flow.scores[1]
			for i in range(90):
				_game._physics_process(DT)
			stopped += 1 if ctx.possession.holder == keeper and _game.flow.scores[1] == goals else 0
	_check("back pass: a very hard one is stopped", stopped == 9, "stopped=%d of 9" % stopped)


## The keeper has the ball and the stick still points at our goal, as when the pass left.
func _with_old_stick() -> Player:
	var passer := set_up(spot_at(14.0, 20.0), CASES["tap, stick stays"], 1)
	var keeper: Player = passer.team.keeper
	for step in range(200):
		_thumbs.next = thumbs_at(step, CASES["tap, stick stays"], passer)
		_game._physics_process(DT)
	return keeper


func _test_stick_is_his_again() -> void:
	var keeper := _with_old_stick()
	var from := keeper.position
	var still: bool = _game.ctx.possession.holder == keeper
	for i in range(60):
		_thumbs.next = PlayerIntent.new()
		_thumbs.next.move = Vector3(keeper.team.attack_sign, 0.0, 0.0)
		_game._physics_process(DT)
	var went := (keeper.position.x - from.x) * keeper.team.attack_sign
	_check("back pass: he waits with the ball, then goes where the stick turns", still and went > 2.0
		and _game.ctx.possession.holder == keeper, "still=%s went=%.1f m" % [still, went])


## PASS with the stick never let go: the ball goes up the court, not into our goal.
func _test_pass_with_the_old_stick() -> void:
	var keeper := _with_old_stick()
	var ctx: MatchContext = _game.ctx
	var goals: int = _game.flow.scores[1]
	var old := _stick
	var way := 0.0
	for i in range(60):
		_thumbs.next = PlayerIntent.new()
		_thumbs.next.move = old
		_thumbs.next.pass_held = i < 6
		_game._physics_process(DT)
		if way == 0.0 and ctx.possession.last_kicker == keeper:
			way = ctx.ball.velocity.x * keeper.team.attack_sign
	_check("back pass: his next pass goes up the court", way > 1.0 and _game.flow.scores[1] == goals, "way=%.1f" % way)
