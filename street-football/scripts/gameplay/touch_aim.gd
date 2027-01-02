class_name TouchAim
extends RefCounted
## Which way the touch on its way will push the ball, known before the foot is there, so that the right foot and the right part of the shoe can
## go to it (Dribbling asks, TouchChoice chooses). Looked at again when he steers another way meanwhile, and once more just before the contact.

var _plan: TouchPlan = TouchPlan.new()
var _dir: Vector3 = Vector3.ZERO
var _turns: bool = false
var _last: bool = false
## The nearest opponent when the foot set off (TouchAim.rival).
var near: Vector3 = Vector3.ZERO


## A foot sets off for the ball and gets there in `wait` seconds. Returns the way it pushes it (flat, one long).
func begins(d: Dribbling, player: Player, ctx: MatchContext, move: Vector3, mode: Dribbling.Mode, wait: float, turning: bool) -> Vector3:
	near = rival(player, ctx)
	player.feels(near)
	_dir = move.normalized()
	_turns = turning
	_last = false
	return _push(d, player, ctx.ball, move, mode, wait)


## At every step until it is there.
func goes_on(d: Dribbling, player: Player, ball: BallPhysics, move: Vector3, mode: Dribbling.Mode, left: float, turning: bool) -> void:
	var late := left <= _n("touch_aim_last", 0.05)
	if turning == _turns and (late == _last) and move.normalized().dot(_dir) > cos(deg_to_rad(_n("touch_aim_degrees", 12.0))):
		return
	_dir = move.normalized()
	_turns = turning
	_last = late
	player.aim_touch(_push(d, player, ball, move, mode, left))


## The nearest opponent on his feet, from him (flat); ZERO: none nearer than touch_sees (m).
static func rival(player: Player, ctx: MatchContext) -> Vector3:
	var nearest := Vector3.ZERO
	var far := _n("touch_sees", 2.5)
	for other: Player in player.team.opponent.players if player.team != null and player.team.opponent != null else []:
		var away := Steering.flat(other.position - player.position)
		if away.length() < far and other.down_time <= 0.0:
			far = away.length()
			nearest = away
	return nearest


func _push(d: Dribbling, player: Player, ball: BallPhysics, move: Vector3, mode: Dribbling.Mode, left: float) -> Vector3:
	var rolls := Steering.flat(ball.velocity)
	var his := Steering.flat(player.motion.velocity)
	var there := Steering.flat(ball.position - player.position) + (rolls - his) * left
	var dir := d._bends._into_curve(_dir, mode)
	var goes: Vector3
	if _turns:
		_plan.make(player, there, dir * move.length(), mode, DribblePace.of(mode, "reach"), DribblePace.of(mode, "meets"), _n("dribble_ball_friction", 3.0))
		goes = _plan.velocity
	else:
		goes = dir * (maxf(0.0, his.dot(dir)) + _n("touch_aim_push", 1.5)) - (there - dir * there.dot(dir)) * _n("dribble_touch_centering", 2.5)
	var change := goes - rolls
	return change.normalized() if change.length() > 0.2 else dir


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
