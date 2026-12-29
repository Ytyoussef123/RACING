class_name Dribbling
extends RefCounted
## Dribbling with touches, like a real player: when moving, he knocks the ball a little ahead and
## catches up with it; sprinting knocks it further (faster, but riskier). Standing still or with
## the joystick released, the ball is stopped and kept at the feet. A ball knocked ahead of its
## dribbler can be stolen by an opponent who gets to it first.
## Each touch is done by a foot (Player.animate_touch): running onto the ball, the foot starts its
## swing a little before the ball is in reach (dribble_touch_windup) and the touch lands when the
## foot gets there; turning with the ball, it is touched at once with the foot on its side.
## Four modes, from the dribbler's intent (Mode): walk (soft joystick: tiny touches, ball at the
## feet), run (full joystick), sprint (SPRINT: long touches straight ahead at full speed, short ones
## while he speeds up, turns or slows down), knock-on (joystick pulled
## hard twice: the ball is pushed knock_on_distance ahead and he runs onto it, again and again).
## Numbers: data/config/player.json (dribble_*, knock_on_*).

enum Mode { WALK, RUN, SPRINT, KNOCK_ON }

var _touch_timer: float = 0.0
## Seconds until a started touch lands (the foot is on its way to the ball); 0 = none.
var _windup: float = 0.0
## The last touch was a knock-on push: the ball stays his (sprint leash) until his next touch, even
## if the knock-on mode ends while he chases it.
var _long_touch: bool = false
## The last touch was a sprint touch: the ball is checked if he slows down, turns or kicks (_check_friction).
var sprint_touch: bool = false
## The ball was just won (pass received, loose ball, steal): the first touch takes it with him.
var _fresh: bool = false
## Seconds a fast ball he has just taken may still roll to his foot; then seconds it takes to die there.
var _arriving: float = 0.0
var _dying: float = 0.0
var _was_rolling: bool = false
## A heavy first touch (FirstControl): seconds the ball rolls off his foot before he plays it again.
var _heavy: float = 0.0
var _bounced: bool = false
## A directed one: the first touch takes it further into his way.
var _directed: bool = false
## Seconds left to bring a ball taken in the air down to the ground.
var _cushion: float = 0.0
## Height at which the foot lets it drop (0: down to the ground).
var _release: float = 0.0
## He has the ball at his feet (look only, set by BallHandling).
var active: bool = false
## The touch on its way turns the ball instead of pushing it ahead.
var _turning: bool = false
## Bending his run: how fast the way he wants turns (radians per second), and that way at the last picture.
var _curve: float = 0.0
var _dir_was: Vector3 = Vector3.ZERO
## Seconds since the last flick of the stick.
var _steady: float = 0.0
## Turning on the spot (SpotTurn): how the ball comes round with him.
var _round: BallRound = BallRound.new()


func reset() -> void:
	_touch_timer = 0.0
	_windup = 0.0
	_long_touch = false
	sprint_touch = false
	_fresh = false
	_arriving = 0.0
	_dying = 0.0
	_heavy = 0.0
	_bounced = false
	_directed = false
	_cushion = 0.0
	_turning = false
	_curve = 0.0
	_dir_was = Vector3.ZERO
	_steady = 0.0
	_round.stop()
	active = false


## He has just taken the ball: his first touch, if he is on the move, sends it ahead of him even
## when he took it beside or a little behind him (he would otherwise run past it).
## `rolling`: it comes fast and is not at his foot yet; it is played when it gets there (FirstTouch).
## `height`: how high it is above the ground (it is brought down softly). `kind`: how he takes a pass (FirstControl).
func on_take(rolling: bool = false, height: float = 0.0, kind: FirstControl.Kind = FirstControl.Kind.USUAL) -> void:
	reset()
	_release = 0.0
	if height > _cfg("air_carry_from", 0.35):
		_cushion = _cfg("air_carry_seconds", 0.3)
		_release = _cfg("air_carry_release", 0.3)
	elif height > 0.12:
		_cushion = minf(2.0 * height / _cfg("air_cushion_speed", 2.4), _cfg("air_cushion_max", 0.32))
	_fresh = true
	_was_rolling = rolling
	_directed = rolling and kind == FirstControl.Kind.DIRECTED
	if rolling:
		_heavy = _cfg("heavy_bounce_seconds", 0.3) if kind == FirstControl.Kind.HEAVY else 0.0
		_arriving = _cfg("first_touch_max_wait", 0.15)
		_dying = _cfg("first_touch_die_seconds", 0.2)


