class_name HandPlacer
extends RefCounted
## His hands (LimbPlacer asks): each on its side of the ball, or one of them on another man, the elbow on its side of the arm.
## Numbers: data/config/animation.json.

## How far his elbow turns around his arm for it (radians), and the weight at the last picture (_elbow_goes).
var _elbow_by: float = 0.0
var _touch_was: float = 0.0


func _place_hands(p: LimbPlacer, locals: Array[Quaternion], chest: Basis, chest_at: Vector3, to_skeleton: Transform3D) -> void:
	var per_meter := to_skeleton.basis.get_scale().y
	# On the ball: each palm on its side of it, as it is drawn.
	var on_ball := p.hands_gap < 0.0
	var ball := to_skeleton * (p.hands_goal + (Vector3.UP * _ball_lift if on_ball else Vector3.ZERO))
	var gap := (_ball_shown + _reach_hands_gap if on_ball else p.hands_gap) * per_meter
	for i in range(2):
		var arm: Array = p._arms[i]
		var shoulder: int = p._clips.parents[arm[0]]
		var base := chest
		var at := chest_at
		if shoulder != p._trunk[p._trunk.size() - 3]:
			at += base * p._origin[shoulder]
			base = base * Basis(locals[shoulder])
		at += base * p._origin[arm[0]]
		var upper := base * Basis(locals[arm[0]])
		var fore := upper * Basis(locals[arm[1]])
		var elbow := at + upper * p._origin[arm[1]]
		var wrist := elbow + fore * p._origin[arm[2]]
		# Each hand on its side of the ball.
		var side := (chest * Vector3.RIGHT) * (gap if i == 0 else -gap)
		var place := ball + side
		if on_ball:
			# The wrist is a palm's length before it, the way the arm comes.
			var comes := place - at
			place -= comes.normalized() * _reach_hands_palm * per_meter
		var goal := wrist.lerp(place, p.hands_weight)
		var bend := Vector3.ZERO
		if p.touch_weight > 0.001 and (p.touch_side < 0.0) == (i == 0):
			goal = wrist.lerp(to_skeleton * p.touch_goal, p.touch_weight)
			bend = _elbow_goes(elbow - at, wrist - at, goal - at, to_skeleton.basis * p.touch_elbow, p.touch_weight)
			if p.touch_elbow != Vector3.ZERO:
				# Only as far as the hand is on him: an arm that is his own again folds as in the movement.
				goal = goal.lerp(_lower_on_him(at, goal, (to_skeleton.basis * p.touch_down).normalized(), _touch_folds * per_meter), smoothstep(0.0, 0.5, p.touch_weight))
		var turns := LimbSolver.solve(at, elbow, wrist, goal, 0.98, bend)
		upper = (turns[0] as Basis) * upper
		p._pose(arm[0], base, upper)
		p._pose(arm[1], upper, (turns[1] as Basis) * fore)


## What to add to the elbow so that it turns around the arm, from its side in the movement to where `pull` has it, by `share`.
## Simply added, a pull the other way went through the arm: the elbow changed sides in one picture.
func _elbow_goes(elbow: Vector3, wrist: Vector3, goal: Vector3, pull: Vector3, share: float) -> Vector3:
	var dir := goal.normalized()
	var own := (LimbSolver.arc(wrist, goal) * elbow).slide(dir)
	var full := (own + pull).slide(dir)
	if own.length() < 0.0001 or full.length() < 0.0001:
		return pull * share
	var by := own.signed_angle_to(full, dir)
	# The way round it has begun: behind him both ways are as long.
	if _touch_was > 0.0 and absf(by + TAU * signf(_elbow_by) - _elbow_by) < absf(by - _elbow_by):
		by += TAU * signf(_elbow_by)
	_elbow_by = by
	return Basis(dir, by * share) * own.lerp(own.normalized() * full.length(), share) - own


## His shoulder is right at the place for his hand: the arm cannot fold that much, the hand would go through. It goes lower down.
static func _lower_on_him(shoulder: Vector3, goal: Vector3, down: Vector3, least: float) -> Vector3:
	var to := goal - shoulder
	if to.length() >= least:
		return goal
	var along := to.dot(down)
	return goal + down * (sqrt(along * along + least * least - to.length_squared()) - along)


func _n(key: String, fallback: float) -> float:
	return LimbPlacer._n(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _reach_hands_palm: float = _n("reach_hands_palm", 0.08)
var _reach_hands_gap: float = _n("reach_hands_gap", 0.13)
## The top of the ball as it is drawn, over its middle in the game.
var _ball_lift: float = float(Config.get_value("ball", "radius", 0.11)) * (_n("ball_visual_scale", 1.2) - 1.0)
var _ball_shown: float = float(Config.get_value("ball", "radius", 0.11)) * _n("ball_visual_scale", 1.2)
var _touch_folds: float = _n("touch_folds", 0.34)
