class_name GoalCelebration
extends RefCounted
## What everybody does between a goal and the kick-off. The scorer runs to an open place, then his
## movement begins (arms up, leap, or knees), and he goes as far as a body really goes: on his knees
## he slides only while the speed of his run lasts. His teammates run after him and gather around him: one
## puts a hand on his shoulder, one raises his arms, one claps. Then he gets up, the arms come down and they
## all run back toward their places, before the kick-off puts everybody there. The other side walks back.
## It writes every player's intent after the team brains, and leads the scorer during his movement
## (Player.lead). No random numbers. Numbers: data/config/celebration.json.

enum Stage { REACT, RUN, MOVE, TOGETHER, LEAVE }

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
## How many movements of "then" have begun.
var _chained: int = 0
## Those who take him in their arms after his movement, or null.
var group: CelebrationGroup = null
## The way from him to the camera (flat; CelebrationCamera).
var seen_from: Vector3 = Vector3.ZERO
var _skipped: bool = false
## Teammate -> {"angle", "delay", "circle", "arrived" (seconds, < 0: not yet), "arms" (gestures, one after the other)}.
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


## The kick-off comes now: they are all on their way back, or he was asked to go on (skip).
func over() -> bool:
	return _skipped or stage == Stage.LEAVE and _time >= _n("leave_seconds", 1.5)


## Enough: straight to the kick-off.
func skip() -> void:
	_skipped = true


## True once he has stopped, where he stays.
func settled() -> bool:
	var speeds: Array = _setup.get("speeds", [])
	return stage == Stage.LEAVE or stage == Stage.MOVE and (speeds.is_empty() or _time >= float(speeds[-1][0]))


## Where he will be once he has stopped, and where he looks there.
func end_place() -> Vector3:
	var speeds: Array = _setup.get("speeds", [])
	var length := maxf(0.0, float(_setup.get("run", 7.0)) - ran) if stage <= Stage.RUN else 0.0
	for i in range(1, speeds.size()):
		length += (float(speeds[i][0]) - float(speeds[i - 1][0])) * (float(speeds[i][1]) + float(speeds[i - 1][1])) * 0.5
	return Steering.flat(scorer.position) + way * length


func end_facing() -> Vector3:
	return _ends_facing(way)


func keepers() -> Array[Player]:
	return _ctx.all_players.filter(func(p: Player) -> bool: return p.is_keeper)


## How much his teammates hold him (0..1), for the camera.
func held() -> float:
	return group.share() if group != null else 0.0


## What the camera follows (flat).
func middle(part: float) -> Vector3:
	return group.middle(part) if group != null and group.time >= 0.0 else Steering.flat(scorer.shown_position(part))


func neck_height() -> float:
	return scorer._animator.model.places.neck_height(scorer._animator.model) if scorer._animator.model != null else scorer.height * 0.85


## After everybody has been posed for this picture.
func settle(delta: float) -> void:
	if group != null:
		group.settle(delta)


