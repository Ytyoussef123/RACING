class_name BallHandling
extends RefCounted
## What one player does with the ball: take control (or steal a ball knocked too far ahead),
## dribble (see Dribbling), shoot (hold to charge), pass, through pass, clear (the kicks: Kicks),
## tackle, shoulder charge, and bounce the ball off the body.
## Power bar: SHOOT fills it from the press (shot_charge_time). PASS, THROUGH and CLEAR held by the
## human go on release (HeldKick): a tap keeps the automatic power, a longer hold the bar's; with
## the finger slid up, PASS and THROUGH play the ball in the air (Kicks.lofted).
## Kicks only happen with the ball within reach: a pass, through pass or shot asked when the ball
## is a little away is kept (with its aim) and played as soon as the ball is reached: first-time
## on an incoming ball, or at the next touch when dribbling.
## Player attributes (stat sheet) change control, shot power and accuracy, pass accuracy and the
## weak foot. Numbers: data/config/player.json and stat_effects.json.

var is_charging: bool = false
## 0..1 while the shoot button is held.
var shot_charge: float = 0.0
## PASS, THROUGH or CLEAR held by the human, with its power bar.
var held_kick: HeldKick = HeldKick.new()
var dribbling: Dribbling = Dribbling.new()
## A ball in the air taken on the chest.
var chest: ChestTouch = ChestTouch.new()

## Seconds he has had the ball (0 without it): just taken, it cannot be stolen yet (DribbleFeet.can_steal).
var time_on_ball: float = 0.0
## Standing tackle: seconds until his foot reaches the ball (< 0: none), see TackleRules.
var stab_left: float = -1.0

var _swing: KickSwing = KickSwing.new()
var _first_touch: FirstTouch = FirstTouch.new()
var _air_touch: AirTouch = AirTouch.new()
var _volley: Volley = Volley.new()
var _cooldown: float = 0.0
var _tackle_cooldown: float = 0.0
var _shoulder_cooldown: float = 0.0
var _skill_cooldown: float = 0.0
## The skill move asked by name (SPRINT slide) that waits, "" for a flick (`_queued_aim`).
var _queued_move: String = ""
## The game's steps when he began to go for an opponent's ball, and when he last could have it.
var _steal_from: int = 0
var _steal_last: int = -9
var _steps: int = 0
## Seconds until the foot is at the ball for the move that waits (below 0: it has not started).
var _skill_wait: float = -1.0
## Kick waiting for the ball: "" (none), "pass", "through", "heel" (BackHeel) or "shot".
var _queued: String = ""
var _queued_charge: float = 0.0
var _queued_lofted: bool = false
var _queued_aim: Vector3 = Vector3.ZERO
## The teammate a waiting pass or through pass is meant for (computer players), or null.
var _queued_mate: Player = null
## Who would get the back-heel he holds the button for.
var _heel_mate: Player = null
## For a queued shot: the point in the goal it is aimed at (ShotAim), and its type (ShotTypes).
var _queued_point: Vector3 = Vector3.ZERO
var _queued_shot_type: String = ""
## Shot type read while SHOOT is held (a slide on the button), kept for the release.
var _shot_type: String = ""
var _queue_timer: float = 0.0
## Seconds a clearance still waits for a ball nobody has.
var _wait_left: float = 0.0
## The leg asked for the kick that waits or is being charged (PlayerIntent.kick_foot); 0: his own choice.
var kick_foot: float = 0.0
## The post a curled shot goes to (+1 / -1 in z), kept from the moment it is asked; 0: none.
var curl_side: float = 0.0
## The side of the slide on SHOOT for a curled shot (PlayerIntent.curl_to), kept with curl_side.
var curl_to: float = 0.0
## Kick count of the last ball he tried to take from the air (one first touch per kick).
var _air_kick: int = -1


