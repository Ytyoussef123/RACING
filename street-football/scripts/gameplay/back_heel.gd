class_name BackHeel
extends RefCounted
## The back-heel of an expert (ExpertPass): running or standing he steps past the ball and sends it with his heel to a teammate behind
## him, without turning round. PASS with the finger slid to a side of the button (HumanInput); the joystick goes on saying where he
## runs. With nobody behind him it is an ordinary pass.
## `plan` says who gets it, where and how fast; the movement (tools/players/back_heel.py) is one more way of the user's own passes
## (SidePass), so he goes over the ground and stands for it in the same manner (PassStep).
## Numbers: data/config/player.json (heel_*) and animation.json (side_pass.heel).

## The kind of this kick while it is held or waits for the ball (BallHandling); once kicked it is a "pass".
const KIND := "heel"
## Its movement (body.json model_clips).
const CLIP := "pass_heel"


## His next kick with PASS would be this one if the finger lifted now.
static func asked(player: Player) -> bool:
	return player.intent.pass_heel and ExpertPass.expert(player) and not player.is_keeper


## Who gets it ("mate"), where the ball meets him ("spot"), "speed" (m/s) and "way" (flat); {} when nobody is behind him.
## `chosen`: the one picked when the finger lifted. `shown`: the one the line shows while it is held: he keeps it (heel_keeps) unless
## another one is much better, or the ball would go to somebody else than the one shown.
static func plan(player: Player, ctx: MatchContext, chosen: Player = null, shown: Player = null) -> Dictionary:
	var best := {}
	var most := -INF
	for mate: Player in ([chosen] if chosen != null else player.team.players):
		var to := Steering.flat(mate.position - ctx.ball.position)
		var far := to.length()
		if chosen == null and (mate == player or mate.is_down() or far < _n("heel_near", 2.0) or far > _n("heel_far", 14.0)):
			continue
		var off := rad_to_deg((-player.motion.facing).angle_to(to.normalized()))
		if chosen == null and off > _n("heel_degrees", 60.0):
			continue
		var one := ExpertPass.to_feet(mate, ctx, -1.0, true)
		var score := minf(float(one["margin"]), _n("expert_margin_cap", 0.4)) * _n("expert_margin_weight", 6.0) - off / 60.0 * _n("heel_degrees_cost", 0.8) \
			- absf(far - _n("heel_usual", 5.0)) * _n("heel_far_cost", 0.12) - float(mate.is_keeper) * _n("heel_keeper_cost", 1.5) \
			+ float(mate == shown) * _n("heel_keeps", 1.2)
		if score > most:
			most = score
			best = one
			best["mate"] = mate
	if not best.is_empty():
		best["way"] = Steering.flat(best["spot"] - ctx.ball.position).normalized()
	return best


## Kicks it: the same rules as for a pass.
static func kick(handling: BallHandling, player: Player, ctx: MatchContext, chosen: Player) -> void:
	var to := plan(player, ctx, chosen)
	ctx.stats.passes[player.team.index] += 1
	Kicks.kick(handling, player, ctx, KickAccuracy.with_error(to["way"] * float(to["speed"]), _n("heel_error_degrees", 1.5), ctx), 0.0, to["mate"], "pass")


## The leg (+1 right): the one asked for; the one on the ball's side when it goes that way, or it would meet the other one; his good one.
static func foot(player: Player, way: Vector3) -> float:
	if player.handling.kick_foot != 0.0:
		return signf(player.handling.kick_foot)
	var side := aside(player, way)
	return side if side != 0.0 else -1.0 if player.preferred_foot == "left" else 1.0


## +1 when the ball goes well to his right behind him, -1 to his left, 0 in between.
static func aside(player: Player, way: Vector3) -> float:
	var facing := player.motion.facing
	var right := way.dot(Vector3(-facing.z, 0.0, facing.x))
	return signf(right) if absf(right) > sin(deg_to_rad(_a("other_foot", 18.0))) else 0.0


## How far across his body the ball goes for SidePass, 180 straight behind him: up to heel_foot_turns degrees beside that his foot
## sends it, for the rest his body turns.
static func across(facing: Vector3, way: Vector3, side: float) -> float:
	var off := rad_to_deg(angle_difference(atan2(-facing.x, -facing.z), atan2(way.x, way.z)))
	var most := _a("foot_turns", 25.0)
	return 180.0 + clampf(off, -most, most) * side


## Whether that is a ball for the heel (SidePass.across says 60 degrees at most).
static func behind(degrees: float) -> bool:
	return degrees > 100.0


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))


static func _a(key: String, fallback: float) -> float:
	return float((SidePass.heel() as Dictionary).get(key, fallback))
