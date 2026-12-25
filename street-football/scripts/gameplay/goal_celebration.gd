class_name GoalCelebration
extends RefCounted
## What everybody does between a goal and the kick-off. The scorer runs to an open place, then his
## movement begins (arms up, leap, or knees), and he goes as far as a body really goes: on his knees
## he slides only while the speed of his run lasts. His teammates run after him and gather around him; the
## other side walks back to its places.
## It writes every player's intent after the team brains, and leads the scorer during his movement
## (Player.lead). No random numbers. Numbers: data/config/celebration.json.

enum Stage { REACT, RUN, MOVE }

var scorer: Player
## The action of his movement ("celebrate", "celebrate_jump", "celebrate_knees").
var action: String
var stage: Stage = Stage.REACT
## Meters he has run.
var ran: float = 0.0
## The way he runs, and which side his movement is played on.
var way: Vector3 = Vector3.RIGHT
var side: float = 1.0

var _ctx: MatchContext
var _setup: Dictionary
var _clock: float = 0.0
## Seconds since the stage began.
var _time: float = 0.0
var _speed_in: float = 0.0
var _last: Vector3
var _chained: bool = false
## Teammate -> {"angle", "delay", "arrived" (seconds, < 0: not yet), "cheer", "cheered"}.
var _mates: Dictionary = {}


func _init(ctx: MatchContext, who: Player, new_action: String) -> void:
	_ctx = ctx
	scorer = who
	action = new_action
	_setup = (_cfg("ways", {}) as Dictionary).get(action, {})
	_last = scorer.position
	way = _open_way()
	side = _side_for(way)
	_choose_places()


## How long the stop lasts: his run, then his movement.
func seconds() -> float:
	var run := float(_setup.get("run", 7.0))
	return _n("react_seconds", 0.25) + run / maxf(1.0, _n("run_speed", 5.8)) + 0.7 + float(_setup.get("hold", 3.5))


## True once he has stopped, where he stays.
func settled() -> bool:
	var speeds: Array = _setup.get("speeds", [])
	return stage == Stage.MOVE and (speeds.is_empty() or _time >= float(speeds[-1][0]))


## Every step, after the brains and before the players move.
func update(delta: float) -> void:
	_clock += delta
	_time += delta
	ran += Steering.flat(scorer.position - _last).length() if stage == Stage.RUN else 0.0
	_last = scorer.position
	_lead_scorer(delta)
	for team in _ctx.teams:
		for p in team.players:
			if p == scorer:
				continue
			p.intent = PlayerIntent.new()
			if _mates.has(p):
				_gather(p, _mates[p], delta)
			elif team != scorer.team:
				_walk_back(p)
			elif p.is_keeper:
				_watch(p, scorer.position)
				if _clock - delta < _n("keeper_cheer_delay", 0.7) and _clock >= _n("keeper_cheer_delay", 0.7):
					p.animate("cheer_arms")


func _enter(next: Stage) -> void:
	stage = next
	_time = 0.0


func _lead_scorer(_delta: float) -> void:
	scorer.intent = PlayerIntent.new()
	scorer.watch(scorer.position + way * _n("look_ahead", 10.0) + Vector3.UP * _n("look_height", 1.8))
	match stage:
		Stage.REACT:
			# He finishes his kick, or gets up, before he runs off.
			var busy := scorer.is_down() or scorer.slide_time > 0.0
			if _time >= _n("react_seconds", 0.25) and (not busy or _time >= _n("react_max_seconds", 1.2)):
				_enter(Stage.RUN)
		Stage.RUN:
			var left := float(_setup.get("run", 7.0)) - ran
			var arrive := float(_setup.get("arrive_speed", 4.0))
			# Slows down over the last meters, to the speed at which his movement starts.
			var speed := minf(_n("run_speed", 5.8), sqrt(arrive * arrive + 2.0 * _n("slow_down", 6.5) * maxf(0.0, left)))
			_run(scorer, way, speed)
			scorer.open_arms = ran > _n("arms_after", 1.5)
			if left <= 0.0 or _time > _n("run_max_seconds", 3.5):
				scorer.open_arms = false
				_speed_in = scorer.motion.velocity.dot(way)
				scorer.animate(action, side)
				_enter(Stage.MOVE)
				scorer.lead(way * _speed_in)
		Stage.MOVE:
			var speed := lerpf(_speed_in, _speed_at(_time), smoothstep(0.0, _n("join_seconds", 0.15), _time))
			scorer.lead(way * speed)
			var next: Array = _setup.get("then", [])
			if not next.is_empty() and not _chained and _time >= float(next[0]):
				_chained = true
				scorer.animate(str(next[1]), side)


