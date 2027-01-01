class_name LegPlacer
extends RefCounted
## One leg of a man, every picture (LimbPlacer asks): the leg as recorded, its foot held on the ground (FootPlanter), put beside the ball
## to stand there, sent to the ball to play it, and the knee and the heel that follow (LimbSolver).
## What is asked of it (foot_goal, stand_goal, plant...) stands in LimbPlacer. Numbers: data/config/animation.json.

## 0: the left one, 1: the right one.
var _i: int
## Thigh, shin, foot, toes.
var _leg: Array
var _s: Skeleton3D
var _origin: Array[Vector3]
## The axis of the knee, in the thigh's own space.
var hinge: Vector3
## How the foot stands at rest, and how high its toes and its ankle are then.
var _flat_rest: Basis
var _toe_rest: float
var _ankle_rest: float
var planter: FootPlanter = FootPlanter.new()
var _on_ball: FootOnBall = FootOnBall.new()
## The foot has played the ball and is down again.
var _played_down: bool = false
## Where the foot is beside his hips (world), INF: not known yet.
var _beside: Vector3 = Vector3.INF

## The picture at hand: the same for both legs...
var _to_world: Transform3D
var _to_skeleton: Transform3D
var _unit: float
var _warp: Basis
var _hips_basis: Basis
var _hips_pos: Vector3
var _yaw: float
## ... and this leg in it: as recorded, then where its ankle goes (world).
var _thigh: Basis
var _shin: Basis
var _foot: Basis
var _recorded: Basis
var _hip: Vector3
var _knee: Vector3
var _ankle: Vector3
var _toe: Vector3
var _sole: float
var _goal: Vector3
var _new_hip: Vector3
var _hip_there: Vector3
## It is this foot that plays the ball (LimbPlacer.foot_side); it does so now.
var _mine: bool
var _plays: bool


func _init(i: int, skeleton: Skeleton3D, leg: Array, origin: Array[Vector3]) -> void:
	_i = i
	_s = skeleton
	_leg = leg
	_origin = origin
	hinge = _s.get_bone_global_rest(leg[0]).basis.orthonormalized().inverse() * Vector3.RIGHT
	_flat_rest = _s.get_bone_global_rest(leg[2]).basis.orthonormalized()


func stands_at_rest(toe_rest: float, ankle_rest: float) -> void:
	_toe_rest = toe_rest
	_ankle_rest = ankle_rest


func reset() -> void:
	planter.reset()
	_beside = Vector3.INF
	_played_down = false


## The hips of this picture.
func begin(to_world: Transform3D, to_skeleton: Transform3D, unit: float, warp: Basis, hips_basis: Basis, hips_pos: Vector3, yaw: float) -> void:
	_to_world = to_world
	_to_skeleton = to_skeleton
	_unit = unit
	_warp = warp
	_hips_basis = hips_basis
	_hips_pos = hips_pos
	_yaw = yaw


## The recorded leg, turned the way he goes: hip, knee, ankle, ball of the foot.
func as_recorded(p: LimbPlacer, locals: Array[Quaternion], hips_turn: Basis, hips_at: Vector3) -> void:
	_mine = (p.foot_side < 0.0) == (_i == 0)
	_thigh = _warp * hips_turn * Basis(locals[_leg[0]])
	_shin = _thigh * Basis(locals[_leg[1]])
	if (p.swing_thigh != 0.0 or p.swing_knee != 0.0) and _mine:
		_shin = Basis(Vector3.RIGHT, p.swing_thigh + p.swing_knee) * _shin
		_thigh = Basis(Vector3.RIGHT, p.swing_thigh) * _thigh
	if p.foot_open != 0.0 and _mine:
		# Around the leg itself: the knee and the foot turn out, the foot stays where it is.
		var shaft := (_thigh * _origin[_leg[1]] + _shin * _origin[_leg[2]]).normalized()
		var out := Basis(shaft, p.foot_open * (-1.0 if _i == 0 else 1.0))
		_thigh = out * _thigh
		_shin = out * _shin
	if p.swing_out[_i] != 0.0:
		var open := Basis(Vector3.BACK, p.swing_out[_i] * (1.0 if _i == 0 else -1.0))
		_thigh = open * _thigh
		_shin = open * _shin
	_foot = _shin * Basis(locals[_leg[2]])
	_hip = hips_at + _warp * (hips_turn * _origin[_leg[0]])
	_knee = _hip + _thigh * _origin[_leg[1]]
	_ankle = _knee + _shin * _origin[_leg[2]]
	_toe = _ankle + _foot * _origin[_leg[3]]
	_sole = minf(_toe.y - _toe_rest, _ankle.y - _ankle_rest) * _unit


