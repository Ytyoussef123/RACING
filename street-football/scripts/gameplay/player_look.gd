class_name PlayerLook
extends RefCounted
## His body as it is drawn: what the game tells it at each picture, and where his hands and shoulders are then (Player, PlayerAnimator).

var _p: Player
var _in_hand := BallInHand.new()
var _grip := KeeperGrip.new()
## What keeps the ball he holds out of his body (look only).
var _held_room := BallRoom.new()
var _held_ball: bool = false


func _init(who: Player) -> void:
	_p = who


## Nobody sees him now, nor will at the next pictures, and he does nothing special: his body is worked out less often
## (it is most of the phone's work). The game itself does not change.
func _out_of_sight() -> bool:
	if _p.selected or _p.ball_in_hands or _p.handling.dribbling.active or not _p._animator.action.is_empty():
		return false
	var camera := _p.get_viewport().get_camera_3d()
	if camera == null:
		return false
	var margin := float(Config.get_value("performance", "out_of_sight_margin", 1.5))
	for off: Vector3 in [Vector3.ZERO, Vector3(margin, 0.0, 0.0), Vector3(-margin, 0.0, 0.0), Vector3(0.0, 0.0, margin),
			Vector3(0.0, 0.0, -margin), Vector3(0.0, _p.height + 0.5, 0.0)]:
		if camera.is_position_in_frustum(_p.position + off):
			return false
	return true


