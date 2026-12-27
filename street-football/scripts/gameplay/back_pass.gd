class_name BackPass
extends RefCounted
## A pass back to the person's own keeper. When it leaves, the person takes over the keeper with his
## stick still pointing the way he passed: at his own goal. That old direction is not an order to the
## keeper: he waits for the ball and stops it at his feet, until the stick is let go or turned
## elsewhere. With the ball at his feet in front of his goal, he never takes it toward the net either.
## A teammate's pass is also stopped by his feet however hard it comes (stops_it).
## Numbers: data/config/player.json (back_pass_*).

## The person plays the keeper now.
var _with_keeper: bool = false
## Where the stick pointed when he took him over, until it changes (ZERO: it is an order again).
var _old_stick: Vector3 = Vector3.ZERO


## Every step, for the person's player: his intent, without what would send the ball into our goal.
func guide(player: Player, intent: PlayerIntent, ctx: MatchContext) -> void:
	var stick := Steering.flat(intent.move)
	if not player.is_keeper:
		_with_keeper = false
		_old_stick = Vector3.ZERO
		return
	if not _with_keeper:
		_with_keeper = true
		_old_stick = stick if stick.x * player.team.attack_sign < 0.0 else Vector3.ZERO
	if stick.length() < 0.2 or (_old_stick != Vector3.ZERO \
			and stick.angle_to(_old_stick) > deg_to_rad(_n("back_pass_stick_degrees", 40.0))):
		_old_stick = Vector3.ZERO
	if player.ball_in_hands:
		return
	if _old_stick != Vector3.ZERO:
		intent.move = Vector3.ZERO
		intent.sprint = false
		intent.knock_on = false
	elif _before_goal(player, ctx) and intent.move.x * player.team.attack_sign < 0.0:
		intent.move.x = 0.0
		intent.sprint = false
		intent.knock_on = false


## True for a ball on its way from a teammate's pass that this keeper stops with his feet at any speed.
static func stops_it(player: Player, ctx: MatchContext) -> bool:
	var possession := ctx.possession
	return player.is_keeper and possession.holder == null and possession.last_kick_kind == "pass" \
		and possession.last_kicker != null and possession.last_kicker != player \
		and possession.last_kicker.team == player.team and possession.last_touch_team == player.team.index


## He is close to his goal, in front of it: a ball he pushes that way could go in.
static func _before_goal(player: Player, ctx: MatchContext) -> bool:
	return absf(player.position.x - player.team.own_goal_x(ctx.court)) < _n("back_pass_guard_depth", 3.0) \
		and absf(player.position.z) < ctx.court.half_goal_width + _n("back_pass_guard_side", 1.0)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