## Held where it stands, lifted over the ground, flat under his weight.
func on_the_ground(p: LimbPlacer, delta: float, other_steps: bool) -> void:
	var carries: float = p.support.weight[_i]
	planter.near = p.feet_near
	planter.leaves = p.feet_leave
	planter.pivots = p.pivots
	if p.plant > 0.01:
		# The other foot is on its way beside the ball: it passes low over the ground, it does not stand there yet.
		var on_way := (p.stand_comes or p.stand_jumps) and not _mine or p.kick_swings and _mine \
			or p.to_ball and not p.foot_on_top and _mine and carries <= 0.0
		if p.rejoins:
			planter.rejoin(_to_world * _toe + p.shift, _sole, p.standing)
		# He needs this foot under him: not farther from his hips than he can stand on.
		var under := Vector3(_to_world.origin.x + (_to_world.basis * _hips_pos).x - (_to_world * _toe).x, 0.0, _to_world.origin.z + (_to_world.basis * _hips_pos).z - (_to_world * _toe).z)
		under = under.normalized() * maxf(0.0, under.length() - _support_reach)
		planter.update(delta, _to_world * _toe + p.shift, _sole, _yaw, p.standing, other_steps, on_way, carries, under)
	else:
		planter.reset()
	_recorded = _foot
	var twist := Basis(Vector3.UP, planter.twist * p.plant)
	_goal = _to_world * (_toe + twist * (_ankle - _toe)) + p.shift + planter.offset * p.plant
	_goal.y += planter.lift * p.plant
	_foot = twist * _foot
	p.soles[_i] = maxf(0.0, _sole + planter.offset.y)
	if carries > 0.0:
		# Its sole flat on the ground, the way it points.
		_foot = LimbSolver.sole_flat(_foot, _flat_rest, carries)
		_goal = _goal + _to_world.basis * (twist * (_toe - _ankle)) - _to_world.basis * (_foot * _origin[_leg[3]])
	# The leg hangs from the hips where they really are.
	_new_hip = _hips_pos + _hips_basis * _origin[_leg[0]]
	_hip_there = _to_world * _new_hip


## The foot he stands on in a kick or a cut, on its way to its place beside the ball.
func beside_the_ball(p: LimbPlacer) -> void:
	if p.stand_weight <= 0.001 or _mine:
		return
	# Flat on the ground, pointing the way he looks.
	var flat := Basis(Vector3.UP, p.stand_turn) * _flat_rest
	_foot = Basis(_foot.get_rotation_quaternion().slerp(flat.get_rotation_quaternion(), p.stand_weight))
	var spot := p.stand_goal - _to_world.basis * (flat * _origin[_leg[3]]) * 0.5
	# On its way there it steps over the ground, it does not slide on it.
	var far := Vector2(spot.x - _goal.x, spot.z - _goal.z).length()
	spot.y = _ankle_rest * _unit
	if p.stand_steps:
		p.stand_ankle = spot
	# Still too far for his leg: it waits low in front of him until his body has come, it is not thrown up there.
	var ahead := Vector3(spot.x - _hip_there.x, 0.0, spot.z - _hip_there.z)
	var most_far := sqrt(maxf(0.0, pow((_hip.distance_to(_knee) + _knee.distance_to(_ankle)) * _unit * _stance_leg_reach, 2.0) - pow(_hip_there.y - spot.y, 2.0)))
	# Once it has stood there it only leaves.
	p.stand_coming = p.stand_weight > p.stand_was or p.stand_coming and p.stand_weight == p.stand_was
	var too_far := maxf(0.0, ahead.length() - most_far) if p.stand_coming else 0.0
	if too_far > 0.0:
		spot -= ahead.normalized() * too_far
		spot.y += _stance_wait_height * p.stand_lift * smoothstep(0.0, 0.08, too_far)
	# It leaves the ground before it goes.
	var goes := smoothstep(p.stand_leaves, 1.0, p.stand_weight) if p.stand_coming and p.stand_leaves > 0.0 else p.stand_weight
	_goal = LimbSolver.swing(_hip_there, _goal, spot, goes)
	_goal.y += p.stand_lift * sqrt(maxf(0.0, sin(p.stand_weight * PI))) * minf(_stance_step_lift, far * 0.5)
	if p.stand_weight > 0.95 and too_far < 0.02:
		p.stand_coming = false
		_hold_as_drawn(p, false)
	elif p.stand_weight > 0.5:
		planter.reset()
	p.stand_was = p.stand_weight