## Every step, after the brains and before the players move.
func update(delta: float) -> void:
	_clock += delta
	_time += delta
	ran += Steering.flat(scorer.position - _last).length() if stage == Stage.RUN else 0.0
	_last = scorer.position
	_lead_scorer(delta)
	if stage == Stage.TOGETHER:
		group.update(delta)
	for team in _ctx.teams:
		for p in team.players:
			if p == scorer:
				continue
			p.intent = PlayerIntent.new()
			if stage <= Stage.TOGETHER and group != null and group.has(p) and not group.missed(p):
				if not group.holds(p):
					_watch(p, scorer.position)
					if not p.is_down() and _clock >= _n("mates_delay", 0.2):
						group.bring(p, float(_setup.get("together_after", 2.0)) - _time, delta)
			elif stage == Stage.LEAVE and team == scorer.team:
				_go_home(p, float(_mates[p]["delay"]) if _mates.has(p) else 0.3)
			elif _mates.has(p):
				_gather(p, _mates[p], delta)
			elif team != scorer.team:
				_walk_back(p)
			elif p.is_keeper:
				_watch(p, scorer.position)
				var cheers := _clock - _n("keeper_cheer_delay", 0.7)
				p.gesture = "" if cheers < 0.0 else ("up" if cheers < _n("keeper_cheer_seconds", 2.4) else "clap")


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
			scorer.gesture = "open" if ran > _n("arms_after", 1.5) else ""
			if left <= 0.0 or _time > _n("run_max_seconds", 3.5):
				scorer.gesture = ""
				_speed_in = scorer.motion.velocity.dot(way)
				scorer.animate(action, side)
				_enter(Stage.MOVE)
				scorer.lead(way * _speed_in)
				_form_group()
		Stage.MOVE:
			var speed := lerpf(_speed_in, _speed_at(_time), smoothstep(0.0, _n("join_seconds", 0.15), _time))
			scorer.lead(way * speed)
			var then: Array = _setup.get("then", [])
			if _chained < then.size() and _time >= float(then[_chained][0]):
				if _chained == 0 and _setup.has("ends_turned"):
					# His movement has turned his body: from here on he faces that way.
					scorer.face_now(_ends_facing(way))
				scorer.animate(str(then[_chained][1]), side)
				_chained += 1
			if _chained > 0 and _setup.has("ends_turned"):
				scorer.watch(scorer.position + _ends_facing(way) * _n("look_ahead", 10.0) + Vector3.UP * _n("look_height", 1.8))
			var late := _time - float(_setup.get("hold", 3.0))
			if group != null:
				late = _time - float(_setup.get("together_after", 2.0)) - _n("group_wait_seconds", 1.6)
				if _time >= float(_setup.get("together_after", 2.0)) and group.try_begin(scorer.position):
					_enter(Stage.TOGETHER)
					return
				if late >= 0.0:
					# Nobody could come: he goes back with the others.
					group = null
			if group == null and late >= 0.0 and (_beside() >= int(_n("mates_wait_for", 2.0)) or late >= _n("mates_wait_seconds", 0.8)):
				scorer.release()
				_enter(Stage.LEAVE)
		Stage.TOGETHER:
			if group.done():
				for p in scorer.team.players:
					if p == scorer or group.holds(p):
						p.release()
				_enter(Stage.LEAVE)
		Stage.LEAVE:
			_go_home(scorer, 0.0)


## The nearest of his teammates will take him in their arms, the others jump on them.
func _form_group() -> void:
	var move := str(_setup.get("together", ""))
	var end := end_place()
	var mates := scorer.team.players.filter(func(p: Player) -> bool: return p != scorer and not p.is_keeper and not p.is_down())
	if move.is_empty() or mates.is_empty():
		return
	mates.sort_custom(func(a: Player, b: Player) -> bool: return a.flat_distance_to(end) < b.flat_distance_to(end))
	var front := end_facing()
	group = CelebrationGroup.new(scorer, move, mates, end, front, seen_from if seen_from != Vector3.ZERO else front, _ctx.court)


## How many teammates have reached him.
func _beside() -> int:
	return _mates.keys().filter(func(p: Player) -> bool: return p.flat_distance_to(scorer.position) < _n("mates_beside", 2.0)).size()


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


## How far his movement still takes him.
func _left_to_go() -> float:
	var speeds: Array = _setup.get("speeds", [])
	var left := 0.0
	var t := _time
	while not speeds.is_empty() and t < float(speeds[-1][0]):
		left += _speed_at(t) * 0.05
		t += 0.05
	return left


## The celebration is over: he runs back toward his place, `delay` seconds after the others.
func _go_home(p: Player, delay: float) -> void:
	if p.is_keeper or p.is_down():
		p.gesture = ""
		return
	if _time < delay:
		return
	p.gesture = ""
	var goal := FormationPositions.kickoff_position(p, _ctx.court, false)
	_watch(p, goal)
	var to := Steering.flat(goal - p.position)
	if to.length() > 0.6:
		_run(p, to.normalized(), minf(_n("leave_speed", 3.4), to.length() * 1.5))


