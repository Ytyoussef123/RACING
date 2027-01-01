class_name AskedKick
extends RefCounted
## What the joystick and the buttons ask of his foot: a kick, a move, a tackle (BallHandling, PlayerIntent).


## The pass or through pass he is asking for, held or waiting for the ball ({}: none): "kind", "power",
## "lofted", "aim" and "mate" (the teammate the computer chose, or null). PassPreview shows it.
func asked_pass(h: BallHandling, player: Player) -> Dictionary:
	if h.held_kick.kind in ["pass", "through"]:
		if h.held_kick.kind == "pass" and BackHeel.asked(player):
			return {"kind": BackHeel.KIND, "power": Kicks.AUTO, "lofted": false, "aim": aim_direction(player, player.intent), "mate": h._asked._heel_mate}
		return {"kind": h.held_kick.kind, "power": h.held_kick.power(), "lofted": h.held_kick.lofted,
			"aim": aim_direction(player, player.intent), "mate": null}
	if h._asked._queued in ["pass", "through", BackHeel.KIND]:
		return {"kind": h._asked._queued, "power": h._asked._queued_charge, "lofted": h._asked._queued_lofted, "aim": h._asked._queued_aim, "mate": h._asked._queued_mate}
	return {}


## The shot he is asking for, held or waiting for the ball ({}: none): "point" in the goal and "type"
## (ShotTypes). PassPreview shows it.
func asked_shot(h: BallHandling, player: Player, ctx: MatchContext) -> Dictionary:
	if h.is_charging:
		return {"point": ShotAim.target(player, ctx, _stick(player.intent)), "type": h._shot_type}
	if h._asked._queued == "shot":
		return {"point": h._asked._queued_point, "type": h._asked._queued_shot_type}
	return {}


## What he is asked for, a kick, a move, a tackle: each waits until his foot can be there.
func _hear(h: BallHandling, player: Player, ctx: MatchContext, delta: float) -> void:
	var intent := player.intent
	var possession := ctx.possession
	var aim := aim_direction(player, intent)
	var has_ball := possession.holder == player
	if intent.pass_pressed:
		h._asked._queue(h, "pass", intent.kick_power, aim, has_ball, intent.pass_lofted)
		h._asked._queued_mate = intent.through_to
	elif intent.through_pressed:
		h._asked._queue(h, "through", intent.kick_power, aim, has_ball, intent.through_lofted)
		h._asked._queued_mate = intent.through_to
	elif intent.clear_pressed:
		h._asked._queue(h, "clear", Kicks.AUTO, aim, has_ball)
	# While his leg already swings at the ball (up to 0.4 s for a hard shot, a cross from the wing or a volley) a move does not take the kick away.
	elif intent.skill != Vector3.ZERO and has_ball and h._skill_cooldown <= 0.0 and not h._swing.active():
		h._skill_cooldown = float(Config.get_value("skills", "cooldown", 1.0))
		h._asked._queue(h, "skill", 0.0, intent.skill, true)
	elif not intent.skill_move.is_empty() and h._skill_cooldown <= 0.0 and not h._swing.active() and not h._volley.active(ctx) and h._dribbling_it(player, ctx):
		# Asked with SPRINT: also between two touches of his run (the ball rolls ahead, nobody holds
		# it); it waits a moment (kick_buffer_seconds) and is played when the ball is at his foot.
		h._skill_cooldown = float(Config.get_value("skills", "cooldown", 1.0))
		h._asked._queue(h, "skill", 0.0, Vector3.ZERO, false)
		h._queued_move = intent.skill_move
	h._asked._heel_mate = BackHeel.plan(player, ctx, null, h._asked._heel_mate).get("mate") if h.held_kick.kind == "pass" and BackHeel.asked(player) else null
	var released := h.held_kick.update(intent, delta)
	if not released.is_empty():
		var heel := BackHeel.plan(player, ctx, h._asked._heel_mate) if released["kind"] == "pass" and BackHeel.asked(player) else {}
		if heel.is_empty():
			h._asked._queue(h, str(released["kind"]), float(released["power"]), aim, has_ball, bool(released["lofted"]))
		else:
			h._asked._queue(h, BackHeel.KIND, Kicks.AUTO, heel["way"], has_ball)
			h._asked._queued_mate = heel["mate"]
	if intent.shoulder_pressed and not has_ball:
		if h._shoulder_cooldown <= 0.0:
			h._shoulder_cooldown = _cfg("shoulder_cooldown", 1.0)
			ShoulderCharge.attempt(player, ctx)
	elif intent.tackle_pressed and not has_ball:
		if h._tackle_cooldown <= 0.0:
			h._tackle_cooldown = _cfg("tackle_cooldown", 0.8)
			TackleRules.attempt(player, ctx, intent.tackle_slide)
	elif not h._asked._queued.is_empty() and h._can_kick(player, ctx):
		h._asked._kick_when_ready(h, player, ctx, delta)
	elif intent.shoot_held:
		h.is_charging = true
		h.shot_charge = minf(1.0, h.shot_charge + delta / maxf(0.01, _cfg("shot_charge_time", 0.9)))
		_curl_leg(h, player, ctx, intent.shot_type)
		h._shot_type = intent.shot_type
	elif h.is_charging:
		var shot_point := ShotAim.target(player, ctx, _stick(intent))
		var shot_type := intent.shot_type if not intent.shot_type.is_empty() else h._shot_type
		if possession.holder == null or possession.holder == player:
			h._asked._queue(h, "shot", h.shot_charge, aim, has_ball)
			h._asked._queued_point = shot_point
			h._asked._queued_shot_type = shot_type
			_curl_leg(h, player, ctx, shot_type)
			if shot_type == "curl":
				# The post and the leg do not change while he takes his last step.
				h.curl_side = ShotTypes.curl_side(player, ctx)
		h.is_charging = false
		h.shot_charge = 0.0
		h._shot_type = ""
		if not h._asked._queued.is_empty() and h._can_kick(player, ctx):
			h._asked._kick_when_ready(h, player, ctx, delta)


## The leg of a curled shot (ShotTypes.curl_foot); given back when the finger slides on to another shot.
func _curl_leg(h: BallHandling, player: Player, ctx: MatchContext, shot_type: String) -> void:
	if shot_type == "curl":
		if player.intent.shot_type == "curl":
			h.curl_to = player.intent.curl_to
		h.kick_foot = ShotTypes.curl_foot(player, ctx)
	elif h._shot_type == "curl":
		h.kick_foot = player.intent.kick_foot


## The raw stick of the intent (its aim when set, else its move); ZERO when released.
static func _stick(intent: PlayerIntent) -> Vector3:
	var aim := Vector3(intent.aim.x, 0.0, intent.aim.z)
	return aim if aim.length() > 0.3 else Vector3(intent.move.x, 0.0, intent.move.z)


## Kick direction: the intent's aim if set, else its move direction, else where the player faces.
func aim_direction(player: Player, intent: PlayerIntent) -> Vector3:
	var aim := Vector3(intent.aim.x, 0.0, intent.aim.z)
	if aim.length() > 0.3:
		return aim.normalized()
	var flat := Vector3(intent.move.x, 0.0, intent.move.z)
	if flat.length() > 0.3:
		return flat.normalized()
	return player.motion.facing


func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