## His speed `t` seconds after the start of his movement.
func _speed_at(t: float) -> float:
	var before: Array = [0.0, 0.0]
	for point: Array in _setup.get("speeds", []):
		if t < float(point[0]):
			return lerpf(float(before[1]), float(point[1]), (t - float(before[0])) / (float(point[0]) - float(before[0])))
		before = point
	return 0.0


## Runs `to` (unit) at `speed` m/s.
static func _run(p: Player, to: Vector3, speed: float) -> void:
	p.intent.sprint = true
	p.intent.move = to * clampf(speed / maxf(0.1, p.motion.top_speed(true)), 0.0, 1.0)


## A teammate runs behind the scorer, then to his own place beside him, and cheers.
func _gather(p: Player, mate: Dictionary, delta: float) -> void:
	_watch(p, scorer.position)
	if p.is_down() or _clock < float(mate["delay"]):
		return
	var facing := _ends_facing(way)
	var beside := facing.rotated(Vector3.UP, deg_to_rad(float(mate["angle"])))
	var goal := scorer.position + beside * _n("mates_circle", 1.35)
	if not settled():
		# While he still moves they stay behind him, out of his way.
		goal = scorer.position - way * _n("mates_behind", 1.6) + beside * 0.7
	var to := Steering.flat(goal - p.position)
	var far := to.length()
	if settled() and (far < _n("mates_arrived", 0.35) or float(mate["arrived"]) >= 0.0):
		mate["arrived"] = maxf(0.0, float(mate["arrived"])) + delta
		p.intent.face = Steering.flat(scorer.position - p.position)
		if not mate["cheered"] and float(mate["arrived"]) > _n("mates_cheer_delay", 0.15):
			mate["cheered"] = true
			p.animate(str(mate["cheer"]), 1.0 if float(mate["angle"]) > 0.0 else -1.0)
		elif mate["cheer"] == "cheer_jump" and float(mate["arrived"]) > _n("mates_cheer_again", 1.4):
			# He has jumped: arms up like the others.
			mate["cheer"] = "cheer_arms"
			mate["cheered"] = false
		return
	var speed := lerpf(_n("mates_near_speed", 4.6), _n("mates_far_speed", 6.4), clampf(far / _n("mates_far", 9.0), 0.0, 1.0))
	# He slows down as he comes near, and does not run into anybody.
	speed = minf(speed, maxf(0.9, far * 2.6) + (scorer.motion.velocity.length() if not settled() else 0.0))
	if far > 0.1:
		_run(p, to / far, speed)


func _walk_back(p: Player) -> void:
	if p.is_keeper or p.is_down():
		return
	var goal := FormationPositions.kickoff_position(p, _ctx.court, true)
	var room := _n("others_room", 5.0)
	# They leave the celebration alone: they wait beside it, and walk around it.
	var end := scorer.position if stage == Stage.MOVE else scorer.position + way * maxf(0.0, float(_setup.get("run", 7.0)) - ran)
	var off := Steering.flat(goal - end)
	if off.length() < room:
		var out := Steering.flat(p.position - end)
		goal = end + (out if out.length() > 0.1 else -way).normalized() * room
	var to := Steering.flat(goal - p.position)
	var away := Steering.flat(p.position - end)
	if to.length() > 0.5:
		p.intent.move = (to.normalized() + away.normalized() * 2.0 * (1.0 - clampf(away.length() / room, 0.0, 1.0))).normalized()
		p.intent.walk = true