## Builds the body meshes if needed and animates the body for `delta` seconds (look only).
## Called every frame; tests that step the match by hand call it themselves.
func update_look(delta: float, part: float = 1.0) -> void:
	_p._rig.refresh()
	_p._animator.keeper = _p.is_keeper
	_p._animator.holding = _p.ball_in_hands
	_p._animator.awaiting = _p.reception.expecting()
	_p._animator.next_way = _p.handling.next_way
	_p._animator.has_ball = _p.handling.dribbling.active
	# With the ball, where he wants to take it; not the steps he makes to go to it (DribbleAssist).
	var goes := _p.intent.dribble_dir if _p.intent.dribble_dir != Vector3.ZERO and _p.handling.dribbling.active else _p.intent.move
	_p._animator.carries = goes if goes != _p.intent.move else Vector3.ZERO
	_p._animator.wanted = Vector3(goes.x, 0.0, goes.z) if not _p.is_keeper and _p.stun_timer <= 0.0 and _p.slide_time <= 0.0 else Vector3.ZERO
	_p._animator.goes_for = _p.motion.goal_speed()
	_p._animator.brakes = _p.motion.brakes()
	_p._animator.tired = Stamina.tired(_p)
	_p._animator._touches.good_foot = -1.0 if _p.preferred_foot == "left" else 1.0
	_p._animator.strafing = _p.intent.face.length() > 0.1 or _p.is_keeper
	_p._animator.pivot = _p.motion.spot.shown()
	_p._animator.pivot_left = _p.motion.spot.left
	_p._animator.watches = _p.ai.watch.active
	_p._animator.guarding = _p.intent.match_up_held and _p.intent.face.length() > 0.1
	_p._animator.sliding = _p.slide_time > 0.0
	_p._animator.slide_took = _p.slide_took
	_p._animator.slide_wins = is_instance_valid(_p.slide_wins)
	# Nobody has the ball yet in a warm-up: "ball != null" asked by several cores at once is not safe while it is null (BodyCrew).
	var ball_is := is_instance_valid(_p.ball)
	_p._animator.ball_known = ball_is
	_p._animator.team = _p.team
	_p._animator.rival = _p._contact_way if _p._contact_left > 0.0 and _p.down_time <= 0.0 else Vector3.ZERO
	_p._animator.duel = _p.footing.lean if _p.down_time <= 0.0 else 0.0
	_p._animator.rival_man = _p._contact_with if _p._animator.rival != Vector3.ZERO and is_instance_valid(_p._contact_with) else null
	_p._animator.holds = _p.footing.lean if is_instance_valid(_p.footing.held_by) and _p.down_time <= 0.0 else 0.0
	var shield := _p.handling.dribbling.shield
	if shield.near > 0.0 and _p._animator.holds <= 0.0 and is_instance_valid(shield.man) and _p.down_time <= 0.0:
		# Nobody leans on him yet: low already, his arm out to the man he keeps from the ball.
		_p._animator.rival_man = shield.man
		_p._animator.rival = Steering.flat(shield.man.position - _p.position).normalized()
		_p._animator.holds = shield.near * BallShield._n("shield_low", 0.6)
	if _p.acts.near != Vector3.ZERO and _p._animator.rival == Vector3.ZERO and _p.down_time <= 0.0:
		# He passes with a man on him: his arm is between them.
		_p._animator.rival = _p.acts.near.normalized()
	_p._animator.hurt = _p.injury_left > 0.0 and _p.down_time <= 0.0
	_p._animator.beat = float(_p.number + (_p.team.index * 7 if _p.team != null else 0))
	if ball_is:
		if _p.ball_in_hands and _p._animator.model != null and not _p._animator.throwing():
			_hold_under_chin(part, delta)
		_p._animator.ball_at = _p.ball.shown(part)
		_p._animator.ball_speed = Vector3(_p.ball.velocity.x, 0.0, _p.ball.velocity.z)
		_p._animator.ball_rise = _p.ball.velocity.y
		_p._animator.ball_meets = _p.handling.dribbling.next_touch(_p, _p.ball) if _p.handling.dribbling.active else -1.0
	if _p._watching:
		_p._animator.ball_known = true
		_p._animator.ball_at = _p._watched
		_p._animator.ball_speed = Vector3.ZERO
	_p._animator.gesture = _p.gesture
	_p._animator.gesture_at = _p.gesture_at
	_p._animator.calm = _p._watching
	_p._animator.chest = _p.handling.chest
	# A held kick winds the body up: the shot or clearance, or the pass.
	_p._animator.windup = ""
	_p._animator.windup_amount = 0.0
	_p._animator.pass_held = _p.handling.held_kick.kind in ["pass", "through"]
	_p._animator.pass_long = _p.handling.held_kick.lofted
	if _p._animator.pass_held:
		_p._animator.windup_side = KickStance.foot(_p, "pass_long" if _p._animator.pass_long else "pass", _p.handling.next_way)
	_hold_side_pass()
	_p.acts.show_meeting(part)
	if _p.handling.bar_shown():
		_p._animator.windup = "kick" if _p.handling.is_charging or _p.handling.held_kick.kind == "clear" else "pass"
		_p._animator.windup_amount = _p.handling.bar_value()
		if _p._animator.held_way == Vector3.ZERO:
			_p._animator.windup_side = KickStance.foot(_p, _p._animator.windup, Vector3.ZERO)
	# As he is drawn (_show_at): a move can turn him after that, the next picture shows it.
	_p._animator.update(delta, _p.motion.velocity, Vector3(sin(_p._body.rotation.y), 0.0, cos(_p._body.rotation.y)), _p.motion.turn_rate, _p.motion.top_speed(true))
	if _p.ball_in_hands and ball_is and _p._animator.model != null and _p._animator.throwing():
		_in_hand.see(_p._animator.model.places.hand(_p._animator.model, _p._animator.side), delta)
		_p.ball.in_hand = _in_hand.drawn(_p._animator.action_time)
		if _p.ball.in_hand == Vector3.INF:
			_p.ball.in_hand = _p.ball.shown(part)
		_p.ball.in_hand += _out_of_him(_p.ball.in_hand, delta)
	elif _in_hand.active():
		_in_hand.forget()
		if ball_is:
			_p.ball.in_hand = Vector3.INF
	elif ball_is and _p.ball_in_hands == false and _held_ball:
		_p.ball.in_hand = Vector3.INF
	if _p.ball_in_hands or _grip.active():
		_grip.finish(_p, delta, _p.ball.shown(part) + Vector3.UP * (_p._animator.model.ball_round - _p.ball.radius) if ball_is and _p.ball_in_hands and _p._animator.model != null else Vector3.INF)
	_held_ball = _p.ball_in_hands
	if _p._contact_left > 0.0 and _p._animator.model != null:
		_p._animator.model.places.keep_trunk(_p._animator.model, _p.shown_position(part))