func reset() -> void:
	is_charging = false
	shot_charge = 0.0
	_shot_type = ""
	held_kick.reset()
	_air_kick = -1
	_cooldown = 0.0
	_tackle_cooldown = 0.0
	_shoulder_cooldown = 0.0
	_skill_cooldown = 0.0
	_queued = ""
	_skill_wait = -1.0
	_queue_timer = 0.0
	_swing.cancel()
	_first_touch.reset()
	_air_touch.reset()
	_volley.reset()
	chest.reset()
	stab_left = -1.0
	time_on_ball = 0.0
	dribbling.reset()


## Stops this player from taking the ball for a while (after a kick, or when beaten).
func block_control(seconds: float) -> void:
	_cooldown = maxf(_cooldown, seconds)


## Where the kick that waits for the ball will go (look only: the body opens before it).
var next_way: Vector3 = Vector3.ZERO
## The pass he holds the button for, when he stands: SidePass.asked (look only).
var held_pass: Dictionary = {}


## His leg swings for a pass and the ball is close enough: he shortens his last steps (Player.move).
func steps_in(player: Player) -> bool:
	return _swing.active() and _queued in ["pass", "through", BackHeel.KIND] and player.ball != null \
		and player.flat_distance_to(player.ball.position) < _cfg("kick_swing_slow_room", 0.75)


## CLEAR is held, or waits for the ball.
func clears_soon() -> bool:
	return held_kick.kind == "clear" or _queued == "clear"


func has_queued_kick() -> bool:
	return not _queued.is_empty()


## The pass or through pass he is asking for, held or waiting for the ball ({}: none): "kind", "power",
## "lofted", "aim" and "mate" (the teammate the computer chose, or null). PassPreview shows it.
func asked_pass(player: Player) -> Dictionary:
	if held_kick.kind in ["pass", "through"]:
		if held_kick.kind == "pass" and BackHeel.asked(player):
			return {"kind": BackHeel.KIND, "power": Kicks.AUTO, "lofted": false, "aim": aim_direction(player, player.intent), "mate": _heel_mate}
		return {"kind": held_kick.kind, "power": held_kick.power(), "lofted": held_kick.lofted,
			"aim": aim_direction(player, player.intent), "mate": null}
	if _queued in ["pass", "through", BackHeel.KIND]:
		return {"kind": _queued, "power": _queued_charge, "lofted": _queued_lofted, "aim": _queued_aim, "mate": _queued_mate}
	return {}


## The shot he is asking for, held or waiting for the ball ({}: none): "point" in the goal and "type"
## (ShotTypes). PassPreview shows it.
func asked_shot(player: Player, ctx: MatchContext) -> Dictionary:
	if is_charging:
		return {"point": ShotAim.target(player, ctx, _stick(player.intent)), "type": _shot_type}
	if _queued == "shot":
		return {"point": _queued_point, "type": _queued_shot_type}
	return {}


## The power bar above the human's player: the shot charge, or a held pass, through or clear.
func bar_value() -> float:
	return shot_charge if is_charging else held_kick.bar_value()


func bar_shown() -> bool:
	return is_charging or held_kick.shown()


## His last kick has just left (he cannot retake the ball yet).
func just_kicked() -> bool:
	return _cooldown > 0.0


## After any kick (Kicks): the touch rhythm starts again and the ball cannot be retaken at once.
func after_kick() -> void:
	dribbling.reset()
	_cooldown = _cfg("kick_cooldown", 0.35)


