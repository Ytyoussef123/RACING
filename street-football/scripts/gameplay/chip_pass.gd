class_name ChipPass
extends RefCounted
## The user's little chips on the run (look only): a short ball in the air played with a stab of the foot under it, that foot comes
## down in front of him and he runs on. Made from his Mixamo files "Chip" to "Chip 3" (tools/players/captured_moves.py), two movements,
## each with both legs: across him, for the small cross from a wing (WING), and straight on, over the defender (AHEAD).
## This file is the rule, `movement`; every other lofted pass keeps the movement it had (WingCross, CrossKick).
## Where the ball lands, its height and its precision are not decided here (Kicks.lofted). The movement is joined to his run by HardShot.
## Numbers: data/config/animation.json (chip_*, and hard_others.chip_wing / chip_ahead).

const WING := "chip_wing"
const AHEAD := "chip_ahead"


static func is_one(action: String) -> bool:
	return action == WING or action == AHEAD


## Which of the two plays for the lofted pass he asks for along `way`, "" when it is another movement.
static func asked(player: Player, ctx: MatchContext, action: String, way: Vector3) -> String:
	if action != "pass_long":
		return ""
	var pass_on := player.handling.asked_pass(player)
	if pass_on.is_empty() or not bool(pass_on["lofted"]):
		return ""
	var plan := Kicks.lofted_plan(player, ctx, pass_on["aim"], float(pass_on["power"]), pass_on["kind"] == "through")
	return movement(player, action, way, float(plan["distance"]))


## A short one (`distance`: where it comes down, m), on the run, in front of him or to a side. The leg is the one that sends the ball
## across him; from a wing it is the outside one, as for every cross: if that is another leg, the usual movement stays.
static func movement(player: Player, action: String, way: Vector3, distance: float) -> String:
	if action != "pass_long" or player.team == null or player.is_keeper or player.ball_in_hands or player.in_a_slide() or way == Vector3.ZERO:
		return ""
	if distance > _n("chip_distance_most", 15.0) or Steering.flat(player.motion.velocity).length() < _n("chip_speed_least", 2.2):
		return ""
	var across := WingCross.to_left(player.motion.facing, way)
	if absf(across) <= deg_to_rad(_n("chip_ahead_degrees", 20.0)):
		return AHEAD
	if absf(across) > deg_to_rad(_n("chip_wing_degrees", 110.0)):
		return ""
	var leg := signf(across)
	var outside := CrossKick.wing_foot(player, way)
	var wanted := player.handling.kick_foot
	return "" if outside != 0.0 and outside != leg or wanted != 0.0 and signf(wanted) != leg else WING


## The leg of WING: the right one when the ball goes to his left.
static func foot(facing: Vector3, way: Vector3) -> float:
	return 1.0 if WingCross.to_left(facing, way) > 0.0 else -1.0


## How far the body turns from the way he runs: only what is missing or too much beside the way the ball goes in his file.
static func turn(clip: String, facing: Vector3, way: Vector3, side: float) -> float:
	var most := deg_to_rad(float(HardShot.value(clip, "hard_turn_max", 70.0)))
	var own := side * deg_to_rad(float(HardShot.value(clip, "chip_ball_degrees", 0.0)))
	return clampf(WingCross.to_left(facing, way) - own, -most, most) * float(HardShot.value(clip, "hard_turn_share", 0.9))


## Sprinting he may have caught up with the ball: it will be nearer than his foot plays it (`ball`: from him, at the contact), by this much (m).
static func short(clip: String, ball: Vector3, velocity: Vector3) -> float:
	return clampf(float(HardShot.value(clip, "hard_ball_ahead", 0.55)) - ball.dot(velocity.normalized()), 0.0, _n("chip_waits_most", 0.25))


## His body waits for it, that much behind (look only), and catches up after it: 0 to 1.
static func waits(time: float, lead: float) -> float:
	return smoothstep(0.0, lead, time) if time < lead else 1.0 - smoothstep(0.0, _n("chip_waits_out", 0.5), time - lead)


## The ball sent further across than in his file: the foot that played it comes down further across too. His hips go over it, or the
## other leg would come forward through it. How far (m, world), `since` seconds after the ball.
static func over_foot(clip: String, since: float, facing: Vector3, way: Vector3, side: float) -> Vector3:
	if since <= 0.0:
		return Vector3.ZERO
	var share := clampf(turn(clip, facing, way, side) * side / deg_to_rad(_n("chip_over_degrees", 35.0)), 0.0, 1.0)
	var left := Vector3(facing.z, 0.0, -facing.x) * side
	return left * _n("chip_over_foot", 0.18) * share * smoothstep(0.0, 0.14, since) * (1.0 - smoothstep(0.26, 0.6, since))


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
