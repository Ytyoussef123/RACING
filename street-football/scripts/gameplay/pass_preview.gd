class_name PassPreview
extends RefCounted
## Where the pass or shot he is asking for would go if his finger lifted now: the teammate it is for
## and the place it is sent to. Nothing is decided here: it asks the same functions as the kick (Kicks,
## PassTargeting, ThroughLane, LoftedKick, ShotAim, ShotTypes), without the player's aim error.
## Drawn by PassLine. Numbers: data/config/ui.json (pass_line -> open_length, wall_gap).


## {} when no kick is asked, else "target" (Player, null: nobody on that side), "end" (Vector3 on the
## ground, inside the court; for a shot, on the goal line), "lofted" (the ball goes in the air and comes
## down at "end") and "shot".
static func plan(player: Player, ctx: MatchContext) -> Dictionary:
	var shot := _shot(player, ctx)
	if not shot.is_empty():
		return shot
	var found := _plan(player, ctx)
	if not found.is_empty():
		found["end"] = _inside(ctx.ball.position, found["end"], ctx.court)
	return found


## True while the way between the defenders is searched (THROUGH, before the bar starts; any pass of an expert): the
## costly plan, which PassLine asks for less often.
static func searching(player: Player, ctx: MatchContext) -> bool:
	var asked := _asked(player, ctx)
	if asked.is_empty() or player.ball_in_hands:
		return false
	return asked["kind"] == "through" and float(asked["power"]) < 0.0 or ExpertPass.expert(player) and not bool(asked["lofted"]) and asked["kind"] != BackHeel.KIND


static func _asked(player: Player, ctx: MatchContext) -> Dictionary:
	var holder := ctx.possession.holder
	if holder != null and holder != player or player.is_down():
		return {}
	return player.handling.asked_pass(player)


## The shot: straight to its point in the goal; a curled one to its post (ShotTypes.curl_target).
static func _shot(player: Player, ctx: MatchContext) -> Dictionary:
	var holder := ctx.possession.holder
	if holder != null and holder != player or player.is_down():
		return {}
	var asked := player.handling.asked_shot(player, ctx)
	if asked.is_empty():
		return {}
	var point: Vector3 = ShotTypes.curl_target(player, ctx) if asked["type"] == "curl" else asked["point"]
	return _result(null, point, false, true)


static func _plan(player: Player, ctx: MatchContext) -> Dictionary:
	var asked := _asked(player, ctx)
	if asked.is_empty():
		return {}
	var aim: Vector3 = asked["aim"]
	var power: float = asked["power"]
	var through: bool = asked["kind"] == "through"
	if player.ball_in_hands:
		return _from_hands(player, ctx, asked)
	if bool(asked["lofted"]):
		var flight := Kicks.lofted_plan(player, ctx, aim, power, through)
		return _result(flight["target"], ctx.ball.position + flight["dir"] * float(flight["distance"]), true)
	if asked["kind"] == BackHeel.KIND:
		var back := BackHeel.plan(player, ctx, asked["mate"])
		if not back.is_empty():
			return _result(back["mate"], back["spot"], false)
	var target := PassTargeting.choose(player, aim, ctx)
	if target == null:
		return _result(null, ctx.ball.position + aim * _n("open_length", 7.0), false)
	if through:
		return _result(target, _through_spot(player, target, ctx, power), false)
	return _result(target, _meeting(player, target, PassTargeting.pass_velocity(player, target, Kicks.pass_speed(power), ctx)), false)


## The keeper's throw (PASS), or his long kick (THROUGH), which comes down far away.
static func _from_hands(player: Player, ctx: MatchContext, asked: Dictionary) -> Dictionary:
	var aim: Vector3 = asked["aim"]
	var power: float = asked["power"]
	var target: Player = asked["mate"] if asked["mate"] != null else PassTargeting.choose(player, aim, ctx)
	if asked["kind"] == "through":
		var kick := KeeperHands.long_kick_velocity(player, target, aim, power)
		var seconds := 2.0 * kick.y / maxf(1.0, float(Config.get_value("ball", "gravity", 9.81)))
		return _result(target, player.position + Steering.flat(kick) * seconds, true)
	if target == null:
		return _result(null, player.position + aim * _n("open_length", 7.0), false)
	return _result(target, _meeting(player, target, KeeperHands.throw_velocity(player, target, aim, power)), false)


## A through pass: the way found between the defenders (a tap), else the space in front of him.
static func _through_spot(player: Player, target: Player, ctx: MatchContext, power: float) -> Vector3:
	var lane := Kicks.through_lane(player, target, ctx, power)
	if not lane.is_empty():
		return lane["spot"]
	return PassTargeting.through_spot(player, target, ctx, Kicks.through_lead(power))


## The point of the ball's way nearest the receiver when the ball gets there.
static func _meeting(player: Player, target: Player, kick: Vector3) -> Vector3:
	var way := Steering.flat(kick)
	var seconds := player.flat_distance_to(target.position) / maxf(0.1, way.length())
	var there := Steering.flat(target.position + target.motion.velocity * seconds - player.position)
	return player.position + way.normalized() * maxf(0.0, there.dot(way.normalized()))


## A ball sent past the edge of the court meets the wall: the line stops there, in the same direction.
static func _inside(from: Vector3, end: Vector3, court: CourtData) -> Vector3:
	var start := Steering.flat(from)
	var way := end - start
	var part := 1.0
	for side: Array in [[start.x, way.x, court.half_length], [start.z, way.z, court.half_width]]:
		var room := float(side[2]) - _n("wall_gap", 0.4)
		if absf(float(side[0]) + float(side[1])) > room and absf(float(side[1])) > 0.01:
			part = minf(part, maxf(0.0, (room - float(side[0]) * signf(float(side[1]))) / absf(float(side[1]))))
	return start + way * part


static func _result(target: Player, end: Vector3, lofted: bool, shot: bool = false) -> Dictionary:
	return {"target": target, "end": Steering.flat(end), "lofted": lofted, "shot": shot}


static func _n(key: String, fallback: float) -> float:
	return float((Config.get_value("ui", "pass_line", {}) as Dictionary).get(key, fallback))