func update(delta: float, player: Player, ctx: MatchContext) -> void:
	player.ball = ctx.ball
	time_on_ball = time_on_ball + delta if ctx.possession.holder == player else 0.0
	if player.is_down():
		_volley.reset()
		return
	TackleRules.stab_update(player, ctx, delta)
	TackleRules.slide_update(player, ctx, delta)
	_tick_timers(delta, player, ctx)
	var ball := ctx.ball
	var possession := ctx.possession
	var intent := player.intent
	# Kept from the frame it is asked: the leg does not change once the kick is on its way.
	if not _swing.active() and curl_side == 0.0 and intent.kick_foot != 0.0:
		kick_foot = intent.kick_foot
	elif _queued.is_empty() and not bar_shown():
		kick_foot = 0.0
		curl_side = 0.0
		curl_to = 0.0
	if _queued != "shot" or _queued_shot_type == "chip" or _cooldown > 0.0:
		# Another kick asked while the volley is on its way: he gives the volley up.
		_volley.reset()
	elif _volley.active(ctx) or not (_swing.active() or _first_touch.kicking(ctx)):
		_volley.watch(player, ctx, _kick_way(player, ctx), delta)
	if _cooldown <= 0.0:
		var movement := _movement()
		if movement.is_empty():
			if not ((chest.comes(ctx) or _air_kick != ctx.possession.kick_count) and chest.watch(player, ctx, delta)):
				_air_touch.watch(player, ctx)
		elif chest.comes(ctx):
			chest.reset()
		if (not movement.is_empty() or not _air_touch.ready(ctx)) and not _volley.active(ctx) and not chest.comes(ctx):
			_first_touch.watch(player, ctx, movement, _kick_way(player, ctx))
	_try_take(player, ctx)
	var aim := aim_direction(player, intent)
	var has_ball := possession.holder == player
	if intent.pass_pressed:
		_queue("pass", intent.kick_power, aim, has_ball, intent.pass_lofted)
		_queued_mate = intent.through_to
	elif intent.through_pressed:
		_queue("through", intent.kick_power, aim, has_ball, intent.through_lofted)
		_queued_mate = intent.through_to
	elif intent.clear_pressed:
		_queue("clear", Kicks.AUTO, aim, has_ball)
	# While his leg already swings at the ball (up to 0.4 s for a hard shot, a cross from the wing or a volley) a move does not take the kick away.
	elif intent.skill != Vector3.ZERO and has_ball and _skill_cooldown <= 0.0 and not _swing.active():
		_skill_cooldown = float(Config.get_value("skills", "cooldown", 1.0))
		_queue("skill", 0.0, intent.skill, true)
	elif not intent.skill_move.is_empty() and _skill_cooldown <= 0.0 and not _swing.active() and not _volley.active(ctx) and _dribbling_it(player, ctx):
		# Asked with SPRINT: also between two touches of his run (the ball rolls ahead, nobody holds
		# it); it waits a moment (kick_buffer_seconds) and is played when the ball is at his foot.
		_skill_cooldown = float(Config.get_value("skills", "cooldown", 1.0))
		_queue("skill", 0.0, Vector3.ZERO, false)
		_queued_move = intent.skill_move
	_heel_mate = BackHeel.plan(player, ctx, null, _heel_mate).get("mate") if held_kick.kind == "pass" and BackHeel.asked(player) else null
	var released := held_kick.update(intent, delta)
	if not released.is_empty():
		var heel := BackHeel.plan(player, ctx, _heel_mate) if released["kind"] == "pass" and BackHeel.asked(player) else {}
		if heel.is_empty():
			_queue(str(released["kind"]), float(released["power"]), aim, has_ball, bool(released["lofted"]))
		else:
			_queue(BackHeel.KIND, Kicks.AUTO, heel["way"], has_ball)
			_queued_mate = heel["mate"]
	if intent.shoulder_pressed and not has_ball:
		if _shoulder_cooldown <= 0.0:
			_shoulder_cooldown = _cfg("shoulder_cooldown", 1.0)
			ShoulderCharge.attempt(player, ctx)
	elif intent.tackle_pressed and not has_ball:
		if _tackle_cooldown <= 0.0:
			_tackle_cooldown = _cfg("tackle_cooldown", 0.8)
			TackleRules.attempt(player, ctx, intent.tackle_slide)
	elif not _queued.is_empty() and _can_kick(player, ctx):
		_kick_when_ready(player, ctx, delta)
	elif intent.shoot_held:
		is_charging = true
		shot_charge = minf(1.0, shot_charge + delta / maxf(0.01, _cfg("shot_charge_time", 0.9)))
		_curl_leg(player, ctx, intent.shot_type)
		_shot_type = intent.shot_type
	elif is_charging:
		var shot_point := ShotAim.target(player, ctx, _stick(intent))
		var shot_type := intent.shot_type if not intent.shot_type.is_empty() else _shot_type
		if possession.holder == null or possession.holder == player:
			_queue("shot", shot_charge, aim, has_ball)
			_queued_point = shot_point
			_queued_shot_type = shot_type
			_curl_leg(player, ctx, shot_type)
			if shot_type == "curl":
				# The post and the leg do not change while he takes his last step.
				curl_side = ShotTypes.curl_side(player, ctx)
		is_charging = false
		shot_charge = 0.0
		_shot_type = ""
		if not _queued.is_empty() and _can_kick(player, ctx):
			_kick_when_ready(player, ctx, delta)
	if player.in_a_trick() and (possession.holder != player or player.stun_timer > 0.0):
		player.roulette.cancel()
		player.trick.cancel()
	if possession.holder == player:
		if player.in_a_trick():
			dribbling.reset()
			if player.roulette.active:
				player.roulette.carry(player, ctx, delta)
			else:
				player.trick.carry(player, ctx, delta)
		elif player.ball_in_hands:
			_in_hands(player, ctx, delta)
		elif chest.carries():
			if not chest.carry(player, ctx, delta):
				dribbling.on_take()
		elif not dribbling.update(player, ctx, delta, not _queued.is_empty(), is_charging or bar_shown()):
			possession.release(ball)
			_cooldown = _cfg("kick_cooldown", 0.35)
	elif chest.comes(ctx):
		# It flies to his chest: it does not bounce off him before.
		pass
	elif possession.holder == null or possession.holder.team != player.team:
		BodyBounce.apply(player, ctx)
	next_way = Vector3.ZERO if player.in_a_trick() or player.ball_in_hands else waiting_kick_way(player, ctx)
	held_pass = SidePass.asked(player, ctx, false) if held_kick.kind in ["pass", "through"] and possession.holder == player else {}
	dribbling.active = possession.holder == player and not player.ball_in_hands and not player.in_a_trick()
	if player.ball_in_hands and possession.holder != player:
		player.ball_in_hands = false


