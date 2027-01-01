extends "res://tests/team_ai_test.gd"
## Headless checks of body against body at a walk or standing (HoldOff, Footing), run by CI:
##   godot --headless --path street-football res://tests/hold_off_test.tscn
## Prints "TEST PASS" / "TEST FAIL" lines, then "HOLD OFF TESTS DONE: N failure(s)".

var _duel: BodyDuel
var _man: Player
var _rival: Player
## The ball is this far in front of him.
const BALL := 0.5


func _ready() -> void:
	_build()
	for team in _ctx.teams:
		team.keeper.is_keeper = true
	_man = _home.players[2]
	_rival = _away.players[2]
	_test_how_long()
	_test_strength()
	_test_back_turned()
	_test_no_foot_goes_in()
	_test_how_it_ends()
	_test_not_held()
	_test_together()
	_test_bodies()
	print("HOLD OFF TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## He has the ball and looks to +x; the rival stands `gap` meters from him, `around` degrees from where he looks (180: at his back).
func _setup(around: float = 90.0, gap: float = 0.95) -> void:
	_place([[-17, 0], [-14, -9], [0, 0], [-14, 9], [-15, 10]], [[17, 0], [14, 9], [0, 6], [14, -9], [15, -10]], _man)
	_man.reset_to(Vector3.ZERO, Vector3.RIGHT)
	var to := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(around))
	_rival.reset_to(to * gap, -to)
	_ctx.foul = {}
	_ctx.events.clear()
	_duel = BodyDuel.new()
	for p: Player in [_man, _rival]:
		p.strength = 60.0
		p.balance = 60.0


## The rival goes at him, he goes `way`, until one gives way or `seconds` are over. How long they were against each other, who gave way ("me", "him" or "").
func _lean(way: Vector3 = Vector3.ZERO, seconds: float = 4.0, sprint: bool = false) -> Dictionary:
	var held := 0.0
	var steals := false
	var nearest := 9.0
	var farthest := 0.0
	var most := 0.0
	for i in range(int(seconds / DT)):
		for p in _ctx.all_players:
			p.intent = PlayerIntent.new()
		_man.intent.move = way
		_man.intent.sprint = sprint
		_rival.intent.move = Steering.flat(_man.position - _rival.position).limit_length(0.3)
		_rival.intent.face = Steering.flat(_man.position - _rival.position)
		var had := _ctx.possession.holder == _man
		_step()
		if _man.footing.held_by == _rival:
			held += DT
			nearest = minf(nearest, _man.flat_distance_to(_rival.position))
			farthest = maxf(farthest, _man.flat_distance_to(_rival.position))
			most = maxf(most, _man.footing.lean)
			steals = steals or held > 0.1 and DribbleFeet.can_steal(_rival, _ctx)
		if had and _ctx.possession.holder != _man:
			return {"held": held, "gives": "me", "steals": steals, "near": nearest, "far": farthest, "lean": most}
		if _man.footing.free_of == _rival:
			return {"held": held, "gives": "him", "steals": steals, "near": nearest, "far": farthest, "lean": most}
	return {"held": held, "gives": "", "steals": steals, "near": nearest, "far": farthest, "lean": most}


func _step() -> void:
	for p in _ctx.all_players:
		p.move(DT, _ctx.court, _ctx.possession.holder == p)
	PlayerCollisions.resolve(_ctx)
	_duel.update(_ctx, DT)
	for p in _ctx.all_players:
		p.handling.update(DT, p, _ctx)
	if _ctx.possession.holder == _man:
		_ctx.ball.position = _man.position + _man.motion.facing * BALL + Vector3.UP * 0.11
		_ctx.ball.velocity = _man.motion.velocity
	else:
		_ctx.ball.step(DT)


func _test_how_long() -> void:
	var times: Array[float] = []
	var me := 0
	for i in range(40):
		_setup(90.0 if i % 2 == 0 else -90.0)
		var r := _lean()
		times.append(r["held"])
		me += 1 if r["gives"] == "me" else 0
	times.sort()
	_check("hold: they lean on each other for about a second", times[20] > 0.75 and times[20] < 1.5 and times[4] > 0.5 and times[36] < 2.2, "%.2f %.2f %.2f" % [times[4], times[20], times[36]])
	_check("hold: at equal strength either of them gives way", me > 8 and me < 32, str(me))


func _test_strength() -> void:
	var wins := {90.0: 0, 30.0: 0}
	for mine: float in wins:
		for i in range(20):
			_setup()
			_man.strength = mine
			_rival.strength = 120.0 - mine
			wins[mine] += 1 if _lean()["gives"] == "him" else 0
	_check("hold: the strong one stays on his feet more often", wins[90.0] > wins[30.0] + 8, str(wins))


