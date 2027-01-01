class_name QueuedKick
extends RefCounted
## A kick that was asked for and waits until his foot can be there (BallHandling).

## Kick waiting for the ball: "" (none), "pass", "through", "heel" (BackHeel) or "shot".
var _queued: String = ""
var _queued_charge: float = 0.0
var _queued_lofted: bool = false
var _queued_aim: Vector3 = Vector3.ZERO
## The teammate a waiting pass or through pass is meant for (computer players), or null.
var _queued_mate: Player = null
## Who would get the back-heel he holds the button for.
var _heel_mate: Player = null
## For a queued shot: the point in the goal it is aimed at (ShotAim), and its type (ShotTypes).
var _queued_point: Vector3 = Vector3.ZERO
var _queued_shot_type: String = ""
var _queue_timer: float = 0.0
## Seconds a clearance still waits for a ball nobody has.
var _wait_left: float = 0.0


func has_queued_kick() -> bool:
	return not _queued.is_empty()


func _queue(h: BallHandling, kind: String, charge: float, aim: Vector3, dribbling_now: bool, lofted: bool = false) -> void:
	if h.curl_side != 0.0:
		h.curl_side = 0.0
		h.kick_foot = 0.0
	_queued = kind
	_queued_charge = charge
	_queued_lofted = lofted
	_queued_aim = aim
	_queued_mate = null
	_queued_shot_type = ""
	h._queued_move = ""
	h._skill_wait = -1.0
	# A clearance waits while he runs to a ball nobody has.
	_wait_left = _cfg("clear_wait_seconds", 1.6) if kind == "clear" else 0.0
	_queue_timer = _cfg("kick_buffer_dribble_seconds", 1.2) if dribbling_now else _cfg("kick_buffer_seconds", 0.5)


## Swings the leg, then plays the waiting kick when the foot meets the ball (KickSwing).
func _kick_when_ready(h: BallHandling, player: Player, ctx: MatchContext, delta: float) -> void:
	if h._volley.active(ctx):
		# The volley's foot is on its way: the ball leaves when it meets it.
		if not h._volley.due(ctx):
			_queue_timer = maxf(_queue_timer, delta * 2.0)
			return
		h._volley.reset()
		_play_queued(h, player, ctx)
		return
	if _queued == "skill":
		if _foot_goes_first(h, player, ctx, delta):
			_queue_timer = maxf(_queue_timer, delta * 2.0)
			return
	else:
		if not h._swing.ready(player, ctx, KeeperHands.movement(_queued) if player.ball_in_hands else _movement(), _kick_way(player, ctx), delta):
			_queue_timer = maxf(_queue_timer, delta * 2.0)
			return
	_play_queued(h, player, ctx)


## A skill move plays the ball with a foot: it comes to the ball first, a tenth of a second, then the ball goes. True: on its way.
func _foot_goes_first(h: BallHandling, player: Player, ctx: MatchContext, delta: float) -> bool:
	if h._skill_wait < 0.0:
		var move := SkillMoves.asked(player, ctx, h._queued_move, _queued_aim)
		if move.is_empty() or move == "roulette" or TrickMove.is_one(move):
			return false
		h._skill_wait = float(Config.get_value("skills", "foot_first_seconds", 0.1))
		player.animate_touch(DribbleFeet.foot_for(player, Steering.flat(ctx.ball.position - player.position)), h._skill_wait, true)
		return true
	h._skill_wait -= delta
	if h._skill_wait > 0.0:
		return true
	h._skill_wait = -1.0
	return false


## The movement of the kick that waits for the ball ("" when none).
func _movement() -> String:
	return "" if _queued.is_empty() or _queued == "skill" else KickSwing.action_for(_queued, _queued_lofted, _queued_charge, _queued_shot_type)


func _kick_way(player: Player, ctx: MatchContext) -> Vector3:
	if _queued == BackHeel.KIND:
		return BackHeel.plan(player, ctx, _queued_mate)["way"]
	if _queued_mate != null:
		return _queued_aim
	return KickSwing.way_for(_queued, _queued_aim, _queued_point, player, ctx)


## Where the pass, shot or clearance that waits for the ball will go (ZERO: none).
func waiting_kick_way(player: Player, ctx: MatchContext) -> Vector3:
	return Vector3.ZERO if _movement().is_empty() else _kick_way(player, ctx)


func _play_queued(h: BallHandling, player: Player, ctx: MatchContext) -> void:
	match _queued:
		"pass":
			if _queued_lofted and not player.ball_in_hands:
				Kicks.lofted(h, player, ctx, _queued_aim, _queued_charge, false)
			else:
				Kicks.pass_ball(h, player, ctx, _queued_aim, _queued_charge, _queued_mate)
		"through":
			if _queued_lofted and not player.ball_in_hands:
				Kicks.lofted(h, player, ctx, _queued_aim, _queued_charge, true)
			else:
				Kicks.through_ball(h, player, ctx, _queued_aim, _queued_charge, _queued_mate)
		BackHeel.KIND:
			BackHeel.kick(h, player, ctx, _queued_mate)
		"shot":
			Kicks.shoot(h, player, ctx, _queued_point, _queued_charge, _queued_shot_type)
		"clear":
			Kicks.clear(h, player, ctx, _queued_aim, _queued_charge)
		"skill":
			# A flick that makes no move (forward with nobody close), or a move by name that this
			# player cannot do, gives the cooldown back.
			var done := SkillMoves.perform_named(player, ctx, h._queued_move) if not h._queued_move.is_empty() \
				else SkillMoves.perform(player, ctx, _queued_aim)
			if done.is_empty():
				h._skill_cooldown = 0.0
	_queued = ""
	h._skill_wait = -1.0
	_queue_timer = 0.0
	h.is_charging = false
	h.shot_charge = 0.0


func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
