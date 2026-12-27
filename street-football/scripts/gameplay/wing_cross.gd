class_name WingCross
extends RefCounted
## The cross from the wing of the user's three videos (look only): he runs on, takes his last step, curls the ball
## with the foot on the outside of the court and lands into his run. This file says when it plays and joins its movement to his run.
## The rule (which wing, where, which way) is `plays` and the numbers cross_wing_* of data/config/animation.json;
## every other lofted pass keeps the movement it had (CrossKick). The ball leaves when the game says (KickSwing).

const ACTION := "cross_wing"

var _serial: int = -1
## Seconds before the ball where the movement starts, and whether his stride has been set to land into the run.
var _from: float = 0.0
var _landed: bool = false


## Whether this lofted pass is the user's cross: from a wing in cross_wing_sides ("left", "right": his own left and
## right when he attacks), near the opponents' goal, toward the other side, and across the way he runs or faces.
static func plays(player: Player, action: String, way: Vector3) -> bool:
	if action != "pass_long" or player.team == null or player.is_keeper or way == Vector3.ZERO:
		return false
	if not CrossKick.is_cross(player.position, player.team.attack_sign, way):
		return false
	var wing := "left" if player.position.z * player.team.attack_sign < 0.0 else "right"
	if not (Config.get_value("animation", "cross_wing_sides", ["left", "right"]) as Array).has(wing):
		return false
	# From the left wing the ball goes to his right.
	var across := rad_to_deg(to_left(player.motion.facing, way)) * (-1.0 if wing == "left" else 1.0)
	if across < _n("cross_wing_min_degrees", 20.0) or across > _n("cross_wing_max_degrees", 125.0):
		return false
	# Asked with the other leg (PlayerIntent.kick_foot), this cross cannot be curled: the usual one plays, with that leg.
	var asked := player.handling.kick_foot
	return asked == 0.0 or signf(asked) == foot(player.motion.facing, way)


## The foot on the outside of the court curls it (+1 right, -1 left): the left one when the ball goes to his right.
static func foot(facing: Vector3, way: Vector3) -> float:
	return 1.0 if to_left(facing, way) > 0.0 else -1.0


## Radians from `facing` to `way`, + to his left.
static func to_left(facing: Vector3, way: Vector3) -> float:
	return wrapf(atan2(way.x, way.z) - atan2(facing.x, facing.z), -PI, PI)


## How far the body turns from the way he runs: only what is missing or too much beside the angle of the videos.
static func turn(facing: Vector3, way: Vector3, side: float) -> float:
	var most := deg_to_rad(_n("wing_turn_max", 35.0))
	return clampf(to_left(facing, way) - side * deg_to_rad(_n("wing_ball_degrees", 59.0)), -most, most) * _n("wing_turn_share", 0.8)


## Seconds from the button to the ball: the end of the stride he is in (`phase` 0..1), then the strike.
static func lead_for(phase: float, side: float, run: float) -> float:
	var step := _enter(phase, side)
	var whip := _n("wing_whip", 0.1)
	return lerpf(_n("wing_lead_stand", 0.32), clampf(whip + (step - whip) / _n("wing_catch_up", 1.2), _n("wing_lead_min", 0.16), _n("wing_lead_max", 0.42)), run)


## Where the movement is: seconds from the ball. It starts where its run-up looks like his own stride.
func at(serial: int, time: float, lead: float, phase: float, side: float, run: float) -> float:
	if serial != _serial and time < lead:
		_serial = serial
		_landed = false
		_from = lerpf(_n("wing_from_stand", 0.4), _enter(phase, side), run)
	var left := lead - time
	var whip := minf(_n("wing_whip", 0.1), lead)
	if left <= whip or lead <= whip + 0.001:
		return -left
	return -(whip + (left - whip) * (maxf(_from, whip) - whip) / (lead - whip))


## The phase his stride must have now to land into it, once per cross; -1: leave it.
func landing(time: float, lead: float, side: float, rate: float) -> float:
	var after := time - lead
	if _landed or after < 0.05:
		return -1.0
	_landed = true
	return fposmod(_n("wing_run_phase", 0.72) + (0.0 if side >= 0.0 else 0.5) - rate * (_n("wing_run_at", 0.3) - after), 1.0)


## How much of the movement shows `after` seconds from the ball: running, his legs run again once he has landed.
static func weight(after: float, speed: float) -> float:
	var run := smoothstep(1.2, 3.0, speed)
	return 1.0 - smoothstep(lerpf(_n("wing_through_stand", 0.3), _n("wing_through", 0.3), run), lerpf(_n("wing_out_stand", 0.7), _n("wing_out", 0.55), run), after)


## His hips go over the standing foot while the other leg comes round: meters to that side now.
static func aside(time: float, lead: float) -> float:
	var after := time - lead
	return _n("wing_aside", 0.08) * (smoothstep(-minf(lead, 0.25), -0.03, after) if after < 0.0 else 1.0 - smoothstep(0.08, 0.35, after))


## Where the standing foot goes, from the ball (flat): behind it along his run and on the side of the middle of his body.
static func beside(facing: Vector3, side: float) -> Vector3:
	return Vector3(facing.z, 0.0, -facing.x) * side * _n("wing_stand_beside", 0.25) - facing * _n("wing_stand_behind", 0.24)


## How much the standing foot is held there `after` seconds from the ball: his last step lands just before it. Without a
## run (`speed`) he stays on it until the other foot is back on the ground.
static func stand(after: float, speed: float) -> float:
	if after < 0.0:
		return smoothstep(-_n("wing_stand_from", 0.17), -_n("wing_stand_down", 0.08), after)
	var stays := 1.0 - smoothstep(1.2, 3.0, speed)
	return 1.0 - smoothstep(_n("wing_stand_until", 0.05), _n("wing_stand_out", 0.14), after - stays * _n("wing_stand_stays", 0.4))


## His last step is in the air (`after`: seconds of the movement from the ball).
static func stepping(after: float) -> bool:
	return after > -_n("wing_step_from", 0.46) and after < -_n("wing_stand_down", 0.08)


## The kicking foot is in the air, from behind him until he lands on it.
static func swings(after: float) -> bool:
	return after > -_n("wing_swing_from", 0.16) and after < _n("wing_swing_until", 0.27)


## During his last step the ball slows a little more or less, never pushed on, so that it is in front of him by
## wing_ball_ahead when his foot comes. `gap`: from him to the ball (flat); returns its new speed (flat).
static func ball_speed(gap: Vector3, ball: Vector3, him: Vector3, left: float, delta: float) -> Vector3:
	var way := him.normalized()
	if way == Vector3.ZERO or left < delta or gap.dot(way) < 0.0:
		return ball
	var wanted := him.length() + (_n("wing_ball_ahead", 0.42) - gap.dot(way)) / left
	return ball + way * clampf(wanted - ball.dot(way), -_n("wing_ball_brake", 14.0) * delta, _n("wing_ball_keep", 9.0) * delta)


static func _enter(phase: float, side: float) -> float:
	var at_phase := fposmod(phase + (0.0 if side >= 0.0 else 0.5), 1.0)
	var list: Array = Config.get_value("animation", "wing_enter", [[0.0, 0.25], [1.0, 0.25]])
	for i in range(1, list.size()):
		if at_phase <= float(list[i][0]):
			return remap(at_phase, float(list[i - 1][0]), float(list[i][0]), float(list[i - 1][1]), float(list[i][1]))
	return float(list[-1][1])


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
