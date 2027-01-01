class_name BallStance
extends RefCounted
## How he holds his body with the ball (look only): as he changes his way, brakes, sets off or takes a touch to the side he sinks
## on his knees, his hips go over to the side he wants to go, his feet stand wider and his arms open, the one on the outside
## almost level; going straight on he is tall again. Waiting for a ball that is nearly there he is ready, a little low.
## His back never goes to the front for it: he goes down with his knees.
## Read by ModelDriver, after everything else has asked the limbs for something. Numbers: data/config/animation.json ("with_ball").

## How low and how open he is (0..1), softly.
var low: float = 0.0
## Where his hips go over to (world, flat, 0..1 long): the way he pushes himself. It stays there as his body comes round under it.
var over: Vector3 = Vector3.ZERO
## How much each arm is opened (left, right).
var arms: Array[float] = [0.0, 0.0]

var _low_goes: float = 0.0
var _over_goes: Vector3 = Vector3.ZERO
var _open: float = 0.0
var _open_goes: float = 0.0
## How much his foot is on its way to the ball, softly.
var _reaches: float = 0.0
## His lean at the last picture (radians), and the share of the sinking he is given now.
var _leans: float = 0.0
var _sinks: float = 1.0
## How much of the wider stand of his feet he has (0..1).
var _widens: float = 1.0
## How much he leans on an opponent (0..1).
var _leans_on: float = 0.0
## How much of his lean he has room for (0..1).
var _has_room: float = 1.0
## Seconds left of a change of way: he does not stand up in the middle of it.
var _keeps: float = 0.0
var _last: Vector3 = Vector3.ZERO
## 0..1: he plays a pass first time (KickStance.soon), set by ModelDriver.
var first_time: float = 0.0
var _pushed: Vector3 = Vector3.ZERO


func reset() -> void:
	low = 0.0
	over = Vector3.ZERO
	arms = [0.0, 0.0]
	_low_goes = 0.0
	_over_goes = Vector3.ZERO
	_open = 0.0
	_open_goes = 0.0
	_keeps = 0.0
	_reaches = 0.0
	_leans_on = 0.0
	_has_room = 1.0
	_pushed = Vector3.ZERO


