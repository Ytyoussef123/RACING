class_name DribbleTouch
extends RefCounted
## One touch: how hard and where his foot sends the ball ahead, or turns it with him (Dribbling, DribblePace).


## A touch ahead: the ball runs off a gap ahead of him at its farthest (DribblePace.gap; in a sprint _sprint_gap; a held kick
## keeps it run_on_gap away), whatever he does meanwhile: gathering speed, running steadily or slowing down.
## The computer's player who prepares a shot keeps a small extra speed (dribble_touch_extra_min).
func _touch(d: Dribbling, player: Player, ctx: MatchContext, to_ball: Vector3, dir: Vector3, player_along: float,
		mode: Dribbling.Mode, charging: bool) -> void:
	var ball := ctx.ball
	dir = d._bends._into_curve(dir, mode)
	var ahead := to_ball.dot(dir)
	var closer := player.stat("dribble_touch_extra_mult", 1.0)
	var easing := RunOn.easing(player)
	var farthest := DribblePace.gap(mode, closer)
	d._slows = DribblePace.of(mode, "slows")
	if mode == Dribbling.Mode.KNOCK_ON:
		farthest = DribblePace.of(mode, "gap")
	elif charging and player.selected:
		# A kick is held: he runs on with the ball near his foot, ready for the moment the finger lifts.
		farthest = _cfg("run_on_gap", 0.6) * closer
	elif easing > 0.0:
		# Out of his sprint he slows almost as much as the ball: a smaller push goes as far.
		farthest = _cfg("dribble_sprint_gap_short", 0.7) * closer
	elif mode == Dribbling.Mode.RUN:
		# A run at a walking pace (the computer's players, slowly on their way): the short touches of a walk.
		var pace := clampf(inverse_lerp(player.motion.walk_speed(true), player.motion.top_speed(false, true), maxf(player_along, player.motion.goal_speed())), 0.0, 1.0)
		farthest = lerpf(DribblePace.gap(Dribbling.Mode.WALK, closer), farthest, pace)
	elif mode == Dribbling.Mode.SPRINT:
		farthest = minf((_cfg("burst_gap", 1.15) if d._stops.burst else _sprint_gap(player, dir, player_along)) * closer, DribblePace.of(Dribbling.Mode.KNOCK_ON, "gap"))
	d._stops.burst = false
	if mode in [Dribbling.Mode.WALK, Dribbling.Mode.CALM] and d._aim.near != Vector3.ZERO and d._aim.near.length() < _cfg("tight_near", 2.0):
		# A defender is close: a small touch at every step, left, right, left, right.
		farthest = minf(farthest, DribblePace.of(mode, "reach") + _cfg("tight_runs", 0.06))
	var goes := player.motion.goal_speed()
	var gathers := _cfg("touch_gathers", 8.0)
	if goes < player_along:
		gathers = easing if easing > 0.0 else _cfg("deceleration", 11.0) * _cfg("touch_brakes_share", 0.8)
	var speed := player_along + _cfg("dribble_touch_extra_min", 1.2) * closer if charging and not player.selected \
		else DribblePace.push(farthest, ahead, player_along, goes, gathers, d._slows)
	# Push along the wanted direction, steering the ball back onto the line in front of him.
	var lateral := to_ball - dir * to_ball.dot(dir)
	var v := dir * speed - lateral * _cfg("dribble_touch_centering", 2.5)
	ball.velocity.x = v.x
	ball.velocity.z = v.z
	d._touch_timer = _cfg("dribble_touch_interval", 0.2)
	d._long_touch = mode == Dribbling.Mode.KNOCK_ON
	d.sprint_touch = mode == Dribbling.Mode.SPRINT or mode == Dribbling.Mode.KNOCK_ON
	ctx.possession.touched(player)


## Poked past a defender with the tip of his shoe (ToePoke): he runs after it.
func _poked(d: Dribbling, player: Player, ctx: MatchContext) -> void:
	d._slows = DribblePace.of(Dribbling.Mode.SPRINT, "slows")
	d._touch_timer = _cfg("dribble_touch_interval", 0.2)
	d._meets_in = 0.0
	d._long_touch = true
	d.sprint_touch = true
	ctx.possession.touched(player)


## How far ahead a sprint touch sends the ball: dribble_sprint_gap at full sprint straight ahead,
## down to dribble_sprint_gap_short at run speed or when he bends his run by dribble_sprint_bend_degrees.
static func _sprint_gap(player: Player, dir: Vector3, player_along: float) -> float:
	var run := player.motion.top_speed(false, true)
	var sprint := player.motion.top_speed(true, true)
	var pace := clampf((player_along - run) / maxf(0.1, sprint - run), 0.0, 1.0)
	var straight := 1.0 - clampf(DribbleFeet._bend(player, dir) / _cfg("dribble_sprint_bend_degrees", 25.0), 0.0, 1.0)
	return lerpf(_cfg("dribble_sprint_gap_short", 0.7), DribblePace.of(Dribbling.Mode.SPRINT, "gap"), pace * straight)


## Extra slowing (m/s2) of a ball pushed far ahead in a sprint when he no longer runs after it: he
## slows down, turns away or wants to kick. The ball waits for his foot instead of running off.
func _check_friction(d: Dribbling, player: Player, ball: BallPhysics, to_ball: Vector3, dir: Vector3, mode: Dribbling.Mode, wants_kick: bool) -> float:
	if not d.sprint_touch or to_ball.length() <= _cfg("dribble_check_distance", 0.75):
		return 0.0
	var way := Steering.flat(ball.velocity)
	var turning := way.dot(dir) < way.length() * cos(deg_to_rad(_cfg("dribble_sprint_bend_degrees", 25.0)))
	# From the press on, before the finger lifts: the ball is already coming back when the leg swings.
	var pressed := player.intent.pass_held or player.intent.through_held or player.intent.shoot_held
	if turning and not wants_kick:
		# He brakes at once and slides on to it: it must not run away from his foot meanwhile.
		return _cfg("dribble_turn_check_friction", 20.0)
	return _cfg("dribble_check_friction", 9.0) if wants_kick or pressed or turning or not mode in [Dribbling.Mode.SPRINT, Dribbling.Mode.KNOCK_ON] else 0.0


## Turning with the ball: the touch sends it where he meets it again a moment later on his new way (TouchPlan), so it turns
## with him instead of being left at his side.
func _turn_touch(d: Dribbling, player: Player, ctx: MatchContext, to_ball: Vector3, move: Vector3, mode: Dribbling.Mode) -> void:
	var ball := ctx.ball
	var ahead := DribblePace.of(mode, "reach")
	var meets := DribblePace.of(mode, "meets")
	if d._directed:
		ahead = _cfg("directed_touch_ahead", 0.6)
		meets = _cfg("directed_touch_meets", 0.5)
	d._directed = false
	d._slows = _cfg("dribble_ball_friction", 3.0)
	d._plan.make(player, to_ball, d._bends._into_curve(move.normalized(), mode) * move.length(), mode, ahead, meets, d._slows)
	ball.velocity.x = d._plan.velocity.x
	ball.velocity.z = d._plan.velocity.z
	d._meets_in = d._plan.seconds
	d._meets_dir = move.normalized()
	d._touch_timer = _cfg("dribble_touch_interval", 0.2)
	d._long_touch = mode == Dribbling.Mode.KNOCK_ON
	d.sprint_touch = false
	ctx.possession.touched(player)


static func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
