class_name BallReach
extends RefCounted
## Layer 4, the ball: where his feet go for it (ModelDriver asks, LimbPlacer places them). The foot meets the ball at the contact of a touch
## or a kick and stays with it just before; a standing tackle pokes at it. Numbers: data/config/animation.json.

var _cfg: Dictionary = Config.get_section("animation")
## Where the ball was at the contact of the touch or kick in progress.
var _contact_at: Vector3 = Vector3.ZERO
var _ball_rolls: Vector3 = Vector3.ZERO
## Where the ball he controls comes from (flat).
var _from: Vector3 = Vector3.ZERO
## Room his hips make for the ball he holds (_make_room), and the clock of his weight on one leg then the other.
## Where he holds the ball in his hands.
var _held_at: Vector3 = Vector3.UP
## How much the foot of a slide goes to the ball.
var _slide_weight: float = 0.0
var _last_step: float = 0.0
## The foot that played the ball at the last picture, and how much.
var _foot_was: float = 0.0
var _weight_was: float = 0.0


## The leading foot of a slide goes to the ball when it is near, and on through the place where it took it.
func _slide_to_ball(d: ModelDriver, limbs: LimbPlacer) -> void:
	limbs.foot_side = d._a.side
	var wanted := 1.0 if d._a.poke_left > 0.0 else 0.0
	if d._slide.aims(d._a):
		var away := Vector3(d._a.ball_at.x - d._model.place().x, 0.0, d._a.ball_at.z - d._model.place().z)
		_contact_at = d._a.ball_at
		wanted = (1.0 - smoothstep(_slide_foot_near, _slide_foot_far, away.length())) * smoothstep(0.0, 0.18, d._a.action_time)
		if SlideTackle.playing(d._a):
			wanted = d._slide.foot_goes(d._a, away, wanted)
	limbs.foot_follows = not d._slide.aims(d._a)
	# It goes there and comes back as a leg does, not at once.
	_slide_weight = move_toward(_slide_weight, wanted, _last_step * (d._slide.foot_rate(d._a) if wanted > _slide_weight else _slide_foot_out_rate))
	limbs.foot_weight = smoothstep(0.0, 1.0, _slide_weight)
	limbs.foot_goal = _contact_at


