class_name LegFold
extends RefCounted
## How a leg folds on its way: the knee and the foot of a step (LegPlacer).


## Where the foot is, whether it is down and how fast it goes beside him, for the others.
func _tells(l: LegPlacer, p: LimbPlacer, delta: float) -> void:
	var i := l._i
	var to_world := l._to_world
	var at := l._goal + to_world.basis * (l._foot * l._origin[l._leg[3]]) * 0.5
	p.foot_at[i] = at
	p.foot_down[i] = l.planter.planted
	if delta > 0.0:
		var beside := at - to_world * l._hips_pos
		p.foot_speed[i] = Vector3.ZERO if l._beside == Vector3.INF else ((beside - l._beside) / delta).limit_length(12.0)
		l._beside = beside


func _folds(l: LegPlacer, p: LimbPlacer, goal_here: Vector3, floor_at: float) -> void:
	var leg: Array = l._leg
	var hip := l._new_hip
	var thigh := l._thigh
	var foot := l._foot
	var moved := hip - l._hip
	var bend := Vector3.ZERO
	if p.knee_ahead > 0.0 and p.foot_weight > 0.001 and l._mine:
		bend = l._warp * Vector3.BACK * l._hip.distance_to(l._knee) * p.knee_ahead * p.foot_weight
	var knee := l._knee + moved
	var ankle := l._ankle + moved
	var stretch := l._plant_leg_stretch
	var axis := thigh * l.hinge
	var turns := LimbSolver.solve(hip, knee, ankle, goal_here, stretch, bend, false, axis, true)
	var down := p.foot_down[l._i]
	var toes := l._origin[leg[3]]
	var heel := LimbSolver.heel_up(turns, foot * toes, down, deg_to_rad(_ankle_least_degrees), deg_to_rad(_ankle_soft_degrees))
	if heel > 0.0:
		# His ankle cannot fold more: the heel comes up over the toes that stay down.
		var tilt := Basis((turns[0] as Basis) * thigh * l.hinge, heel)
		var toes_by := foot * toes - tilt * foot * toes
		# On its way the heel turns alone, but its toes do not go into the ground for it.
		var under_by := floor_at - (l._to_world * (goal_here + tilt * foot * toes)).y
		if down or under_by > 0.0:
			goal_here += toes_by if down else l._to_skeleton.basis * (Vector3.UP * minf(under_by, maxf(0.0, (l._to_world.basis * toes_by).y)))
			turns = LimbSolver.solve(hip, knee, ankle, goal_here, stretch, bend, false, axis, true)
		foot = tilt * foot
		l._foot = foot
	thigh = (turns[0] as Basis) * thigh
	var shin := (turns[1] as Basis) * l._shin
	l._thigh = thigh
	l._shin = shin
	LimbPlacer.pose(l._s, leg[0], l._hips_basis, thigh)
	LimbPlacer.pose(l._s, leg[1], thigh, shin)
	LimbPlacer.pose(l._s, leg[2], shin, foot)


func _n(key: String, fallback: float) -> float:
	return LimbPlacer._n(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _ankle_least_degrees: float = _n("ankle_least_degrees", 78.0)
var _ankle_soft_degrees: float = _n("ankle_soft_degrees", 14.0)
