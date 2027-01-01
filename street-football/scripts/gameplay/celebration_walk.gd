class_name CelebrationWalk
extends RefCounted
## Everybody after a goal: his team comes to the scorer, then all walk back to their places (GoalCelebration).


## The celebration is over: he runs back toward his place, `delay` seconds after the others.
func _go_home(c: GoalCelebration, p: Player, delay: float) -> void:
	if p.is_keeper or p.is_down():
		p.gesture = ""
		return
	if c._time < delay:
		return
	p.gesture = ""
	var goal := FormationPositions.kickoff_position(p, c._ctx.court, false)
	GoalCelebration._watch(p, goal)
	var to := Steering.flat(goal - p.position)
	if to.length() > 0.6:
		GoalCelebration._run(p, to.normalized(), minf(_n("leave_speed", 3.4), to.length() * 1.5))


## A teammate runs behind the scorer, then to his own place beside him, and cheers.
func _gather(c: GoalCelebration, p: Player, mate: Dictionary, delta: float) -> void:
	GoalCelebration._watch(p, c.scorer.position)
	if p.is_down() or c._clock < float(mate["delay"]):
		return
	var facing := c._finds._ends_facing(c, c.way)
	var beside := facing.rotated(Vector3.UP, deg_to_rad(float(mate["angle"])))
	var goal := c.scorer.position + beside * float(mate["circle"])
	if c.stage == GoalCelebration.Stage.MOVE:
		goal += c.way * c._left_to_go()
	else:
		# While he still moves they stay behind him, out of his way.
		goal = c.scorer.position - c.way * _n("mates_behind", 1.6) + beside * 0.7
	var to := Steering.flat(goal - p.position)
	var far := to.length()
	if c.stage == GoalCelebration.Stage.MOVE and far < _n("mates_open_arms", 5.0) and float(mate["arrived"]) < 0.0:
		p.gesture = "open" if mate["arms"][0] != "clap" else ""
	if c.stage == GoalCelebration.Stage.MOVE and (far < _n("mates_arrived", 0.35) or float(mate["arrived"]) >= 0.0):
		mate["arrived"] = maxf(0.0, float(mate["arrived"])) + delta
		p.intent.face = Steering.flat(c.scorer.position - p.position)
		var arms: Array = mate["arms"]
		p.gesture = str(arms[mini(arms.size() - 1, int(float(mate["arrived"]) / _n("mates_cheer_seconds", 1.3)))])
		p.gesture_at = c.scorer.look.shoulder_toward(p.position)
		return
	var speed := lerpf(_n("mates_near_speed", 4.6), _n("mates_far_speed", 6.4), clampf(far / _n("mates_far", 9.0), 0.0, 1.0))
	# He slows down as he comes near, and does not run into anybody.
	speed = minf(speed, maxf(0.9, far * 2.6) + (c.scorer.motion.velocity.length() if not c.settled() else 0.0))
	if far > 0.1:
		GoalCelebration._run(p, to / far, speed)


## The other side goes back, slowly; their keeper to his goal. They leave the celebration alone, and the place where the camera is:
## they wait beside it, and go around it.
func _walk_back(c: GoalCelebration, p: Player) -> void:
	if p.is_down():
		return
	var goal := FormationPositions.kickoff_position(p, c._ctx.court, true)
	if p.is_keeper:
		goal = Vector3(-p.team.attack_sign * (c._ctx.court.half_length - 1.0), 0.0, 0.0)
	# His eyes on the ground ahead of him.
	p.watch(p.position + p.motion.facing * 4.0)
	var end := c.scorer.position if c.stage >= GoalCelebration.Stage.MOVE else c.end_place()
	var push := Vector3.ZERO
	var hurry := 0.0
	for spot: Array in [[end, _n("others_room", 5.0)], [end + c.seen_from * _n("others_camera", 4.2), _n("others_camera_room", 3.0)]]:
		var room: float = spot[1]
		var off := Steering.flat(goal - (spot[0] as Vector3))
		var away := Steering.flat(p.position - (spot[0] as Vector3))
		if off.length() < room:
			goal = (spot[0] as Vector3) + (away if away.length() > 0.1 else -c.way).normalized() * room
		var near := 1.0 - clampf(away.length() / room, 0.0, 1.0)
		push += away.normalized() * 2.0 * near
		hurry = maxf(hurry, near)
	var to := Steering.flat(goal - p.position)
	if to.length() > 0.5 or hurry > 0.0:
		p.intent.move = (to.normalized() * minf(1.0, to.length()) + push).normalized()
		p.intent.walk = hurry < 0.15


static func _n(key: String, fallback: float) -> float:
	return float(_cfg(key, fallback))


static func _cfg(key: String, fallback: Variant) -> Variant:
	return Config.get_value("celebration", key, fallback)