## The foot meets the ball at the contact of a touch or a kick, and stays with it just before; a
## standing tackle pokes at it; the keeper's hands go to it when he dives or catches.
func _reach_for_ball(d: ModelDriver) -> void:
	var a := d._a
	var action := a.action
	var limbs := d._model.limbs
	limbs.foot_weight = 0.0
	limbs.hands_weight = 0.0
	limbs.foot_on_top = false
	limbs.foot_stretches = 0.0
	limbs.foot_rolls = false
	limbs.foot_folds = false
	limbs.foot_points = 0.0
	limbs.foot_low = action == "cut" or action.is_empty() and d._pivot > 0.05
	limbs.foot_follows = false
	limbs.foot_lands = false
	limbs.foot_rises = false
	limbs.knee_ahead = float(HardShot.value(a.clip, "hard_knee_ahead", 0.6)) if HardShot.is_one(action) else 0.0
	limbs.foot_open = 0.0
	if action == HardShot.CURL and a.lead > 0.0:
		# Turned out as the leg comes through, back after it has gone round the ball.
		var past := a.action_time - a.lead
		limbs.foot_open = deg_to_rad(float(HardShot.value(a.clip, "hard_foot_open", 35.0))) \
			* (smoothstep(-0.12, -0.02, past) if past < 0.0 else 1.0 - smoothstep(0.1, 0.35, past))
	limbs.foot_under = action == "receive_air"
	limbs.foot_inside = a.kick_way if action in ["pass", "pass_long", "cross_wing", "tackle_stand"] else Vector3.ZERO
	if a.clip == PassWays.DRIVEN:
		# The top of his foot behind the ball, his toes down.
		limbs.foot_inside = Vector3.ZERO
		limbs.foot_points = deg_to_rad(PassWays.driven("points"))
	elif a.clip == PassWays.OUTSIDE:
		limbs.foot_stretches = PassWays.outside("stretches")
	limbs.foot_heel = a.kick_way if a.clip == SidePass.CLIP and action == "pass" and BackHeel.behind(a.across) else Vector3.ZERO
	if action == "receive":
		# The inside of the foot faces the ball that comes; it keeps that when the ball is dead.
		if a.action_time <= a.lead and a.ball_speed.length() > 1.0:
			_from = -a.ball_speed.normalized()
		limbs.foot_inside = _from
	if not a.ball_known or a.throwing():
		return
	var contact := -1.0
	var time := 0.0
	if a.touch_time >= 0.0:
		contact = a.touch_lead
		time = a.touch_time
		limbs.foot_side = a.touch_side
		if a.touch_push != Vector3.ZERO:
			_plays_it_with(d, limbs)
	# He pushes the ball on before the end of his control or kick: that touch has the foot.
	var touch_again := contact >= 0.0 and a.lead > 0.0 and a.action_time - a.touch_time > a.lead + _reach_touch_again
	if touch_again:
		limbs.foot_under = false
		limbs.foot_inside = Vector3.ZERO
		limbs.foot_heel = Vector3.ZERO
	if not action.is_empty() and action != ChestTouch.ACTION and not touch_again and (a.lead > 0.0 or action == "tackle_stand"):
		contact = a.lead if a.lead > 0.0 else a.action_duration * 0.4
		time = a.action_time
		limbs.foot_side = a.side
	if contact >= 0.0:
		# Controlling it, the foot stays on the ball while it dies.
		var with_ball := 0.0 if touch_again else _receive_hold_seconds if action == "receive" else _receive_air_hold_seconds if action == "receive_air" else 0.0
		if action == WingCross.ACTION and not touch_again and time > contact - 0.008:
			# The ball has just left: his foot goes through the place where it was.
			if time <= contact + 0.008:
				_contact_at += Vector3(_ball_rolls.x, 0.0, _ball_rolls.z) / 60.0
		elif time <= contact + with_ball:
			_contact_at = a.ball_at
			_ball_rolls = a.ball_speed
			if not touch_again and HardShot.is_one(action) and time < contact and contact < float(HardShot.value(a.clip, "hard_lead_min", 0.2)):
				# First time: the ball that comes to him is met where it will be.
				_contact_at += a.ball_speed * (contact - time)
			if not touch_again and a.first_time and time < contact and (action == "pass" or action == "pass_long"):
				# Played first time, it is met where it will be: looked for where it is now, his leg leapt to it in the last two pictures.
				_contact_at += a.ball_speed * (contact - time)
			if not touch_again and action in ["receive", "receive_air", "volley"] and time < contact:
				# It waits where the ball comes, not running after it.
				_contact_at += a.ball_speed * (contact - time)
				if action in ["receive_air", "volley"]:
					_contact_at.y += a.ball_rise * (contact - time) - 0.5 * float(Config.get_value("ball", "gravity", 9.81)) * pow(contact - time, 2.0)
		var out := _reach_out_seconds
		var w := smoothstep(0.0, 1.0, time / contact) if time < contact else 1.0 - smoothstep(0.0, out, time - contact - with_ball)
		var ground := Vector3(_contact_at.x, 0.0, _contact_at.z).distance_to(Vector3(d._model.place().x, 0.0, d._model.place().z))
		if a.first_time and time < contact and not touch_again:
			# Seen from where he will be then.
			var there := d._model.place() + d._model.goes * (contact - time)
			ground = Vector3(_contact_at.x - there.x, 0.0, _contact_at.z - there.z).length()
		limbs.foot_goal = _contact_at
		if (action.is_empty() or touch_again) and a.move > 0.5:
			# Pushing it on as he runs: his stride brings the foot, only what is missing is added at the end, then it goes on and lands.
			limbs.foot_follows = time > contact
			limbs.foot_lands = time > contact
			if time < contact:
				w = pow(clampf(1.0 - (contact - time) / _touch_reach_seconds, 0.0, 1.0), 2.0)
		if a.touch_time >= 0.0 and action == "cut" and time < contact:
			# In a cut it leaves the ground as late as it can: until then it carries him.
			w = smoothstep(0.0, 1.0, 1.0 - (contact - time) / minf(contact, _touch_cut_seconds))
		if not touch_again and time < contact and action == "receive":
			# He waits on both feet: the foot goes out to the ball when it comes, it is not held out for it.
			w = smoothstep(_receive_reach_from, 1.0, time / contact)
		if not touch_again and time < contact and action in ModelDriver.SHOTS:
			# The leg swings back first: the foot goes to the ball in the last part.
			var late := float(HardShot.value(a.clip, "hard_reach_from", 0.65)) if HardShot.is_one(action) else _reach_kick_from
			if HardShot.is_one(action):
				# First time, his foot still needs a moment to come to the ball.
				late = clampf(1.0 - float(HardShot.value(a.clip, "hard_reach_seconds", 0.085)) / contact, 0.0, late)
			w = pow(clampf((time / contact - late) / (1.0 - late), 0.0, 1.0), 2.0)
		if not touch_again and (action == "pass" or action == "pass_long"):
			# The foot swings back first, comes faster and faster, and goes on a little after the ball.
			var through := maxf(0.0, time - contact)
			var long := action == "pass_long"
			var from := _reach_long_from if long else _reach_inside_from
			var last := clampf((time / contact - from) / (1.0 - from), 0.0, 1.0)
			limbs.foot_follows = through > 0.0
			w = last * last if through <= 0.0 else 1.0 - smoothstep(0.0, _reach_inside_out, through)
			if a.clip == SidePass.CLIP:
				# The movement brings the foot to the ball: only what is missing is added at the end, and it goes on through it.
				w = pow(clampf(1.0 - (contact - time) / ModelDriver._side("reach_seconds", 0.08), 0.0, 1.0), 2.0) if through <= 0.0 else 1.0 - smoothstep(0.0, ModelDriver._side("reach_out", 0.16), through)
			var reach := _reach_long_through if long else _reach_inside_through
			limbs.foot_goal += a.kick_way * reach * (1.0 - exp(-through * _strike_speed(d) / reach))
			if long:
				limbs.foot_goal.y += _reach_long_lift * smoothstep(0.0, 0.1, through)
		if not touch_again and action in ModelDriver.SHOTS and time > contact:
			# The leg goes on through the ball, it does not stop where the ball was.
			limbs.foot_follows = true
			# After a chip on the run it goes down, he lands on it.
			limbs.foot_rises = not ChipPass.is_one(action)
			limbs.foot_lands = ChipPass.is_one(action)
			w = 1.0 - smoothstep(0.0, float(HardShot.value(a.clip, "hard_reach_out", _reach_kick_out)), time - contact)
		if not touch_again and ChipPass.is_one(action):
			# His toes come under the back of the ball, not into it.
			limbs.foot_goal -= a.kick_way * float(HardShot.value(a.clip, "chip_toes_behind", 0.0)) \
				+ Vector3.UP * float(HardShot.value(a.clip, "chip_toes_under", 0.0))
		if not touch_again and action == Volley.ACTION:
			# The recording brings the foot across to the ball: only what is missing is added at the end, and it goes on through.
			limbs.foot_follows = time > contact
			w = pow(clampf(1.0 - (contact - time) / _volley_reach_seconds, 0.0, 1.0), 2.0) if time < contact else 1.0 - smoothstep(0.0, _volley_reach_out, time - contact)
		if not touch_again and action == WingCross.ACTION:
			# The movement brings the foot to the ball by itself: only what is missing is added at the end, and it goes on through it.
			limbs.foot_follows = time > contact
			w = pow(clampf(1.0 - (contact - time) / _wing_reach_seconds, 0.0, 1.0), 2.0) if time < contact else 1.0 - smoothstep(0.0, _wing_reach_out, time - contact)
		if not touch_again and time < contact and a.kick_way != Vector3.ZERO:
			# It meets the ball at full speed: just before, it is still behind it, it does not wait there.
			limbs.foot_goal -= a.kick_way * minf((contact - time) * _strike_speed(d), _reach_strike_most)
		if action.is_empty() or touch_again:
			d._model.stride.goes_on_to_ball(_last_step)
			w *= d._model.stride.touch_share
		limbs.foot_folds = a.touch_time >= 0.0 and (action.is_empty() or action == "cut" or touch_again)
		if limbs.foot_folds:
			limbs.foot_open = a._touches.opens * w
		elif a.clip == PassWays.OUTSIDE or a.clip == PassWays.DRIVEN:
			limbs.foot_open = a.plays.opens * w
		limbs.foot_weight = w * (1.0 - smoothstep(_reach_foot_near, _reach_foot_far, ground))
	if (a.sliding or _slide_weight > 0.0) and (action == "tackle_run" or action == "tackle"):
		_slide_to_ball(d, limbs)
	else:
		_slide_weight = 0.0
	if action == "roulette":
		d._holds._soles_on_ball(d, limbs)
	elif TrickMove.is_one(action):
		d._holds._trick_on_ball(d, limbs)
	d._holds._sole_rolls(d, limbs)
	if a.keeper and (_cfg.get("reach_hands_actions", []) as Array).has(action):
		var t := a.action_time / a.action_duration
		var near := 1.0 - smoothstep(_reach_hands_near, _reach_hands_far, a.ball_at.distance_to(d._model.place() + Vector3.UP))
		limbs.hands_goal = a.ball_at
		limbs.hands_weight = near * RigPose.envelope(clampf(t, 0.0, 1.0), 0.15, 0.8)
		# Putting the ball down: his hands do not leave it before it is on the ground.
		if action == "place" and a.holding:
			limbs.hands_weight = 1.0
		elif a.holding:
			# Once he has it, his hands stay on it until he throws it: it does not float in front of him.
			limbs.hands_weight = maxf(limbs.hands_weight, near * smoothstep(0.0, 0.15, t))
	elif a.holding:
		limbs.hands_goal = a.ball_at
		limbs.hands_weight = 1.0
		if action == KeeperHands.DROP_KICK:
			# He lets the ball fall in front of his foot: his hands stay on it until it falls.
			var opens := a.lead - BallInHand.falls(_held_at)
			limbs.hands_weight = 1.0 - smoothstep(opens, opens + _keeper_opens_seconds, a.action_time)
		else:
			_held_at = a.ball_at


