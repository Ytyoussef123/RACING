class_name KickSwing
extends RefCounted
## The short swing of the leg before the ball leaves: a kick asked with the ball in reach starts the
## movement, and the ball goes when the foot meets it (kick_swing_seconds). A ball coming fast is hit
## first time, at once. Also picks the movement that suits the kick.
## Numbers: data/config/player.json (kick_swing_*).

## Seconds until the foot meets the ball; below 0: no swing in progress.
var _left: float = -1.0
## Seconds he has run on to get the ball at his foot before the swing (RunOn).
var _waited: float = 0.0
## The swing in progress is the cross from the wing (WingCross).
var _wing: bool = false
## The swing in progress is one of the user's chips on the run (ChipPass).
var _chip: bool = false
## The last step of a ground pass of an expert, or at a sprint, in progress (PassStep.choose), {} for another kick.
var _step: Dictionary = {}
## How much the ball of the pass in progress bends (PassWays), + to its left.
var bends: float = 0.0


func cancel() -> void:
	bends = 0.0
	_left = -1.0
	_waited = 0.0
	_step = {}


func active() -> bool:
	return _left >= 0.0


## Every frame while a kick waits with the ball in reach: true when the ball must be hit now.
func ready(player: Player, ctx: MatchContext, action: String, way: Vector3, delta: float) -> bool:
	if active():
		_left -= delta
		if _left > 0.0:
			if (_chip or HardShot.is_one(action)) and RunOn.running(player) and ctx.possession.holder == player:
				var rolls := HardShot.ball_speed(player.movement_shown(), Steering.flat(ctx.ball.position - player.position), Steering.flat(ctx.ball.velocity),
					Steering.flat(player.motion.velocity), _left, delta, way)
				ctx.ball.velocity.x = rolls.x
				ctx.ball.velocity.z = rolls.z
			if _wing and RunOn.running(player) and ctx.possession.holder == player:
				var rolls := WingCross.ball_speed(Steering.flat(ctx.ball.position - player.position), Steering.flat(ctx.ball.velocity),
					Steering.flat(player.motion.velocity), _left, delta)
				ctx.ball.velocity.x = rolls.x
				ctx.ball.velocity.z = rolls.z
			if not _step.is_empty() and ctx.possession.holder == player:
				var rolls := PassStep.ball_speed(_step["meets"], Steering.flat(ctx.ball.position - player.position), Steering.flat(ctx.ball.velocity),
					Steering.flat(player.motion.velocity), _left, delta)
				ctx.ball.velocity.x = rolls.x
				ctx.ball.velocity.z = rolls.z
			return false
		var kept := bends
		cancel()
		bends = kept
		return true
	if player.ball_in_hands:
		# The arm goes back first, or he drops the ball in front of his foot.
		_wing = false
		_chip = false
		_left = KeeperHands.release(player, ctx, action, way)
		return false
	var seconds := seconds_for(action)
	var chip := ChipPass.asked(player, ctx, action, way)
	_chip = not chip.is_empty()
	_wing = not _chip and WingCross.plays(player, action, way)
	var long := not _chip and not _wing and action == "pass_long" and LongPass.asked(player, ctx)
	if _chip:
		action = chip
	if _wing:
		# The end of his stride first, then the strike.
		action = WingCross.ACTION
		seconds = player.acts.last_step(action, way, seconds)
	elif HardShot.is_one(action):
		# One last step first: without it his leg would jump from his stride to behind him.
		seconds = player.acts.last_step(action, way, seconds)
	elif long:
		seconds = LongPass.swing()
	elif player.selected:
		# The person has already waited for his finger to lift: his kick leaves sooner.
		# With the ball still falling from his chest he has more time.
		seconds = minf(seconds, _n("chest_kick_lead", 0.2) if player.handling.chest.carries() else _n("kick_swing_button_max", 0.12))
	var closing := Steering.flat(ctx.ball.velocity - player.motion.velocity).length()
	if seconds <= 0.0 or player.ball_in_hands or closing > _n("kick_swing_max_ball_speed", 5.0) \
			or ctx.ball.position.y > _n("kick_swing_max_height", 0.35) and not player.handling.chest.carries():
		if RunOn.runs_off(player, ctx, _waited):
			_waited += delta
			return false
		# A fast ball is hit when it reaches the foot, which is already on its way (FirstTouch).
		return player.ball_in_hands or not FirstTouch.on_its_way(player, ctx)
	# A cross from the wing has its last step for that: the ball slows for his foot (WingCross.ball_speed).
	if not _wing and RunOn.still_far(player, ctx, seconds, _waited):
		_waited += delta
		return false
	# A chip leaves on the very step his look is ready for (HardShot.on_step), not one later by a rounding.
	_left = HardShot.on_step(action, seconds) - 0.001 if _chip else seconds
	if _wing:
		# The ball leaves on a whole step of the game, and his look is one step ahead: the foot is there at that very picture.
		seconds = (ceilf(seconds / delta) + 1.0) * delta
	if action == "pass" or action == "pass_long" or _chip:
		player.acts.passes(ctx, PassWays.lands(player, ctx) if action == "pass_long" else 0.0)
	var asked := SidePass.asked(player, ctx, true) if action == "pass" else {}
	_step = PassStep.choose(player, asked, ctx) if SidePass.steps(player) else {}
	if _step.is_empty() and asked.has("heel"):
		if _waited < PassStep.heel_waits():
			# Not with the ball or his feet as they are: in a moment.
			_waited += delta
			_left = -1.0
			return false
		_step = PassStep.choose(player, asked, ctx, true)
	if not _step.is_empty():
		# The ball leaves on a whole step of the game, and his foot is there at that very picture.
		seconds = ceilf(float(_step["lead"]) / delta - 0.001) * delta
		_left = seconds - 0.001
		asked.merge(_step)
	else:
		asked.merge(PassWays.choose(player, asked, ctx, seconds))
	bends = float(asked.get("bends", 0.0))
	player.acts.animate_kick(action, player.flat_distance_to(ctx.ball.position), seconds, way, asked)
	player.acts.swings_long(long)
	return false


