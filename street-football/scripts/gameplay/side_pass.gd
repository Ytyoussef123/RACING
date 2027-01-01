class_name SidePass
extends RefCounted
## The user's own passes (look only): he sends the ball straight on or across his body with the inside of the foot and does
## not turn first. Made from his Mixamo files (tools/players/side_passes.py), four ways from straight ahead to 55 degrees; two
## neighbours are mixed for the ways in between (ModelBody), and the left foot plays them mirrored. What is left of the way
## beyond that, the body turns (KickStance). Today's pass stays for the others: `plays` is the rule.
## Where the ball goes, its speed, its precision and when it leaves are not decided here.
## Numbers: data/config/animation.json (side_pass; ways in degrees, places in meters from where he started, + to his left).

## The movement (body.json model_clips, with its three neighbours), and the pose he waits in while PASS is held.
const CLIP := "pass_side"
const READY := "pass_side_ready"


## The ground pass he asks for, held or waiting for his foot: "way" (flat) and "pace" (m/s) of the ball as Kicks will send it, without his
## error; {} when there is none. `kicks`: his leg starts now (else a through pass is not searched between the defenders, which costs time).
static func asked(player: Player, ctx: MatchContext, kicks: bool) -> Dictionary:
	var pass_on := player.handling.asked_pass(player)
	if pass_on.is_empty() or bool(pass_on["lofted"]) or player.ball_in_hands or not may(player):
		return {}
	if pass_on["kind"] == BackHeel.KIND:
		var back := BackHeel.plan(player, ctx, pass_on["mate"]) if kicks else {}
		return {} if back.is_empty() else {"way": back["way"], "pace": back["speed"], "heel": true}
	var aim: Vector3 = pass_on["aim"]
	var power: float = pass_on["power"]
	var target: Player = pass_on["mate"] if pass_on["mate"] != null else PassTargeting.choose(player, aim, ctx)
	var ball := Vector3.ZERO
	if pass_on["kind"] == "through":
		var lane := Kicks.through_lane(player, target, ctx, power) if kicks and target != null else {}
		if not lane.is_empty():
			ball = Steering.flat(lane["spot"] - ctx.ball.position).normalized() * float(lane["speed"])
		else:
			ball = aim * Kicks.through_open(power) if target == null else PassTargeting.through_velocity(player, target, ctx, Kicks.through_lead(power))
	else:
		ball = aim * Kicks.pass_open(power) if target == null else PassTargeting.pass_velocity(player, target, Kicks.pass_speed(power), ctx if kicks else null)
	ball.y = 0.0
	return {"way": ball.normalized(), "pace": ball.length()}


## He goes slowly enough for one of these: no faster than a man can run.
static func may(player: Player) -> bool:
	return Steering.flat(player.motion.velocity).length() <= (float(Config.get_value("player", "expert_step_speed", 5.0)) if steps(player) else _n("speed_most", 2.2))


## His last step is looked for before the swing (PassStep): an expert always, anybody else at a sprint. There today's pass had no
## step of its own, his feet came together and shuffled under him (sprint_steps 0: as it was).
static func steps(player: Player) -> bool:
	return ExpertPass.expert(player) or _n("sprint_steps", 1.0) > 0.0 and Steering.flat(player.motion.velocity).length() > _n("speed_most", 2.2)


## Whether a ground pass along `way` is one of these. `pace`: how fast the ball will leave (m/s, below 0: not known, a ball
## played first time); `lead`: seconds until his foot meets it. Without time to swing, sprinting, getting up from a slide, or for a
## ball back behind him on the run, today's pass stays.
static func plays(player: Player, way: Vector3, pace: float, lead: float) -> bool:
	if way == Vector3.ZERO or pace < 0.0 or player.ball_in_hands or lead < _n("lead_min", 0.1) or not may(player) or player.in_a_slide():
		return false
	var aside := absf(rad_to_deg(_turn(player.motion.facing, way)))
	if aside > _n("behind_most", 140.0) and Steering.flat(player.motion.velocity).length() > _n("goes_all", 1.0):
		return false
	return pace >= _n("strong_from", 14.0) or aside >= _n("aside_from", 15.0) or steps(player)


## The foot (+1 right, -1 left) that sends it across his body: his good one, the other one for a ball that goes more than
## other_foot degrees to its own side. `had`: the foot he waits with already (0: none), kept other_foot_keeps degrees longer.
static func foot(facing: Vector3, way: Vector3, good: float, had: float = 0.0) -> float:
	var to_own := -rad_to_deg(_turn(facing, way)) * good
	var limit := _n("other_foot", 15.0)
	if had != 0.0:
		limit += _n("other_foot_keeps", 10.0) * (1.0 if had == good else -1.0)
	return -good if to_own > limit else good


## How far across his body the movement sends it (degrees), when he faces `facing` and kicks with `side`.
static func across(facing: Vector3, way: Vector3, side: float) -> float:
	var ways := _ways()
	return clampf(rad_to_deg(_turn(facing, way)) * side, float(ways[0]["degrees"]), float(ways[-1]["degrees"]))


## The way his body faces for it (radians around the vertical).
static func yaw(way: Vector3, degrees: float, side: float) -> float:
	return atan2(way.x, way.z) - deg_to_rad(degrees) * side


