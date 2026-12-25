extends "res://tests/team_ai_test.gd"
## Headless checks of the fouls (Fouls), run by CI:
##   godot --headless --path street-football res://tests/fouls_test.tscn
## Prints "TEST PASS" / "TEST FAIL" lines, then "FOULS TESTS DONE: N failure(s)".


func _ready() -> void:
	_build()
	for team in _ctx.teams:
		team.keeper.is_keeper = true
	_test_slides()
	_test_fall()
	_test_injury()
	_test_keeper_charged()
	_test_free_kick()
	_test_face_to_face()
	print("FOULS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _setup(at: Vector3 = Vector3.ZERO) -> void:
	_place([[-17, 0], [-10, 0], [at.x, at.z], [-6, 8], [-6, -8]], [[17, 0], [8, 8], [0, 6], [9, -8], [12, 0]], _home.players[2])
	_ctx.foul = {}
	_home.players[2].injury_left = 0.0


## A slide from `from` at the carrier, who runs; returns what became of it.
func _slide(from: Vector3) -> String:
	_setup()
	var carrier := _home.players[2]
	var tackler := _away.players[2]
	var won := _ctx.stats.balls_won[1]
	carrier.motion.velocity = Vector3.RIGHT * 4.0
	tackler.reset_to(from, -from)
	tackler.motion.velocity = -from.normalized() * 6.5
	for i in range(60):
		for p in _ctx.all_players:
			p.intent = PlayerIntent.new()
		carrier.intent.move = Vector3.RIGHT
		tackler.intent.tackle_pressed = i == 0
		tackler.intent.tackle_slide = true
		for p in _ctx.all_players:
			p.move(DT, _ctx.court, _ctx.possession.holder == p)
		PlayerCollisions.resolve(_ctx)
		for p in _ctx.all_players:
			p.handling.update(DT, p, _ctx)
		_ctx.ball.step(DT)
		if not _ctx.foul.is_empty():
			return "foul"
	return "ball" if _ctx.stats.balls_won[1] > won else "nothing"


func _count(from: Vector3) -> Dictionary:
	var seen := {"foul": 0, "ball": 0, "nothing": 0}
	for i in range(60):
		seen[_slide(from)] += 1
	return seen


func _test_slides() -> void:
	var behind := _count(Vector3(-1.3, 0.0, 0.15))
	var side := _count(Vector3(1.0, 0.0, 1.5))
	_check("foul: sliding in from behind is mostly a foul", int(behind["foul"]) > 25 and int(behind["foul"]) > int(behind["ball"]), str(behind))
	_check("foul: a slide on the ball from the side is mostly clean", int(side["ball"]) > int(side["foul"]), str(side))


func _test_fall() -> void:
	_setup()
	var carrier := _home.players[2]
	Fouls.commit(_away.players[2], carrier, _ctx)
	_check("foul: the player falls and loses the ball", carrier.is_down() and _ctx.possession.holder == null)
	_check("foul: counted for the side at fault", _ctx.stats.fouls[1] > 0)
	var from := carrier.position
	for i in range(60):
		carrier.intent = PlayerIntent.new()
		carrier.intent.move = Vector3.RIGHT
		carrier.move(DT, _ctx.court, false)
		carrier.handling.update(DT, carrier, _ctx)
	_check("foul: on the ground he cannot run or take the ball", carrier.is_down() and carrier.position.distance_to(from) < 0.3
		and _ctx.possession.holder != carrier)
	for i in range(360):
		carrier.move(DT, _ctx.court, false)
	_check("foul: then he gets up", not carrier.is_down() and carrier.position.distance_to(from) > 1.0)


func _test_injury() -> void:
	var speeds: Array[float] = []
	for hurt: float in [0.0, 20.0]:
		_setup()
		var p := _home.players[2]
		p.injury_left = hurt
		for i in range(120):
			p.intent = PlayerIntent.new()
			p.intent.move = Vector3.RIGHT
			p.move(DT, _ctx.court, false)
		speeds.append(p.motion.velocity.length())
	_check("injury: he runs slower", speeds[1] < speeds[0] * 0.9 and speeds[1] > speeds[0] * 0.7, str(speeds))
	var player := _home.players[2]
	for i in range(1300):
		player.move(DT, _ctx.court, false)
	_check("injury: it goes away", player.injury_left == 0.0)


func _test_keeper_charged() -> void:
	_setup()
	var keeper := _away.keeper
	keeper.reset_to(Vector3(_ctx.court.half_length - 1.0, 0.0, 0.0), Vector3.LEFT)
	_ctx.ball.place(keeper.position + Vector3(-0.3, 1.0, 0.0))
	_ctx.possession.take(keeper, _ctx.ball)
	KeeperHands.take(keeper, _ctx)
	var attacker := _home.players[2]
	attacker.reset_to(keeper.position + Vector3.LEFT, Vector3.RIGHT)
	ShoulderCharge.attempt(attacker, _ctx)
	_check("foul: a keeper with the ball in his hands is charged", not _ctx.foul.is_empty() and keeper.ball_in_hands and not keeper.is_down())
	if _ctx.foul.is_empty():
		return
	RestartPlacer.apply_restart(_ctx, Fouls.restart_plan(_ctx))
	_check("foul: he starts again with the ball in his hands", keeper.ball_in_hands and _ctx.possession.holder == keeper and _ctx.foul.is_empty())


func _test_free_kick() -> void:
	_setup(Vector3(_ctx.court.half_length - 1.5, 0.0, 1.0))
	var victim := _home.players[2]
	Fouls.commit(_away.players[2], victim, _ctx)
	var plan := Fouls.restart_plan(_ctx)
	var spot: Vector3 = plan["spot"]
	_check("free kick: near the goal it is taken outside the area", _ctx.court.half_length - spot.x > _ctx.court.number("goal_area_depth", 3.0) + 1.0)
	RestartPlacer.apply_restart(_ctx, plan)
	var taker := _ctx.possession.holder
	_check("free kick: for his team, by a player on his feet", taker != null and taker.team == _home and taker != victim)
	_check("free kick: the taker faces the goal", taker.motion.facing.x > 0.8)
	var nearest := _away.nearest_distance_to(spot)
	_check("free kick: the others keep away", nearest > 2.5, "nearest=%.2f" % nearest)


## Two opponents who run into each other stop on one another: no overlap, no shaking.
func _test_face_to_face() -> void:
	_setup()
	var a := _home.players[2]
	var d := _away.players[2]
	a.reset_to(Vector3(-2.0, 0.0, 0.0), Vector3.RIGHT)
	d.reset_to(Vector3(2.0, 0.0, 0.1), Vector3.LEFT)
	_ctx.ball.position = Vector3(0.0, 0.11, 8.0)
	var nearest := 9.0
	var shakes := 0
	var before := Vector3.ZERO
	for i in range(150):
		a.intent = PlayerIntent.new()
		d.intent = PlayerIntent.new()
		a.intent.move = Vector3.RIGHT
		d.intent.move = Vector3.LEFT
		var at := a.position
		a.move(DT, _ctx.court, false)
		d.move(DT, _ctx.court, false)
		PlayerCollisions.resolve(_ctx)
		nearest = minf(nearest, a.position.distance_to(d.position))
		var step := (a.position - at) / DT
		if i > 70 and step.distance_to(before) > 1.0:
			shakes += 1
		before = step
	_check("face to face, the two bodies stay apart", nearest >= 0.7, "%.2f m" % nearest)
	_check("face to face, nobody shakes", shakes == 0, "%d jumps of speed" % shakes)