## The foot that plays the ball goes to it, over the ground, there and back. `played`: how much it did so at the last picture.
func to_the_ball(p: LimbPlacer, played: float) -> void:
	_plays = p.foot_weight > 0.001 and _mine
	_played_down = _played_down and _plays and p.foot_weight <= played
	_plays = _plays and not _played_down
	if not _plays:
		return
	if p.foot_rolls:
		_foot = LimbSolver.sole_flat(_foot, _flat_rest, p.foot_weight)
	if not p.foot_follows:
		p.foot_away = _on_ball.ankle(p, _to_world, _foot * _origin[_leg[3]], _unit, _toe_rest, _ankle_rest) - _goal
	var step := Vector2(p.foot_away.x, p.foot_away.z).length()
	var away := p.foot_away
	if p.foot_lands:
		away.y *= p.foot_weight
		step = 0.0
	# A ball under his own hips is out of reach: no leg folds that far.
	if p.foot_low:
		# Too far for his leg: the foot goes as near as it can over the ground, the leg is not thrown up toward it.
		var there := _goal + away - _hip_there
		var most_far := sqrt(maxf(0.0, pow((_hip.distance_to(_knee) + _knee.distance_to(_ankle)) * _unit * _stance_leg_reach, 2.0) - there.y * there.y))
		var out := Vector2(there.x, there.z).length()
		if out > most_far:
			away -= Vector3(there.x, 0.0, there.z) * (1.0 - most_far / out)
	var room := smoothstep(_reach_too_near, _reach_near_enough, _hip_there.distance_to(_goal + away) / maxf(0.01, (_hip.distance_to(_knee) + _knee.distance_to(_ankle)) * _unit))
	_goal = LimbSolver.swing(_hip_there, _goal, _goal + away, p.foot_weight * room)
	_goal.y += pow(sin(p.foot_weight * room * PI), 2.0) * minf(_reach_step_lift, step * 0.3)


## Out of the ground, held where it lands, let go when it is too far; then the knee and the heel. Returns how much his hips must come down
## for this leg (skeleton), `wanted` when the other one asks for more.
func bends(p: LimbPlacer, delta: float, played: float, wanted: float) -> float:
	# Neither its toes nor its ankle go into the ground on the way.
	var toe_at := _goal.y + (_to_world.basis * (_foot * _origin[_leg[3]])).y
	var floor_at := p.floor_height()
	# The foot that plays the ball passes over the ground, it does not sweep it, as long as the other one carries him.
	var skims := _reach_over_ground * p.foot_weight if _mine and not planter.planted and p.foot_down[1 - _i] else 0.0
	_goal.y += maxf(0.0, maxf(floor_at + skims - toe_at, (_to_world * Vector3(0.0, _ankle_rest * 0.7, 0.0)).y - _goal.y)) * p.plant
	var goal_here := _to_skeleton * _goal
	var length := _hip.distance_to(_knee) + _knee.distance_to(_ankle)
	# It comes down from the ball: where it lands it stays, it is not drawn back over the ground to where the recording has it,
	# if he can stand on it there.
	if _plays and planter.planted and p.foot_weight < played and toe_at < floor_at + _played_lands \
			and _new_hip.distance_to(goal_here) < length:
		_played_down = true
		_hold_as_drawn(p, true)
	if p.drops and not (p.foot_rises and _mine):
		wanted = maxf(wanted, _new_hip.distance_to(goal_here) - length * _plant_leg_stretch)
	# Left too far behind to stay on the ground: it lifts instead of being dragged.
	# The same when his body comes down on it.
	if planter.planted and ((_new_hip.distance_to(goal_here) - length) * _unit > _plant_overreach \
			or _new_hip.distance_to(goal_here) < length * _plant_underreach):
		planter.let_go()
	_tells(p, delta)
	_folds(p, goal_here, floor_at)
	return wanted


## Where the foot is, whether it is down and how fast it goes beside him, for the others.
func _tells(p: LimbPlacer, delta: float) -> void:
	p.foot_at[_i] = _goal + _to_world.basis * (_foot * _origin[_leg[3]]) * 0.5
	p.foot_down[_i] = planter.planted
	var beside := p.foot_at[_i] - _to_world * _hips_pos
	if delta > 0.0:
		p.foot_speed[_i] = Vector3.ZERO if _beside == Vector3.INF else ((beside - _beside) / delta).limit_length(12.0)
		_beside = beside