## Keeper with the ball in his hands: hold it, put it down on a double tap, play it when the
## time in his hands is up (keeper_hands_seconds).
func _in_hands(player: Player, ctx: MatchContext, delta: float) -> void:
	if player.intent.drop_ball and not KeeperHands.placing(player):
		KeeperHands.drop(player)
	if KeeperHands.placing(player):
		KeeperHands.put_down(player, ctx, delta)
		return
	KeeperHands.hold(player, ctx)
	player.hands_time += delta
	if player.hands_time >= _cfg("keeper_hands_seconds", 6.0) and _queued.is_empty():
		var outlet := KeeperOutlet.best(player, ctx)
		if outlet.is_empty():
			_queue("clear", Kicks.AUTO, KeeperOutlet.clear_way(player, ctx), true)
		else:
			var mate: Player = outlet["mate"]
			_queue("through" if bool(outlet["long"]) else "pass", Kicks.AUTO, Steering.flat(mate.position - player.position).normalized(), true)
			_queued_mate = mate


func _tick_timers(delta: float, player: Player, ctx: MatchContext) -> void:
	_steps += 1
	_cooldown = maxf(0.0, _cooldown - delta)
	_tackle_cooldown = maxf(0.0, _tackle_cooldown - delta)
	_shoulder_cooldown = maxf(0.0, _shoulder_cooldown - delta)
	_skill_cooldown = maxf(0.0, _skill_cooldown - delta)
	player.placed_left = maxf(0.0, player.placed_left - delta)
	# A button pressed while the pass is still coming to him is not forgotten on the way.
	var early := player.selected and _queue_timer > 0.0 and ctx.possession.holder == null and (ctx.possession.pass_target == player \
		or _queued == "clear" and _wait_left > 0.0)
	_wait_left = maxf(0.0, _wait_left - delta)
	if not early and not _volley.active(ctx):
		_queue_timer = maxf(0.0, _queue_timer - delta)
	if _queue_timer <= 0.0:
		_queued = ""
		_skill_wait = -1.0
		_swing.cancel()
		_volley.reset()


