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
var _walks: CelebrationWalk = CelebrationWalk.new()
var _finds: CelebrationPlaces = CelebrationPlaces.new()


func _init(ctx: MatchContext, who: Player, new_action: String) -> void:
	_ctx = ctx
	scorer = who
	action = new_action
	_setup = (_cfg("ways", {}) as Dictionary).get(action, {})
	_last = scorer.position
	way = _finds._open_way(self)
	side = CelebrationPlaces._side_for(way)
	_finds._choose_places(self)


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
	return _finds._ends_facing(self, way)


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
						group._ways.bring(group, p, float(_setup.get("together_after", 2.0)) - _time, delta)
			elif stage == Stage.LEAVE and team == scorer.team:
				_walks._go_home(self, p, float(_mates[p]["delay"]) if _mates.has(p) else 0.3)
			elif _mates.has(p):
				_walks._gather(self, p, _mates[p], delta)
			elif team != scorer.team:
				_walks._walk_back(self, p)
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
					scorer.face_now(_finds._ends_facing(self, way))
				scorer.animate(str(then[_chained][1]), side)
				_chained += 1
			if _chained > 0 and _setup.has("ends_turned"):
				scorer.watch(scorer.position + _finds._ends_facing(self, way) * _n("look_ahead", 10.0) + Vector3.UP * _n("look_height", 1.8))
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
			_walks._go_home(self, scorer, 0.0)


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


static func _watch(p: Player, at: Vector3) -> void:
	p.watch(at + Vector3.UP)


static func _n(key: String, fallback: float) -> float:
	return float(_cfg(key, fallback))


static func _cfg(key: String, fallback: Variant) -> Variant:
	return Config.get_value("celebration", key, fallback)
