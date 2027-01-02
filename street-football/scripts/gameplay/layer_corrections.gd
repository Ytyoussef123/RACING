class_name LayerCorrections
extends RefCounted
## Layer 5, the corrections: what no body does is taken out of the pose, one thing after the other, each in its own class. The order matters:
## join, back, knees, feet held, legs apart, ground, limits of the joints, one foot down, ball, weight of the feet, soles, toes, lying, hands, arms, wrists.

var _carry: PoseCarry = PoseCarry.new()
var _hands: SoftHands = null
var _limits: JointLimits = null
var _around: HandsApart = null
var _ground: GroundKeeper = GroundKeeper.new()
var _palms: HandsDown = HandsDown.new()
var _hold: FootHold = FootHold.new()
var _weight: FootWeight = FootWeight.new()
var _skims: FootSkims = FootSkims.new()
var _one_down: OneFootDown = OneFootDown.new()
var _toes: ToeBend = ToeBend.new()
var _arms: ArmWeight = ArmWeight.new()
var _legs_apart: LegsApart = LegsApart.new()
var _ball_apart: BallApart = BallApart.new()
var _knees: KneeEase = KneeEase.new()


## `who`: the name of his file. `arms`: shoulder, upper arm, forearm and hand of each side; `legs`: LimbPlacer.legs.
func setup(clips: ClipBlender, who: String, arms: Array, legs: Array) -> void:
	_ground.setup(clips)
	_palms.setup(clips, who)
	_hold.setup(clips)
	_weight.setup(clips)
	_skims.setup(clips, legs)
	_legs_apart.setup(clips)
	_arms.setup(clips, arms)
	_around = HandsApart.new()
	if not _around.setup(clips):
		_around = null
	_limits = JointLimits.new()
	_limits.setup(clips)
	_hands = SoftHands.new()
	if not _hands.setup(clips):
		_hands = null
	_toes.setup(clips, legs)
	_one_down.setup(clips, legs)


func reset() -> void:
	_carry.reset()
	_knees.reset()
	if _limits != null:
		_limits.reset()
	_hold.reset()
	_weight.reset()
	_skims.reset()
	_one_down.reset()
	_toes.reset()
	_arms.reset()
	_legs_apart.reset()
	_ball_apart.reset()
	if _around != null:
		_around.reset()
	if _hands != null:
		_hands.reset()


