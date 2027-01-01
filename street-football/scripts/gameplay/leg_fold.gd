class_name LegFold
extends RefCounted
## How a leg folds on its way: the knee and the foot of a step (LegPlacer).


## Where the foot is, whether it is down and how fast it goes beside him, for the others.
func _tells(l: LegPlacer, p: LimbPlacer, delta: float) -> void:
	p.foot_at[l._i] = l._goal + l._to_world.basis * (l._foot * l._origin[l._leg[3]]) * 0.5
	p.foot_down[l._i] = l.planter.planted
	var beside := p.foot_at[l._i] - l._to_world * l._hips_pos
	if delta > 0.0:
		p.foot_speed[l._i] = Vector3.ZERO if l._beside == Vector3.INF else ((beside - l._beside) / delta).limit_length(12.0)
		l._beside = beside


func _folds(l: LegPlacer, p: LimbPlacer, goal_here: Vector3, floor_at: float) -> void:
	var moved := l._new_hip - l._hip
	var bend := Vector3.ZERO
	if p.knee_ahead > 0.0 and p.foot_weight > 0.001 and l._mine:
		bend = l._warp * Vector3.BACK * l._hip.distance_to(l._knee) * p.knee_ahead * p.foot_weight
	var turns := LimbSolver.solve(l._new_hip, l._knee + moved, l._ankle + moved, goal_here, l._plant_leg_stretch, bend, false, l._thigh * l.hinge, true)
	var heel := LimbSolver.heel_up(turns, l._foot * l._origin[l._leg[3]], p.foot_down[l._i], deg_to_rad(_ankle_least_degrees), deg_to_rad(_ankle_soft_degrees))
	if heel > 0.0:
		# His ankle cannot fold more: the heel comes up over the toes that stay down.
		var tilt := Basis((turns[0] as Basis) * l._thigh * l.hinge, heel)
		var toes_by := l._foot * l._origin[l._leg[3]] - tilt * l._foot * l._origin[l._leg[3]]
		# On its way the heel turns alone, but its toes do not go into the ground for it.
		var under_by := floor_at - (l._to_world * (goal_here + tilt * l._foot * l._origin[l._leg[3]])).y
		if p.foot_down[l._i] or under_by > 0.0:
			goal_here += toes_by if p.foot_down[l._i] else l._to_skeleton.basis * (Vector3.UP * minf(under_by, maxf(0.0, (l._to_world.basis * toes_by).y)))
			turns = LimbSolver.solve(l._new_hip, l._knee + moved, l._ankle + moved, goal_here, l._plant_leg_stretch, bend, false, l._thigh * l.hinge, true)
		l._foot = tilt * l._foot
	l._thigh = (turns[0] as Basis) * l._thigh
	l._shin = (turns[1] as Basis) * l._shin
	LimbPlacer.pose(l._s, l._leg[0], l._hips_basis, l._thigh)
	LimbPlacer.pose(l._s, l._leg[1], l._thigh, l._shin)
	LimbPlacer.pose(l._s, l._leg[2], l._shin, l._foot)


func _n(key: String, fallback: float) -> float:
	return LimbPlacer._n(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _ankle_least_degrees: float = _n("ankle_least_degrees", 78.0)
var _ankle_soft_degrees: float = _n("ankle_soft_degrees", 14.0)
