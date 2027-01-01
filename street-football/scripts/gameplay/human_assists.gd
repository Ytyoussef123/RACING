class_name HumanAssists
extends RefCounted
## Assists for the human's player: receive assist while a pass comes to him; PRESS and MATCH-UP
## when his side does not have the ball, and CLEAR on a ball nobody has: he runs to it. PRESS with the joystick moved is a sprint where the stick
## points, pulled a little toward the press (PressAssist.pull); released, the automatic press.


static func apply(player: Player, intent: PlayerIntent, attacking: bool, delta: float,
		ctx: MatchContext, human: HumanControl) -> PlayerIntent:
	if attacking or not intent.match_up_held:
		MatchUpAssist.let_go(player)
	if attacking:
		if player.is_keeper:
			intent = _keeper_stick(player, intent, ctx, human)
		if human.is_receiving(ctx):
			return ReceiveAssist.apply(player, intent, ctx)
		return intent
	if player.handling.clears_soon() and ctx.possession.holder == null:
		# CLEAR on a ball nobody has: he runs to it, the stick says where it goes.
		return ReceiveAssist.apply(player, intent, ctx)
	if intent.press_held:
		if Steering.flat(intent.move).length() > 0.2:
			return PressAssist.pull(player, intent, ctx)
		return PressAssist.apply(player, intent, delta, ctx)
	if intent.match_up_held:
		return MatchUpAssist.apply(player, intent, ctx, delta)
	return intent


## A back pass makes the keeper ours while the thumb still holds the passer's run toward our goal: that
## stick does not move him until it is let go or moved, and with the ball at his feet he never walks it
## over his own goal line (user, 0.9.18 test: back pass own goals). Numbers: data/config/match.json.
static func _keeper_stick(player: Player, intent: PlayerIntent, ctx: MatchContext, human: HumanControl) -> PlayerIntent:
	if human.stick_carried(intent):
		intent.move = Vector3.ZERO
		intent.sprint = false
		return intent
	if ctx.possession.holder != player or player.ball_in_hands:
		return intent
	var team := player.team
	var from_line := (player.position.x - team.own_goal_x(ctx.court)) * team.attack_sign
	var back := intent.move.x * -team.attack_sign
	if back > 0.0:
		# In front of the goal more room: a ball rolled back with the sole for a half turn goes two meters.
		var before_goal := absf(player.position.z) < ctx.court.half_goal_width + float(Config.get_value("match", "keeper_goal_side", 1.0))
		if from_line < float(Config.get_value("match", "keeper_goal_room" if before_goal else "keeper_line_room", 3.0 if before_goal else 1.2)):
			intent.move.x = 0.0
		if from_line < float(Config.get_value("match", "keeper_line_calm_room", 6.0)):
			# The ball of a longer touch would roll on over the line.
			intent.sprint = false
			intent.knock_on = false
			intent.calm = true
	return intent
