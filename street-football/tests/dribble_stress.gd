extends Node
## Looks for the moments a dribbler loses his ball behind him, with a thumb that moves like a person's:
## the stick turns by random angles, smoothly or at once, sprint on and off, the stick sometimes not
## pushed fully. Counts how many times the ball ends behind him (along the way he runs) while he keeps
## going, and how many times he loses it with nobody near.
##   godot --headless --path . res://tests/dribble_stress.tscn -- trials=300 seed=1 [model=1] [calm=1] [verbose=1]
## Prints "STRESS ..." lines (measures only: it checks nothing).

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
## Left behind: the ball this far behind him along the way he runs, for at least FRAMES frames.
const BEHIND := 0.35
const FRAMES := 4

var _trials := 300
var _seed := 1
## The stick alone is the person's calm speed (calm=1), or the run of the computer's players.
var _calm := false
var _model := false
var _verbose := false
var _trace := -1
var _take := false
var _buttons := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"trials": _trials = int(parts[1])
			"seed": _seed = int(parts[1])
			"calm": _calm = parts[1] == "1"
			"model": _model = parts[1] == "1"
			"verbose": _verbose = parts[1] == "1"
			"trace": _trace = int(parts[1])
			"take": _take = parts[1] == "1"
			"buttons": _buttons = parts[1] == "1"
	_rng.seed = _seed
	var counts := {"behind": 0, "lost": 0, "frames": 0, "worst": 0.0, "far": 0, "near": 0.0}
	var kinds := {}
	for t in range(_trials):
		var r := _trial(t)
		counts["behind"] += r["behind"]
		counts["lost"] += r["lost"]
		counts["frames"] += r["frames"]
		counts["worst"] = maxf(counts["worst"], r["worst"])
		counts["far"] += r["far"]
		counts["near"] += r["near"]
		for k: String in r["kinds"]:
			kinds[k] = int(kinds.get(k, 0)) + int(r["kinds"][k])
	print("STRESS %d trials, %.0f s with the ball: left behind %d times, lost alone %d times, worst %.2f m behind" % [
		_trials, counts["frames"] * DT, counts["behind"], counts["lost"], counts["worst"]])
	print("STRESS ball %.3f m from him on average, exposed (dribble_exposed_distance) %.2f%% of the time" % [
		counts["near"] / maxf(1.0, counts["frames"]), 100.0 * counts["far"] / maxf(1.0, counts["frames"])])
	for k: String in kinds:
		print("STRESS when: %s %d" % [k, kinds[k]])
	print("STRESS DONE")
	get_tree().quit()