static func _watch(p: Player, at: Vector3) -> void:
	p.watch(at + Vector3.UP)


## The way with room for his whole run: ahead rather than back, toward the camera, without a sharp turn,
## and with nobody in it.
func _open_way() -> Vector3:
	var speeds: Array = _setup.get("speeds", [])
	var length := float(_setup.get("run", 7.0))
	var room := _n("wall_room", 2.5)
	for i in range(1, speeds.size()):
		length += (float(speeds[i][0]) - float(speeds[i - 1][0])) * (float(speeds[i][1]) + float(speeds[i - 1][1])) * 0.5
	var from := Steering.flat(scorer.position)
	var going := Steering.flat(scorer.motion.velocity)
	going = going.normalized() if going.length() > 1.0 else scorer.motion.facing
	var best := going
	var best_score := -INF
	for i in range(24):
		var to := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 24.0)
		var end := from + to * length
		var out := maxf(0.0, absf(end.x) + room - _ctx.court.half_length) + maxf(0.0, -end.z + room - _ctx.court.half_width) \
			+ maxf(0.0, end.z + _n("wall_room_camera", 4.5) - _ctx.court.half_width)
		var score := to.x * scorer.team.attack_sign * _n("way_forward", 0.5) + _ends_facing(to).z * _n("way_camera", 0.8) \
			+ to.dot(going) * _n("way_turn", 0.9) - out * _n("way_wall", 1.5)
		for p in _ctx.all_players:
			if p != scorer:
				var along := clampf(Steering.flat(p.position - from).dot(to), 0.0, length)
				var gap := (from + to * along).distance_to(Steering.flat(p.position))
				if along > 0.0:
					score -= maxf(0.0, 1.0 - gap / _n("crowd_room", 1.6)) * _n("way_crowd", 0.7)
		if score > best_score:
			best_score = score
			best = to
	return best


## Where he looks at the end when he runs `to`: some movements turn him.
func _ends_facing(to: Vector3) -> Vector3:
	return to.rotated(Vector3.UP, -deg_to_rad(float(_setup.get("ends_turned", 0.0))) * _side_for(to))


## Turning in the air, he turns toward the camera (+z).
static func _side_for(to: Vector3) -> float:
	return 1.0 if to.x >= 0.0 else -1.0


## Each teammate gets the place around the scorer that is nearest to where he comes from.
func _choose_places() -> void:
	var angles: Array = (_cfg("mates_angles", [80.0, -80.0, 140.0, -140.0]) as Array).duplicate()
	var cheers: Array = _cfg("mates_cheers", ["cheer_arms"])
	var facing := _ends_facing(way)
	var end := scorer.position + way * float(_setup.get("run", 7.0))
	var mates := scorer.team.players.filter(func(p: Player) -> bool: return p != scorer and not p.is_keeper)
	mates.sort_custom(func(a: Player, b: Player) -> bool: return a.flat_distance_to(end) < b.flat_distance_to(end))
	for p: Player in mates:
		if angles.is_empty():
			return
		var near := func(angle: float) -> float:
			var beside := facing.rotated(Vector3.UP, deg_to_rad(angle))
			# Nobody stands between him and the camera (+z).
			return p.flat_distance_to(end + beside * _n("mates_circle", 1.35)) + (100.0 if beside.z > _n("mates_hide_z", 0.45) else 0.0)
		angles.sort_custom(func(a: float, b: float) -> bool: return near.call(a) < near.call(b))
		_mates[p] = {"angle": float(angles.pop_front()), "delay": _n("mates_delay", 0.2) + _mates.size() * _n("mates_delay_step", 0.15),
			"arrived": -1.0, "cheer": str(cheers[_mates.size() % cheers.size()]), "cheered": false}


static func _n(key: String, fallback: float) -> float:
	return float(_cfg(key, fallback))


static func _cfg(key: String, fallback: Variant) -> Variant:
	return Config.get_value("celebration", key, fallback)