## Runs every frame for the player who has the ball. Returns false when the ball got too far.
func update(player: Player, ctx: MatchContext, delta: float, kick_waiting: bool, charging: bool) -> bool:
	var ball := ctx.ball
	var to_ball := Steering.flat(ball.position - player.position)
	var dist := to_ball.length()
	var mode := mode_of(player, charging)
	var fast := mode == Mode.SPRINT or mode == Mode.KNOCK_ON or _long_touch
	if _cushion > 0.0:
		# Slower and slower on its way down: it does not bounce.
		ball.velocity.y = -2.0 * maxf(0.0, ball.position.y - maxf(ball.radius, _release)) / maxf(_cushion, delta * 2.0)
		_cushion -= delta
	if dist > (_cfg("dribble_leash_sprint", 3.6) if fast else _cfg("dribble_leash", 2.4)):
		return false
	if _arriving > 0.0:
		_arriving -= delta
		if FirstTouch.on_its_way(player, ctx):
			ball.controlled = false
			return true
		_arriving = 0.0
	if _heavy > 0.0:
		_heavy_touch(player, ctx, delta)
		return true
	var reach := _cfg("dribble_touch_reach", 0.75)
	var touch_reach := _reach_for(mode)
	# Where he wants to take the ball (DribbleAssist may be walking him to it first).
	var wanted := player.intent.dribble_dir if player.intent.dribble_dir != Vector3.ZERO else player.intent.move
	var move := Steering.flat(wanted)
	if player.intent.trap or move.length() < 0.2:
		_windup = 0.0
		_round.stop()
		if _dying > 0.0 and dist <= _cfg("dribble_first_touch_reach", 1.2):
			# The foot goes back with the ball, which dies against it.
			_dying -= delta
			_hold_at_feet(player, ball, 1.0 - exp(-_cfg("first_touch_die_rate", 40.0) * delta))
		elif dist <= reach:
			_hold_at_feet(player, ball)
		else:
			ball.controlled = false
			_slow_ball(ball, delta, _cfg("dribble_stop_friction", 8.0) + (_cfg("dribble_check_friction", 9.0) if sprint_touch else 0.0))
		return true
	_dying = 0.0
	ball.controlled = false
	var dir := move.normalized()
	_follow_curve(dir, delta)
	_slow_ball(ball, delta, _cfg("dribble_ball_friction", 3.0) + _check_friction(player, ball, to_ball, dir, mode, kick_waiting or charging))
	_touch_timer = maxf(0.0, _touch_timer - delta)
	if _round.active():
		if _round.goes_on(player, ball, dir, kick_waiting):
			if _round.step(player, ball, delta, dir, player.stat("dribble_touch_extra_mult", 1.0)):
				_long_touch = false
				sprint_touch = false
				ctx.possession.touched(player)
			_windup = 0.0
			_touch_timer = 0.0
			return true
		_round.stop()
	var ball_vel := Steering.flat(ball.velocity)
	var player_along := maxf(0.0, Steering.flat(player.motion.velocity).dot(dir))
	if _fresh:
		_fresh = false
		# A fast ball that is already at his foot as he takes it: played now, a moment later it is through his legs.
		var closing_in := ball_vel - Steering.flat(player.motion.velocity)
		_was_rolling = _was_rolling or closing_in.length() > _cfg("first_touch_min_speed", 4.0) and to_ball.dot(closing_in) < 0.0
		if not kick_waiting and (_was_rolling or to_ball.dot(dir) < _cfg("dribble_first_touch_ahead", 0.35)) \
				and dist <= _cfg("dribble_first_touch_reach", 1.2):
			if not _was_rolling:
				player.animate_touch(_foot(player, to_ball), 0.0)
			_turn_touch(player, ctx, to_ball, move, mode)
			return true
	if _windup > 0.0:
		_windup -= delta
		if mode == Mode.SPRINT and not _turning and _bend(player, dir) > _cfg("dribble_touch_redirect_degrees", 35.0):
			# He turned while the foot was on its way: the same touch turns the ball with him.
			_turning = true
		if _windup <= 0.0 and _turning and sprint_touch and dist > _cfg("dribble_sprint_turn_contact", 0.92) \
				and to_ball.dot(ball_vel - Steering.flat(player.motion.velocity)) < 0.0:
			# Still sliding on to it: the foot turns it a moment later, when it gets there.
			_windup = 0.001
		# The foot reaches the ball now (unless a kick takes over or the ball got away).
		if _windup <= 0.0 and _turning:
			_turning = false
			if not kick_waiting and dist <= _cfg("dribble_turn_reach", 1.0) * _cfg("dribble_turn_reach_margin", 1.15):
				_turn_touch(player, ctx, to_ball, move, mode)
		elif _windup <= 0.0 and not kick_waiting and dist <= touch_reach * _cfg("dribble_windup_reach_margin", 1.3):
			_touch(player, ctx, to_ball, dir, player_along, mode, charging)
		return true
	var redirect := cos(deg_to_rad(_cfg("dribble_touch_redirect_degrees", 35.0)))
	var off_course := ball_vel.length() > 0.5 and ball_vel.normalized().dot(dir) < redirect
	var behind := to_ball.dot(dir) < 0.15
	# Bending his run, the ball slips out to one side: the foot of that side takes it back while it is still near.
	var beside := mode == Mode.RUN and absf(_curve) > deg_to_rad(_cfg("dribble_curve_from_degrees", 40.0)) and (to_ball - dir * to_ball.dot(dir)).length() > _cfg("dribble_curve_beside", 0.3)
	# A change of direction does not wait as long as the next push.
	if kick_waiting or _touch_timer > (_cfg("dribble_touch_interval", 0.2) * 0.5 if off_course or beside else 0.0):
		return true
	if off_course or behind or beside:
		# Turning with the ball: touched at once, with the foot on its side, toward where he goes.
		if not kick_waiting and dist <= _cfg("dribble_turn_reach", 1.0) and _round.starts(player, to_ball, dir):
			return true
		if dist <= _cfg("dribble_turn_reach", 1.0):
			# At speed the foot needs a moment to get to the ball: it turns when the foot is there.
			var fast_turn := (off_course or beside) and Steering.flat(player.motion.velocity).length() > _cfg("dribble_turn_windup_speed", 2.5)
			# The same when the ball is not right at his feet: it does not turn before a foot has come to it.
			var wait := _cfg("dribble_turn_windup", 0.1) if fast_turn else _cfg("dribble_turn_windup_slow", 0.05) if dist > _cfg("dribble_turn_windup_from", 0.5) else 0.0
			player.animate_touch(_foot(player, to_ball), wait, true)
			if wait > 0.0:
				_windup = wait
				_turning = true
			else:
				_turn_touch(player, ctx, to_ball, move, mode)
		return true
	# It rolls away to one side (after a turn): a small touch brings it back in front of him at once,
	# rather than a detour to fetch it later.
	var drift := to_ball + ball_vel * _cfg("dribble_drift_seconds", 0.45)
	drift -= dir * drift.dot(dir)
	var astray := drift.length() > _cfg("dribble_drift_max", 0.4) and dist <= touch_reach * _cfg("dribble_windup_reach_margin", 1.3)
	if ball_vel.dot(dir) > player_along + 0.3 and not astray:
		return true
	# Running onto the ball: the swing starts when the ball will be in reach at the end of it.
	var lead := _cfg("dribble_touch_windup", 0.1)
	var closing := maxf(0.0, player_along - ball_vel.dot(dir))
	if dist - closing * lead > touch_reach and not astray:
		return true
	player.animate_touch(_foot(player, to_ball), lead)
	if lead <= 0.0:
		_touch(player, ctx, to_ball, dir, player_along, mode, charging)
	else:
		_windup = lead
	return true


