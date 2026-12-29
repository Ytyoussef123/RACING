extends Node
## Headless checks of the defence in zones (ZoneDefence, ZoneRun), run by CI:
##   godot --headless --fixed-fps 60 --path street-football res://tests/zone_defence_test.tscn --quit-after 30000
## User, 2026-12-29: one man follows him, the others do not run at him, they come back to close a zone or stand in front of
## the goal; for both sides. Prints "TEST PASS" / "TEST FAIL" lines, then "ZONE DEFENCE TESTS DONE: N failure(s)".

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const SEEDS: Array[int] = [2, 5, 9]
const SECONDS := 45.0

var _failures := 0
var _ctx: MatchContext
var _home: Team
var _away: Team


func _ready() -> void:
	Engine.max_fps = 0
	SaveGame.in_memory = true
	_test_one_presses()
	_test_places()
	_test_relief()
	_test_keeps_the_job()
	_test_person_presses()
	_test_person_leaves_him()
	_test_switched_off()
	await _test_matches()
	print("ZONE DEFENCE TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


func _team(index: int, attack: float) -> Team:
	var team := Team.new()
	team.index = index
	team.attack_sign = attack
	team.tuning = AiTuning.for_difficulty("normal")
	for i in range(5):
		var p: Player = PLAYER_SCENE.instantiate()
		add_child(p)
		p.team = team
		p.is_keeper = i == 0
		team.players.append(p)
	return team


## Home defends the goal at -x, away has the ball: the first number of each man is his x, the second his z.
func _place(home: Array, away: Array, carrier: int = 1) -> void:
	for node in get_children():
		node.free()
	_home = _team(0, 1.0)
	_away = _team(1, -1.0)
	_home.opponent = _away
	_away.opponent = _home
	_ctx = MatchContext.new()
	_ctx.court = CourtData.load_court("cage_concrete", "medium")
	_ctx.rng.seed = 3
	_ctx.ball = BallPhysics.new()
	_ctx.add_team(_home)
	_ctx.add_team(_away)
	for team: Team in [_home, _away]:
		team.formation = FormationData.load_formation("2-1-1")
	_home.brain = TeamBrain.new(_home)
	_away.brain = TeamBrain.new(_away)
	for i in range(5):
		_home.players[i].reset_to(Vector3(home[i][0], 0.0, home[i][1]), Vector3.RIGHT)
		_away.players[i].reset_to(Vector3(away[i][0], 0.0, away[i][1]), Vector3.LEFT)
	_give(_away.players[carrier])


func _give(p: Player) -> void:
	_ctx.ball.place(p.position + p.motion.facing * 0.5 + Vector3.UP * 0.11)
	_ctx.possession.take(p, _ctx.ball)


## `seconds` of the home side alone; the man with the ball runs with `velocity`, the others of his side stand.
func _run(seconds: float, velocity: Vector3 = Vector3.ZERO, human: Player = null) -> Array[int]:
	var near: Array[int] = []
	var him := _ctx.possession.holder
	for i in range(int(seconds * 60.0)):
		him.position += velocity * DT
		him.motion.velocity = velocity
		_ctx.ball.position = him.position + velocity.normalized() * 0.5 + Vector3.UP * 0.11
		_home.brain.update(DT, _ctx, human)
		for p in _home.players:
			if p != human:
				p.move(DT, _ctx.court, false)
		near.append(_home.outfield().filter(func(p: Player) -> bool: return p.flat_distance_to(him.position) < 4.0).size())
	return near


## He comes down the wing, four men stand around: one goes, nobody else is ever within 4 m.
func _test_one_presses() -> void:
	_place([[-24, 0], [-12, 1], [-6, 6], [-4, -3], [0, 3]], [[24, 0], [4, 9], [-2, -8], [2, 0], [-6, 0]])
	var near := _run(2.5, Vector3(-2.0, 0.0, 0.0))
	var most: int = near.max()
	var brain := _home.brain
	_check("one man goes to the ball", brain.chaser != null and brain.chaser.flat_distance_to(_ctx.ball.position) < 4.0)
	_check("nobody else comes near it", most <= 1, "%d men within 4 m" % most)


func _test_places() -> void:
	_place([[-24, 0], [-12, 1], [-6, 6], [-4, -3], [0, 3]], [[24, 0], [4, 9], [-2, -8], [2, 0], [-6, 0]])
	_run(3.0)
	var zone := _home.brain.zone
	var cover := zone.player_of(ZoneDefence.Job.COVER)
	var last := zone.player_of(ZoneDefence.Job.GOAL)
	var far := zone.player_of(ZoneDefence.Job.FAR)
	var ball := _ctx.ball.position
	_check("ball on a wing: a cover, a man in front of the goal and one on the far side", cover != null and last != null and far != null)
	if cover == null or last == null or far == null:
		return
	_check("the cover is behind the presser, on the way to the goal", cover.position.x < _home.brain.chaser.position.x and cover.position.z > 1.0,
		str(cover.position))
	_check("the last man stands between the ball and the goal, in the middle", last.position.x < cover.position.x + 1.0 and absf(last.position.z) < 5.0,
		str(last.position))
	_check("the far side is not left empty", far.position.z < -1.5 and far.position.x < ball.x, str(far.position))
	var least := INF
	for a in _home.outfield():
		for b in _home.outfield():
			if a != b:
				least = minf(least, a.flat_distance_to(b.position))
	_check("they stand apart", least > 4.0, "%.1f m" % least)
	# The ball in the middle: one on each side.
	_place([[-24, 0], [-14, 1], [-8, 7], [-6, -6], [-3, 2]], [[24, 0], [4, 0], [-4, -9], [-4, 9], [8, 0]])
	_run(2.0)
	zone = _home.brain.zone
	var left := zone.player_of(ZoneDefence.Job.LEFT)
	var right := zone.player_of(ZoneDefence.Job.RIGHT)
	_check("ball in the middle: one on each side", left != null and right != null and left.position.z < -2.5 and right.position.z > 2.5)


## The man who presses is passed: the cover takes the ball carrier, the other one runs back to a free place.
func _test_relief() -> void:
	_place([[-24, 0], [-6, 5], [1.5, 7], [-8, -5], [-14, 0]], [[24, 0], [4, 7], [-2, -8], [8, 0], [0, 0]])
	_run(0.2)
	var first := _home.brain.chaser
	# In one step he is behind him, at full speed.
	_away.players[1].position = Vector3(first.position.x - 1.5, 0.0, first.position.z + 1.2)
	_give(_away.players[1])
	_run(0.1, Vector3(-5.0, 0.0, 0.0))
	var second := _home.brain.chaser
	_check("beaten, a teammate takes his place", second != null and second != first)
	_check("and the beaten one has a zone", _home.brain.zone.jobs.has(first))
	var from_goal := first.position.x
	var near := _run(1.2, Vector3(-4.0, 0.0, 0.0))
	_check("he runs back", first.position.x < from_goal - 2.0, "%.1f m" % (from_goal - first.position.x))
	_check("never three around him", near.max() <= 2, str(near.max()))


## Two men about as near: they do not take turns.
func _test_keeps_the_job() -> void:
	_place([[-24, 0], [-2, 4], [-2, -4], [-12, 6], [-14, -3]], [[24, 0], [4, 0], [-4, -9], [-4, 9], [8, 0]])
	var who := {}
	for i in range(90):
		var z := sin(i * 0.2) * 0.8
		_away.players[1].position.z = z
		_run(DT)
		who[_home.brain.chaser] = true
	_check("two men as near as each other: one goes, always the same", who.size() == 1, "%d men" % who.size())


## The person's player goes to him: no teammate comes with him.
func _test_person_presses() -> void:
	_place([[-24, 0], [-6, 5], [-1, 3], [-8, -5], [-3, 6]], [[24, 0], [4, 4], [-2, -8], [8, 0], [0, 0]])
	var me := _home.players[2]
	me.intent = PlayerIntent.new()
	me.intent.press_held = true
	_run(1.0, Vector3.ZERO, me)
	_check("the person presses: nobody else goes to the ball", _home.brain.chaser == null and _home.brain.zone.presser == me)


## The person takes another player who goes for the ball: the one he leaves goes back to a zone.
func _test_person_leaves_him() -> void:
	_place([[-24, 0], [-6, 5], [0, 3], [-8, -5], [-3, 4]], [[24, 0], [4, 4], [-2, -8], [8, 0], [0, 0]])
	var old := _home.players[2]
	var new := _home.players[4]
	old.intent = PlayerIntent.new()
	old.intent.press_held = true
	_run(0.5, Vector3.ZERO, old)
	new.intent = PlayerIntent.new()
	new.intent.press_held = true
	new.position = Vector3(1.5, 0.0, 4.0)
	_run(DT, Vector3.ZERO, new)
	_check("another one goes for the ball: the first one leaves it to him at once", _home.brain.zone.presser == new and _home.brain.zone.jobs.has(old))
	_run(1.5, Vector3.ZERO, new)
	_check("and goes to his zone", old.flat_distance_to(_ctx.ball.position) > 4.0, "%.1f m" % old.flat_distance_to(_ctx.ball.position))


func _test_switched_off() -> void:
	ZoneDefence.sides_override = 0
	_place([[-24, 0], [-12, 1], [-6, 6], [-4, -3], [0, 3]], [[24, 0], [4, 9], [-2, -8], [2, 0], [-6, 0]])
	_run(0.5)
	_check("zone_sides 0: the marking of before", not _home.brain.zone.on)
	ZoneDefence.sides_override = -1


## Whole matches: how often three men are around the one who runs with the ball, far from the goal.
func _test_matches() -> void:
	for node in get_children():
		node.free()
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = SECONDS
	MatchSetup.difficulty = "normal"
	var frames := 0
	var three := 0
	var empty := 0
	for seed_: int in SEEDS:
		MatchSetup.test_seed = seed_
		var game := MATCH_SCENE.instantiate()
		add_child(game)
		var over := [false]
		game.full_time.connect(func(_a = null, _b = null) -> void: over[0] = true)
		for p: Player in game.ctx.all_players:
			p._animator.model = null
			p.set_process(false)
		while not over[0]:
			await get_tree().physics_frame
			var him: Player = game.ctx.possession.holder
			if him == null or him.is_keeper or game.flow.state != MatchFlow.State.PLAYING:
				continue
			var others: Team = him.team.opponent
			var goal := Vector3(others.own_goal_x(game.ctx.court), 0.0, 0.0)
			if him.flat_distance_to(goal) < 14.0:
				continue
			frames += 1
			var near := 0
			var far_side := false
			for p in others.outfield():
				near += int(p.flat_distance_to(him.position) < 4.0)
				far_side = far_side or p.position.z * signf(him.position.z) < 0.0
			three += int(near >= 3)
			empty += int(absf(him.position.z) > 4.0 and not far_side)
		game.free()
	_check("whole matches: three men around him 2 % of the time at most", three <= frames * 0.02, "%.1f %% of %d pictures" % [100.0 * three / maxf(1, frames), frames])
	_check("the far side empty 12 % of the time at most", empty <= frames * 0.12, "%.1f %%" % (100.0 * empty / maxf(1, frames)))
