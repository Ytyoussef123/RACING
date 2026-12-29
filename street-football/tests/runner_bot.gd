class_name RunnerBot
extends BalanceBot
## A person who likes to run with the ball (the user, 2026-12-29: "quand j'ai la balle, il m'attaque trois joueurs"): he takes
## it down a wing or through the middle for some seconds, goes round the man in front of him, and passes late. For the labs
## that count who comes at him (feel_lab bot=runner). `holds` (bot=holder): he keeps it without a sprint, turns away from the
## nearest man and looks for somebody, up to 8 s.

var holds := false

## The z he runs along, as a share of the half width; drawn again each time he gets the ball.
var _lane := 0.0
var _keeps := 4.0


func _decide(me: Player, mine: bool) -> void:
	if not mine:
		_lane = [-0.8, -0.7, 0.0, 0.7, 0.8][rng.randi_range(0, 4)]
		_keeps = rng.randf_range(4.0, 8.0) if holds else rng.randf_range(2.5, 6.0)
	var goal := Vector3(me.team.target_goal_x(ctx.court), 0.0, 0.0)
	var far := me.flat_distance_to(goal)
	# Along his lane, then to the goal.
	var ahead := Vector3(me.position.x + me.team.attack_sign * 8.0, 0.0, _lane * ctx.court.half_width)
	var way := Steering.flat((goal if far < 13.0 else ahead) - me.position).normalized()
	var near := INF
	for opp in me.team.opponent.outfield():
		var to := _spot(opp) - me.position
		near = minf(near, to.length())
		if to.length() < 3.0 and way.dot(to.normalized()) > 0.3:
			var side := Vector3(-way.z, 0.0, way.x)
			way = (way - side * signf(side.dot(to)) * 0.8).normalized()
	_stick = way.rotated(Vector3.UP, deg_to_rad(rng.randfn(0.0, AIM_ERROR * 0.4)))
	_sprint = rng.randf() < (0.6 if near > 3.5 else 0.3)
	if holds and mine:
		var away := Vector3.ZERO
		for opp in me.team.opponent.outfield():
			var to := _spot(opp) - me.position
			away -= to.normalized() / maxf(1.0, to.length() - 1.0)
		var middle := Vector3(-me.position.x * 0.03, 0.0, -me.position.z * 0.08)
		_stick = (away + middle + Vector3(me.team.attack_sign * 0.15, 0.0, 0.0)).normalized().rotated(Vector3.UP, deg_to_rad(rng.randfn(0.0, 30.0)))
		_sprint = false
	if not mine or not _button.is_empty():
		return
	if far < 10.0:
		if rng.randf() < 0.6:
			_button = "shot"
			_down = rng.randf_range(0.2, 0.7)
		return
	if _had_ball > _keeps or near < 1.4 and rng.randf() < 0.25:
		var mate := _pick_mate(me)
		if mate != null:
			_stick = Steering.flat(_spot(mate) - me.position).normalized().rotated(Vector3.UP, deg_to_rad(rng.randfn(0.0, AIM_ERROR)))
			_button = "pass"
			_down = TAP
			_think = 0.3