## The ball does not die at a heavy foot: it rolls off it a little, and he has to go after it.
func _heavy_touch(player: Player, ctx: MatchContext, delta: float) -> void:
	var ball := ctx.ball
	ball.controlled = false
	if not _bounced:
		_bounced = true
		var next := player.intent.aim if Steering.flat(player.intent.aim).length() > 0.3 else player.intent.move
		var off := FirstControl.bounce(Steering.flat(ball.velocity), next)
		ball.velocity.x = off.x + player.motion.velocity.x * 0.5
		ball.velocity.z = off.z + player.motion.velocity.z * 0.5
		ctx.possession.touched(player)
	_slow_ball(ball, delta, _cfg("heavy_bounce_friction", 3.0))
	_heavy -= delta
	if _heavy <= 0.0:
		_fresh = false
		_dying = 0.0


## How fast he bends his run. A flick of the stick is a new way, not a bend: he has to bend for a moment before it counts.
func _follow_curve(dir: Vector3, delta: float) -> void:
	var turned := _dir_was.signed_angle_to(dir, Vector3.UP) if _dir_was != Vector3.ZERO else 0.0
	_dir_was = dir
	_steady = _steady + delta if absf(turned) < deg_to_rad(_cfg("dribble_curve_flick_speed", 260.0)) * delta else 0.0
	var share := smoothstep(0.1, _cfg("dribble_curve_steady", 0.3), _steady)
	_curve = lerpf(_curve, turned / maxf(delta, 0.001) * share, 1.0 - exp(-_cfg("dribble_curve_rate", 12.0) * delta)) if _steady > 0.0 else 0.0


