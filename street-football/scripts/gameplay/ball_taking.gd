class_name BallTaking
extends RefCounted
## Taking a ball that comes to him or lies free, with the foot or on the chest (BallHandling).


## Takes a loose ball in control range, or steals one an opponent knocked too far ahead.
## A ball coming down from the air gets one first touch per kick (AirControl): clean, he takes it;
## heavy, it bounces off him.
func _try_take(h: BallHandling, player: Player, ctx: MatchContext) -> void:
	if h._cooldown > 0.0 or player.stun_timer > 0.0 or player.ghost_timer > 0.0:
		return
	# About to hit it first time: he does not control it before.
	if not h._asked._queued.is_empty() and h._asked._queued != "skill" and (FirstTouch.on_its_way(player, ctx) or h._volley.active(ctx)):
		return
	if h.chest.comes(ctx):
		_take_on_chest(h, player, ctx)
		return
	if AirControl.reachable(player, ctx):
		if h._air_touch.waits(player, ctx):
			return
		if h._air_kick == ctx.possession.kick_count:
			return
		h._air_kick = ctx.possession.kick_count
		if not AirControl.first_touch(player, ctx):
			h.block_control(_cfg("air_heavy_touch_block", 0.4))
			return
	elif not _can_take(player, ctx):
		return
	var holder := ctx.possession.holder
	# Decided before the take (it forgets who passed last): a keeper's hands, not on a back-pass.
	var hands := KeeperHands.may_handle(player, ctx)
	var received := ctx.possession.last_kick_kind == "pass"
	if holder == null:
		var rolling := FirstTouch.fast(player, ctx)
		ctx.possession.take(player, ctx.ball)
		h.dribbling.on_take(rolling, ctx.ball.position.y - ctx.ball.radius, FirstControl.of(player) if received else FirstControl.Kind.USUAL)
	elif DribbleFeet.can_steal(player, ctx):
		if not _foot_is_there(h, player, ctx):
			return
		holder.handling.block_control(_cfg("dribble_steal_cooldown", 0.4))
		holder.handling.dribbling.reset()
		ctx.possession.take(player, ctx.ball)
		h.dribbling.on_take()
		ctx.stats.balls_won[player.team.index] += 1
	else:
		return
	if hands:
		KeeperHands.take(player, ctx)
	elif received and not h._air_touch.ready(ctx):
		h._first_touch.surprised(player, ctx)


## A ball that ran too far from its dribbler is taken with a foot: it comes to it first (dribble_steal_steps of the game).
func _foot_is_there(h: BallHandling, player: Player, ctx: MatchContext) -> bool:
	var step := h._steps
	if step - h._steal_last > 1:
		h._steal_from = step
		player.animate_touch(DribbleFeet.foot_for(player, Steering.flat(ctx.ball.position - player.position)), _cfg("dribble_steal_steps", 5.0) / 60.0, true)
	h._steal_last = step
	return step - h._steal_from >= int(_cfg("dribble_steal_steps", 5.0))


## A ball on its way to his chest is his when it is there; with an opponent close to it, as soon as it is in reach, as any
## ball in the air. A heavy touch is as likely as with his foot.
func _take_on_chest(h: BallHandling, player: Player, ctx: MatchContext) -> void:
	if not h.chest.due() and (ChestBall.alone(player, ctx) or not AirControl.reachable(player, ctx)):
		return
	if h._air_kick != ctx.possession.kick_count:
		h._air_kick = ctx.possession.kick_count
		h.chest.clean = AirControl.is_clean(player, ctx)
	if h.chest.clean:
		ctx.possession.take(player, ctx.ball)
		h.dribbling.on_take()
	elif h.chest.due():
		h.chest.loses(player)
		AirControl.bounce_off(player, ctx, h.chest.way, h.chest.bounce_speed(player))
		h.block_control(_cfg("air_heavy_touch_block", 0.4))


## Ball low enough, close enough and not too fast to control (ball control, jump), or to cut
## out when the other team played it last (interception).
func _can_take(player: Player, ctx: MatchContext) -> bool:
	var ball := ctx.ball
	if ball.position.y > player.stat("control_max_ball_height", _cfg("control_max_ball_height", 0.6)):
		return false
	var radius := player.stat("control_radius", _cfg("control_radius", 0.9))
	var last := ctx.possession.last_touch_team
	if ctx.possession.holder == null and last >= 0 and last != player.team.index:
		radius = player.stat("intercept_radius", radius)
		if player.team.tuning != null:
			radius *= player.team.tuning.intercept_reach
	if player.flat_distance_to(ball.position) > radius:
		return false
	if KeeperHands.foot_stops(player, ctx):
		return true
	var rel := Vector2(ball.velocity.x - player.motion.velocity.x, ball.velocity.z - player.motion.velocity.z)
	return rel.length() <= player.stat("control_max_relative_speed", _cfg("control_max_relative_speed", 17.0))


func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
