class_name BodyContact
extends RefCounted
## Two opponents who touch: who holds his ground and who gives way. The one with his back to the
## other (shielding), with the ball, nearer to it, or stronger on his legs moves less. A keeper with
## the ball in his own area is not moved at all, by anyone.
## Used by PlayerCollisions. Numbers: data/config/player.json (contact_*).


## Share of the push `a` takes (0..1); `b` takes the rest. Teammates share it equally.
static func share(a: Player, b: Player, ctx: MatchContext) -> float:
	if _is_safe_keeper(a, ctx):
		return 0.0
	if _is_safe_keeper(b, ctx):
		return 1.0
	if a.team == b.team:
		return 0.5
	var edge := _hold(a, b, ctx) - _hold(b, a, ctx)
	var least := _cfg("contact_min_share", 0.1)
	return clampf(0.5 - edge * 0.5, least, 1.0 - least)


## A keeper who has the ball, in his hands or at his feet, inside his own area.
static func _is_safe_keeper(player: Player, ctx: MatchContext) -> bool:
	return player.is_keeper and ctx.possession.holder == player and KeeperHands.in_area(player, ctx)


## How well `player` holds his ground against `other`.
static func _hold(player: Player, other: Player, ctx: MatchContext) -> float:
	var hold := ShoulderCharge.duel_power(player) * _cfg("contact_strength_factor", 0.01)
	var to_ball := player.flat_distance_to(ctx.ball.position)
	var near := _cfg("contact_ball_distance", 1.5)
	# Away from the ball only strength counts: nobody has anything to shield.
	if minf(to_ball, other.flat_distance_to(ctx.ball.position)) > near:
		return hold
	hold += (1.0 - minf(to_ball / near, 1.0)) * _cfg("contact_ball_weight", 0.3)
	if ctx.possession.holder == player:
		hold += _cfg("contact_carrier_bonus", 0.2)
	var away := Steering.flat(player.position - other.position)
	if away.length() > 0.001:
		hold += maxf(0.0, player.motion.facing.dot(away.normalized())) * _cfg("contact_back_weight", 0.4)
	return hold


static func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