## `dir` as it will be a moment later when he bends his run: the ball is pushed into the bend, not straight out of it.
## Sprinting he plays it far ahead and runs onto it.
func _into_curve(dir: Vector3, mode: Mode) -> Vector3:
	if mode != Mode.RUN and mode != Mode.WALK:
		return dir
	var most := deg_to_rad(_cfg("dribble_curve_most_degrees", 25.0))
	return dir.rotated(Vector3.UP, clampf(_curve * _cfg("dribble_curve_seconds", 0.18), -most, most))


## The dribbling mode from the dribbler's intent. Charging a shot never knocks the ball far.
static func mode_of(player: Player, charging: bool = false) -> Mode:
	var intent := player.intent
	if intent.knock_on and not charging:
		return Mode.KNOCK_ON
	if intent.sprint or intent.knock_on:
		return Mode.SPRINT
	if intent.walk:
		return Mode.WALK
	return Mode.RUN


## How close the ball must be (predicted) for the next touch, by mode.
static func _reach_for(mode: Mode) -> float:
	match mode:
		Mode.WALK:
			return _cfg("dribble_walk_reach", 0.42)
		Mode.SPRINT:
			return _cfg("dribble_sprint_reach", 0.5)
		Mode.KNOCK_ON:
			return _cfg("knock_on_reach", 0.6)
	return _cfg("dribble_run_reach", 0.55)


## True when `player` (an opponent of the dribbler) is closer to a ball knocked ahead of him, once
## the dribbler has had it for steal_wait seconds (AiTuning of the player's side).
static func can_steal(player: Player, ctx: MatchContext) -> bool:
	var holder := ctx.possession.holder
	# Caught in a dive, the ball is far from his feet: it is his all the same.
	if holder == null or holder.team == player.team or holder.ball_in_hands:
		return false
	if player.team.tuning != null and holder.handling.time_on_ball < player.team.tuning.steal_wait:
		return false
	# Leaning on him, he has to win the duel first: the carrier must stagger.
	if player.footing.just_leaned() and holder.footing.just_leaned() and holder.footing.stagger_left <= 0.0:
		return false
	var holder_dist := holder.flat_distance_to(ctx.ball.position)
	var exposed := holder.stat("dribble_exposed_distance", _cfg("dribble_exposed_distance", 0.8))
	return holder_dist > exposed and player.flat_distance_to(ctx.ball.position) < holder_dist


