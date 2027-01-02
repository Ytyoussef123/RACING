class_name DribbleAssist
extends RefCounted
## Helps the player who has the ball (human or AI) reach it when needed: with the joystick
## released he goes to stop the ball, when a pass or shot is waiting he runs onto the ball to
## play it (no kicking from a distance), and when he turns away from a ball that is out of reach
## he first goes to it, then turns with it (Dribbling touches it toward intent.dribble_dir).
## Numbers: data/config/player.json (dribble_*).


static func adjust(player: Player, ctx: MatchContext) -> void:
	var shield := player.handling.dribbling.shield
	if ctx.possession.holder != player:
		shield.stop()
		return
	var intent := player.intent
	intent.dribble_dir = Vector3.ZERO
	var wants_kick := player.handling.has_queued_kick()
	var move := Steering.flat(intent.move)
	var no_input := move.length() < 0.2
	var to_ball := Steering.flat(ctx.ball.position - player.position)
	var d := to_ball.length()
	shield.adjust(player, ctx, no_input and not wants_kick and d <= float(Config.get_value("player", "stop_near", 0.75)))
	move = Steering.flat(intent.move)
	# A sprint touch sent it far: he runs to it before he walks or stops with it.
	var far := d > float(Config.get_value("player", "dribble_trap_far", 0.9))
	if far and intent.walk:
		intent.walk = false
		intent.move = move.normalized()
		move = intent.move
	if d > float(Config.get_value("player", "dribble_hurry_sprint_from" if player.handling.dribbling.sprint_touch else "dribble_hurry_from", 1.15)) and not (no_input or intent.sprint or intent.knock_on):
		# It got away from him: he hurries after it.
		intent.calm = false
		intent.walk = false
		# Pushed for a sprint just before he let go of it: he does not brake before he has it again.
		intent.sprint = player.handling.dribbling.sprint_touch
		intent.move = move.normalized()
		move = intent.move
	if not (wants_kick or no_input):
		# After a sprint touch he turns at once: braking, he slides on to the ball, and turns it on the way.
		var sliding := player.handling.dribbling.sprint_touch and DribblePace.in_reach(to_ball, player.motion.facing, true)
		# Only when he really turns: the stick still along his run with the ball behind him, he would run
		# on and leave it there (user's match video, 0:46): he goes back to it at once.
		if player.handling.dribbling.meeting():
			return
		if not sliding or _along_run(player, move):
			_turn_to_ball(player, intent, move, to_ball, d)
		if intent.dribble_dir == Vector3.ZERO:
			_chase_drift(player, intent, move, to_ball, d, Steering.flat(ctx.ball.velocity))
		return
	if d <= float(Config.get_value("player", "stop_near", 0.75)) and (wants_kick or Steering.flat(ctx.ball.velocity).length() < 1.0 or d <= 0.6):
		return
	var speed := 1.0 if wants_kick or far else float(Config.get_value("player", "dribble_trap_move", 0.6))
	intent.move = to_ball / d * speed
	intent.trap = no_input and not wants_kick


## Turning away from a ball that is out of reach: he goes to the ball first, keeping where he
## wants to take it in dribble_dir.
static func _turn_to_ball(player: Player, intent: PlayerIntent, move: Vector3, to_ball: Vector3, d: float) -> void:
	var near := to_ball * float(Config.get_value("player", "dribble_turn_near", 1.05))
	if DribblePace.in_reach(near, player.motion.facing) or player.motion.spot.slow >= 0.5 and DribblePace.in_round_reach(near, player.motion.facing):
		return
	var away := cos(deg_to_rad(float(Config.get_value("player", "dribble_turn_assist_degrees", 50.0))))
	if to_ball.dot(move.normalized()) >= away * d:
		return
	intent.dribble_dir = move
	# Ahead of him but aside: he bends his run toward it. Behind: he goes straight to it.
	var way := move.normalized()
	var aside := maxf(0.0, to_ball.dot(way) / d)
	var keep := float(Config.get_value("player", "dribble_turn_keep", 0.7)) * smoothstep(0.0, 0.5, aside)
	intent.move = (to_ball / d + way * keep).normalized() * move.length()


## The ball is ahead of him but rolls off his way (he bent his run after a long touch, or it left the
## foot aside): he runs to where it will be, not along the stick, so it does not end beside or behind
## him. Dribbling then touches it back onto his way (dribble_dir). Numbers: dribble_chase_* in player.json.
static func _chase_drift(player: Player, intent: PlayerIntent, move: Vector3, to_ball: Vector3, d: float, ball_vel: Vector3) -> void:
	var reach := float(Config.get_value("player", "dribble_chase_from", 0.7))
	var way := move.normalized()
	if d <= reach or to_ball.dot(way) <= 0.0:
		return
	var speed := maxf(1.0, Steering.flat(player.motion.velocity).length())
	var meet := clampf(d / speed, 0.0, float(Config.get_value("player", "dribble_chase_seconds", 0.5)))
	var there := to_ball + ball_vel * meet
	var aside := there - way * there.dot(way)
	if aside.length() <= float(Config.get_value("player", "dribble_drift_max", 0.4)) or there.dot(way) <= 0.0:
		return
	intent.dribble_dir = move
	var keep := float(Config.get_value("player", "dribble_chase_keep", 0.25))
	intent.move = (there.normalized() + way * keep).normalized() * move.length()


## The stick points the way he already runs (within dribble_turn_assist_degrees).
static func _along_run(player: Player, move: Vector3) -> bool:
	var run := Steering.flat(player.motion.velocity)
	if run.length() < 1.0:
		return false
	return run.normalized().dot(move.normalized()) > cos(deg_to_rad(float(Config.get_value("player", "dribble_turn_assist_degrees", 50.0))))