## Takes a loose ball in control range, or steals one an opponent knocked too far ahead.
## A ball coming down from the air gets one first touch per kick (AirControl): clean, he takes it;
## heavy, it bounces off him.
func _try_take(player: Player, ctx: MatchContext) -> void:
	if _cooldown > 0.0 or player.stun_timer > 0.0 or player.ghost_timer > 0.0:
		return
	# About to hit it first time: he does not control it before.
	if not _queued.is_empty() and _queued != "skill" and (FirstTouch.on_its_way(player, ctx) or _volley.active(ctx)):
		return
	if chest.comes(ctx):
		_take_on_chest(player, ctx)
		return
	if AirControl.reachable(player, ctx):
		if _air_touch.waits(player, ctx):
			return
		if _air_kick == ctx.possession.kick_count:
			return
		_air_kick = ctx.possession.kick_count
		if not AirControl.first_touch(player, ctx):
			block_control(_cfg("air_heavy_touch_block", 0.4))
			return
	elif not _can_take(player, ctx):
		return
	var holder := ctx.possession.holder
	# Decided before the take (it forgets who passed last): a keeper's hands, not on a back-pass.
	var hands := KeeperHands.may_handle(player, ctx)
	var received := ctx.possession.last_kick_kind == "pass"
	if holder == null:
		var rolling := FirstTouch.fast(player, ctx)
		ctx.possession.take(player, ctx.ball)
		dribbling.on_take(rolling, ctx.ball.position.y - ctx.ball.radius, FirstControl.of(player) if received else FirstControl.Kind.USUAL)
	elif DribbleFeet.can_steal(player, ctx):
		if not _foot_is_there(player, ctx):
			return
		holder.handling.block_control(_cfg("dribble_steal_cooldown", 0.4))
		holder.handling.dribbling.reset()
		ctx.possession.take(player, ctx.ball)
		dribbling.on_take()
		ctx.stats.balls_won[player.team.index] += 1
	else:
		return
	if hands:
		KeeperHands.take(player, ctx)
	elif received and not _air_touch.ready(ctx):
		_first_touch.surprised(player, ctx)


## A ball that ran too far from its dribbler is taken with a foot: it comes to it first (dribble_steal_steps of the game).
func _foot_is_there(player: Player, ctx: MatchContext) -> bool:
	var step := _steps
	if step - _steal_last > 1:
		_steal_from = step
		player.animate_touch(DribbleFeet.foot_for(player, Steering.flat(ctx.ball.position - player.position)), _cfg("dribble_steal_steps", 5.0) / 60.0, true)
	_steal_last = step
	return step - _steal_from >= int(_cfg("dribble_steal_steps", 5.0))


## A ball on its way to his chest is his when it is there; with an opponent close to it, as soon as it is in reach, as any
## ball in the air. A heavy touch is as likely as with his foot.
func _take_on_chest(player: Player, ctx: MatchContext) -> void:
	if not chest.due() and (ChestBall.alone(player, ctx) or not AirControl.reachable(player, ctx)):
		return
	if _air_kick != ctx.possession.kick_count:
		_air_kick = ctx.possession.kick_count
		chest.clean = AirControl.is_clean(player, ctx)
	if chest.clean:
		ctx.possession.take(player, ctx.ball)
		dribbling.on_take()
	elif chest.due():
		chest.loses(player)
		AirControl.bounce_off(player, ctx, chest.way, chest.bounce_speed(player))
		block_control(_cfg("air_heavy_touch_block", 0.4))


