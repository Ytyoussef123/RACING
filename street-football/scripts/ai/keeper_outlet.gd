class_name KeeperOutlet
extends RefCounted
## Where the keeper plays the ball: a teammate nobody can beat to it. For a throw (or a pass with the
## feet) every opponent is timed to each point of the ball's way; a long kick goes over them, but
## nobody may stand close in front of him. When nobody is free he waits and steps aside from the
## opponent in his way (step_aside); at the end he clears it where there is most room (clear_way).
## Used by KeeperAI, and for the human's keeper when his time is up (BallHandling).
## Numbers: data/config/ai.json (keeper_outlet_*).


## The best teammate to play to now: {"mate": Player, "long": bool}, or {} when nobody is free.
static func best(keeper: Player, ctx: MatchContext) -> Dictionary:
	var found := {}
	var best_score := -INF
	var throw_max := _n("keeper_throw_max_distance", 14.0)
	for mate in keeper.team.outfield():
		if mate.is_down():
			continue
		var d := keeper.flat_distance_to(mate.position)
		if d < _n("keeper_outlet_min_distance", 3.0) or d > _n("keeper_outlet_max_distance", 26.0):
			continue
		var score: float
		var long := d > throw_max
		if long:
			if not keeper.ball_in_hands or room(keeper, mate.position, ctx) < _n("keeper_outlet_front_room", 1.2):
				continue
			score = minf(keeper.team.opponent.nearest_distance_to(mate.position), 4.0) * 0.1 - _n("keeper_outlet_long_cost", 0.3)
		else:
			score = spare_time(keeper, mate, ctx)
			if score < _n("keeper_outlet_min_margin", 0.15):
				continue
		if score > best_score:
			best_score = score
			found = {"mate": mate, "long": long}
	return found


## Seconds the best placed opponent comes too late to cut out a throw to `mate` (below 0: he gets it).
static func spare_time(keeper: Player, mate: Player, ctx: MatchContext) -> float:
	var velocity := Steering.flat(PassTargeting.pass_velocity(keeper, mate))
	var speed := maxf(1.0, velocity.length())
	var way := velocity / speed
	var from := Steering.flat(keeper.position)
	var length := keeper.flat_distance_to(mate.position)
	var react := _n("keeper_outlet_react_seconds", 0.25)
	var margin := INF
	var rolled := 0.5
	while rolled <= length:
		for opp in keeper.team.opponent.players:
			var reach := opp.stat("intercept_radius", float(Config.get_value("player", "control_radius", 0.9))) + 0.15
			var gap := Steering.flat(opp.position).distance_to(from + way * rolled) - reach
			var arrives := 0.0 if gap <= 0.0 else react + gap / maxf(1.0, opp.motion.top_speed(true))
			margin = minf(margin, arrives - rolled / speed)
		rolled += 0.5
	return margin


## How far the nearest opponent in front of the keeper is from the first meters of a ball to `target`.
static func room(keeper: Player, target: Vector3, ctx: MatchContext) -> float:
	var from := Vector2(keeper.position.x, keeper.position.z)
	var way := (Vector2(target.x, target.z) - from).normalized()
	var to := from + way * _n("keeper_outlet_front_length", 4.5)
	var least := INF
	for opp in ctx.all_players:
		if opp.team == keeper.team:
			continue
		var at := Vector2(opp.position.x, opp.position.z)
		least = minf(least, at.distance_to(Geometry2D.get_closest_point_to_segment(at, from, to)))
	return least


## The way up the court with the most room in front of him.
static func clear_way(keeper: Player, ctx: MatchContext) -> Vector3:
	var ahead := Vector3(keeper.team.attack_sign, 0.0, 0.0)
	var way := ahead
	var most := -INF
	for degrees: float in [0.0, 15.0, -15.0, 30.0, -30.0, 45.0, -45.0, 60.0, -60.0]:
		var there := ahead.rotated(Vector3.UP, deg_to_rad(degrees))
		var free := minf(room(keeper, keeper.position + there, ctx), 3.0) - absf(degrees) * 0.005
		if free > most:
			most = free
			way = there
	return way


## Steps away from an opponent who stands in front of him, inside his area (ZERO: nobody does).
static func step_aside(keeper: Player, ctx: MatchContext) -> Vector3:
	var near: Player = null
	var least := _n("keeper_outlet_blocker_distance", 3.5)
	for opp in keeper.team.opponent.players:
		var d := keeper.flat_distance_to(opp.position)
		if d < least:
			least = d
			near = opp
	if near == null:
		return Vector3.ZERO
	var half := ctx.court.number("goal_area_width", 7.0) * 0.5 - 0.4
	var off := keeper.position.z - near.position.z
	# To the side where he already is, unless there is no room left there.
	var side := signf(off) if absf(off) > 0.3 else (-signf(keeper.position.z) if absf(keeper.position.z) > 0.3 else 1.0)
	if keeper.position.z * side > half:
		side = -side
	return Vector3(0.0, 0.0, side)


static func _n(key: String, fallback: float) -> float:
	return Steering.num(key, fallback)