## Seconds from the start of the movement until the foot meets the ball.
static func seconds_for(action: String) -> float:
	return float((Config.get_value("player", "kick_swing_seconds", {}) as Dictionary).get(action, 0.0))


## The movement for a kick waiting in BallHandling: its kind, in the air or not, the power (0..1) and
## the shot's type.
static func action_for(kind: String, lofted: bool, power: float, shot_type: String) -> String:
	match kind:
		BackHeel.KIND:
			return "pass"
		"pass", "through":
			return "pass_long" if lofted else "pass"
		"clear":
			return "kick_long"
	if shot_type == "chip":
		return "chip"
	if shot_type == "curl":
		return HardShot.CURL
	if shot_type == "low":
		return "kick_placed"
	return shot_for(power)


## Which shot plays at which power (the user's choice): a hard shot (HardShot varies them) above kick_swing_hard_shot of
## the bar, below it the strong shot from kick_swing_power_shot, and under that the light one.
static func shot_for(power: float) -> String:
	if power > _n("kick_swing_hard_shot", 0.5):
		return "kick_hard"
	return "kick_power" if power >= _n("kick_swing_power_shot", 0.25) else "kick"


## Where a waiting kick will go (flat): a pass goes to a teammate near its aim, a shot to its point.
static func way_for(kind: String, aim: Vector3, point: Vector3, player: Player, ctx: MatchContext) -> Vector3:
	var way := aim
	if kind == "pass" or kind == "through":
		var target := PassTargeting.choose(player, aim, ctx)
		if target != null:
			way = target.position - ctx.ball.position
	elif kind == "shot":
		way = point - ctx.ball.position
	return Steering.flat(way).normalized()


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