## The leg of a curled shot (ShotTypes.curl_foot); given back when the finger slides on to another shot.
func _curl_leg(player: Player, ctx: MatchContext, shot_type: String) -> void:
	if shot_type == "curl":
		if player.intent.shot_type == "curl":
			curl_to = player.intent.curl_to
		kick_foot = ShotTypes.curl_foot(player, ctx)
	elif _shot_type == "curl":
		kick_foot = player.intent.kick_foot


func _queue(kind: String, charge: float, aim: Vector3, dribbling_now: bool, lofted: bool = false) -> void:
	if curl_side != 0.0:
		curl_side = 0.0
		kick_foot = 0.0
	_queued = kind
	_queued_charge = charge
	_queued_lofted = lofted
	_queued_aim = aim
	_queued_mate = null
	_queued_shot_type = ""
	_queued_move = ""
	_skill_wait = -1.0
	# A clearance waits while he runs to a ball nobody has.
	_wait_left = _cfg("clear_wait_seconds", 1.6) if kind == "clear" else 0.0
	_queue_timer = _cfg("kick_buffer_dribble_seconds", 1.2) if dribbling_now else _cfg("kick_buffer_seconds", 0.5)


## Swings the leg, then plays the waiting kick when the foot meets the ball (KickSwing).
func _kick_when_ready(player: Player, ctx: MatchContext, delta: float) -> void:
	if _volley.active(ctx):
		# The volley's foot is on its way: the ball leaves when it meets it.
		if not _volley.due(ctx):
			_queue_timer = maxf(_queue_timer, delta * 2.0)
			return
		_volley.reset()
		_play_queued(player, ctx)
		return
	if _queued == "skill":
		if _foot_goes_first(player, ctx, delta):
			_queue_timer = maxf(_queue_timer, delta * 2.0)
			return
	else:
		if not _swing.ready(player, ctx, KeeperHands.movement(_queued) if player.ball_in_hands else _movement(), _kick_way(player, ctx), delta):
			_queue_timer = maxf(_queue_timer, delta * 2.0)
			return
	_play_queued(player, ctx)


## A skill move plays the ball with a foot: it comes to the ball first, a tenth of a second, then the ball goes. True: on its way.
func _foot_goes_first(player: Player, ctx: MatchContext, delta: float) -> bool:
	if _skill_wait < 0.0:
		var move := SkillMoves.asked(player, ctx, _queued_move, _queued_aim)
		if move.is_empty() or move == "roulette" or TrickMove.is_one(move):
			return false
		_skill_wait = float(Config.get_value("skills", "foot_first_seconds", 0.1))
		player.animate_touch(DribbleFeet.foot_for(player, Steering.flat(ctx.ball.position - player.position)), _skill_wait, true)
		return true
	_skill_wait -= delta
	if _skill_wait > 0.0:
		return true
	_skill_wait = -1.0
	return false


## The movement of the kick that waits for the ball ("" when none).
func _movement() -> String:
	return "" if _queued.is_empty() or _queued == "skill" else KickSwing.action_for(_queued, _queued_lofted, _queued_charge, _queued_shot_type)


func _kick_way(player: Player, ctx: MatchContext) -> Vector3:
	if _queued == BackHeel.KIND:
		return BackHeel.plan(player, ctx, _queued_mate)["way"]
	if _queued_mate != null:
		return _queued_aim
	return KickSwing.way_for(_queued, _queued_aim, _queued_point, player, ctx)


## Where the pass, shot or clearance that waits for the ball will go (ZERO: none).
func waiting_kick_way(player: Player, ctx: MatchContext) -> Vector3:
	return Vector3.ZERO if _movement().is_empty() else _kick_way(player, ctx)