func update(delta: float, a: PlayerAnimator, model: ModelBody, velocity: Vector3) -> void:
	if delta <= 0.0:
		return
	if GetUp.playing(a):
		# He falls: the fall joins on to the body as it was seen last (PoseCarry), nothing of this is left in it.
		reset()
		_last = velocity
		model.balance = arms
		return
	var limbs := model.limbs
	_pushed = _pushed.lerp((velocity - _last) / delta, 1.0 - exp(-_push_rate * delta))
	_last = velocity
	var wanted := 0.0
	var side := Vector3.ZERO
	var open := 0.0
	if a.has_ball and not a.keeper and (a.action.is_empty() or a.action == "cut"):
		var speed := velocity.length()
		var turns := _turns(a, velocity, speed)
		var aside := _pushed - velocity.normalized() * _pushed.dot(velocity.normalized()) if speed > 0.3 else Vector3.ZERO
		turns = maxf(turns, smoothstep(_curve_from, _curve_full, aside.length()))
		turns = maxf(turns, a.pivot * _pivot_share)
		if turns > 0.5:
			_keeps = _keep_seconds
		var along := maxf(smoothstep(_brake_from, _brake_full, -a.accel) * _brake_share,
			smoothstep(_push_from, _push_full, a.accel) * (1.0 - smoothstep(_push_slow, _push_fast, speed)) * _push_share)
		# A sprint keeps the height and the arms of a sprint.
		var sprints := smoothstep(_sprint_from, _sprint_full, speed)
		wanted = maxf(_always * (1.0 - sprints), maxf(turns, along))
		if _keeps > 0.0:
			wanted = maxf(wanted, _keep_share)
		# Over to where he pushes himself: from the way he goes to the way he wants to go.
		var to := a.wanted.normalized() - velocity.normalized() * minf(1.0, speed) if a.wanted.length() > 0.3 else aside
		if to.length() > 0.01:
			side = to.normalized() * turns
		open = maxf(_arms_always, wanted) * lerpf(1.0, _arms_sprint, sprints)
	elif a.awaiting and not a.keeper and a.action.is_empty() and a.ball_known:
		var gap := Vector2(a.ball_at.x - model.place().x, a.ball_at.z - model.place().z).length()
		var comes := gap / maxf(1.0, a.ball_speed.length())
		wanted = _await_share * (1.0 - smoothstep(_await_near, _await_far, comes))
		open = wanted
	elif not a.keeper and (a.action.is_empty() or a.action == "cut") and a.pivot > 0.01:
		# Turning on the spot without the ball: low on the planted foot, his feet wide, his hands out.
		wanted = a.pivot * _alone_share
		open = wanted
	elif first_time > 0.0 and a.action_time < a.lead + _first_seconds:
		# A pass played first time: he sinks on the leg that carries him, so that the other one reaches the ball.
		wanted = first_time * _first_low
		open = first_time
	_leans_on = lerpf(_leans_on, maxf(a.holds, a.duel * _duel_run) if is_instance_valid(a.rival_man) and not a.keeper else 0.0, 1.0 - exp(-_duel_rate * delta))
	if _leans_on > 0.01:
		# Against an opponent he is low and leans into him, his other leg and his other arm far out.
		wanted = maxf(wanted, _duel_low * _leans_on)
		side = side * (1.0 - _leans_on) + a.rival * _leans_on
		open = maxf(open, _leans_on)
	_keeps = maxf(0.0, _keeps - delta)
	# Down fast, up again slowly; a spring without bounce, so that nothing starts with a jerk.
	var quick := not a.action.is_empty() and a.action != "cut"
	var sinks := _spring(delta, low, _low_goes, wanted, (_down_rate if first_time <= 0.0 else _first_rate) if wanted > low else _leave_rate if quick else _up_rate)
	low = clampf(sinks.x, 0.0, 1.0)
	_low_goes = sinks.y
	var goes := exp(-_side_rate * delta)
	var step := (_over_goes + (over - side) * _side_rate) * delta
	over = side + (over - side + step) * goes
	_over_goes = (_over_goes - step * _side_rate) * goes
	var arms_go := _spring(delta, _open, _open_goes, open, _arms_leave_rate if quick else _arms_rate)
	_open = clampf(arms_go.x, 0.0, 1.0)
	_open_goes = arms_go.y
	_ask(delta, a, model, limbs)


## The same at any number of pictures a second: where it is after `delta`, and how fast it goes.
static func _spring(delta: float, at: float, speed: float, wanted: float, rate: float) -> Vector2:
	var goes := exp(-rate * delta)
	var step := (speed + (at - wanted) * rate) * delta
	return Vector2(wanted + (at - wanted + step) * goes, (speed - step * rate) * goes)


## How much he is asking his body to go another way (0..1): seen in his stick before his speed has changed.
func _turns(a: PlayerAnimator, velocity: Vector3, speed: float) -> float:
	if a.wanted.length() < 0.3 or speed < 0.3:
		return 0.0
	return smoothstep(_turn_from, _turn_full, velocity.angle_to(a.wanted)) * smoothstep(_turn_slow, _turn_speed, speed)