func _test_back_turned() -> void:
	var kept := {180.0: 0, 20.0: 0}
	for around: float in kept:
		for i in range(20):
			_setup(around)
			kept[around] += 1 if _lean()["gives"] == "him" else 0
	_check("hold: with his back to the other one he keeps the ball more often", kept[180.0] > kept[20.0] + 6, str(kept))


func _test_no_foot_goes_in() -> void:
	_setup()
	var r := _lean()
	_check("hold: no foot takes the ball while they lean", not r["steals"])
	_check("hold: both lean with their whole weight", r["lean"] > 0.8, str(r["lean"]))


func _test_how_it_ends() -> void:
	var loose := false
	var behind := false
	for i in range(30):
		_setup()
		_man.strength = 30.0 if i < 15 else 90.0
		_rival.strength = 90.0 if i < 15 else 30.0
		var r := _lean()
		if r["gives"] == "me" and not loose:
			loose = true
			_check("hold: he gives way: the ball is loose, without a foul", _ctx.possession.holder == null and _ctx.foul.is_empty() and _ctx.ball.velocity.length() > 1.5)
			_check("hold: it goes to the side of the other one", _ctx.ball.velocity.dot(_rival.position - _man.position) > 0.0)
			_check("hold: nobody falls of it", not _man.is_down() and not _rival.is_down())
		elif r["gives"] == "him" and not behind:
			behind = true
			_check("hold: the other one gives way: he keeps the ball and is free of him", _ctx.possession.holder == _man and not HoldOff.against(_man, _rival, _ctx))
	_check("hold: both ends were seen", loose and behind)


func _test_not_held() -> void:
	_setup(90.0, 1.6)
	_check("hold: an arm away they are not against each other", not HoldOff.against(_man, _rival, _ctx))
	_setup()
	_ctx.ball.position.x += 4.0
	_check("hold: far from the ball they are not", not HoldOff.against(_man, _rival, _ctx))
	_setup()
	_man.motion.velocity = Vector3.RIGHT * 6.0
	_check("hold: he runs past him: no", not HoldOff.against(_man, _rival, _ctx))
	_setup(180.0)
	var r := _lean(Vector3.RIGHT, 2.5, true)
	_check("hold: he can always run away from a man at his back", r["held"] < 0.6 and r["gives"] != "me", str(r))


func _test_together() -> void:
	_setup()
	var r := _lean(Vector3.RIGHT * 0.35)
	_check("hold: walking on, they stay together", r["held"] > 0.5 and r["far"] < _man.radius + _rival.radius + 0.45, str(r))
	_check("hold: the bodies do not go into each other", r["near"] > _man.radius + _rival.radius - 0.06, str(r))


## On the bodies themselves: they lean on each other, nobody's trunk, elbow or hand goes into the other one.
func _test_bodies() -> void:
	_man.use_model_body("res://assets/art/players/bodies/man_0.glb")
	_rival.use_model_body("res://assets/art/players/bodies/body_1.glb")
	for around: float in [0.0, 60.0, 90.0, -90.0, 130.0, 180.0]:
		_setup(around)
		var trunks := 9.0
		var arms := 9.0
		var hand := 9.0
		for i in range(int(1.6 / DT)):
			for p in _ctx.all_players:
				p.intent = PlayerIntent.new()
			_rival.intent.move = Steering.flat(_man.position - _rival.position).limit_length(0.3)
			_rival.intent.face = Steering.flat(_man.position - _rival.position)
			# Nobody gives way: all of it is looked at.
			_man.footing.left = 0.9
			_rival.footing.left = 0.9
			_step()
			ModelBody.by_hand += 1
			for p: Player in [_man, _rival]:
				p.update_look(DT, Engine.get_physics_interpolation_fraction())
			if i < 12:
				continue
			for one: Array in [[_man, _rival], [_rival, _man]]:
				for h in range(6):
					trunks = minf(trunks, _off(_bone(one[0], "Hips").lerp(_bone(one[0], "Neck"), h / 5.0), one[1]))
				for side: String in ["Left", "Right"]:
					arms = minf(arms, _off(_bone(one[0], side + "ForeArm"), one[1]))
					if i > 50:
						hand = minf(hand, _off(_bone(one[0], side + "Hand"), one[1]))
		_check("hold: against each other, not in each other (%d)" % int(around), trunks > 0.28 and arms > 0.15 and hand > 0.1, "%.2f %.2f %.2f" % [trunks, arms, hand])
		_check("hold: a hand lies on the other one (%d)" % int(around), hand < 0.4, "%.2f" % hand)


func _bone(p: Player, bone: String) -> Vector3:
	var s: Skeleton3D = p._animator.model._skeleton
	return (s.global_transform * s.get_bone_global_pose(p._animator.model._bones[bone])).origin


## Meters from a point to the middle of his trunk.
func _off(at: Vector3, p: Player) -> float:
	return at.distance_to(Geometry3D.get_closest_point_to_segment(at, _bone(p, "Hips"), _bone(p, "Neck")))