## What no body does is taken out, one thing after the other, from the joins down to the hands.
func _correct(b: ModelBody, delta: float) -> void:
	var limbs := b.limbs
	var legs := limbs.legs()
	var hinges := limbs.hinges()
	var down := limbs.foot_down
	var kicking := b.kicking
	var loose := b._falls or limbs.plant < 0.98
	_carry.steps = not loose
	_carry.steps_in = b._side_pass
	_carry.turned = b._gets_up > 0
	_carry.stands = down
	_carry.hips_seconds = limbs.shift_seconds
	_carry.arms = b._arm_bones if b._side_pass and kicking != 0.0 else []
	_carry.step_to = limbs.stand_ankle if b._side_pass and kicking != 0.0 else Vector3.INF
	_carry.step_seconds = maxf(0.03, limbs.stand_seconds * float(ModelBody._anim_cfg("carry_step_share", 0.85)))
	_carry.kicking = -1 if kicking == 0.0 else 0 if kicking < 0.0 else 1
	_carry.knees_ahead = limbs.knee_ahead
	_carry.on_ball = -1 if kicking != 0.0 or not limbs.foot_folds or limbs.foot_weight <= 0.0 else 0 if limbs.foot_side < 0.0 else 1
	_carry.ball_share = limbs.foot_weight
	_carry.hinges = hinges
	_carry.toes = limbs.toes()
	_carry.floors = limbs.floor_height()
	_carry.finish(delta, b._skeleton, b._blender.active, b._bones["Hips"], b.started, b.started_lead, legs)
	for i in range(2):
		if _carry.from_drawn[i]:
			_weight.begins(i)
	b.upper._share_back(b)
	var on_ball := limbs.foot_weight > 0.4
	_knees.finish(delta, b._skeleton, legs, hinges, [down[0] or on_ball and limbs.foot_side < 0.0,
		down[1] or on_ball and limbs.foot_side > 0.0], _carry.kicking)
	var toe := _human_foot_height
	var floors := limbs.floor_height()
	var free: Array[bool] = [false, false]
	for i in range(2):
		# While he kicks, the standing foot has its own place beside the ball (KickStance): held once it is there.
		var side := -1.0 if i == 0 else 1.0
		free[i] = loose and b._gets_up < 2 or kicking == side or kicking != 0.0 and not down[i] or on_ball and limbs.foot_side == side
		# One of the user's own passes: held where it lands, not a step before, still on its way there.
		free[i] = free[i] or b._side_pass and _carry.away[i] > 0.01
	_hold.finish(delta, floors, legs, hinges, free)
	if not loose and not b.sliding:
		_legs_apart.finish(delta, legs, [free[0] and on_ball or down[0], free[1] and on_ball or down[1]])
	_ground.comes = -1 if kicking == 0.0 else 1 if kicking < 0.0 else 0
	_ground.steps = b._gets_up == 2
	_ground.stand(delta, floors - toe, legs, hinges, toe)
	if _limits != null:
		_limits.finish(delta, down)
	# On the ground he slides, lies and gets up as recorded.
	var recorded := loose or b.sliding or b._gets_up > 0
	if not recorded:
		_one_down.finish(delta, legs, hinges, _busy_feet(b), b.goes, b.may_fly, down)
	if not b._falls and b._gets_up == 0:
		var plays := (0 if limbs.foot_side < 0.0 else 1) if limbs.foot_weight > 0.05 else -1
		_ball_apart.finish(delta, b.ball_drawn, b.ball_round, legs, hinges, _carries_him(b), plays, floors - toe)
	# The foot that is asked for a kick now is the kick's.
	_weight.held = [_one_down.has(0) and kicking != -1.0, _one_down.has(1) and kicking != 1.0]
	_weight.finish(delta, floors, legs, hinges, _foot_change(b), recorded)
	if not recorded:
		_skims.finish(delta, floors, legs, hinges, _one_down.lands() if kicking == 0.0 or b.has_struck else 1 if kicking < 0.0 else 0, _one_down.leaves(), _toes.bend, down)
		_one_down.watch(delta, legs, _skims.high)
		if _one_down.who >= 0:
			_carry.drawn(b._skeleton, b._blender.active, legs[_one_down.who], _one_down.who)
			_hold.forget(_one_down.who)
			_knees.drawn(b._skeleton, legs[_one_down.who], _one_down.who, delta)
		if _carry.on_ball >= 0 and _carry.on_ball != _one_down.who and kicking == 0.0:
			# Nor from where the foot on the ball was asked to be, but from where it is. It goes on with him: what the ball has pushed it
			# aside in this picture (BallApart) is not the way it goes.
			_carry.drawn(b._skeleton, b._blender.active, legs[_carry.on_ball], _carry.on_ball)
			_carry.goes(_carry.on_ball, b.goes)
		for i in range(2 if b.plain else 0):
			if i != _one_down.who and i != _carry.on_ball and _weight.late(i) > _late_from:
				# Nor from where a foot was asked to be that is not there yet: a kick, which lets it go as fast as it can, threw it there.
				_carry.drawn(b._skeleton, b._blender.active, legs[i], i)
		_toes.finish(delta, floors, legs)
	else:
		_skims.reset()
		_one_down.reset()
		_toes.reset()
	_ground.fallen = b._falls
	_ground.kneels = not limbs.drops
	_ground.lie(delta, legs, hinges, toe)
	if b._gets_up > 0:
		_palms.finish(delta, floors - toe, _ground.arms, b._gets_up == 2)
		_ground.carried = _palms.held
	elif _palms.used:
		_palms.reset()
	if _around != null:
		_around.wide = b.hands_wide
		_around.finish(delta, limbs.hands_weight, b.hands_under)
	_arms.finish(delta, recorded or limbs.hands_weight > 0.02, b._read_now)
	if _hands != null:
		_hands.finish(delta, limbs.hands_weight)


## The feet that stand on the ground and carry him: not the one that plays the ball.
func _carries_him(b: ModelBody) -> Array[bool]:
	var carries: Array[bool] = [false, false]
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var plays := b.limbs.foot_weight > 0.05 and b.limbs.foot_side == side
		carries[i] = not plays and b.kicking != side and (b.limbs.foot_down[i] or b.kicking != 0.0)
	return carries


## The feet that have something else to do than to carry him: until the strike both, the one that kicks and the one that stands beside the
## ball (KickStance); the one that is at the ball.
func _busy_feet(b: ModelBody) -> Array[bool]:
	var busy: Array[bool] = [false, false]
	for i in range(2):
		busy[i] = b.kicking != 0.0 and not b.has_struck or b.limbs.foot_side == (-1.0 if i == 0 else 1.0) and b.limbs.foot_weight > 0.5
	return busy


## How much each foot may change its speed in a second: the one that kicks is whipped, the one on the ball has to be there.
func _foot_change(b: ModelBody) -> Array[float]:
	var most: Array[float] = [0.0, 0.0]
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var on_ball := b.limbs.foot_side == side and b.limbs.foot_weight > 0.05
		most[i] = _weight.usual if _one_down.has(i) and b.kicking != side else _weight.kick if b.kicking != 0.0 else _weight.ball if on_ball else _weight.usual
	return most


func _n(key: String, fallback: float) -> float:
	return float(ModelBody._cfg(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _human_foot_height: float = _n("human_foot_height", 0.03)
var _late_from: float = LimbPlacer._n("weight_late_from", 0.03)
