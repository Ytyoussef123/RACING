extends "res://tests/team_ai_test.gd"
## Headless checks of the goalkeeper with the ball, run by CI:
##   godot --headless --path street-football res://tests/keeper_test.tscn
## Nobody can push him or the ball into his goal, and he does not give the ball to an opponent.
## Prints "TEST PASS" / "TEST FAIL" lines, then "KEEPER TESTS DONE: N failure(s)".


func _ready() -> void:
	_build()
	for team in _ctx.teams:
		team.keeper.is_keeper = true
	_test_charged()
	_test_opponent_in_front()
	print("KEEPER TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## The game's own order: moves, bodies apart, then the ball. Returns the goal side (0: none).
func _step_match() -> int:
	for p in _ctx.all_players:
		p.move(DT, _ctx.court, _ctx.possession.holder == p)
	PlayerCollisions.resolve(_ctx)
	for p in _ctx.all_players:
		p.handling.update(DT, p, _ctx)
	_ctx.ball.step(DT)
	return GoalDetector.check(_ctx.ball, _ctx.court)


## The away keeper has the ball in his hands on his line (standing, or on the ground after a dive);
## an attacker runs into him from each side for three seconds.
func _test_charged() -> void:
	var keeper := _away.keeper
	var attacker := _home.players[4]
	var line := _ctx.court.half_length
	for dives: bool in [false, true]:
		var goals := 0
		var lost := 0
		var moved := 0.0
		for side: int in range(9):
			for off: float in [0.4, 1.0]:
				var way := Vector3.LEFT.rotated(Vector3.UP, deg_to_rad(-88.0 + side * 22.0))
				_place([[-17, 0], [-10, 0], [-8, 4], [-6, -4], [0, 0]],
					[[line - off, 0], [-3, 9], [-3, -9], [-5, 7], [-5, -7]], null, Vector3(line - off - 0.3, 0.0, 0.0))
				_ctx.ball.place(keeper.position + Vector3(0.35, 0.6, 0.1) if dives else keeper.position + Vector3(-0.3, 0.6, 0.3))
				_ctx.possession.take(keeper, _ctx.ball)
				KeeperHands.take(keeper, _ctx)
				if dives:
					keeper.animate_dive(_ctx.ball.position)
				attacker.reset_to(keeper.position + way * 1.6, -way)
				var from := keeper.position
				for i in range(180):
					for p in _ctx.all_players:
						p.intent = PlayerIntent.new()
					attacker.intent.move = Steering.flat(keeper.position - attacker.position).normalized()
					attacker.intent.sprint = true
					attacker.intent.shoulder_pressed = i % 50 == 20
					keeper.update_look(DT)
					if _step_match() != 0:
						goals += 1
						break
				lost += 0 if _ctx.possession.holder == keeper else 1
				moved = maxf(moved, keeper.position.distance_to(from))
		var name := "on the ground after a dive" if dives else "standing"
		_check("keeper: charged with the ball in his hands, %s, no goal" % name, goals == 0, "goals=%d of 18" % goals)
		_check("keeper: charged, %s, he keeps the ball" % name, lost == 0, "lost=%d of 18" % lost)
		_check("keeper: charged, %s, he is not pushed" % name, moved < 0.05, "moved=%.2f m" % moved)


## An opponent stands in front of the keeper, who has the ball in his hands: the ball must not go to him.
func _test_opponent_in_front() -> void:
	var line := _ctx.court.half_length
	for near: float in [0.9, 1.5, 2.5, 4.0]:
		var given := 0
		var stuck := 0
		for run in range(12):
			var z := -2.0 + 4.0 * run / 11.0
			_place([[-17, 0], [4, 3], [2, -5], [10, 5.0 - run], [line - 1.5 - near, z]],
				[[line - 1.5, z], [12, 5], [10, -6], [4, 2], [-2, -3]], null, Vector3(line - 1.8, 0.0, z))
			_ctx.possession.take(_away.keeper, _ctx.ball)
			KeeperHands.take(_away.keeper, _ctx)
			var kicked := false
			for i in range(600):
				for team in _ctx.teams:
					team.brain.update(DT, _ctx, _home.players[4])
				# He stays in the keeper's way.
				var me := _home.players[4]
				me.intent = PlayerIntent.new()
				if not kicked:
					var stand := _away.keeper.position + Vector3.LEFT * near
					me.intent.move = Steering.flat(stand - me.position).limit_length(1.0)
				_step_match()
				kicked = kicked or _ctx.possession.last_kicker == _away.keeper
				if kicked and _ctx.possession.last_touch_team == _home.index:
					given += 1
					break
				if kicked and _ctx.possession.holder != null:
					break
			stuck += 0 if kicked else 1
		_check("keeper: an opponent %.1f m in front of him does not get the ball" % near, given <= 1, "given=%d of 12" % given)
		_check("keeper: he plays it all the same (%.1f m)" % near, stuck == 0, "stuck=%d" % stuck)