func _folds(p: LimbPlacer, goal_here: Vector3, floor_at: float) -> void:
	var moved := _new_hip - _hip
	var bend := Vector3.ZERO
	if p.knee_ahead > 0.0 and p.foot_weight > 0.001 and _mine:
		bend = _warp * Vector3.BACK * _hip.distance_to(_knee) * p.knee_ahead * p.foot_weight
	var turns := LimbSolver.solve(_new_hip, _knee + moved, _ankle + moved, goal_here, _plant_leg_stretch, bend, false, _thigh * hinge, true)
	var heel := LimbSolver.heel_up(turns, _foot * _origin[_leg[3]], p.foot_down[_i], deg_to_rad(_ankle_least_degrees), deg_to_rad(_ankle_soft_degrees))
	if heel > 0.0:
		# His ankle cannot fold more: the heel comes up over the toes that stay down.
		var tilt := Basis((turns[0] as Basis) * _thigh * hinge, heel)
		var toes_by := _foot * _origin[_leg[3]] - tilt * _foot * _origin[_leg[3]]
		# On its way the heel turns alone, but its toes do not go into the ground for it.
		var under_by := floor_at - (_to_world * (goal_here + tilt * _foot * _origin[_leg[3]])).y
		if p.foot_down[_i] or under_by > 0.0:
			goal_here += toes_by if p.foot_down[_i] else _to_skeleton.basis * (Vector3.UP * minf(under_by, maxf(0.0, (_to_world.basis * toes_by).y)))
			turns = LimbSolver.solve(_new_hip, _knee + moved, _ankle + moved, goal_here, _plant_leg_stretch, bend, false, _thigh * hinge, true)
		_foot = tilt * _foot
	_thigh = (turns[0] as Basis) * _thigh
	_shin = (turns[1] as Basis) * _shin
	LimbPlacer.pose(_s, _leg[0], _hips_basis, _thigh)
	LimbPlacer.pose(_s, _leg[1], _thigh, _shin)
	LimbPlacer.pose(_s, _leg[2], _shin, _foot)


## The foot as it is drawn now stays there when nothing else holds it, beside where the recording has it. `there`: FootPlanter.hold.
func _hold_as_drawn(p: LimbPlacer, there: bool) -> void:
	var at := _to_world * _toe + p.shift
	var toe := _goal + _to_world.basis * (_foot * _origin[_leg[3]])
	var rest := _flat_rest.inverse() * Vector3.BACK
	var now := _foot * rest
	var was := _recorded * rest
	planter.hold(at, toe - at, _yaw, wrapf(atan2(now.x, now.z) - atan2(was.x, was.z), -PI, PI), there)


## This foot has something else to do than to carry him: play the ball, stand where a kick or a cut wants it.
func has_to_go(p: LimbPlacer) -> bool:
	var plays := (p.foot_side < 0.0) == (_i == 0)
	# Low over the ground after a long time in the air, the foot that has played the ball may carry him.
	var lands := p.to_ball and not p.kick_swings and p.support.air > _support_ball_air and p.soles[_i] < _support_ball_height
	return plays and (p.to_ball and not lands or p.kick_swings) or not plays and (p.stand_weight > 0.001 or p.stand_jumps)


func _n(key: String, fallback: float) -> float:
	return LimbPlacer._n(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _ankle_least_degrees: float = _n("ankle_least_degrees", 78.0)
var _ankle_soft_degrees: float = _n("ankle_soft_degrees", 14.0)
var _plant_leg_stretch: float = _n("plant_leg_stretch", 0.995)
var _plant_overreach: float = _n("plant_overreach", 0.05)
var _plant_underreach: float = _n("plant_underreach", 0.4)
var _reach_near_enough: float = _n("reach_near_enough", 0.6)
var _reach_over_ground: float = _n("reach_over_ground", 0.035)
var _played_lands: float = _n("played_lands", 0.02)
var _reach_step_lift: float = _n("reach_step_lift", 0.06)
var _reach_too_near: float = _n("reach_too_near", 0.35)
var _stance_leg_reach: float = _n("stance_leg_reach", 0.97)
var _stance_step_lift: float = _n("stance_step_lift", 0.09)
var _stance_wait_height: float = _n("stance_wait_height", 0.1)
var _support_ball_air: float = _n("support_ball_air", 0.13)
var _support_ball_height: float = _n("support_ball_height", 0.09)
var _support_reach: float = _n("support_reach", 0.4)