## A teammate runs behind the scorer, then to his own place beside him, and cheers.
func _gather(p: Player, mate: Dictionary, delta: float) -> void:
	_watch(p, scorer.position)
	if p.is_down() or _clock < float(mate["delay"]):
		return
	var facing := _ends_facing(way)
	var beside := facing.rotated(Vector3.UP, deg_to_rad(float(mate["angle"])))
	var goal := scorer.position + beside * float(mate["circle"])
	if stage == Stage.MOVE:
		goal += way * _left_to_go()
	else:
		# While he still moves they stay behind him, out of his way.
		goal = scorer.position - way * _n("mates_behind", 1.6) + beside * 0.7
	var to := Steering.flat(goal - p.position)
	var far := to.length()
	if stage == Stage.MOVE and far < _n("mates_open_arms", 5.0) and float(mate["arrived"]) < 0.0:
		p.gesture = "open" if mate["arms"][0] != "clap" else ""
	if stage == Stage.MOVE and (far < _n("mates_arrived", 0.35) or float(mate["arrived"]) >= 0.0):
		mate["arrived"] = maxf(0.0, float(mate["arrived"])) + delta
		p.intent.face = Steering.flat(scorer.position - p.position)
		var arms: Array = mate["arms"]
		p.gesture = str(arms[mini(arms.size() - 1, int(float(mate["arrived"]) / _n("mates_cheer_seconds", 1.3)))])
		p.gesture_at = scorer.shoulder_toward(p.position)
		return
	var speed := lerpf(_n("mates_near_speed", 4.6), _n("mates_far_speed", 6.4), clampf(far / _n("mates_far", 9.0), 0.0, 1.0))
	# He slows down as he comes near, and does not run into anybody.
	speed = minf(speed, maxf(0.9, far * 2.6) + (scorer.motion.velocity.length() if not settled() else 0.0))
	if far > 0.1:
		_run(p, to / far, speed)


## The other side goes back, slowly; their keeper to his goal. They leave the celebration alone, and the place where the camera is:
## they wait beside it, and go around it.
func _walk_back(p: Player) -> void:
	if p.is_down():
		return
	var goal := FormationPositions.kickoff_position(p, _ctx.court, true)
	if p.is_keeper:
		goal = Vector3(-p.team.attack_sign * (_ctx.court.half_length - 1.0), 0.0, 0.0)
	# His eyes on the ground ahead of him.
	p.watch(p.position + p.motion.facing * 4.0)
	var end := scorer.position if stage >= Stage.MOVE else end_place()
	var push := Vector3.ZERO
	var hurry := 0.0
	for spot: Array in [[end, _n("others_room", 5.0)], [end + seen_from * _n("others_camera", 4.2), _n("others_camera_room", 3.0)]]:
		var room: float = spot[1]
		var off := Steering.flat(goal - (spot[0] as Vector3))
		var away := Steering.flat(p.position - (spot[0] as Vector3))
		if off.length() < room:
			goal = (spot[0] as Vector3) + (away if away.length() > 0.1 else -way).normalized() * room
		var near := 1.0 - clampf(away.length() / room, 0.0, 1.0)
		push += away.normalized() * 2.0 * near
		hurry = maxf(hurry, near)
	var to := Steering.flat(goal - p.position)
	if to.length() > 0.5 or hurry > 0.0:
		p.intent.move = (to.normalized() * minf(1.0, to.length()) + push).normalized()
		p.intent.walk = hurry < 0.15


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
	var cheers: Array = _cfg("mates_cheers", [["up", "clap"]])
	var facing := _ends_facing(way)
	var end := scorer.position + way * float(_setup.get("run", 7.0))
	var mates := scorer.team.players.filter(func(p: Player) -> bool: return p != scorer and not p.is_keeper)
	mates.sort_custom(func(a: Player, b: Player) -> bool: return a.flat_distance_to(end) < b.flat_distance_to(end))
	for p: Player in mates:
		if angles.is_empty():
			return
		var arms: Array = cheers[_mates.size() % cheers.size()]
		# A hand on his shoulder comes from the side or from behind, not from in front of him.
		var pats := arms.has("pat")
		var near := func(angle: float) -> float:
			var beside := facing.rotated(Vector3.UP, deg_to_rad(angle))
			# Nobody stands between him and the camera (+z).
			return p.flat_distance_to(end + beside * _n("mates_circle", 1.35)) + (100.0 if beside.z > _n("mates_hide_z", 0.45) else 0.0) \
				+ (3.0 if pats and absf(angle) < 60.0 else 0.0)
		angles.sort_custom(func(a: float, b: float) -> bool: return near.call(a) < near.call(b))
		_mates[p] = {"angle": float(angles.pop_front()), "delay": _n("mates_delay", 0.2) + _mates.size() * _n("mates_delay_step", 0.15),
			"arrived": -1.0, "arms": arms, "circle": _n("mates_near_circle", 0.8) if pats else _n("mates_circle", 1.35)}


static func _n(key: String, fallback: float) -> float:
	return float(_cfg(key, fallback))


static func _cfg(key: String, fallback: Variant) -> Variant:
	return Config.get_value("celebration", key, fallback)