## The two movements around that way and how much of the second: [first, second, share].
static func between(degrees: float) -> Array:
	var ways := _ways()
	if BackHeel.behind(degrees):
		return [ways.size(), ways.size(), 0.0]
	for i in range(1, ways.size()):
		if degrees <= float(ways[i]["degrees"]) or i == ways.size() - 1:
			return [i - 1, i, clampf(inverse_lerp(float(ways[i - 1]["degrees"]), float(ways[i]["degrees"]), degrees), 0.0, 1.0)]
	return [0, 0, 0.0]


## The name of movement `i` of `kind` (CLIP or READY) in body.json.
static func clip(kind: String, i: int) -> String:
	return BackHeel.CLIP if i == _ways().size() else kind if i == 0 else "%s_%d" % [kind, i]


## A place of that pass ("ball", "stand") from where he started, in the world but for where he stands: turned as his body faces, in his size.
static func place(what: String, degrees: float, side: float, facing_yaw: float, size: float) -> Vector3:
	var two := between(degrees)
	var a: Array = _way(two[0])[what]
	var b: Array = _way(two[1])[what]
	return _world(Vector2(a[0], a[1]).lerp(Vector2(b[0], b[1]), two[2]), side, facing_yaw, size)


## Where his standing foot points beside his body (radians, + to his left).
static func stand_turn(degrees: float, side: float) -> float:
	var two := between(degrees)
	return deg_to_rad(lerpf(float(_way(two[0])["stand_degrees"]), float(_way(two[1])["stand_degrees"]), two[2])) * side


## How far his hips have gone from where he started, `since` seconds after the ball (below 0: before).
static func hips(degrees: float, since: float, side: float, facing_yaw: float, size: float) -> Vector3:
	var two := between(degrees)
	return _world(_path(two[0], since).lerp(_path(two[1], since), two[2]), side, facing_yaw, size)


## Seconds from the ball in the movement: its last part at its own speed; what comes before is played a little faster when there is no time for all of it.
static func at(time: float, lead: float) -> float:
	var left := lead - time
	var whip := minf(_n("whip", 0.1), lead)
	if left <= whip:
		return -left
	var from := minf(_n("contact", 0.4), whip + (lead - whip) * _n("fastest", 1.6))
	return -(whip + (left - whip) * (from - whip) / (lead - whip))


## The lead his joints have to be in the movement (PoseCarry): with little time his leg is there sooner, to be seen going back first.
static func joins(lead: float) -> float:
	return minf(lead, maxf(_n("join_least", 0.085), lead * _n("join_share", 0.65))) if lead < 0.2 else lead


## How much of the movement shows `since` seconds after the ball, for his chest and arms, or for his `legs`: standing to its end;
## when he goes, his legs walk or run on once his standing foot `leaves` the ground, his chest and arms a little later.
static func weight(since: float, speed: float, leaves: float, legs: bool) -> float:
	var ends: Array = (Config.get_value("animation", "side_pass", {}) as Dictionary)["legs_out" if legs else "chest_out"]
	return 1.0 - SidePassGround.moves(speed) * smoothstep(leaves + float(ends[0]), leaves + float(ends[1]), since)


## + to his left (radians).
static func _turn(facing: Vector3, way: Vector3) -> float:
	return wrapf(atan2(way.x, way.z) - atan2(facing.x, facing.z), -PI, PI)


static func _world(from: Vector2, side: float, facing_yaw: float, size: float) -> Vector3:
	return Basis(Vector3.UP, facing_yaw) * Vector3(from.x * side, 0.0, from.y) * size


## The way of the hips over the ground in movement `i`, 60 places a second from its start.
static var _paths: Dictionary = {}


## Reads them all, before the first pass of the match.
static func know() -> void:
	for i in range(_ways().size() + 1):
		_path(i, 0.0)


static func _path(i: int, since: float) -> Vector2:
	if not _paths.has(i):
		var setup: Dictionary = (Config.get_value("body", "model_clips", {}) as Dictionary)[clip(CLIP, i)]
		var anim := ModelLibrary.animation_named(str(setup["scene"]), str(setup["anim"]))
		var way: Array[Vector2] = []
		for track in range(anim.get_track_count()):
			if anim.track_get_type(track) == Animation.TYPE_POSITION_3D and str(anim.track_get_path(track)).ends_with("Hips"):
				for k in range(int(anim.length * 60.0) + 1):
					var there := anim.position_track_interpolate(track, k / 60.0)
					way.append(Vector2(there.x, there.z))
		_paths[i] = way
	var path: Array = _paths[i]
	var t := clampf((since + _n("contact", 0.4)) * 60.0, 0.0, path.size() - 1.001)
	return (path[int(t)] as Vector2).lerp(path[int(t) + 1], t - floorf(t))


static func _ways() -> Array:
	return (Config.get_value("animation", "side_pass", {}) as Dictionary)["ways"]


## The numbers of the back-heel (BackHeel), the way after the last one.
static func heel() -> Dictionary:
	return (Config.get_value("animation", "side_pass", {}) as Dictionary)["heel"]


static func _way(i: int) -> Dictionary:
	return heel() if i == _ways().size() else _ways()[i]


static func _n(key: String, fallback: float) -> float:
	return float((Config.get_value("animation", "side_pass", {}) as Dictionary).get(key, fallback))