func _ask(delta: float, a: PlayerAnimator, model: ModelBody, limbs: LimbPlacer) -> void:
	# His foot goes out to the ball: his body stays over the other one.
	_reaches = lerpf(_reaches, limbs.foot_weight, 1.0 - exp(-_reach_rate * delta))
	var free := 1.0 - _touch_keeps * _reaches
	# A cut is recorded low already.
	_sinks = lerpf(_sinks, 1.0 if a.action != "cut" else _back_low if TurnBack.playing(a) else _cut_share, 1.0 - exp(-_reach_rate * delta))
	# His feet stand where the recording of a turn back has them: wider, his knees would snap.
	_widens = lerpf(_widens, 0.0 if TurnBack.playing(a) else 1.0, 1.0 - exp(-_wide_rate * delta))
	limbs.sink = _crouch * low * _sinks
	var way := model.way()
	var left := Vector3(way.x.x, 0.0, way.x.z).normalized()
	var ahead := Vector3(way.z.x, 0.0, way.z.z).normalized()
	var aside := over.dot(left)
	# Little of it to the front: he is not to be seen falling forward.
	var along := over.dot(ahead)
	limbs.make_room += (left * aside + ahead * along * (_front_share if along > 0.0 else _back_share)) * _hips_over * free
	var lean := deg_to_rad(_lean) * aside * free
	lean = clampf(limbs.lean_side + lean, -deg_to_rad(_lean_most), deg_to_rad(_lean_most))
	# Against an opponent's body, whatever he leans for. Never all at once: his hips would jump.
	_has_room = move_toward(_has_room, _fits(a, model, limbs, left, lean) if is_instance_valid(a.rival_man) else 1.0, _room_rate * delta)
	limbs.make_room *= _has_room
	lean *= _has_room
	# A body does not swing over from one picture to the next, whatever asks for it.
	_leans = move_toward(_leans, lean, deg_to_rad(_lean_fastest) * delta) if low > 0.05 else lean
	limbs.lean_side = _leans
	limbs.head_level = minf(1.0, over.length()) * _head_level
	for i in range(2):
		if limbs.swing_out[i] == 0.0:
			limbs.swing_out[i] = deg_to_rad(_wide) * low * _widens
	# The arm away from the side he leans to goes up most.
	for i in range(2):
		# The arm between him and an opponent is the brace's.
		var others := 1.0 - maxf(model.open, maxf(model.brace if (i == 0) == (model.brace_side < 0.0) else 0.0, model.cheer))
		var away := clampf((aside if i == 1 else -aside) * 0.5 + 0.5, 0.0, 1.0)
		arms[i] = _open * _arms_weight * others
		if arms[i] <= 0.0:
			continue
		var stride := model.stride.over_right_leg() * (1.0 if i == 0 else -1.0) * a.move
		var high := low * smoothstep(0.3, 1.0, away)
		a.pose.blend_arm(-1.0 if i == 0 else 1.0, lerpf(_arm_forward, _arm_forward_high, high) + _arm_swing * stride,
			lerpf(lerpf(_arm_out, _arm_out_low, low), _arm_out_high, high), lerpf(_arm_elbow, _arm_elbow_high, high), 1.0)
	model.balance = arms


## How much of his lean (0..1) he has room for: against the other man, never into him. Looked at where his hips are and at his neck.
func _fits(a: PlayerAnimator, model: ModelBody, limbs: LimbPlacer, left: Vector3, lean: float) -> float:
	var here := model.place()
	var fits := 1.0
	for high: float in [_trunk_low, _trunk_high]:
		var him := a.rival_man.look.body_toward(here, high, 0.0)
		var to := Vector3(him.x - here.x, 0.0, him.z - here.z)
		var gap := to.length()
		if gap < 0.01:
			continue
		var goes := (limbs.make_room + left * sin(lean) * high).dot(to / gap)
		if goes > 0.01:
			fits = minf(fits, clampf((gap - _trunks_apart) / goes, 0.0, 1.0))
	return fits


## His hand comes on the opponent he leans on: on his chest, his side or his back, whatever is turned to him. After CheerArms.
func hand_on(a: PlayerAnimator, model: ModelBody, limbs: LimbPlacer) -> void:
	if _leans_on <= 0.02 or not is_instance_valid(a.rival_man):
		return
	limbs.touch_side = model.brace_side
	limbs.touch_goal = a.rival_man.look.body_toward(model.place(), _hand_height, _hand_deep)
	limbs.touch_weight = maxf(limbs.touch_weight, smoothstep(0.2, 1.0, _leans_on) * smoothstep(0.2, 0.9, a.brace))
	limbs.touch_down = (a.rival_man.look.body_toward(model.place(), _trunk_low, _hand_deep) - limbs.touch_goal).normalized()
	# The elbow hangs down and back on his own side: out to the side, it would go through the other man.
	limbs.touch_elbow = (Vector3.DOWN - a.rival * _elbow_back) * _elbow_down


## data/config/animation.json, "with_ball".
static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_value("animation", "with_ball", {})
	return float(_numbers.get(key, fallback))


