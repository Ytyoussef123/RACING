extends Node
## Headless checks of the calmer play (Containment, KickOffWait, each one's own reaction, MatchCamera.glide,
## turning), run by CI:
##   godot --headless --path street-football res://tests/calm_play_test.tscn
## Prints one "TEST PASS" / "TEST FAIL" line per check, then "CALM PLAY TESTS DONE: N failure(s)".
## Two 1-2-1 sides on the cage court (42 x 25 m); home attacks +x.

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

var _failures := 0
var _ctx: MatchContext
var _home: Team
var _away: Team


func _ready() -> void:
	TeamSheet.sides_override = 0
	_build()
	_test_keeps_off()
	_test_goes_in()
	_test_loose_ball()
	_test_near_goal()
	_test_pass_on_its_way()
	_test_passed()
	_test_difficulty()
	_test_reactions()
	_test_kick_off()
	_test_marker_pace()
	_test_turn()
	_test_camera()
	print("CALM PLAY TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


func _build() -> void:
	_ctx = MatchContext.new()
	_ctx.court = CourtData.load_court("cage_concrete")
	_ctx.rng.seed = 7
	_ctx.ball = BallPhysics.new()
	_home = _make_team(0, 1.0)
	_away = _make_team(1, -1.0)
	_home.opponent = _away
	_away.opponent = _home
	_ctx.add_team(_home)
	_ctx.add_team(_away)


func _make_team(index: int, attack_sign: float) -> Team:
	var team := Team.new()
	team.index = index
	team.attack_sign = attack_sign
	team.tuning = AiTuning.for_difficulty("normal")
	team.formation = FormationData.load_formation("1-2-1")
	for i in range(5):
		var p: Player = PLAYER_SCENE.instantiate()
		add_child(p)
		p.team = team
		team.players.append(p)
	team.assign_slots()
	team.brain = TeamBrain.new(team)
	return team


## The man with the ball (home 2) at the middle, facing the other goal; the defender (away 3) 6 m in
## front of him; the others out of the way.
func _face_to_face(at: Vector3 = Vector3.ZERO, gap: float = 6.0) -> void:
	var home := [[-20, 0], [-15, 8], [at.x, at.z], [-15, -8], [-12, 0]]
	var away := [[20, 0], [18, 9], [18, -9], [at.x + gap, at.z], [16, 10]]
	for i in range(5):
		_home.players[i].reset_to(Vector3(float(home[i][0]), 0.0, float(home[i][1])), Vector3.RIGHT)
		_away.players[i].reset_to(Vector3(float(away[i][0]), 0.0, float(away[i][1])), Vector3.LEFT)
	_ctx.kick_off_by = null
	_ctx.possession = Possession.new()
	_ctx.possession.stats = _ctx.stats
	_ctx.ball.velocity = Vector3.ZERO
	var carrier := _home.players[2]
	_ctx.ball.place(carrier.position + carrier.motion.facing * 0.5 + Vector3.UP * float(Config.get_value("ball", "radius", 0.11)))
	_ctx.possession.take(carrier, _ctx.ball)
	for team in _ctx.teams:
		team.brain.reset()
		team.brain.kick_seen = _ctx.possession.kick_count


## The defender alone goes for the man with the ball, who stands still, for `seconds`: how near he came.
func _defend(seconds: float) -> float:
	var carrier := _home.players[2]
	var defender := _away.players[3]
	var nearest := INF
	for i in range(int(seconds / DT)):
		_step(defender)
		nearest = minf(nearest, defender.flat_distance_to(carrier.position))
	return nearest


func _step(defender: Player) -> void:
	defender.intent = SupportAI._chase(defender, DT, _ctx)
	defender.move(DT, _ctx.court, false)


func _test_keeps_off() -> void:
	_face_to_face()
	var carrier := _home.players[2]
	var defender := _away.players[3]
	defender.ai.contain_man = carrier
	defender.ai.contain_left = 99.0
	var nearest := _defend(3.0)
	var room := _away.tuning.contain_room
	_check("contain: he stops at his distance", nearest > room - 0.6, "nearest=%.2f" % nearest)
	_check("contain: and does not stay far", defender.flat_distance_to(carrier.position) < room + 0.8,
		"now=%.2f" % defender.flat_distance_to(carrier.position))
	_check("contain: he is between the man and our goal", defender.position.x > carrier.position.x + 1.0)
	_check("contain: he faces the ball", defender.motion.facing.dot(Vector3.LEFT) > 0.9, str(defender.motion.facing))


func _test_goes_in() -> void:
	_face_to_face()
	var defender := _away.players[3]
	defender.ai.contain_man = _home.players[2]
	defender.ai.contain_left = 0.6
	var nearest := _defend(4.0)
	_check("contain: when his time is up he goes in", nearest < 1.4, "nearest=%.2f" % nearest)
	_check("contain: then he waits again", defender.ai.contain_left > 0.0)


func _test_loose_ball() -> void:
	_face_to_face(Vector3.ZERO, 2.6)
	var defender := _away.players[3]
	defender.ai.contain_man = _home.players[2]
	defender.ai.contain_left = 99.0
	_check("contain: the ball at the feet, he waits", Containment.intent_for(defender, _home.players[2], DT, _ctx) != null)
	_ctx.ball.place(Vector3(1.5, 0.11, 0.0))
	_check("contain: a long touch, he goes for the ball at once",
		Containment.intent_for(defender, _home.players[2], DT, _ctx) == null)


func _test_near_goal() -> void:
	_face_to_face(Vector3(13.0, 0.0, 0.0), 2.4)
	var defender := _away.players[3]
	defender.ai.contain_man = _home.players[2]
	defender.ai.contain_left = 99.0
	_check("contain: near our goal he does not wait", Containment.intent_for(defender, _home.players[2], DT, _ctx) == null)


func _test_pass_on_its_way() -> void:
	_face_to_face(Vector3(-8.0, 0.0, 0.0), 12.0)
	var receiver := _home.players[4]
	receiver.reset_to(Vector3(0.0, 0.0, 8.0), Vector3.RIGHT)
	_ctx.possession.kicked(_home.players[2], receiver, _ctx.ball, "pass")
	_ctx.ball.velocity = Steering.flat(receiver.position - _ctx.ball.position).normalized() * 12.0
	var far := _away.players[3]
	far.reset_to(Vector3(6.0, 0.0, 3.0), Vector3.LEFT)
	var waits := Containment.waiting_for(far, _ctx)
	_check("pass on its way: too far to cut it, he gets into place for the man it goes to",
		waits != null and waits.move.length() > 0.2 and not waits.sprint)
	far.reset_to(Vector3(-3.0, 0.0, 4.5), Vector3.LEFT)
	_check("pass on its way: it comes by near him, he goes for it", Containment.waiting_for(far, _ctx) == null)


func _test_passed() -> void:
	_face_to_face()
	var carrier := _home.players[2]
	var defender := _away.players[3]
	carrier.motion.velocity = Vector3(5.0, 0.0, 0.0)
	defender.reset_to(Vector3(0.1, 0.0, 1.2), Vector3.RIGHT)
	_check("shoulder: the man runs past him toward our goal", Containment.is_passed(defender, carrier, _ctx))
	carrier.motion.velocity = Vector3(0.0, 0.0, 5.0)
	_check("shoulder: not when the man runs across", not Containment.is_passed(defender, carrier, _ctx))


func _test_difficulty() -> void:
	var easy := AiTuning.for_difficulty("easy")
	var normal := AiTuning.for_difficulty("normal")
	var hard := AiTuning.for_difficulty("hard")
	_check("difficulty: the harder, the nearer and the sooner he goes in", easy.contain_room > normal.contain_room
		and normal.contain_room > hard.contain_room and easy.contain_seconds > normal.contain_seconds
		and normal.contain_seconds > hard.contain_seconds and easy.react_spread > hard.react_spread)


func _test_reactions() -> void:
	_face_to_face()
	_ctx.possession.kicked(_home.players[2], _home.players[4], _ctx.ball, "pass")
	_home.brain.update(DT, _ctx, null)
	var waits := {}
	for i in [1, 2, 3]:
		waits[snappedf(_home.players[i].ai.react_left, 0.001)] = true
	_check("reactions: each one sees a pass at his own moment", waits.size() == 3, str(waits.keys()))
	_check("reactions: the one it goes to sees it at once", _home.players[4].ai.react_left <= 0.0)


func _test_kick_off() -> void:
	RestartPlacer.kickoff(_ctx, _home)
	_check("kick-off: the other side waits", KickOffWait.holds(_away, _ctx) and not KickOffWait.holds(_home, _ctx))
	var taker := RestartPlacer.most_attacking(_home)
	_ctx.possession.take(taker, _ctx.ball)
	var before := _away.players[3].position
	for i in range(90):
		KickOffWait.tick(_ctx, DT)
		_away.brain.update(DT, _ctx, null)
		for p in _away.outfield():
			p.move(DT, _ctx.court, false)
	_check("kick-off: nobody of the other side has moved", _away.players[3].flat_distance_to(before) < 0.6,
		"%.2f" % _away.players[3].flat_distance_to(before))
	_ctx.possession.kicked(taker, _home.players[1], _ctx.ball, "pass")
	KickOffWait.tick(_ctx, DT)
	_check("kick-off: after the first pass they play", not KickOffWait.holds(_away, _ctx))
	RestartPlacer.kickoff(_ctx, _home)
	_ctx.ball.place(Vector3(4.0, 0.11, 0.0))
	KickOffWait.tick(_ctx, DT)
	_check("kick-off: or when the ball is run out of the middle", not KickOffWait.holds(_away, _ctx))


## Two steps from his place he goes there at a jog; far from a man who gets away he runs.
func _test_marker_pace() -> void:
	_face_to_face(Vector3(-10.0, 0.0, 0.0), 8.0)
	var man := _home.players[4]
	var marker := _away.players[1]
	man.reset_to(Vector3(5.0, 0.0, 9.0), Vector3.RIGHT)
	marker.reset_to(Marking.point(marker, man, _ctx) + Vector3(1.0, 0.0, 0.0), Vector3.LEFT)
	var near := Marking.intent_for(marker, man, _ctx)
	_check("marking: a step away he does not dash", near.move.length() < 0.6 and not near.sprint, "%.2f" % near.move.length())
	marker.reset_to(Marking.point(marker, man, _ctx) + Vector3(-5.0, 0.0, 0.0), Vector3.LEFT)
	var late := Marking.intent_for(marker, man, _ctx)
	_check("marking: his man is past him, far from our goal: he runs, he does not dash", late.move.length() > 0.7 and not late.sprint,
		"%.2f" % late.move.length())
	man.reset_to(Vector3(11.0, 0.0, 4.0), Vector3.RIGHT)
	marker.reset_to(Marking.point(marker, man, _ctx) + Vector3(-5.0, 0.0, 0.0), Vector3.LEFT)
	_check("marking: past him and near our goal, he sprints", Marking.intent_for(marker, man, _ctx).sprint)


## At a sprint a square turn takes a rounder way than at a walk.
func _test_turn() -> void:
	var fast := _seconds_to_turn(6.0, true)
	var slow := _seconds_to_turn(1.6, false)
	_check("turn: at a sprint a square turn takes 0.55 to 1.1 s", fast > 0.55 and fast < 1.1, "%.2f" % fast)
	_check("turn: at a walk it stays quick", slow < 0.35, "%.2f" % slow)


func _seconds_to_turn(speed: float, sprint: bool) -> float:
	var motion := PlayerMotion.new()
	motion.velocity = Vector3(speed, 0.0, 0.0)
	for i in range(180):
		motion.step(DT, Vector3(0.0, 0.0, 1.0), sprint, false, not sprint)
		if motion.velocity.normalized().dot(Vector3(0.0, 0.0, 1.0)) > 0.99:
			return i * DT
	return INF


func _test_camera() -> void:
	var still: Array = MatchCamera.glide(Vector3.ZERO, Vector3.ZERO, Vector3(1.5, 0.0, 0.0), 2.0, 0.45, DT)
	_check("camera: the ball moves a little, the camera does not", (still[0] as Vector3).length() < 0.001)
	var at := Vector3.ZERO
	var speed := Vector3.ZERO
	var most := 0.0
	var hardest := 0.0
	for i in range(180):
		var before := speed
		var next: Array = MatchCamera.glide(at, speed, Vector3(12.0, 0.0, 0.0), 2.0, 0.45, DT)
		at = next[0]
		speed = next[1]
		most = maxf(most, at.x)
		hardest = maxf(hardest, (speed - before).length() / DT)
	_check("camera: it arrives and does not go past", absf(at.x - 10.0) < 0.15 and most < 10.05, "at=%.2f most=%.2f" % [at.x, most])
	var twice := Vector3.ZERO
	var twice_speed := Vector3.ZERO
	for i in range(30):
		var step: Array = MatchCamera.glide(twice, twice_speed, Vector3(12.0, 0.0, 0.0), 2.0, 0.45, DT * 2.0)
		twice = step[0]
		twice_speed = step[1]
	var once := Vector3.ZERO
	var once_speed := Vector3.ZERO
	for i in range(60):
		var step: Array = MatchCamera.glide(once, once_speed, Vector3(12.0, 0.0, 0.0), 2.0, 0.45, DT)
		once = step[0]
		once_speed = step[1]
	_check("camera: the same way at 30 and at 60 pictures a second", twice.distance_to(once) < 0.25, "%.2f" % twice.distance_to(once))