func _play_queued(player: Player, ctx: MatchContext) -> void:
	match _queued:
		"pass":
			if _queued_lofted and not player.ball_in_hands:
				Kicks.lofted(self, player, ctx, _queued_aim, _queued_charge, false)
			else:
				Kicks.pass_ball(self, player, ctx, _queued_aim, _queued_charge, _queued_mate)
		"through":
			if _queued_lofted and not player.ball_in_hands:
				Kicks.lofted(self, player, ctx, _queued_aim, _queued_charge, true)
			else:
				Kicks.through_ball(self, player, ctx, _queued_aim, _queued_charge, _queued_mate)
		BackHeel.KIND:
			BackHeel.kick(self, player, ctx, _queued_mate)
		"shot":
			Kicks.shoot(self, player, ctx, _queued_point, _queued_charge, _queued_shot_type)
		"clear":
			Kicks.clear(self, player, ctx, _queued_aim, _queued_charge)
		"skill":
			# A flick that makes no move (forward with nobody close), or a move by name that this
			# player cannot do, gives the cooldown back.
			var done := SkillMoves.perform_named(player, ctx, _queued_move) if not _queued_move.is_empty() \
				else SkillMoves.perform(player, ctx, _queued_aim)
			if done.is_empty():
				_skill_cooldown = 0.0
	_queued = ""
	_skill_wait = -1.0
	_queue_timer = 0.0
	is_charging = false
	shot_charge = 0.0


## He has the ball, or it rolls just ahead of him after his own touch (nobody holds it).
func _dribbling_it(player: Player, ctx: MatchContext) -> bool:
	var possession := ctx.possession
	if possession.holder == player:
		return true
	return possession.holder == null and possession.last_touch_team == player.team.index \
		and (possession.pass_target == null or possession.pass_target == player) \
		and player.flat_distance_to(ctx.ball.position) <= Config.get_value("skills", "skill_queue_reach", 2.0)


## Ball low enough, close enough and not too fast to control (ball control, jump), or to cut
## out when the other team played it last (interception).
func _can_take(player: Player, ctx: MatchContext) -> bool:
	var ball := ctx.ball
	if ball.position.y > player.stat("control_max_ball_height", _cfg("control_max_ball_height", 0.6)):
		return false
	var radius := player.stat("control_radius", _cfg("control_radius", 0.9))
	var last := ctx.possession.last_touch_team
	if ctx.possession.holder == null and last >= 0 and last != player.team.index:
		radius = player.stat("intercept_radius", radius)
		if player.team.tuning != null:
			radius *= player.team.tuning.intercept_reach
	if player.flat_distance_to(ball.position) > radius:
		return false
	if KeeperHands.foot_stops(player, ctx):
		return true
	var rel := Vector2(ball.velocity.x - player.motion.velocity.x, ball.velocity.z - player.motion.velocity.z)
	return rel.length() <= player.stat("control_max_relative_speed", _cfg("control_max_relative_speed", 17.0))


## True when this player can kick now: the ball (his own, or loose) is within reach.
func _can_kick(player: Player, ctx: MatchContext) -> bool:
	var holder := ctx.possession.holder
	if holder != null and holder != player or player.in_a_trick():
		return false
	if player.ball_in_hands:
		return true
	var ball := ctx.ball
	if ball.position.y > _cfg("kick_max_ball_height", 1.0) or chest.too_high(ball):
		return false
	return player.flat_distance_to(ball.position) <= _cfg("kick_reach", 1.1)


## The raw stick of the intent (its aim when set, else its move); ZERO when released.
static func _stick(intent: PlayerIntent) -> Vector3:
	var aim := Vector3(intent.aim.x, 0.0, intent.aim.z)
	return aim if aim.length() > 0.3 else Vector3(intent.move.x, 0.0, intent.move.z)


## Kick direction: the intent's aim if set, else its move direction, else where the player faces.
func aim_direction(player: Player, intent: PlayerIntent) -> Vector3:
	var aim := Vector3(intent.aim.x, 0.0, intent.aim.z)
	if aim.length() > 0.3:
		return aim.normalized()
	var flat := Vector3(intent.move.x, 0.0, intent.move.z)
	if flat.length() > 0.3:
		return flat.normalized()
	return player.motion.facing


func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