func _trial(index: int) -> Dictionary:
	var team := Team.new()
	team.index = 0
	team.attack_sign = 1.0
	team.tuning = AiTuning.for_difficulty("normal")
	var player: Player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.team = team
	team.players.append(player)
	if _model:
		player.use_model_body()
	player.motion.speed_factor = 1.0
	player.reset_to(Vector3(-6.0, 0.0, 0.0), Vector3.RIGHT)
	var ctx := MatchContext.new()
	ctx.court = CourtData.load_court("city_night")
	ctx.add_team(team)
	ctx.ball = BallPhysics.new()
	var radius := float(Config.get_value("ball", "radius", 0.11))
	ctx.ball.place(Vector3(-5.5, radius, 0.0))
	ctx.possession.take(player, ctx.ball)
	var stick := Vector3.RIGHT
	var target := stick
	var turn_rate := 20.0
	var power := 1.0
	var sprint := false
	var segment := 0.0
	var behind_run := 0
	var result := {"behind": 0, "lost": 0, "frames": 0, "worst": 0.0, "kinds": {}, "far": 0, "near": 0.0}
	if _take:
		return _take_trial(index, player, ctx, result)
	var last_kind := "straight"
	var since_change := 9.0
	var held := 0.0
	for i in range(int(6.0 / DT)):
		segment -= DT
		since_change += DT
		if segment <= 0.0:
			segment = _rng.randf_range(0.25, 1.3)
			var angle := 0.0
			var roll := _rng.randf()
			if roll < 0.3:
				angle = _rng.randf_range(-25.0, 25.0)
			elif roll < 0.65:
				angle = _rng.randf_range(35.0, 100.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
			else:
				angle = _rng.randf_range(110.0, 180.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
			# Back toward the middle near the walls.
			var p := player.position
			if absf(p.x) > 13.0 or absf(p.z) > 7.0:
				var home := Steering.flat(-p).normalized()
				angle = rad_to_deg(stick.signed_angle_to(home, Vector3.UP))
			target = stick.rotated(Vector3.UP, deg_to_rad(angle))
			turn_rate = _rng.randf_range(6.0, 40.0)
			power = 1.0 if _rng.randf() < 0.7 else _rng.randf_range(0.6, 0.95)
			sprint = _rng.randf() < 0.45
			last_kind = "%s%s" % ["sprint " if sprint else "run ", "straight" if absf(angle) < 30.0 else ("turn" if absf(angle) < 105.0 else "u-turn")]
			since_change = 0.0
			# Sometimes a pass is held, then called off (finger slid down), as when he waits for a mate.
			held = _rng.randf_range(0.2, 0.8) if _buttons and _rng.randf() < 0.35 else 0.0
			if held > 0.0:
				last_kind += " pass held"
		stick = stick.slerp(target, 1.0 - exp(-turn_rate * DT)).normalized()
		var intent := PlayerIntent.new()
		intent.move = stick * power
		intent.sprint = sprint
		intent.calm = _calm and not sprint
		if held > 0.0:
			held -= DT
			intent.pass_held = held > 0.0
			intent.kick_cancel = held <= 0.0
		player.intent = intent
		DribbleAssist.adjust(player, ctx)
		player.move(DT, ctx.court, ctx.possession.holder == player)
		player.handling.update(DT, player, ctx)
		ctx.ball.step(DT)
		CourtBounds.resolve(ctx.ball, ctx.court)
		if _model:
			player.update_look(DT)
		if ctx.possession.holder != player:
			result["lost"] += 1
			_add(result["kinds"], "lost after " + last_kind)
			if _verbose:
				print("STRESS lost trial %d frame %d (%s, %.2f s after the change)" % [index, i, last_kind, since_change])
			break
		result["frames"] += 1
		var away := player.flat_distance_to(ctx.ball.position)
		result["near"] += away
		result["far"] += 1 if away > float(Config.get_value("player", "dribble_exposed_distance", 0.8)) else 0
		if index == _trace:
			var tb := Steering.flat(ctx.ball.position - player.position)
			print("TRACE %d stick=(%.2f,%.2f)%s v=(%.2f,%.2f) |v|=%.2f ball_rel=(%.2f,%.2f) dist=%.2f ballv=(%.2f,%.2f) brake=%.1f goal=%.1f windup=%.2f timer=%.2f sprint_touch=%s" % [i, stick.x, stick.z, " S" if sprint else "", player.motion.velocity.x, player.motion.velocity.z, Steering.flat(player.motion.velocity).length(), tb.x, tb.z, tb.length(), ctx.ball.velocity.x, ctx.ball.velocity.z, player.motion.soft_braking, player.motion.goal_speed(), player.handling.dribbling._windup, player.handling.dribbling._touch_timer, player.handling.dribbling.sprint_touch])
		var vel := Steering.flat(player.motion.velocity)
		if i < 20 or vel.length() < 1.0:
			behind_run = 0
			continue
		var along := Steering.flat(ctx.ball.position - player.position).dot(vel.normalized())
		var toward_stick := Steering.flat(ctx.ball.position - player.position).dot(stick)
		if along < -BEHIND and toward_stick < -BEHIND:
			behind_run += 1
			result["worst"] = maxf(result["worst"], -along)
			if behind_run == FRAMES:
				result["behind"] += 1
				_add(result["kinds"], last_kind)
				if _verbose:
					print("STRESS behind trial %d frame %d (%s, %.2f s after the change) %.2f m, speed %.1f" % [index, i, last_kind, since_change, -along, vel.length()])
		else:
			behind_run = 0
	player.free()
	return result


static func _add(d: Dictionary, k: String) -> void:
	d[k] = int(d.get(k, 0)) + 1


## A ball passed from behind, slower than him, that he reaches on the run with the stick forward
## (the user's video, 0:46): how far behind him it ends, after he took it.
func _take_trial(index: int, player: Player, ctx: MatchContext, result: Dictionary) -> Dictionary:
	ctx.possession.reset(ctx.ball)
	var sprint := _rng.randf() < 0.6
	var side := _rng.randf_range(-1.0, 1.0)
	var ball_speed := _rng.randf_range(1.5, 5.0)
	var radius := float(Config.get_value("ball", "radius", 0.11))
	ctx.ball.place(player.position + Vector3(_rng.randf_range(2.0, 5.0), radius, side))
	ctx.ball.velocity = Vector3(ball_speed, 0.0, _rng.randf_range(-0.6, 0.6))
	player.motion.velocity = Vector3.RIGHT * (6.0 if sprint else 4.0)
	var taken := -1
	var gone := false
	for i in range(int(3.0 / DT)):
		var intent := PlayerIntent.new()
		intent.move = Vector3.RIGHT
		intent.sprint = sprint
		intent.calm = _calm and not sprint
		player.intent = intent
		DribbleAssist.adjust(player, ctx)
		player.move(DT, ctx.court, ctx.possession.holder == player)
		player.handling.update(DT, player, ctx)
		ctx.ball.step(DT)
		CourtBounds.resolve(ctx.ball, ctx.court)
		if ctx.possession.holder == player and taken < 0:
			taken = i
		if taken < 0:
			continue
		if ctx.possession.holder != player:
			result["lost"] += 1
			gone = true
			break
		var along := Steering.flat(ctx.ball.position - player.position).x
		result["worst"] = maxf(result["worst"], -along)
		result["frames"] += 1
	var w: float = result["worst"]
	if taken >= 0 and (w > 1.0 or gone):
		result["behind"] += 1
		_add(result["kinds"], "%s, ball %.1f m/s" % ["sprint" if sprint else "run", ball_speed])
		if _verbose:
			print("STRESS take trial %d: %.2f m behind%s (%s, ball %.1f m/s, side %.1f)" % [index, w, ", lost" if gone else "", "sprint" if sprint else "run", ball_speed, side])
	elif taken < 0:
		_add(result["kinds"], "never taken")
	player.free()
	return result
