class_name PlayerActs
extends RefCounted
## What his body is asked to play with the ball: which kick, with which foot, how long its last step takes (Player, PlayerAnimator).

var _p: Player
## Where the ball and he will be when his foot meets it (`meets_at`).
var _ball_then: Vector3 = Vector3.INF
var _him_then: Vector3 = Vector3.INF


func _init(who: Player) -> void:
	_p = who


## A kick's movement ("pass", "kick", "chip"...) with the preferred foot, which meets the ball in
## `lead` seconds, and goes along `way`. When it has already started (BallHandling), it goes on.
## `asked`: a ground pass as it will leave (SidePass.asked): it may be one of the user's own.
func animate_kick(action: String, reach: float, lead: float = 0.0, way: Vector3 = Vector3.ZERO, asked: Dictionary = {}) -> void:
	if lead <= 0.0 and _p._animator.striking():
		return
	var foot := KickStance.foot(_p, action, way)
	var movement := CrossKick.movement(_p, action, way)
	meets_at(asked.get("ball", Vector3.INF), asked.get("him", Vector3.INF))
	if not asked.is_empty() and (asked.has("ball") or SidePass.plays(_p, asked["way"], asked["pace"], lead)) and _p._animator.model != null:
		# An expert has chosen his foot and his moment already (PassStep).
		var side: float = asked.get("foot", _side_foot(asked["way"]))
		var across: float = asked.get("across", SidePass.across(_p.motion.facing, asked["way"], side))
		if asked.has("ball") or _p._animator.can_stand(asked["way"], across, side, lead, _p.position, _p.motion.velocity):
			_p._animator.pace = asked["pace"] if SidePass.steps(_p) and not BackHeel.behind(across) else INF
			way = asked["way"]
			foot = side
			movement = SidePass.CLIP
			_p._animator.across = across
			# How he gets to a ball farther away: SidePassGround, he does not lean to it.
			reach = 0.0
	if action == HardShot.ACTION:
		movement = _hard_shot(foot, lead)
		if _p.team != null:
			_p.team.hard_shots.append(movement)
			if _p.team.hard_shots.size() > 6:
				_p.team.hard_shots.pop_front()
	if lead > 0.0 and (action == HardShot.ACTION or ChipPass.is_one(action)):
		lead = HardShot.on_step(movement, lead)
	if not _p._animator.play(action, foot, reach, lead, way):
		return
	_p._animator.use_clip(movement)
	if movement == SidePass.CLIP:
		_p._animator.started_lead = SidePass.joins(lead)


## The kick just started meets a ball that only comes now (FirstTouch), not the one at his feet.
func plays_first_time() -> void:
	_p._animator.first_time = true


## The kick just started is the long pass of an expert: a full swing (KickShape).
func swings_long(on: bool) -> void:
	_p._animator.long_swing = on


## The foot for one of the user's own passes: the leg asked for, or the one that sends it across him.
func _side_foot(way: Vector3) -> float:
	if _p.handling.kick_foot != 0.0:
		return signf(_p.handling.kick_foot)
	return SidePass.foot(_p.motion.facing, way, -1.0 if _p.preferred_foot == "left" else 1.0, _p._animator.windup_side if _p._animator.held_way != Vector3.ZERO else 0.0)


## PassStep: the foot he would play that ground pass with, his size beside the skeleton of the movement, and whether he can stand upright
## for it in `lead` seconds, the ball and he at those places then (flat).
func pass_foot(way: Vector3) -> float:
	return _side_foot(way)


func pass_size() -> float:
	return _p._animator.model.recordings.size_for(_p._animator.model, SidePass.CLIP)


func stands_for(way: Vector3, across: float, foot: float, lead: float, ball_then: Vector3, him_then: Vector3) -> bool:
	return _p._animator.can_stand(way, across, foot, lead, _p.position, _p.motion.velocity, ball_then, him_then)


## The same places, looked for again in each step of the game until his foot is there (INF: as they go now).
func meets_at(ball_then: Vector3, him_then: Vector3) -> void:
	_ball_then = ball_then
	_him_then = him_then


## For his body at this picture, `part` (0..1) of the way through the last step: he and the ball are drawn so much behind where the game
## has them, and will be then.
func show_meeting(part: float) -> void:
	var known := _ball_then != Vector3.INF and is_instance_valid(_p.ball)
	_p._animator.meets = _ball_then + _p.ball.shown(part) - _p.ball.position if known else Vector3.INF
	_p._animator.meets_from = _him_then + _p.shown_position(part) - _p.position if known else Vector3.INF


## How fast (m/s, beside his body) the leg that kicks would have to go back to swing for a ball that leaves in `lead` seconds.
func swings_back(foot: float, lead: float) -> float:
	return 0.0 if _p._animator._driver == null else _p._animator._driver.swings_back(foot, lead, _p.position, _p.motion.facing)


## How far that foot is from the ball (m, over the ground).
func foot_from_ball(foot: float) -> float:
	return INF if _p._animator._driver == null else _p._animator._driver.foot_from_ball(foot, _p.motion.facing)


## Seconds his last step takes before a hard shot (HardShot) or a cross from the wing (WingCross), from the stride he is in.
func last_step(action: String, way: Vector3, usual: float) -> float:
	if _p._animator.model == null:
		return usual
	var foot := KickStance.foot(_p, action, way)
	if action == WingCross.ACTION:
		return _p._animator.model.stride.wing_step(foot)
	return _p._animator.model.stride.hard_step(_hard_shot(foot, usual) if action == HardShot.ACTION else action, foot)


## The leg his stride brings sooner for this movement, his `good` one when it does not matter much.
func stride_leg(action: String, good: float) -> float:
	if _p._animator.model == null:
		return good
	return good if _p._animator.model.stride.hard_step(action, good) <= _p._animator.model.stride.hard_step(action, -good) + float(Config.get_value("animation", "chip_good_leg_waits", 0.03)) else -good


## The leg (+1 right, -1 left) that will come forward in his stride `seconds` from now.
func leg_coming(seconds: float) -> float:
	return 1.0 if _p._animator.model == null else _p._animator.model.stride.swinging_foot(seconds)


func has_movement(clip: String) -> bool:
	return _p._animator.model != null and _p._animator.model.recordings.has_clip(clip)


## Which hard shot he plays now; with too little time for a last step, one that suits a first-time shot.
func _hard_shot(foot: float, lead: float) -> String:
	if _p._animator.model == null:
		return HardShot.ACTION
	var recent: Array[String] = []
	return _p._animator.model.stride.hard_shot(foot, lead < float(Config.get_value("animation", "hard_lead_min", 0.2)), recent if _p.team == null else _p.team.hard_shots)