## The part of the shoe that was chosen for this touch (TouchChoice): its inside or its outside square behind the ball, the farther the ball the
## nearer to his toes; the sole on top of it; else the toes.
func _plays_it_with(d: ModelDriver, limbs: LimbPlacer) -> void:
	var part := d._a._touches.part
	limbs.foot_on_top = part == TouchChoice.SOLE
	limbs.foot_rolls = limbs.foot_on_top
	if part == TouchChoice.LACES:
		limbs.foot_points = deg_to_rad(TouchChoice.number("laces_points"))
	if part == TouchChoice.INSIDE or part == TouchChoice.OUTSIDE:
		limbs.foot_inside = d._a.touch_push
		limbs.foot_stretches = smoothstep(_touch_inside_near, _touch_inside_far, Vector2(d._a.ball_at.x - d._model.place().x, d._a.ball_at.z - d._model.place().z).length())
		if part == TouchChoice.OUTSIDE:
			limbs.foot_stretches = maxf(limbs.foot_stretches, _touch_outside_ahead)


## How fast the foot goes through the ball in this kick (m/s).
func _strike_speed(d: ModelDriver) -> float:
	if HardShot.is_one(d._a.action):
		return float(HardShot.value(d._a.clip, "hard_strike_speed", 0.0))
	if d._a.clip == SidePass.CLIP:
		return ModelDriver._side("strike_speed", 9.0)
	return float((_cfg.get("reach_strike_speeds", {}) as Dictionary).get(d._a.action, 0.0))