## A touch ahead: the ball gets the player's speed plus what takes it a gap ahead of him (its
## farthest point): dribble_walk_gap, dribble_run_gap and
## _sprint_gap (good dribblers a little closer, never beyond a knock-on), knock_on_distance (always exact).
## The computer's player who prepares a shot keeps a small extra speed (dribble_touch_extra_min).
func _touch(player: Player, ctx: MatchContext, to_ball: Vector3, dir: Vector3, player_along: float,
		mode: Mode, charging: bool) -> void:
	var ball := ctx.ball
	dir = _into_curve(dir, mode)
	if mode == Mode.RUN and not charging:
		# Starting off he gathers speed at once: pushed at the speed he has now, the ball would be under his feet.
		player_along += _cfg("dribble_start_push", 2.2) * (1.0 - smoothstep(0.5, 2.5, Steering.flat(player.motion.velocity).length()))
	var ahead := to_ball.dot(dir)
	var closer := player.stat("dribble_touch_extra_mult", 1.0)
	var extra: float
	if mode == Mode.KNOCK_ON:
		extra = _push_for_gap(_cfg("knock_on_distance", 1.3), ahead, player_along)
	elif RunOn.easing(player) > 0.0:
		# Out of his sprint he slows almost as much as the ball: a smaller push goes as far. Short
		# touches bring the ball back to his foot (a held kick keeps its own gap).
		extra = _push_for_gap((_cfg("run_on_gap", 0.75) if charging else _cfg("dribble_sprint_gap_short", 0.55)) * closer, ahead, player_along, RunOn.easing(player))
	elif charging and player.selected:
		# A kick is held: he runs on with the ball near his foot, ready for the moment the finger lifts.
		extra = _push_for_gap(_cfg("run_on_gap", 0.75) * closer, ahead, player_along)
	elif charging:
		extra = _cfg("dribble_touch_extra_min", 1.2) * closer
	elif mode == Mode.WALK:
		extra = _push_for_gap(_cfg("dribble_walk_gap", 0.45) * closer, ahead, player_along)
	elif mode == Mode.SPRINT:
		extra = _push_for_gap(minf(_sprint_gap(player, dir, player_along) * closer, _cfg("knock_on_distance", 1.3)), ahead, player_along)
	elif sprint_touch and player_along > player.motion.top_speed(false, true):
		# Just out of a sprint, still faster than a run: a short touch, he is slowing down.
		extra = _push_for_gap(_cfg("dribble_sprint_gap_short", 0.55) * closer, ahead, player_along)
	else:
		extra = _push_for_gap(_cfg("dribble_run_gap", 0.5) * closer, ahead, player_along)
	# Push along the wanted direction, steering the ball back onto the line in front of him.
	var lateral := to_ball - dir * to_ball.dot(dir)
	var v := dir * (player_along + extra) - lateral * _cfg("dribble_touch_centering", 2.5)
	ball.velocity.x = v.x
	ball.velocity.z = v.z
	_touch_timer = _cfg("dribble_touch_interval", 0.2)
	_long_touch = mode == Mode.KNOCK_ON
	sprint_touch = mode == Mode.SPRINT
	ctx.possession.touched(player)


