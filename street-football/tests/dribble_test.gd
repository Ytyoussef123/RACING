extends Node
## Headless check that a dribbler never runs past his own ball (the ball left behind him while he
## keeps going), in the situations of a real match: running, sprinting, changing speed, holding a
## kick button, zigzagging, running past an opponent. Prints one "DRIBBLE" line per situation and
## "DRIBBLE TESTS DONE: N failure(s)".

## So many moments after a touch at a sprint: two whole rounds of them (46 steps each).
const TOUCH_ROUND := 92
const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
## The ball counts as left behind when it is this far behind him (along the way he runs).
const BEHIND := 0.35

var _failures := 0
var _answer := -1


func _ready() -> void:
	for scenario in ["run", "sprint", "walk", "run_partial", "run_to_sprint", "sprint_to_run", "walk_to_sprint",
			"run_hold_pass", "sprint_hold_pass", "sprint_hold_shoot", "sprint_zigzag", "run_zigzag",
			"sprint_past_opponent", "run_past_opponent", "knock_on",
			"run_onto_ball_beside", "sprint_onto_ball_beside", "sprint_onto_ball_crossing", "run_onto_ball_behind_side"]:
		_scenario(scenario)
	_touch_lengths()
	_fast_passes()
	_stops()
	print("DRIBBLE TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name, " ", detail)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


## Runs 4 s with the ball and counts the frames where the ball is behind him.
func _scenario(scenario: String) -> void:
	var home := _make_team(0, 1.0)
	var away := _make_team(1, -1.0)
	home.opponent = away
	away.opponent = home
	var player := _spawn(home, Vector3(-18.0, 0.0, 0.0), Vector3.RIGHT)
	var opponent: Player = null
	if scenario.ends_with("past_opponent"):
		# Close to his way but not on the ball (1.5 m aside).
		opponent = _spawn(away, Vector3(-12.0, 0.0, 1.5), Vector3.LEFT)
	var ctx := MatchContext.new()
	ctx.court = CourtData.load_court("cage_concrete")
	ctx.add_team(home)
	ctx.add_team(away)
	ctx.ball = BallPhysics.new()
	var radius := float(Config.get_value("ball", "radius", 0.11))
	ctx.ball.place(Vector3(-17.45, radius, 0.0))
	# Taking a loose ball on the move: lying beside his way, crossing it, or just behind his side.
	var loose := scenario.contains("onto_ball")
	match scenario:
		"run_onto_ball_beside", "sprint_onto_ball_beside":
			ctx.ball.place(Vector3(-14.0, radius, 0.8))
		"sprint_onto_ball_crossing":
			ctx.ball.place(Vector3(-13.0, radius, 3.0))
			ctx.ball.velocity = Vector3(0.0, 0.0, -4.0)
		"run_onto_ball_behind_side":
			ctx.ball.place(Vector3(-17.2, radius, 0.85))
	if not loose:
		ctx.possession.take(player, ctx.ball)
	var taken_at := -1
	var kept := true
	var behind_frames := 0
	var worst := 0.0
	var max_ahead := 0.0
	for i in range(240):
		var t := i * DT
		var intent := PlayerIntent.new()
		intent.move = Vector3.RIGHT
		match scenario:
			"sprint", "sprint_past_opponent", "sprint_hold_pass", "sprint_hold_shoot":
				intent.sprint = true
			"walk":
				intent.walk = true
			"run_partial":
				intent.move = Vector3.RIGHT * 0.75
			"run_to_sprint":
				intent.sprint = t > 1.5
			"sprint_to_run":
				intent.sprint = t < 1.5
			"walk_to_sprint":
				intent.walk = t < 1.5
				intent.sprint = t >= 1.5
			"sprint_zigzag", "run_zigzag":
				intent.sprint = scenario == "sprint_zigzag"
				intent.move = Vector3(1.0, 0.0, 0.6 if int(t / 0.7) % 2 == 0 else -0.6).normalized()
			"knock_on":
				intent.knock_on = true
			"sprint_onto_ball_beside", "sprint_onto_ball_crossing":
				intent.sprint = true
		if scenario.ends_with("hold_pass") and t > 0.8:
			intent.pass_held = true
		if scenario.ends_with("hold_shoot") and t > 0.8:
			intent.shoot_held = true
		player.intent = intent
		if opponent != null:
			opponent.intent = PlayerIntent.new()
		DribbleAssist.adjust(player, ctx)
		player.move(DT, ctx.court, ctx.possession.holder == player)
		player.handling.update(DT, player, ctx)
		if opponent != null:
			opponent.move(DT, ctx.court, false)
			opponent.handling.update(DT, opponent, ctx)
		ctx.ball.step(DT)
		CourtBounds.resolve(ctx.ball, ctx.court)
		if loose and taken_at < 0:
			if ctx.possession.holder == player:
				taken_at = i
			elif i > 150:
				kept = false
				break
			continue
		if ctx.possession.holder != player:
			kept = false
			break
		var vel := Steering.flat(player.motion.velocity)
		# After the first half second (or the first touch of a ball he has just taken).
		if i < (taken_at + 6 if loose else 30) or vel.length() < 1.0:
			continue
		var along := Steering.flat(ctx.ball.position - player.position).dot(vel.normalized())
		max_ahead = maxf(max_ahead, along)
		worst = minf(worst, along)
		if along < -BEHIND:
			behind_frames += 1
	player.queue_free()
	if opponent != null:
		opponent.queue_free()
	var detail := "kept=%s behind_frames=%d most_behind=%.2f max_ahead=%.2f" % [kept, behind_frames, -worst, max_ahead]
	print("DRIBBLE ", scenario, ": ", detail)
	_check("dribble %s: the ball is never left behind" % scenario, kept and behind_frames == 0, detail)


## He runs to a ball played hard at him, then on with it.
func _fast_passes() -> void:
	var worst := 0.0
	var lost := 0
	for speed: float in [8.0, 12.0, 15.0]:
		for n in range(12):
			var home := _make_team(0, 1.0)
			var player := _spawn(home, Vector3(-10.0, 0.0, 0.0), Vector3.RIGHT)
			var ctx := MatchContext.new()
			ctx.court = CourtData.load_court("cage_concrete")
			ctx.add_team(home)
			ctx.ball = BallPhysics.new()
			# At another place between two pictures each time.
			ctx.ball.place(Vector3(-4.0 + n * 0.025, float(Config.get_value("ball", "radius", 0.11)), 0.0))
			ctx.ball.velocity = Vector3(-speed, 0.0, 0.0)
			ctx.possession.last_kick_kind = "pass"
			ctx.possession.kick_count += 1
			var had := false
			for i in range(90):
				player.intent = PlayerIntent.new()
				player.intent.move = Vector3.RIGHT
				DribbleAssist.adjust(player, ctx)
				player.move(DT, ctx.court, ctx.possession.holder == player)
				player.handling.update(DT, player, ctx)
				ctx.ball.step(DT)
				had = had or ctx.possession.holder == player
				if had:
					worst = maxf(worst, player.position.x - ctx.ball.position.x)
			lost += 0 if ctx.possession.holder == player else 1
			player.free()
	_check("a fast pass from in front stops at his foot, never through his legs", worst < 0.2 and lost == 0, "behind=%.2f lost=%d" % [worst, lost])


## He lets go of the joystick at any moment of the real sprint (second pull of the stick): the ball dies in front of him, he
## never runs over it. Until 2026-12-30 his last touch was too short for his way to stop: 7 moments of 60 left it between his feet.
func _stops() -> void:
	var least := INF
	for at in range(100, 160, 3):
		var team := _make_team(0, 1.0)
		var player := _spawn(team, Vector3(-18.0, 0.0, 0.0), Vector3.RIGHT)
		var ctx := MatchContext.new()
		ctx.court = CourtData.load_court("cage_concrete")
		ctx.add_team(team)
		ctx.ball = BallPhysics.new()
		ctx.ball.place(Vector3(-17.45, float(Config.get_value("ball", "radius", 0.11)), 0.0))
		ctx.possession.take(player, ctx.ball)
		for i in range(at + 80):
			var intent := PlayerIntent.new()
			intent.move = Vector3.RIGHT if i < at else Vector3.ZERO
			intent.sprint = i < at
			intent.knock_on = i > 30 and i < at
			player.intent = intent
			DribbleAssist.adjust(player, ctx)
			player.move(DT, ctx.court, ctx.possession.holder == player)
			player.handling.update(DT, player, ctx)
			ctx.ball.step(DT)
			CourtBounds.resolve(ctx.ball, ctx.court)
			if i >= at:
				least = minf(least, ctx.ball.position.x - player.position.x)
		player.free()
	_check("he stops out of the real sprint with the ball in front of him", least > 0.2, "%.2f m ahead at least" % least)


## Long touches in a straight sprint, short ones once he slows down or turns, whenever he does it
## between two touches (24 moments).
func _touch_lengths() -> void:
	var run := _farthest("run", 120)
	var sprint := _farthest("sprint", 120)
	_check("touches: a straight sprint pushes the ball further than a run", sprint.x > run.x + 0.02 and sprint.x > 0.95 and sprint.x < 1.15,
		"sprint=%.2f run=%.2f" % [sprint.x, run.x])
	for change: String in ["slow", "walk", "stop", "turn45", "turn90", "turn180"]:
		var far := 0.0
		var settled := 0.0
		var kept := true
		for offset in range(24):
			var seen := _farthest(change, 120 + offset)
			far = maxf(far, seen.x)
			settled = maxf(settled, seen.y)
			kept = kept and seen.x < 50.0
		if change == "turn90" or change == "turn180":
			var slowest := 0
			var total := 0
			# Two whole rounds of his touches at a sprint (46 steps each): with half a round the average was luck (13.1 or 14.8). Over 200 moments it is 15.9
			# and 12.1, before stage 5 and since.
			for offset in range(TOUCH_ROUND):
				var wait := _turn_delay(change, 120 + offset)
				slowest = maxi(slowest, wait)
				total += wait
			print("DRIBBLE TURN %s: he answers the stick after %.1f frames on average, %d at most" % [change, total / float(TOUCH_ROUND), slowest])
			# At once when the ball is near his foot. Asked just after a sprint touch, he runs it down first (at most half a
			# second): nobody turns a ball that rolls a meter in front of him.
			_check("touches: %s answers the stick at once" % change, total / float(TOUCH_ROUND) <= 16.5 and slowest <= 31, "average=%.1f slowest=%d frames" % [total / float(TOUCH_ROUND), slowest])
		print("DRIBBLE CHANGE %s: ball at most %.2f m from him, %.2f m from 0.7 s on" % [change, far, settled])
		# Turning, he sprints on: only the turn itself counts.
		var close := far < 1.3 if change.begins_with("turn") else far < 1.4 and settled < 1.1
		_check("touches: ball close after %s" % change, kept and close, "far=%.2f settled=%.2f" % [far, settled])


## Frames from the stick turning to him leaving his old way (his speed that way 10 % lower).
func _turn_delay(change: String, at: int) -> int:
	_answer = -1
	_farthest(change, at)
	return _answer if _answer >= 0 else 90


## Sprints, then does `change` at frame `at`. Returns the farthest the ball gets from him in the 1.5 s that follow,
## and the same from 0.7 s on (99: ball lost).
func _farthest(change: String, at: int) -> Vector2:
	var team := _make_team(0, 1.0)
	var player := _spawn(team, Vector3(-18.0, 0.0, 0.0), Vector3.RIGHT)
	var ctx := MatchContext.new()
	ctx.court = CourtData.load_court("cage_concrete")
	ctx.add_team(team)
	ctx.ball = BallPhysics.new()
	ctx.ball.place(Vector3(-17.45, float(Config.get_value("ball", "radius", 0.11)), 0.0))
	ctx.possession.take(player, ctx.ball)
	var seen := Vector2.ZERO
	var pace := 0.0
	for i in range(at + 90):
		var after := i >= at
		var intent := PlayerIntent.new()
		intent.move = Vector3.RIGHT
		intent.sprint = change != "run" and not (after and change in ["slow", "walk", "stop"])
		if after:
			match change:
				"walk":
					intent.walk = true
				"stop":
					intent.move = Vector3.ZERO
				"turn45", "turn90", "turn180":
					intent.move = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(float(change.trim_prefix("turn"))))
		player.intent = intent
		DribbleAssist.adjust(player, ctx)
		player.move(DT, ctx.court, ctx.possession.holder == player)
		player.handling.update(DT, player, ctx)
		ctx.ball.step(DT)
		CourtBounds.resolve(ctx.ball, ctx.court)
		if ctx.possession.holder != player:
			seen = Vector2(99.0, 99.0)
			break
		var gap := player.flat_distance_to(ctx.ball.position)
		if i == at - 1:
			pace = player.motion.velocity.x
		if after and _answer < 0 and player.motion.velocity.x < pace * 0.9:
			_answer = i - at
		if after:
			seen.x = maxf(seen.x, gap)
		if i >= at + 42:
			seen.y = maxf(seen.y, gap)
	player.free()
	return seen


func _make_team(index: int, attack_sign: float) -> Team:
	var team := Team.new()
	team.index = index
	team.attack_sign = attack_sign
	team.tuning = AiTuning.for_difficulty("normal")
	return team


func _spawn(team: Team, pos: Vector3, facing: Vector3) -> Player:
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.team = team
	team.players.append(p)
	p.reset_to(pos, facing)
	return p
