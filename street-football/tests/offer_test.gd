extends "res://tests/team_ai_test.gd"
## Headless checks of the runs to offer a pass (OfferRun) and of the marking (Marking), run by CI:
##   godot --headless --path street-football res://tests/offer_test.tscn
## Prints "TEST PASS" / "TEST FAIL" lines, then "OFFER TESTS DONE: N failure(s)".


func _ready() -> void:
	_build()
	_test_offer()
	_test_offer_limits()
	_test_marker()
	_test_marker_late()
	_test_cover_leans()
	print("OFFER TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Home has the ball at the middle, all three teammates behind a defender.
func _hidden_setup() -> Array[Player]:
	_place([[-17, 0], [-8, 1], [0, 0], [3, -7], [9, 5]],
		[[17, 0], [-6, 0.8], [8, 4.4], [2.2, -5.2], [1.5, 0.3]], _home.players[2])
	_home.tuning.offer_rate = 100.0
	return [_home.players[1], _home.players[3], _home.players[4]]


func _offering(off: Array[Player]) -> Array[Player]:
	return off.filter(func(p: Player) -> bool: return p.ai.offer_left > 0.0)


func _test_offer() -> void:
	var off := _hidden_setup()
	var carrier := _home.players[2]
	OfferRun.look(_home, off, carrier, _ctx)
	var first := _offering(off)
	_check("offer: nobody can be found, one teammate runs", first.size() == 1)
	if first.is_empty():
		return
	var runner := first[0]
	_check("offer: to a place where the ball reaches him", OfferRun.is_free(carrier, runner.ai.offer_spot, _home)
		and not OfferRun.is_free(carrier, runner.position, _home))
	var intent := AttackShape.intent_for(runner, DT, _ctx, _home.brain)
	_check("offer: he sprints there", intent.sprint and intent.move.dot(runner.ai.offer_spot - runner.position) > 0.0)
	for i in range(3):
		OfferRun.look(_home, off, carrier, _ctx)
	_check("offer: never more than two at a time", _offering(off).size() <= 2)
	runner.position = runner.ai.offer_spot
	OfferRun.tick(_home, DT)
	intent = AttackShape.intent_for(runner, DT, _ctx, _home.brain)
	_check("offer: there, he waits facing the ball", runner.ai.offer_there and intent.move == Vector3.ZERO
		and intent.face.dot(_ctx.ball.position - runner.position) > 0.0)
	for i in range(60):
		OfferRun.tick(_home, DT)
	_check("offer: then goes back to his job and rests", runner.ai.offer_left <= 0.0 and not runner.ai.offer_there)
	_hidden_setup()
	OfferRun.look(_home, off, carrier, _ctx)
	AttackRoles.clear(_home)
	_check("offer: over when the ball is lost", _offering(off).is_empty())


func _test_offer_limits() -> void:
	var off := _hidden_setup()
	_home.tuning.offer_rate = 0.0
	OfferRun.look(_home, off, _home.players[2], _ctx)
	_check("offer: none when the difficulty says never", _offering(off).is_empty())
	_home.tuning.offer_rate = AiTuning.for_difficulty("normal").offer_rate
	var rates := ["easy", "normal", "hard"].map(func(d: String) -> float: return AiTuning.for_difficulty(d).offer_rate)
	_check("offer: more often on a harder level", rates[0] < rates[1] and rates[1] < rates[2], "%s" % [rates])


func _marker_setup() -> void:
	_place([[-17, 0], [-8, 0], [-3, 2], [-7, -4], [4, 5]],
		[[17, 0], [-6, -7], [9, -5], [-1, 4], [6, 0]], _away.players[3])


func _test_marker() -> void:
	_marker_setup()
	var marker := _home.players[3]
	var man := _away.players[1]
	var spot := Marking.point(marker, man, _ctx)
	# The ball is 12 m from that man: he may leave him some room (mark_far_mult), at the ball he is nearer.
	_check("marking: near his man, on our goal's side", spot.distance_to(Steering.flat(man.position)) < 2.8
		and spot.x < man.position.x, "%s" % spot)
	var straight := Steering.flat(Vector3(_home.own_goal_x(_ctx.court), 0.0, 0.0) - man.position).normalized()
	var to_ball := Steering.flat(_ctx.ball.position - man.position)
	_check("marking: a little toward the ball", (spot - man.position).normalized().dot(to_ball.normalized()) > straight.dot(to_ball.normalized()))
	marker.position = Vector3(-14, 0, 2)
	_check("marking: late, the ball far away: he runs", Marking.intent_for(marker, man, _ctx).move.length() > 0.9)
	_ctx.possession.pass_target = man
	_check("marking: late, the ball on its way to his man: he sprints", Marking.intent_for(marker, man, _ctx).sprint)
	_ctx.possession.pass_target = null
	marker.position = spot
	_check("marking: he stands when his man stands", Marking.intent_for(marker, man, _ctx).move == Vector3.ZERO)
	man.motion.velocity = Vector3(-5, 0, 0)
	_check("marking: he goes when his man runs", Marking.intent_for(marker, man, _ctx).move != Vector3.ZERO)


## A sharp run leaves the marker behind for a moment, less on a harder level.
func _test_marker_late() -> void:
	_marker_setup()
	var man := _away.players[1]
	man.motion.velocity = Vector3(5, 0, 0)
	var gaps := []
	for level in ["easy", "normal", "hard"]:
		_home.tuning = AiTuning.for_difficulty(level)
		gaps.append(Marking.point(_home.players[3], man, _ctx).distance_to(Steering.flat(man.position)))
	_home.tuning = AiTuning.for_difficulty("normal")
	_check("marking: nearer on a harder level", gaps[0] > gaps[1] and gaps[1] > gaps[2], "%s" % [gaps])


func _test_cover_leans() -> void:
	# The marking of before the zones (ai.json zone_sides 0): it still plays while nobody has the ball.
	ZoneDefence.sides_override = 0
	_place([[-17, 0], [-7, 0], [-9, 2], [-8, -6], [6, 6]],
		[[17, 0], [-9, -7], [-6, 6], [-3, 0], [-2, 9]], _away.players[3])
	_home.brain.update(DT, _ctx, _home.players[4])
	var brain := _home.brain
	var spot := SupportAI.cover_point(_home, _ctx)
	var man := brain.cover_man
	_check("cover: leans toward the opponent nobody marks", man != null and brain.cover != null
		and SupportAI._cover_spot(brain.cover, man, _ctx).distance_to(man.position) < spot.distance_to(man.position) - 0.5)
	ZoneDefence.sides_override = -1