## How far ahead a sprint touch sends the ball: dribble_sprint_gap at full sprint straight ahead,
## down to dribble_sprint_gap_short at run speed or when he bends his run by dribble_sprint_bend_degrees.
static func _sprint_gap(player: Player, dir: Vector3, player_along: float) -> float:
	var run := player.motion.top_speed(false, true)
	var sprint := player.motion.top_speed(true, true)
	var pace := clampf((player_along - run) / maxf(0.1, sprint - run), 0.0, 1.0)
	var straight := 1.0 - clampf(_bend(player, dir) / _cfg("dribble_sprint_bend_degrees", 25.0), 0.0, 1.0)
	return lerpf(_cfg("dribble_sprint_gap_short", 0.55), _cfg("dribble_sprint_gap", 1.1), pace * straight)


## Degrees between the way he runs and `dir` (0 when he hardly moves).
static func _bend(player: Player, dir: Vector3) -> float:
	var speed := Steering.flat(player.motion.velocity)
	return rad_to_deg(speed.angle_to(dir)) if speed.length() > 0.1 else 0.0


## Extra slowing (m/s2) of a ball pushed far ahead in a sprint when he no longer runs after it: he
## slows down, turns away or wants to kick. The ball waits for his foot instead of running off.
func _check_friction(player: Player, ball: BallPhysics, to_ball: Vector3, dir: Vector3, mode: Mode, wants_kick: bool) -> float:
	if not sprint_touch or to_ball.length() <= _cfg("dribble_check_distance", 0.75):
		return 0.0
	var way := Steering.flat(ball.velocity)
	var turning := way.dot(dir) < way.length() * cos(deg_to_rad(_cfg("dribble_sprint_bend_degrees", 25.0)))
	# From the press on, before the finger lifts: the ball is already coming back when the leg swings.
	var pressed := player.intent.pass_held or player.intent.through_held or player.intent.shoot_held
	if turning and not wants_kick:
		# He brakes at once and slides on to it: it must not run away from his foot meanwhile.
		return _cfg("dribble_turn_check_friction", 20.0)
	return _cfg("dribble_check_friction", 9.0) if wants_kick or pressed or turning or mode != Mode.SPRINT else 0.0


## Extra speed for a touch from `ahead` meters that sends the ball `gap` meters ahead of the
## player at its farthest: the ground slows it (dribble friction, rolling friction and drag at the
## player's speed) while he keeps his speed (or slows down himself, by `easing` m/s2).
static func _push_for_gap(gap: float, ahead: float, player_speed: float, easing: float = 0.0) -> float:
	var slowing := _cfg("dribble_ball_friction", 3.0) + float(Config.get_value("ball", "rolling_friction", 1.6)) \
		+ float(Config.get_value("ball", "rolling_drag", 0.25)) * player_speed
	slowing = maxf(0.5, slowing - easing)
	var room := maxf(0.0, gap - maxf(0.0, ahead))
	return minf(sqrt(2.0 * slowing * room), _cfg("dribble_max_push", 6.0))


