class_name CelebrationPlaces
extends RefCounted
## Where the scorer runs to and where his team stands around him (GoalCelebration).


## The way with room for his whole run: ahead rather than back, toward the camera, without a sharp turn,
## and with nobody in it.
func _open_way(c: GoalCelebration) -> Vector3:
	var speeds: Array = c._setup.get("speeds", [])
	var length := float(c._setup.get("run", 7.0))
	var room := _n("wall_room", 2.5)
	for i in range(1, speeds.size()):
		length += (float(speeds[i][0]) - float(speeds[i - 1][0])) * (float(speeds[i][1]) + float(speeds[i - 1][1])) * 0.5
	var from := Steering.flat(c.scorer.position)
	var going := Steering.flat(c.scorer.motion.velocity)
	going = going.normalized() if going.length() > 1.0 else c.scorer.motion.facing
	var best := going
	var best_score := -INF
	for i in range(24):
		var to := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 24.0)
		var end := from + to * length
		var out := maxf(0.0, absf(end.x) + room - c._ctx.court.half_length) + maxf(0.0, -end.z + room - c._ctx.court.half_width) \
			+ maxf(0.0, end.z + _n("wall_room_camera", 4.5) - c._ctx.court.half_width)
		var score := to.x * c.scorer.team.attack_sign * _n("way_forward", 0.5) + _ends_facing(c, to).z * _n("way_camera", 0.8) \
			+ to.dot(going) * _n("way_turn", 0.9) - out * _n("way_wall", 1.5)
		for p in c._ctx.all_players:
			if p != c.scorer:
				var along := clampf(Steering.flat(p.position - from).dot(to), 0.0, length)
				var gap := (from + to * along).distance_to(Steering.flat(p.position))
				if along > 0.0:
					score -= maxf(0.0, 1.0 - gap / _n("crowd_room", 1.6)) * _n("way_crowd", 0.7)
		if score > best_score:
			best_score = score
			best = to
	return best


## Where he looks at the end when he runs `to`: some movements turn him.
func _ends_facing(c: GoalCelebration, to: Vector3) -> Vector3:
	return to.rotated(Vector3.UP, -deg_to_rad(float(c._setup.get("ends_turned", 0.0))) * _side_for(to))


## Turning in the air, he turns toward the camera (+z).
static func _side_for(to: Vector3) -> float:
	return 1.0 if to.x >= 0.0 else -1.0


## Each teammate gets the place around the scorer that is nearest to where he comes from.
func _choose_places(c: GoalCelebration) -> void:
	var angles: Array = (_cfg("mates_angles", [80.0, -80.0, 140.0, -140.0]) as Array).duplicate()
	var cheers: Array = _cfg("mates_cheers", [["up", "clap"]])
	var facing := _ends_facing(c, c.way)
	var end := c.scorer.position + c.way * float(c._setup.get("run", 7.0))
	var mates := c.scorer.team.players.filter(func(p: Player) -> bool: return p != c.scorer and not p.is_keeper)
	mates.sort_custom(func(a: Player, b: Player) -> bool: return a.flat_distance_to(end) < b.flat_distance_to(end))
	for p: Player in mates:
		if angles.is_empty():
			return
		var arms: Array = cheers[c._mates.size() % cheers.size()]
		# A hand on his shoulder comes from the side or from behind, not from in front of him.
		var pats := arms.has("pat")
		var near := func(angle: float) -> float:
			var beside := facing.rotated(Vector3.UP, deg_to_rad(angle))
			# Nobody stands between him and the camera (+z).
			return p.flat_distance_to(end + beside * _n("mates_circle", 1.35)) + (100.0 if beside.z > _n("mates_hide_z", 0.45) else 0.0) \
				+ (3.0 if pats and absf(angle) < 60.0 else 0.0)
		angles.sort_custom(func(a: float, b: float) -> bool: return near.call(a) < near.call(b))
		c._mates[p] = {"angle": float(angles.pop_front()), "delay": _n("mates_delay", 0.2) + c._mates.size() * _n("mates_delay_step", 0.15),
			"arrived": -1.0, "arms": arms, "circle": _n("mates_near_circle", 0.8) if pats else _n("mates_circle", 1.35)}


static func _n(key: String, fallback: float) -> float:
	return float(_cfg(key, fallback))


static func _cfg(key: String, fallback: Variant) -> Variant:
	return Config.get_value("celebration", key, fallback)