var _always: float = _n("always", 0.2)
var _alone_share: float = _n("alone_share", 0.6)
var _arm_elbow: float = _n("arm_elbow", 48.0)
var _arm_elbow_high: float = _n("arm_elbow_high", 28.0)
var _arm_forward: float = _n("arm_forward", 4.0)
var _arm_forward_high: float = _n("arm_forward_high", -4.0)
var _arm_out: float = _n("arm_out", 24.0)
var _arm_out_high: float = _n("arm_out_high", 74.0)
var _arm_out_low: float = _n("arm_out_low", 40.0)
var _arm_swing: float = _n("arm_swing", 12.0)
var _arms_always: float = _n("arms_always", 0.6)
var _arms_leave_rate: float = _n("arms_leave_rate", 20.0)
var _arms_rate: float = _n("arms_rate", 11.0)
var _arms_sprint: float = _n("arms_sprint", 0.15)
var _arms_weight: float = _n("arms_weight", 0.85)
var _await_far: float = _n("await_far", 0.7)
var _await_near: float = _n("await_near", 0.3)
var _await_share: float = _n("await_share", 0.6)
var _back_low: float = _n("back_low", 0.0)
var _back_share: float = _n("back_share", 0.6)
var _brake_from: float = _n("brake_from", 3.0)
var _brake_full: float = _n("brake_full", 8.0)
var _brake_share: float = _n("brake_share", 0.8)
var _crouch: float = _n("crouch", 0.15)
var _curve_from: float = _n("curve_from", 3.0)
var _curve_full: float = _n("curve_full", 9.0)
var _cut_share: float = _n("cut_share", 0.6)
var _duel_low: float = _n("duel_low", 0.85)
var _duel_rate: float = _n("duel_rate", 9.0)
var _duel_run: float = _n("duel_run", 0.6)
var _down_rate: float = _n("down_rate", 18.0)
var _front_share: float = _n("front_share", 0.35)
var _elbow_back: float = _n("elbow_back", 0.5)
var _elbow_down: float = _n("elbow_down", 0.8)
var _hand_deep: float = _n("hand_deep", 0.29)
var _hand_height: float = _n("hand_height", 1.22)
var _head_level: float = _n("head_level", 0.6)
var _first_low: float = _n("first_low", 0.9)
var _first_rate: float = _n("first_rate", 26.0)
var _first_seconds: float = _n("first_seconds", 0.12)
var _hips_over: float = _n("hips_over", 0.1)
var _keep_seconds: float = _n("keep_seconds", 0.15)
var _keep_share: float = _n("keep_share", 0.7)
var _lean: float = _n("lean", 13.0)
var _lean_fastest: float = _n("lean_fastest", 90.0)
var _lean_most: float = _n("lean_most", 22.0)
var _leave_rate: float = _n("leave_rate", 45.0)
var _pivot_share: float = _n("pivot_share", 0.7)
var _push_fast: float = _n("push_fast", 6.0)
var _push_from: float = _n("push_from", 3.0)
var _push_full: float = _n("push_full", 7.0)
var _push_rate: float = _n("push_rate", 16.0)
var _push_share: float = _n("push_share", 0.7)
var _push_slow: float = _n("push_slow", 3.5)
var _reach_rate: float = _n("reach_rate", 6.0)
var _wide_rate: float = _n("wide_rate", 20.0)
var _room_rate: float = _n("room_rate", 6.0)
var _side_rate: float = _n("side_rate", 13.0)
var _sprint_from: float = _n("sprint_from", 4.5)
var _sprint_full: float = _n("sprint_full", 6.5)
var _touch_keeps: float = _n("touch_keeps", 0.45)
var _turn_from: float = deg_to_rad(_n("turn_from", 18.0))
var _turn_full: float = deg_to_rad(_n("turn_full", 70.0))
var _turn_slow: float = _n("turn_slow", 0.6)
var _turn_speed: float = _n("turn_speed", 1.8)
var _trunk_high: float = _n("trunk_high", 1.4)
var _trunk_low: float = _n("trunk_low", 0.98)
var _trunks_apart: float = _n("trunks_apart", 0.43)
var _up_rate: float = _n("up_rate", 7.0)
var _wide: float = _n("wide", 6.0)