## Turning with the ball: the touch sends it to a point just ahead of where the player will be
## once he has turned (his speed builds up toward the new direction while he still slides the old
## way), so the ball turns with him instead of being left at his side.
func _turn_touch(player: Player, ctx: MatchContext, to_ball: Vector3, move: Vector3, mode: Mode) -> void:
	var ball := ctx.ball
	var time := _cfg("dribble_turn_touch_time", 0.3)
	var dir := _into_curve(move.normalized(), mode)
	var player_vel := Steering.flat(player.motion.velocity)
	var target_speed: float
	var lead: float
	match mode:
		Mode.WALK:
			target_speed = player.motion.walk_speed(true)
			lead = _cfg("dribble_walk_turn_lead", 0.4) * player.stat("dribble_touch_extra_mult", 1.0)
		Mode.SPRINT:
			target_speed = player.motion.top_speed(true, true)
			lead = _cfg("dribble_sprint_turn_lead", 0.55) * player.stat("dribble_touch_extra_mult", 1.0)
		Mode.KNOCK_ON:
			target_speed = player.motion.knock_on_speed()
			lead = _cfg("knock_on_distance", 1.3)
		_:
			target_speed = move.limit_length(1.0).length() * player.motion.top_speed(false, true)
			lead = (_cfg("directed_touch_lead", 0.85) if _directed else _cfg("dribble_turn_touch_lead", 0.6)) * player.stat("dribble_touch_extra_mult", 1.0)
	_directed = false
	var target_vel := dir * target_speed
	# A sharper turn takes longer: the ball waits for him instead of leaving without him.
	# He brakes his old way while he builds up the new one (PlayerMotion shares his push between both).
	var change := target_vel - player_vel
	var braking := change.project(player_vel.normalized()) if player_vel.length() > 0.1 else change
	var whole := maxf(time, (braking.length() + (change - braking).length()) / maxf(1.0, _cfg("deceleration", 14.0)))
	# Turning on the spot he sets off when he has come round, not before.
	var waits := player.motion.spot.waits(player.motion.facing.angle_to(dir))
	whole += waits
	# The ball meets him during the turn, not at the end of it: it stays near the place where he turns.
	time = clampf(whole * _cfg("dribble_turn_meet_share", 0.55), time, _cfg("dribble_turn_touch_time_max", 0.55))
	var player_moves := player_vel * time + change / whole * time * time * 0.5
	var travel := player_moves + dir * lead - to_ball
	var distance := travel.length()
	if distance > 0.001:
		# Average speed over the time, plus what friction takes off on the way.
		var friction := _cfg("dribble_ball_friction", 3.0) + float(Config.get_value("ball", "rolling_friction", 1.6))
		var speed := distance / time + friction * time * 0.5
		if distance < friction * time * time * 0.5:
			# A short way: the ball dies there and waits for him.
			speed = sqrt(2.0 * friction * distance)
		# So it does when he has to come round first.
		speed = lerpf(speed, minf(speed, sqrt(2.0 * friction * distance)), clampf(waits / _cfg("dribble_turn_touch_time", 0.3), 0.0, 1.0))
		speed = minf(speed, _cfg("dribble_turn_touch_max_speed", 9.0))
		ball.velocity.x = travel.x / distance * speed
		ball.velocity.z = travel.z / distance * speed
	_touch_timer = _cfg("dribble_touch_interval", 0.2)
	_long_touch = mode == Mode.KNOCK_ON
	sprint_touch = false
	ctx.possession.touched(player)


## Foot for a touch: +1 right / -1 left, the one on the ball's side, else the preferred foot.
static func _foot(player: Player, to_ball: Vector3) -> float:
	var facing := player.motion.facing
	var side := to_ball.dot(Vector3(-facing.z, 0.0, facing.x))
	if absf(side) > _cfg("dribble_foot_side_offset", 0.12):
		return signf(side)
	return -1.0 if player.preferred_foot == "left" else 1.0


## Ball stopped under the sole: it follows the feet closely.
## `grip`: how much of its speed changes now (1: all).
func _hold_at_feet(player: Player, ball: BallPhysics, grip: float = 1.0) -> void:
	ball.controlled = true
	_long_touch = false
	sprint_touch = false
	var target := player.position + player.motion.facing * (_cfg("air_carry_distance", 0.6) if _cushion > 0.0 and _release > 0.0 else _cfg("dribble_distance", 0.55))
	var to_target := Vector3(target.x - ball.position.x, 0.0, target.z - ball.position.z)
	var v := player.motion.velocity + to_target * _cfg("dribble_stiffness", 14.0)
	ball.velocity.x = lerpf(ball.velocity.x, v.x, grip)
	ball.velocity.z = lerpf(ball.velocity.z, v.z, grip)


## Extra slowing of a dribbled ball on the ground (soft touches keep it close).
static func _slow_ball(ball: BallPhysics, delta: float, deceleration: float) -> void:
	if ball.position.y > ball.radius + 0.02:
		return
	var speed := Vector2(ball.velocity.x, ball.velocity.z).length()
	if speed < 0.0001:
		return
	var ratio := maxf(0.0, speed - deceleration * delta) / speed
	ball.velocity.x *= ratio
	ball.velocity.z *= ratio


static func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
