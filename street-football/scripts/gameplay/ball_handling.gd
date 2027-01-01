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
## Shot type read while SHOOT is held (a slide on the button), kept for the release.
var _shot_type: String = ""
## The leg asked for the kick that waits or is being charged (PlayerIntent.kick_foot); 0: his own choice.
var kick_foot: float = 0.0
## The post a curled shot goes to (+1 / -1 in z), kept from the moment it is asked; 0: none.
var curl_side: float = 0.0
## The side of the slide on SHOOT for a curled shot (PlayerIntent.curl_to), kept with curl_side.
var curl_to: float = 0.0
## Kick count of the last ball he tried to take from the air (one first touch per kick).
var _air_kick: int = -1
## Its parts: what is asked, the kick that waits, taking a ball.
var _hears: AskedKick = AskedKick.new()
var _asked: QueuedKick = QueuedKick.new()
var _takes: BallTaking = BallTaking.new()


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
	_asked._queued = ""
	_skill_wait = -1.0
	_asked._queue_timer = 0.0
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
	return _swing.active() and _asked._queued in ["pass", "through", BackHeel.KIND] and player.ball != null \
		and player.flat_distance_to(player.ball.position) < _cfg("kick_swing_slow_room", 0.75)


## CLEAR is held, or waits for the ball.
func clears_soon() -> bool:
	return held_kick.kind == "clear" or _asked._queued == "clear"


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
	elif _asked._queued.is_empty() and not bar_shown():
		kick_foot = 0.0
		curl_side = 0.0
		curl_to = 0.0
	if _asked._queued != "shot" or _asked._queued_shot_type == "chip" or _cooldown > 0.0:
		# Another kick asked while the volley is on its way: he gives the volley up.
		_volley.reset()
	elif _volley.active(ctx) or not (_swing.active() or _first_touch.kicking(ctx)):
		_volley.watch(player, ctx, _asked._kick_way(player, ctx), delta)
	if _cooldown <= 0.0:
		var movement := _asked._movement()
		if movement.is_empty():
			if not ((chest.comes(ctx) or _air_kick != ctx.possession.kick_count) and chest.watch(player, ctx, delta)):
				_air_touch.watch(player, ctx)
		elif chest.comes(ctx):
			chest.reset()
		if (not movement.is_empty() or not _air_touch.ready(ctx)) and not _volley.active(ctx) and not chest.comes(ctx):
			_first_touch.watch(player, ctx, movement, _asked._kick_way(player, ctx))
	_takes._try_take(self, player, ctx)
	_hears._hear(self, player, ctx, delta)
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
		elif not dribbling.update(player, ctx, delta, not _asked._queued.is_empty(), is_charging or bar_shown()):
			possession.release(ball)
			_cooldown = _cfg("kick_cooldown", 0.35)
	elif chest.comes(ctx):
		# It flies to his chest: it does not bounce off him before.
		pass
	elif possession.holder == null or possession.holder.team != player.team:
		BodyBounce.apply(player, ctx)
	next_way = Vector3.ZERO if player.in_a_trick() or player.ball_in_hands else _asked.waiting_kick_way(player, ctx)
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
	if player.hands_time >= _cfg("keeper_hands_seconds", 6.0) and _asked._queued.is_empty():
		var outlet := KeeperOutlet.best(player, ctx)
		if outlet.is_empty():
			_asked._queue(self, "clear", Kicks.AUTO, KeeperOutlet.clear_way(player, ctx), true)
		else:
			var mate: Player = outlet["mate"]
			_asked._queue(self, "through" if bool(outlet["long"]) else "pass", Kicks.AUTO, Steering.flat(mate.position - player.position).normalized(), true)
			_asked._queued_mate = mate


func _tick_timers(delta: float, player: Player, ctx: MatchContext) -> void:
	_steps += 1
	_cooldown = maxf(0.0, _cooldown - delta)
	_tackle_cooldown = maxf(0.0, _tackle_cooldown - delta)
	_shoulder_cooldown = maxf(0.0, _shoulder_cooldown - delta)
	_skill_cooldown = maxf(0.0, _skill_cooldown - delta)
	player.placed_left = maxf(0.0, player.placed_left - delta)
	# A button pressed while the pass is still coming to him is not forgotten on the way.
	var early := player.selected and _asked._queue_timer > 0.0 and ctx.possession.holder == null and (ctx.possession.pass_target == player \
		or _asked._queued == "clear" and _asked._wait_left > 0.0)
	_asked._wait_left = maxf(0.0, _asked._wait_left - delta)
	if not early and not _volley.active(ctx):
		_asked._queue_timer = maxf(0.0, _asked._queue_timer - delta)
	if _asked._queue_timer <= 0.0:
		_asked._queued = ""
		_skill_wait = -1.0
		_swing.cancel()
		_volley.reset()


## He has the ball, or it rolls just ahead of him after his own touch (nobody holds it).
func _dribbling_it(player: Player, ctx: MatchContext) -> bool:
	var possession := ctx.possession
	if possession.holder == player:
		return true
	return possession.holder == null and possession.last_touch_team == player.team.index \
		and (possession.pass_target == null or possession.pass_target == player) \
		and player.flat_distance_to(ctx.ball.position) <= Config.get_value("skills", "skill_queue_reach", 2.0)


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


## A kick is asked for and waits until his foot can be there.
func has_queued_kick() -> bool:
	return _asked.has_queued_kick()


## Where it will go (ZERO: none waits).
func waiting_kick_way(player: Player, ctx: MatchContext) -> Vector3:
	return _asked.waiting_kick_way(player, ctx)


## The pass or the shot he is asking for now (AskedKick).
func asked_pass(player: Player) -> Dictionary:
	return _hears.asked_pass(self, player)


func asked_shot(player: Player, ctx: MatchContext) -> Dictionary:
	return _hears.asked_shot(self, player, ctx)


func aim_direction(player: Player, intent: PlayerIntent) -> Vector3:
	return _hears.aim_direction(player, intent)


func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
