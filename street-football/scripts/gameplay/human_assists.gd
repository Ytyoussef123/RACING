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
	if back > 0.0 and from_line < float(Config.get_value("match", "keeper_line_room", 1.2)):
		intent.move.x = 0.0
	return intent
