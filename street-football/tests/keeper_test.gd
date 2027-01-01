extends "res://tests/team_ai_test.gd"
## Headless checks of the goalkeeper with the ball, run by CI:
##   godot --headless --path street-football res://tests/keeper_test.tscn
## Nobody can push him or the ball into his goal, he does not give the ball to an opponent, and he
## restarts calmly: he holds the ball, puts it down and passes it.
## Prints "TEST PASS" / "TEST FAIL" lines, then "KEEPER TESTS DONE: N failure(s)".

## Places tried for each distance of the opponent in front of the keeper.
const IN_FRONT_RUNS := 36


func _ready() -> void:
	_build()
	for team in _ctx.teams:
		team.keeper.is_keeper = true
	_test_charged()
	_test_opponent_in_front()
	_test_calm_restart()
	_test_caught_in_a_dive()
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
## A ball or two of a hundred is cut out by one of them farther away: counted over many places (since 2026-12-28,
## 36 instead of 12 for each distance: with 12, luck alone gave 0 or 3).
func _test_opponent_in_front() -> void:
	var line := _ctx.court.half_length
	var all_given := 0
	for near: float in [0.9, 1.5, 2.5, 4.0]:
		var given := 0
		var stuck := 0
		for run in range(IN_FRONT_RUNS):
			var z := -2.0 + 4.0 * run / (IN_FRONT_RUNS - 1.0)
			_place([[-17, 0], [4, 3], [2, -5], [10, 5.0 - 12.0 * run / IN_FRONT_RUNS], [line - 1.5 - near, z]],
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
		all_given += given
		print("KEEPER an opponent %.1f m in front of him: %d of %d balls lost" % [near, given, IN_FRONT_RUNS])
		_check("keeper: he plays it all the same (%.1f m)" % near, stuck == 0, "stuck=%d" % stuck)
	_check("keeper: an opponent in front of him does not get the ball", all_given <= 6, "given=%d of %d" % [all_given, 4 * IN_FRONT_RUNS])


## The keeper catches the ball with a computer opponent near him: the opponent leaves him room, he
## puts the ball down, looks up and passes it to a teammate.
func _test_calm_restart() -> void:
	var line := _ctx.court.half_length
	var runs := 8
	var placed := 0
	var kept := 0
	var soonest := INF
	var latest := 0.0
	for run in range(runs):
		var z := -2.0 + 4.0 * run / (runs - 1.0)
		_place([[-17, 0], [4, 3], [2, -5], [8, 5.0 - run], [line - 4.0, z]],
			[[line - 1.5, z], [12, 7], [10, -7], [4, 2], [-2, -3]], null, Vector3(line - 1.8, 0.0, z))
		_ctx.possession.take(_away.keeper, _ctx.ball)
		KeeperHands.take(_away.keeper, _ctx)
		var put_down := false
		var kicked := -1.0
		for i in range(720):
			for team in _ctx.teams:
				team.brain.update(DT, _ctx, null)
			_step_match()
			if kicked < 0.0 and _ctx.possession.holder == _away.keeper and not _away.keeper.ball_in_hands:
				put_down = true
			if kicked < 0.0 and _ctx.possession.holder != _away.keeper:
				kicked = i * DT
			if kicked >= 0.0 and _ctx.possession.holder != null:
				break
		placed += 1 if put_down else 0
		kept += 1 if _ctx.possession.holder != null and _ctx.possession.holder.team == _away else 0
		soonest = minf(soonest, kicked)
		latest = maxf(latest, kicked)
	_check("keeper: left alone, he puts the ball down", placed == runs, "placed=%d of %d" % [placed, runs])
	_check("keeper: he takes his time, but not too long", soonest > 3.0 and latest < 7.0, "from %.1f to %.1f s" % [soonest, latest])
	_check("keeper: his restart goes to a teammate", kept >= runs - 1, "kept=%d of %d" % [kept, runs])


## Caught in a dive, the ball is far from his feet: an opponent beside it does not take it.
func _test_caught_in_a_dive() -> void:
	var line := _ctx.court.half_length
	_place([[-17, 0], [-10, 0], [-8, 4], [-6, -4], [0, 0]],
		[[line - 1.0, 0], [-3, 9], [-3, -9], [-5, 7], [-5, -7]], null, Vector3(line - 1.3, 0.0, 1.6))
	var keeper := _away.keeper
	_ctx.ball.place(keeper.position + Vector3(-0.3, 0.4, 1.6))
	_ctx.possession.take(keeper, _ctx.ball)
	KeeperHands.take(keeper, _ctx)
	keeper.handling.time_on_ball = 5.0
	var attacker := _home.players[4]
	attacker.reset_to(_ctx.ball.position + Vector3(-0.4, 0.0, 0.0), Vector3.RIGHT)
	_check("keeper: a ball caught in a dive cannot be stolen", not DribbleFeet.can_steal(attacker, _ctx))
