class_name DribbleAssist
extends RefCounted
## Helps the player who has the ball (human or AI) reach it when needed: with the joystick
## released he goes to stop the ball, when a pass or shot is waiting he runs onto the ball to
## play it (no kicking from a distance), and when he turns away from a ball that is out of reach
## he first goes to it, then turns with it (Dribbling touches it toward intent.dribble_dir).
## Numbers: data/config/player.json (dribble_*).


static func adjust(player: Player, ctx: MatchContext) -> void:
	if ctx.possession.holder != player:
		return
	var intent := player.intent
	intent.dribble_dir = Vector3.ZERO
	var wants_kick := player.handling.has_queued_kick()
	var move := Steering.flat(intent.move)
	var no_input := move.length() < 0.2
	var to_ball := Steering.flat(ctx.ball.position - player.position)
	var d := to_ball.length()
	# A sprint touch sent it far: he runs to it before he walks or stops with it.
	var far := d > float(Config.get_value("player", "dribble_trap_far", 0.9))
	if far and intent.walk:
		intent.walk = false
		intent.move = move.normalized()
		move = intent.move
	if not (wants_kick or no_input):
		_keep_ball_on_way(player, ctx, intent, move)
		return
	if d <= float(Config.get_value("player", "dribble_touch_reach", 0.75)) * 0.8:
		return
	var speed := 1.0 if wants_kick or far else float(Config.get_value("player", "dribble_trap_move", 0.6))
	intent.move = to_ball / d * speed
	intent.trap = no_input and not wants_kick


## The ball rolls on where the last touch sent it, he goes where the thumb points: when the two part, his
## foot would miss it and he would run past it. He bends his run just enough to meet it (not at all when
## his way already does), keeping where he wants to take it in dribble_dir: the touch turns it there.
static func _keep_ball_on_way(player: Player, ctx: MatchContext, intent: PlayerIntent, move: Vector3) -> void:
	var way := move.normalized()
	if _meets(player, ctx.ball, way, way):
		return
	var to_ball := Steering.flat(ctx.ball.position - player.position)
	var whole := way.signed_angle_to(to_ball, Vector3.UP)
	if not _meets(player, ctx.ball, way.rotated(Vector3.UP, whole), way):
		_turn_to_ball(player, intent, move, to_ball)
		return
	# The smallest bend that works, to within a few degrees.
	var least := 0.0
	var most := 1.0
	for i in range(int(_n("dribble_meet_tries", 5.0))):
		var middle := (least + most) * 0.5
		if _meets(player, ctx.ball, way.rotated(Vector3.UP, whole * middle), way):
			most = middle
		else:
			least = middle
	# A sharp turn with the ball in reach of his foot: he turns at once, and his foot turns it.
	if to_ball.length() <= _n("dribble_turn_reach", 1.0) and absf(whole * most) > deg_to_rad(_n("dribble_meet_bend_degrees", 60.0)):
		return
	intent.dribble_dir = move
	intent.move = way.rotated(Vector3.UP, whole * most) * move.length()


## True when, running toward `run` from now on, he has the ball within dribble_meet_reach before
## dribble_meet_seconds. `way`: where he wants to take it.
static func _meets(player: Player, ball: BallPhysics, run: Vector3, way: Vector3) -> bool:
	var step := _n("dribble_meet_step", 0.05)
	var reach := _n("dribble_meet_reach", 0.6)
	var gap := Steering.flat(ball.position - player.position)
	if gap.length() <= reach:
		return true
	var his := Steering.flat(player.motion.velocity)
	var goal := run * player.motion.wanted_speed(player.intent)
	var its := Steering.flat(ball.velocity)
	var push := _n("deceleration", 14.0) * step
	var time := 0.0
	while time < _n("dribble_meet_seconds", 0.6):
		time += step
		his = his.move_toward(goal, push)
		its = its.move_toward(Vector3.ZERO, player.handling.dribbling.slowing(player, ball, gap, way) * step)
		gap += (its - his) * step
		if gap.length() <= reach:
			return true
	return false


## Too far to meet it in time, and out of reach: he goes to the ball first, keeping where he
## wants to take it in dribble_dir.
static func _turn_to_ball(player: Player, intent: PlayerIntent, move: Vector3, to_ball: Vector3) -> void:
	var d := to_ball.length()
	# After a sprint touch he turns at once: braking, he slides on to the ball, and turns it on the way.
	if player.handling.dribbling.sprint_touch and d <= _n("dribble_sprint_turn_reach", 1.3):
		return
	if d <= _n("dribble_turn_reach", 1.0) * 0.8:
		return
	var away := cos(deg_to_rad(_n("dribble_turn_assist_degrees", 50.0)))
	if to_ball.dot(move.normalized()) >= away * d:
		return
	intent.dribble_dir = move
	# Ahead of him but aside: he bends his run toward it. Behind: he goes straight to it.
	var way := move.normalized()
	var aside := maxf(0.0, to_ball.dot(way) / d)
	var keep := _n("dribble_turn_keep", 0.7) * smoothstep(0.0, 0.5, aside)
	intent.move = (to_ball / d + way * keep).normalized() * move.length()


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