## Turning, a touch that comes before the last one is over: the foot that is on its way goes on from there, it does not fall back.
func _keeps_the_foot(d: ModelDriver, delta: float) -> void:
	var limbs := d._model.limbs
	if limbs.foot_low and limbs.foot_side == _foot_was:
		limbs.foot_weight = maxf(limbs.foot_weight, _weight_was - delta / _touch_lets_go)
	_foot_was = limbs.foot_side
	_weight_was = limbs.foot_weight


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _keeper_opens_seconds: float = _n("keeper_opens_seconds", 0.12)
var _reach_foot_far: float = _n("reach_foot_far", 1.15)
var _reach_foot_near: float = _n("reach_foot_near", 0.8)
var _reach_hands_far: float = _n("reach_hands_far", 2.4)
var _reach_hands_near: float = _n("reach_hands_near", 1.5)
var _reach_inside_from: float = _n("reach_inside_from", 0.5)
var _reach_inside_out: float = _n("reach_inside_out", 0.2)
var _reach_inside_through: float = _n("reach_inside_through", 0.25)
var _reach_kick_from: float = _n("reach_kick_from", 0.5)
var _reach_kick_out: float = _n("reach_kick_out", 0.2)
var _reach_long_from: float = _n("reach_long_from", 0.68)
var _reach_long_lift: float = _n("reach_long_lift", 0.14)
var _reach_long_through: float = _n("reach_long_through", 0.42)
var _reach_out_seconds: float = _n("reach_out_seconds", 0.1)
var _reach_strike_most: float = _n("reach_strike_most", 0.6)
var _reach_touch_again: float = _n("reach_touch_again", 0.1)
var _receive_air_hold_seconds: float = _n("receive_air_hold_seconds", 0.3)
var _receive_hold_seconds: float = _n("receive_hold_seconds", 0.18)
var _receive_reach_from: float = _n("receive_reach_from", 0.4)
var _slide_foot_far: float = _n("slide_foot_far", 1.7)
var _slide_foot_near: float = _n("slide_foot_near", 0.95)
var _slide_foot_out_rate: float = _n("slide_foot_out_rate", 3.5)
var _touch_inside_far: float = _n("touch_inside_far", 0.75)
var _touch_outside_ahead: float = _n("touch_outside_ahead", 0.5)
var _touch_inside_near: float = _n("touch_inside_near", 0.45)
var _touch_lets_go: float = _n("touch_lets_go", 0.12)
var _touch_reach_seconds: float = _n("touch_reach_seconds", 0.16)
var _touch_cut_seconds: float = _n("touch_cut_seconds", 0.14)
var _volley_reach_out: float = _n("volley_reach_out", 0.2)
var _volley_reach_seconds: float = _n("volley_reach_seconds", 0.12)
var _wing_reach_out: float = _n("wing_reach_out", 0.2)
var _wing_reach_seconds: float = _n("wing_reach_seconds", 0.1)
