class_name PlayerSteps
extends RefCounted
## One step of the game for him: down, led, sliding, in a trick, or going where his intent says (Player, PlayerMotion).

var _p: Player
## How he was asked to go in this step of the game (`goes_on`): the way, how fast of his speed (0..1), and the modes.
var _way: Vector3 = Vector3.ZERO
var _sprint: bool = false
var _walk: bool = false
var _knock_on: bool = false


func _init(who: Player) -> void:
	_p = who


## Moves the player with its current intent. dribbling: this player has the ball.
func move(delta: float, court: CourtData, dribbling: bool) -> void:
	_p._glide.begin(_p.position, _p._yaw())
	_p.stun_timer = maxf(0.0, _p.stun_timer - delta)
	_p.ghost_timer = maxf(0.0, _p.ghost_timer - delta)
	_p.injury_left = maxf(0.0, _p.injury_left - delta)
	_p._contact_left = maxf(0.0, _p._contact_left - delta)
	if _p.down_time > 0.0:
		# He falls on along his way, then stays there.
		_p.down_time = maxf(0.0, _p.down_time - delta)
		_p.falls._fall_way *= exp(-float(Config.get_value("player", "fall_slowing", 3.5)) * delta)
		_p.motion.velocity = _p.falls._fall_way
		_p.position += _p.motion.velocity * delta + _p.falls._get_up.step(delta)
		_p.clamp_to_court(court)
		_p._update_visual()
		return
	if _p.led:
		_p.motion.turn_rate = 0.0
		if _p._led_way != Vector3.ZERO:
			# He leans into his curve, not into a movement he makes with others.
			_p.motion.turn_rate = 0.0 if _p.held else _p.motion.facing.signed_angle_to(_p._led_way, Vector3.UP) / maxf(0.001, delta)
			_p.motion.facing = _p._led_way
		_p.position += _p.motion.velocity * delta
		_p.clamp_to_court(court)
		_p._update_visual()
		return
	if _p.slide_time > 0.0:
		# Sliding: he goes on along his way, slowing down, and cannot steer.
		_p.slide_time = maxf(0.0, _p.slide_time - delta)
		if _p.slide_took >= 0.0:
			_p.slide_took += delta
		_p.motion.velocity = _p.falls._slide_dir * _p.falls._slide_speed * (_p.slide_time / _p.falls._slide_total)
		_p.position += _p.motion.velocity * delta
		_p.clamp_to_court(court)
		_p._update_visual()
		return
	if _p.trick.may_end() and _p.trick.asked_out(_p.intent, _p.handling.has_queued_kick()):
		_p.trick.cancel()
		_p._animator.end_action()
	if (_p.in_a_trick() or _p.trick.runs_on) and _p.stun_timer <= 0.0:
		if _p.roulette.active:
			_p.roulette.step(_p, delta)
		else:
			_p.trick.step(_p, delta)
		_p.position += _p.motion.velocity * delta
		_p.clamp_to_court(court)
		_p._update_visual()
		return
	var dir := _p.intent.move
	if dir.length() > 0.1:
		_p.falls._get_up.stop()
	_p.position += _p.falls._get_up.step(delta)
	var sprint := _p.intent.sprint
	var walk := _p.intent.walk
	var knock_on := _p.intent.knock_on and dribbling
	if _p.injury_left > 0.0:
		dir *= float(Config.get_value("player", "injury_move_factor", 0.85))
		knock_on = false
	if _p.stun_timer > 0.0:
		dir *= _p._stun_move_factor
		sprint = false
		walk = false
		knock_on = false
	_way = dir
	_sprint = sprint
	_walk = walk
	_knock_on = knock_on
	if _p.handling.steps_in(_p) and not _p.is_keeper and not RunOn.running(_p):
		dir *= float(Config.get_value("player", "kick_swing_slow", 1.0))
		sprint = false
		knock_on = false
	_p.sprinting = (sprint or knock_on) and dir.length() > 0.2
	Stamina.update(_p, delta, _p.sprinting, walk or dir.length() < 0.2)
	# On the ground after a dive, he does not turn.
	var face := _p.motion.facing if _p.is_diving() else _p.intent.face
	if _p._animator.releasing():
		# He stands and looks where he throws it, not at the ball behind his shoulder.
		dir = Vector3.ZERO
		face = _p._animator.kick_way
	_p.motion.duel_mult = _p.footing.speed_mult()
	_p.motion.turn_factor *= _p.roulette.turn_share(delta)
	_p.motion.in_a_slide = _p.in_a_slide()
	_p.motion.soft_braking = RunOn.braking(_p, dribbling)
	if not dribbling and not _p.is_keeper and dir.length() < 0.05 and _p.motion.soft_braking <= 0.0:
		_p.motion.soft_braking = float(Config.get_value("player", "stop_braking", 0.0))
	_p.motion.calm_to = RunOn.calm_pace(_p) if dribbling and _p.intent.calm else 0.0
	_p.motion.at_once = _p.handling.has_queued_kick() or _p.handling.is_charging or not _p.handling.held_kick.kind.is_empty()
	_p.motion.keeps = _p.is_keeper
	_p.motion.spot.good_side = _p.handling.dribbling.shield.turns_to(_p, 1.0 if _p.preferred_foot == "left" else -1.0)
	_p.motion.step(delta, dir, sprint, dribbling, walk, knock_on, face)
	_p.position += _p.motion.velocity * delta
	if _p.ball_in_hands:
		KeeperHands.clamp_to_area(_p, court)
	_p.clamp_to_court(court)
	_p._update_visual()


## One more step of the game in thought (StepAhead): `thought`, a copy of his motion, goes on as he was asked to go in this step, with a
## pass on its way and the ball `gap` m from him.
func goes_on(thought: PlayerMotion, gap: float, dribbles: bool, delta: float) -> void:
	var near := gap < float(Config.get_value("player", "kick_swing_slow_room", 0.75)) and not _p.is_keeper and not RunOn.running(_p)
	var way := _way * float(Config.get_value("player", "kick_swing_slow", 1.0)) if near else _way
	thought.step(delta, way, _sprint and not near, dribbles, _walk, _knock_on and not near, _p.intent.face)
