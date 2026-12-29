class_name LongPass
extends RefCounted
## The long pass of an expert (special skill "long_pass", the first man the user made: "il doit etre un expert dans les passes
## longues", 2026-12-29). PASS or THROUGH with the finger up, as for everybody, but from long_from m on:
## - it reaches the whole pitch (long_reach m with a full bar instead of lofted_distance_max);
## - the bar chooses the man: of the teammates on the stick's side, the one it would nearly reach gets the ball exactly in his run;
## - it flies lower and faster, and only as high as it must over the opponents on its way;
## - it hardly strays, and comes down soft: easier to control (AirControl).
## Shorter balls (the user's chips) and everybody else's long passes are as before. Numbers: data/config/player.json (long_*).

const SKILL := "long_pass"


static func expert(player: Player) -> bool:
	return player != null and player.profile != null and not player.ball_in_hands and player.profile.special_skills.has(SKILL)


## How far the bar sends it: as everybody's up to long_from m, then quicker, up to long_reach.
static func distance_for(power: float) -> float:
	var usual := LoftedKick.distance_for(power)
	var from := _n("long_from", 16.0)
	if usual <= from:
		return usual
	return remap(usual, from, LoftedKick.distance_for(1.0), from, _n("long_reach", 42.0))


## The power that sends it `distance` m (for the computer).
static func power_for(distance: float) -> float:
	var from := _n("long_from", 16.0)
	return LoftedKick.power_for(distance if distance <= from else remap(distance, from, _n("long_reach", 42.0), from, LoftedKick.distance_for(1.0)))


## As Kicks.lofted_plan, with its height ("apex"); empty: a usual ball.
static func plan(player: Player, ctx: MatchContext, aim: Vector3, power: float, through: bool) -> Dictionary:
	if not expert(player) or power < 0.0:
		return {}
	var asked := distance_for(power)
	if asked < _n("long_from", 16.0):
		return {}
	var from := Steering.flat(ctx.ball.position)
	var stick := Steering.flat(aim).normalized()
	var best := {}
	var least := INF
	for mate in player.team.outfield():
		if mate == player or mate.is_down():
			continue
		var there := _meets(from, mate, player, ctx, through)
		var way := Steering.flat(there - from)
		var far := way.length()
		var aside := rad_to_deg(way.angle_to(stick)) if far > 0.1 else 180.0
		var missed := absf(far - asked)
		if aside > _n("long_cone", 40.0) or far < _n("long_from", 16.0) - _n("long_catch", 5.0) or missed > maxf(_n("long_catch", 5.0), far * _n("long_catch_share", 0.25)):
			continue
		var cost := missed + aside * _n("long_aside_cost", 0.15)
		if cost < least:
			least = cost
			best = {"target": mate, "dir": way.normalized(), "distance": far}
	if best.is_empty():
		# Nobody there: into the open, where the stick and the bar say.
		best = {"target": PassTargeting.choose(player, aim, ctx), "dir": stick, "distance": _inside(from, stick, asked, ctx.court)}
	best["apex"] = apex(from, best["dir"], best["distance"], player.team.opponent)
	return best


## The ball in the air he asks for now is one of these long passes (KickSwing: he takes the time to swing).
static func asked(player: Player, ctx: MatchContext) -> bool:
	if not expert(player):
		return false
	var wanted := player.handling.asked_pass(player)
	return not wanted.is_empty() and bool(wanted["lofted"]) \
		and not plan(player, ctx, wanted["aim"], float(wanted["power"]), wanted["kind"] == "through").is_empty()


## Seconds of his swing: a longer one than for the usual pass.
static func swing() -> float:
	return _n("long_swing_seconds", 0.25)


## Degrees it may stray.
static func error(player: Player) -> float:
	return _n("long_error_degrees", 0.8) * KickAccuracy.pace_mult(player)


## What a ball of his adds to the chance of a clean first touch.
static func softer(ctx: MatchContext) -> float:
	var by := ctx.possession.last_kicker
	return _n("long_soft", 0.15) if ctx.possession.last_kick_kind == "pass" and expert(by) else 0.0


## Its highest point: low for its length, and over every opponent on its way (not the ones it cannot clear any more: right
## in front of his foot, or beside the man who gets it).
static func apex(from: Vector3, dir: Vector3, distance: float, others: Team) -> float:
	var height := clampf(_n("long_apex_base", 1.3) + distance * _n("long_apex_per_meter", 0.075), _n("long_apex_min", 2.4), _n("long_apex_max", 5.0))
	if others == null:
		return height
	for p in others.outfield():
		var off := Steering.flat(p.position - from)
		var along := off.dot(dir)
		if along < _n("long_clears_from", 2.5) or along > distance - _n("long_clears_until", 3.0) or (off - dir * along).length() > _n("long_clears_width", 1.0):
			continue
		var part := along / distance
		height = maxf(height, minf(_n("long_clears_height", 2.4) / (4.0 * part * (1.0 - part)), _n("long_apex_max", 5.0)))
	return height


## Where `mate` meets a ball sent to him now: in his run (a through ball: further on, in the space before him).
static func _meets(from: Vector3, mate: Player, player: Player, ctx: MatchContext, through: bool) -> Vector3:
	if through:
		return PassTargeting.through_spot(player, mate, ctx)
	var there := Steering.flat(mate.position)
	for i in range(2):
		var way := Steering.flat(there - from)
		var flight := 2.0 * sqrt(2.0 * apex(from, way.normalized(), way.length(), null) / maxf(1.0, float(Config.get_value("ball", "gravity", 9.81))))
		there = Steering.flat(mate.position + mate.motion.velocity * flight * _n("long_lead", 0.95))
	var room := _n("long_wall_room", 1.2)
	var court := ctx.court
	return Vector3(clampf(there.x, -court.half_length + room, court.half_length - room), 0.0, clampf(there.z, -court.half_width + room, court.half_width - room))


## Into the open it comes down on the pitch.
static func _inside(from: Vector3, dir: Vector3, distance: float, court: CourtData) -> float:
	var room := _n("long_wall_room", 1.2)
	var x := (court.half_length - room - from.x * signf(dir.x)) / absf(dir.x) if absf(dir.x) > 0.01 else INF
	var z := (court.half_width - room - from.z * signf(dir.z)) / absf(dir.z) if absf(dir.z) > 0.01 else INF
	return maxf(4.0, minf(distance, minf(x, z)))


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
