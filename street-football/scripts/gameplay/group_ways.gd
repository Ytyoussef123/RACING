class_name GroupWays
extends RefCounted
## Each of the three runs to his mark and turns into his part (CelebrationGroup).


## Brings a teammate to his place, so that he is there at his turn. `left`: seconds until the scorer can be taken.
func bring(g: CelebrationGroup, p: Player, left: float, delta: float) -> void:
	var man: Dictionary = g._men[p]
	var goal := g._parts._place(g, p, 0.0)
	var far := Steering.flat(p.position - goal).length()
	p.gesture = "open" if man["part"] == "first" and far < _n("mates_open_arms", 5.0) else "up" if man["part"] != "first" and far < 3.0 else ""
	if man.has("run"):
		_run_on(g, p, man, left, delta)
		return
	var by := _way_round(g, p, goal)
	var points: Array[Vector3] = [Steering.flat(p.position)]
	points.append_array(by)
	points.append(goal)
	# From a standstill he needs longer.
	var pace := Steering.flat(p.motion.velocity).length() / _n("group_run_speed", 4.7)
	var needs := CelebrationRun.length(points) / lerpf(_n("group_start_speed", 2.6), _n("group_run_speed", 4.7), clampf(pace, 0.0, 1.0)) + 0.1
	var starts := (g._parts._place(g, p, 0.05) - goal) / 0.05
	var turn := _turn_of(g, man, needs, left)
	if needs > turn - 0.25:
		var run := CelebrationRun.new(points[0], Steering.flat(p.motion.velocity), by, goal, starts, maxf(needs, turn))
		for again in range(8):
			if run.fastest() <= _n("mates_far_speed", 6.9):
				break
			# A long way round: he cannot be there so soon.
			needs = run.seconds * 1.1
			run = CelebrationRun.new(points[0], Steering.flat(p.motion.velocity), by, goal, starts, maxf(needs, _turn_of(g, man, needs, left)))
		man["run"] = run
		man["ran"] = 0.0
		man["pace"] = 1.0
		_run_on(g, p, man, left, delta)
		return
	# Too early: he comes without hurry, and waits a few steps away, from where he can run to them.
	var to := Steering.flat((by[0] if not by.is_empty() else goal - starts.normalized() * _n("group_waits", 1.8)) - p.position)
	if to.length() < 0.4:
		p.intent.face = Steering.flat(g._from - p.position)
	else:
		GoalCelebration._run(p, to.normalized(), minf(clampf(far / maxf(0.2, turn), _n("group_slowest", 2.4), _n("mates_far_speed", 6.9)), 0.8 + to.length() * 2.6))


## In how many seconds it is his turn, when he needs `needs` to come: the first one when the scorer has done his movement (`left`),
## the others after him, on a jump if they jump together.
func _turn_of(g: CelebrationGroup, man: Dictionary, needs: float, left: float) -> float:
	if man["part"] == "first":
		return maxf(0.0, left) if g.time < 0.0 else 0.0
	var now := g.time if g.time >= 0.0 else -maxf(0.0, left)
	var there := maxf(now + needs, _n("group_%s_after" % man["part"], 0.6))
	var beat := float(g._setup.get("beat", 0.0))
	return (ceilf(there / beat - 0.01) * beat if beat > 0.0 else there) - now


func _run_on(g: CelebrationGroup, p: Player, man: Dictionary, left: float, delta: float) -> void:
	var run: CelebrationRun = man["run"]
	# A little faster or slower than he had thought: he does not stop just before they take him in.
	var rest := maxf(0.0, run.seconds - float(man["ran"]))
	var most := _n("group_pace_most", 1.15)
	var wanted := clampf((rest + 0.3) / (_turn_of(g, man, rest - 0.1, left) + 0.3), 1.0 / most, most)
	man["pace"] = move_toward(float(man.get("pace", 1.0)), wanted, _n("group_pace_rate", 0.6) * delta)
	var step := delta * float(man["pace"])
	man["ran"] = float(man["ran"]) + step
	if float(man["ran"]) >= run.seconds + 0.05:
		# He is there before the others: he waits, looking at them.
		p.lead(Vector3.ZERO, _turned(p, g._from - p.position, delta))
		return
	# Pushed aside by somebody he runs past, he comes back to his way little by little.
	var now := run.at(float(man["ran"]))
	var goes := (now - run.at(float(man["ran"]) - step)) / maxf(0.001, delta) + ((now - Steering.flat(p.position)) * _n("group_back_rate", 5.0)).limit_length(2.0)
	p.lead(goes, _turned(p, goes, delta))


## The way he faces after this step when he turns toward `to`.
func _turned(p: Player, to: Vector3, delta: float) -> Vector3:
	if to.length() < 0.3:
		return p.motion.facing
	var most := _n("group_turn_rate", 7.0) * delta
	return p.motion.facing.rotated(Vector3.UP, clampf(p.motion.facing.signed_angle_to(to, Vector3.UP), -most, most))


## Where he goes by: round to come at the scorer from in front, or behind them to the other side, never between them and the camera.
func _way_round(g: CelebrationGroup, p: Player, goal: Vector3) -> Array[Vector3]:
	var here := Steering.flat(p.position)
	var near := Geometry3D.get_closest_point_to_segment(g._from, here, goal)
	var room := _n("group_round", 1.15)
	if near.distance_to(g._from) < room * 0.85 and near.distance_to(goal) > 0.05 and near.distance_to(here) > 0.05:
		return [g._from - g._to_camera * _n("group_behind", 1.6) + g._way * signf((here - g._from).dot(g._way)) * 0.3]
	return []


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("celebration", key, fallback))
