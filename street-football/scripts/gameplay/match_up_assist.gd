class_name MatchUpAssist
extends RefCounted
## MATCH-UP (hold, when you don't have the ball): the player gets between the ball carrier and the goal and waits for him.
## He slows down in time, stops match_up_far m away, low, and watches him for match_up_wait seconds; then he comes nearer, to
## match_up_contain_distance, and goes step for step with him without diving in; tap TACKLE when ready. A carrier who comes
## at him does not run into him: he backs off as fast, and turns and runs with him when that is too fast to go backward.
## On a loose ball he moves to where he can meet it. Numbers: data/config/player.json (match_up_*).


static func apply(player: Player, intent: PlayerIntent, ctx: MatchContext, delta: float = 1.0 / 60.0) -> PlayerIntent:
	var carrier := ctx.possession.holder
	if carrier != null and carrier.team == player.team:
		return intent
	var assisted := PlayerIntent.new()
	assisted.match_up_held = true
	assisted.tackle_pressed = intent.tackle_pressed
	assisted.tackle_slide = intent.tackle_slide
	assisted.switch_pressed = intent.switch_pressed
	assisted.shoulder_pressed = intent.shoulder_pressed
	if carrier == null:
		_go_to(player, ReceiveAssist.intercept_point(player, ctx), assisted)
		return assisted
	_watch(player, carrier, delta)
	var own_goal := Vector3(player.team.own_goal_x(ctx.court), 0.0, 0.0)
	var goal_side := Steering.flat(own_goal - carrier.position)
	goal_side = goal_side.normalized() if goal_side.length() > 0.01 else Vector3(-player.team.attack_sign, 0.0, 0.0)
	var run := Steering.flat(carrier.motion.velocity)
	var comes := maxf(0.0, run.dot(goal_side))
	var room := _room(player) + minf(comes * _cfg("match_up_run_seconds", 0.3), _cfg("match_up_run_most", 1.2))
	var spot := AttackShape.clamp_to_court(carrier.position + goal_side * room, ctx.court)
	var to := Steering.flat(AttackShape.around_carrier(player, spot, carrier, room * 0.8) - player.position)
	# With him, and to the place in front of him as fast as he can still stop there.
	var goes := run * smoothstep(_cfg("match_up_with_him", 6.0), 1.0, to.length()) \
		+ to.normalized() * sqrt(2.0 * _cfg("match_up_brakes", 5.0) * maxf(0.0, to.length() - _cfg("match_up_still", 0.15)))
	var jog := player.motion.top_speed(false)
	assisted.sprint = goes.length() > jog * 1.05 and (to.length() > _cfg("match_up_sprint_distance", 3.5) or comes > _cfg("match_up_turn_speed", 3.4))
	assisted.move = (goes / maxf(0.5, player.motion.top_speed(assisted.sprint))).limit_length(1.0)
	# Near the carrier he keeps facing the ball while he backs off or steps aside; not when he has to run back.
	if player.flat_distance_to(carrier.position) < _cfg("match_up_face_distance", 4.5) and goes.dot(goal_side) < _cfg("match_up_turn_speed", 3.4):
		assisted.face = Steering.flat(ctx.ball.position - player.position)
	return assisted


## The button is up: the next time he waits again.
static func let_go(player: Player) -> void:
	player.ai.match_up_man = null
	player.ai.match_up_stood = 0.0


## How long he has stood in front of this man.
static func _watch(player: Player, carrier: Player, delta: float) -> void:
	if player.ai.match_up_man != carrier:
		player.ai.match_up_man = carrier
		player.ai.match_up_stood = 0.0
	if player.flat_distance_to(carrier.position) < _cfg("match_up_far", 3.0) + _cfg("match_up_far_near", 0.7):
		player.ai.match_up_stood += delta


static func _room(player: Player) -> float:
	var waits := _cfg("match_up_wait", 0.7)
	return lerpf(_cfg("match_up_far", 3.0), _cfg("match_up_contain_distance", 1.5),
		smoothstep(waits, waits + _cfg("match_up_closes_seconds", 1.0), player.ai.match_up_stood))


static func _go_to(player: Player, target: Vector3, assisted: PlayerIntent) -> void:
	var to := Steering.flat(target - player.position)
	var d := to.length()
	if d > 0.1:
		assisted.move = to / d * clampf(d / _cfg("match_up_arrive_distance", 0.8), 0.0, 1.0)
	assisted.sprint = d > _cfg("match_up_sprint_distance", 3.5)


static func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