## PASS is held and he stands: he waits for one of the user's own passes (SidePass), on the foot that will play it. Once he
## waits so he does not change his mind while the bar fills.
func _hold_side_pass() -> void:
	var held := _p.handling.held_pass
	var had := _p._animator.held_way != Vector3.ZERO
	if not _p._animator.pass_held or _p._animator.pass_long or held.is_empty() or not had and not SidePass.plays(_p, held["way"], held["pace"], 1.0):
		if not _p._animator.striking():
			_p._animator.held_way = Vector3.ZERO
		return
	_p._animator.windup_side = _p.acts._side_foot(held["way"])
	_p._animator.held_way = held["way"]
	_p._animator.held_across = SidePass.across(_p.motion.facing, held["way"], _p._animator.windup_side)


## The keeper gathers the ball: it comes up to his chest as his back does, not in front of his face (look only). His
## hands go to it (LimbPlacer) and lie on it (KeeperGrip).
func _hold_under_chin(part: float, delta: float) -> void:
	_p.ball.in_hand = Vector3.INF
	var at := _p.ball.shown(part)
	var over := at.y - (_p._animator.model.places.neck_height(_p._animator.model) - float(Config.get_value("player", "keeper_ball_under_neck", 0.3)))
	if over > 0.0 and not _p._animator.playing("dive"):
		at += Vector3.DOWN * minf(over, 0.35)
	_p.ball.in_hand = at + _out_of_him(at, delta)


## What keeps the ball he holds at `at` out of his chest and his legs, as he was at the last picture.
func _out_of_him(at: Vector3, delta: float) -> Vector3:
	var model := _p._animator.model
	var round := model.ball_round
	# On the ground after a dive his arms lie on it, too.
	return _held_room.out_of(delta, model.shape.trunk(_p._animator.playing("dive")) + model.shape.leg(0) + model.shape.leg(1), at + Vector3.UP * (round - _p.ball.radius),
		round + (0.0 if _p._animator.throwing() else float(Config.get_value("player", "keeper_ball_room", 0.03))), false)


## Where the ball in his hands is: with the hand that throws it, once the throw has begun (as shown), falling in front
## of his foot before he kicks it out, else `at`.
func thrown_ball(at: Vector3) -> Vector3:
	if _p._animator.action == KeeperHands.DROP_KICK and _p._animator.lead > 0.0:
		var way := _p._animator.kick_way if _p._animator.kick_way != Vector3.ZERO else _p.motion.facing
		return BallInHand.dropped(at, _p.position, way, maxf(0.0, _p._animator.lead - _p._animator.action_time))
	if not _p._animator.throwing() or _p._animator.model == null:
		return at
	return _in_hand.thrown(at, _p._animator.action_time, 1.0 / Engine.physics_ticks_per_second)


## Where he is drawn (x, z), and how his 3D body is turned (y, radians).
func drawn_at() -> Vector3:
	return Vector3(_p.position.x + _p._body.position.x, _p._body.rotation.y + _p._animator.model.turned(), _p.position.z + _p._body.position.z)


## GoalReplay shows him `at` a place he was in (flat), his 3D body turned by `yaw`. The kick-off puts him back in the game (reset_to).
func show_again(at: Vector3, yaw: float) -> void:
	_p.position = at
	_p._glide.begin(at, yaw)
	_p._show_at(Vector3.ZERO, yaw)
	_p._animator.model.turn(0.0)


## Where his shoulder is (world), on the side of `from`: for a hand that comes on it.
func shoulder_toward(from: Vector3) -> Vector3:
	if _p._animator.model == null:
		return _p.position + Vector3.UP * _p.height * 0.8
	return _p._animator.model.places.shoulder_toward(_p._animator.model, from)


## Where his skin is at this height (m, for a man of 1.75), on the side of `from` (world): for the hand of an opponent who leans on him.
func body_toward(from: Vector3, high: float, deep: float) -> Vector3:
	var place := _p.shown_position(Engine.get_physics_interpolation_fraction())
	if _p._animator.model == null:
		return place + Vector3.UP * high + Steering.flat(from - place).limit_length(deep)
	return _p._animator.model.places.body_toward(_p._animator.model, from, high, deep, place)
