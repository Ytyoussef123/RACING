class_name FootOnBall
extends RefCounted
## Which part of the foot meets the ball, and where its ankle is then: the toe behind it, the inside, the heel, the sole on top, the instep
## under it (LegPlacer). Numbers: data/config/animation.json.


## Where the ankle must be for the foot to touch the ball from behind.
func ankle(p: LimbPlacer, to_world: Transform3D, toe_from_ankle: Vector3, unit: float, toe_rest: float, ankle_rest: float) -> Vector3:
	var ahead := Vector3(to_world.basis.z.x, 0.0, to_world.basis.z.z).normalized()
	var way := to_world.basis * toe_from_ankle
	if p.foot_rolls:
		return p.foot_goal - Vector3(way.x, 0.0, way.z) * _sole_rolls_share + Vector3.UP * (_ball_top + toe_rest * unit - way.y)
	if p.foot_on_top:
		return p.foot_goal - Vector3(way.x, 0.0, way.z) * 0.7 + Vector3.UP * _reach_sole_height
	if p.foot_under:
		var below := p.foot_goal - Vector3(way.x, 0.0, way.z) * _reach_under_share
		below.y = maxf(p.foot_goal.y - _reach_under_drop, ankle_rest * unit)
		return below
	if p.foot_heel != Vector3.ZERO:
		# On the other side of the ball, the heel at its middle.
		return p.foot_goal - p.foot_heel * _reach_heel_gap + Vector3.UP * (_reach_heel_height * unit - p.foot_goal.y + ankle_rest * unit)
	if p.foot_inside != Vector3.ZERO:
		# The middle of the foot, square behind the ball.
		var square := p.foot_goal - p.foot_inside * lerpf(_reach_inside_gap, _pivot_inside_gap, p.pivots) - way * lerpf(_reach_inside_share, _reach_toe_share, p.foot_stretches)
		square.y = maxf(square.y, ankle_rest * unit)
		return square
	# The toe of the shoe on the skin of the ball.
	var goal := p.foot_goal - ahead * _reach_ball_gap - Vector3(way.x, 0.0, way.z) * _reach_toe_share
	goal.y -= way.y * _reach_foot_share
	goal.y = maxf(goal.y, ankle_rest * unit)
	return goal


func _n(key: String, fallback: float) -> float:
	return LimbPlacer._n(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _reach_ball_gap: float = _n("reach_ball_gap", 0.12)
var _reach_toe_share: float = _n("reach_toe_share", 1.24)
var _reach_foot_share: float = _n("reach_foot_share", 0.75)
var _reach_heel_gap: float = _n("reach_heel_gap", 0.18)
var _reach_heel_height: float = _n("reach_heel_height", 0.04)
var _reach_inside_gap: float = _n("reach_inside_gap", 0.15)
var _reach_inside_share: float = _n("reach_inside_share", 0.45)
var _reach_under_drop: float = _n("reach_under_drop", 0.12)
var _reach_under_share: float = _n("reach_under_share", 0.8)
var _reach_sole_height: float = _n("reach_sole_height", 0.2)
var _pivot_inside_gap: float = _n("pivot_inside_gap", 0.17)
var _sole_rolls_share: float = _n("sole_rolls_share", 0.85)
var _ball_top: float = float(Config.get_value("ball", "radius", 0.11)) * (2.0 * _n("ball_visual_scale", 1.2) - 1.0)
