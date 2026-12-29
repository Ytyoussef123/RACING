class_name CelebrationGroup
extends RefCounted
## The teammates who take the scorer in their arms after a goal. The first one to arrive goes to a place in front of him, so
## that the camera sees both from the side; from there the two play one movement made for two, on one shared ground: the
## movement says where each one stands and turns at every moment (data/config/together.json, tools/players/together.py), their
## hands go to the body that is really there (TogetherHands). The two others jump on them as soon as they arrive.
## GoalCelebration calls it. Numbers: data/config/celebration.json, group_*.

const PARTS: Array[String] = ["first", "second", "third"]

var scorer: Player
## Seconds since the first one and the scorer took each other (< 0: not yet).
var time: float = -1.0

var _move: String
var _setup: Dictionary
## From the scorer to the first teammate; the camera is on the left of that way (+1) or on its right (-1: all is mirrored).
var _way: Vector3 = Vector3.FORWARD
var _to_camera: Vector3 = Vector3.BACK
var _hand: float = 1.0
var _from: Vector3 = Vector3.ZERO
## Player -> {"part", "in" (he has joined), "began" (when), "off" (from his place then), "turn" (from his way then)}.
var _men: Dictionary = {}
## Seconds they hold each other longer, for one who is still on his way.
var _longer: float = 0.0


## `mates`: the nearest first. `front`: where the scorer looks; `camera`: the way from him to the camera.
func _init(who: Player, move: String, mates: Array, at: Vector3, front: Vector3, camera: Vector3, court: CourtData) -> void:
	scorer = who
	_move = move
	_setup = (Config.get_value("celebration", "groups", {}) as Dictionary).get(move, {})
	_men[scorer] = {"part": "scorer", "in": false}
	for i in range(mini(mates.size(), PARTS.size())):
		if Config.get_section("together").has("%s_%s" % [move, PARTS[i]]):
			_men[mates[i]] = {"part": PARTS[i], "in": false}
	_from = Steering.flat(at)
	_to_camera = camera
	var best := -INF
	for side: float in [-1.0, 1.0]:
		var way := camera.rotated(Vector3.UP, deg_to_rad(float(_setup.get("beside", 72.0))) * side)
		var comes := Steering.flat((mates[0] as Player).position - _from).normalized()
		# From where he comes, and without turning the scorer round more than needed.
		var score := way.dot(comes) + way.dot(front) * _n("group_front_share", 0.8)
		# Not where a wall is.
		var place := _from + way * _n("group_wall", 2.0)
		score -= 2.0 * (maxf(0.0, absf(place.x) - court.half_length) + maxf(0.0, absf(place.z) - court.half_width))
		if score > best:
			best = score
			_way = way
			_hand = signf(Vector3.UP.cross(way).dot(camera))


func has(p: Player) -> bool:
	return _men.has(p)


## He is one of those who hold each other now.
func holds(p: Player) -> bool:
	return _men.has(p) and bool(_men[p]["in"])


func first() -> Player:
	return _man("first")


func seconds() -> float:
	return float(_track("scorer")["seconds"]) + _longer


func done() -> bool:
	return time >= seconds()


## How much they hold each other (0..1).
func share() -> float:
	if time < 0.0:
		return 0.0
	return smoothstep(0.0, 0.6, time) * (1.0 - smoothstep(seconds() - 0.6, seconds(), time))


## The middle of the two men in front of the camera.
func middle(part: float) -> Vector3:
	return Steering.flat(scorer.shown_position(part)).lerp(Steering.flat(first().shown_position(part)), 0.5 * smoothstep(0.0, 1.0, share()))


## The scorer can be taken now, and stays at `at`: the first one begins as soon as he is there.
func try_begin(at: Vector3) -> bool:
	_from = Steering.flat(at)
	var who := first()
	# Beside a wall he can stand nearer than his place.
	var there: bool = _men[who].has("run") and float(_men[who]["ran"]) >= (_men[who]["run"] as CelebrationRun).seconds
	if who.is_down() or Steering.flat(who.position - _place(who, 0.0)).length() > (1.6 if there else _n("group_begins_within", 0.45)):
		return false
	time = 0.0
	_join(scorer)
	_join(who)
	return true


## Brings a teammate to his place, so that he is there at his turn. `left`: seconds until the scorer can be taken.
func bring(p: Player, left: float, delta: float) -> void:
	var man: Dictionary = _men[p]
	var goal := _place(p, 0.0)
	var far := Steering.flat(p.position - goal).length()
	p.gesture = "open" if man["part"] == "first" and far < _n("mates_open_arms", 5.0) else "up" if man["part"] != "first" and far < 3.0 else ""
	if man.has("run"):
		_run_on(p, man, left, delta)
		return
	var by := _way_round(p, goal)
	var points: Array[Vector3] = [Steering.flat(p.position)]
	points.append_array(by)
	points.append(goal)
	# From a standstill he needs longer.
	var pace := Steering.flat(p.motion.velocity).length() / _n("group_run_speed", 4.7)
	var needs := CelebrationRun.length(points) / lerpf(_n("group_start_speed", 2.6), _n("group_run_speed", 4.7), clampf(pace, 0.0, 1.0)) + 0.1
	var starts := (_place(p, 0.05) - goal) / 0.05
	var turn := _turn_of(man, needs, left)
	if needs > turn - 0.25:
		var run := CelebrationRun.new(points[0], Steering.flat(p.motion.velocity), by, goal, starts, maxf(needs, turn))
		for again in range(8):
			if run.fastest() <= _n("mates_far_speed", 6.9):
				break
			# A long way round: he cannot be there so soon.
			needs = run.seconds * 1.1
			run = CelebrationRun.new(points[0], Steering.flat(p.motion.velocity), by, goal, starts, maxf(needs, _turn_of(man, needs, left)))
		man["run"] = run
		man["ran"] = 0.0
		man["pace"] = 1.0
		_run_on(p, man, left, delta)
		return
	# Too early: he comes without hurry, and waits a few steps away, from where he can run to them.
	var to := Steering.flat((by[0] if not by.is_empty() else goal - starts.normalized() * _n("group_waits", 1.8)) - p.position)
	if to.length() < 0.4:
		p.intent.face = Steering.flat(_from - p.position)
	else:
		GoalCelebration._run(p, to.normalized(), minf(clampf(far / maxf(0.2, turn), _n("group_slowest", 2.4), _n("mates_far_speed", 6.9)), 0.8 + to.length() * 2.6))


## In how many seconds it is his turn, when he needs `needs` to come: the first one when the scorer has done his movement (`left`),
## the others after him, on a jump if they jump together.
func _turn_of(man: Dictionary, needs: float, left: float) -> float:
	if man["part"] == "first":
		return maxf(0.0, left) if time < 0.0 else 0.0
	var now := time if time >= 0.0 else -maxf(0.0, left)
	var there := maxf(now + needs, _n("group_%s_after" % man["part"], 0.6))
	var beat := float(_setup.get("beat", 0.0))
	return (ceilf(there / beat - 0.01) * beat if beat > 0.0 else there) - now


func _run_on(p: Player, man: Dictionary, left: float, delta: float) -> void:
	var run: CelebrationRun = man["run"]
	# A little faster or slower than he had thought: he does not stop just before they take him in.
	var rest := maxf(0.0, run.seconds - float(man["ran"]))
	var most := _n("group_pace_most", 1.15)
	var wanted := clampf((rest + 0.3) / (_turn_of(man, rest - 0.1, left) + 0.3), 1.0 / most, most)
	man["pace"] = move_toward(float(man.get("pace", 1.0)), wanted, _n("group_pace_rate", 0.6) * delta)
	var step := delta * float(man["pace"])
	man["ran"] = float(man["ran"]) + step
	if float(man["ran"]) >= run.seconds + 0.05:
		# He is there before the others: he waits, looking at them.
		p.lead(Vector3.ZERO, _turned(p, _from - p.position, delta))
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
func _way_round(p: Player, goal: Vector3) -> Array[Vector3]:
	var here := Steering.flat(p.position)
	var near := Geometry3D.get_closest_point_to_segment(_from, here, goal)
	var room := _n("group_round", 1.15)
	if near.distance_to(_from) < room * 0.85 and near.distance_to(goal) > 0.05 and near.distance_to(here) > 0.05:
		return [_from - _to_camera * _n("group_behind", 1.6) + _way * signf((here - _from).dot(_way)) * 0.3]
	return []


## Moves those who hold each other, and lets the others in.
func update(delta: float) -> void:
	time += delta
	var beat := float(_setup.get("beat", 0.0))
	_wait_for_the_last()
	for p: Player in _men:
		var man: Dictionary = _men[p]
		if not man["in"]:
			var far := Steering.flat(p.position - _place(p, 0.0)).length()
			if time < _n("group_%s_after" % man["part"], 0.6) or time > _last_moment() or p.is_down() or far > _n("group_begins_within", 0.45) \
					or beat > 0.0 and fposmod(time, beat) > delta:
				continue
			_join(p, delta)
		_go_out(p, man)
		var t := time - float(man["began"])
		var fades := 1.0 - smoothstep(0.0, _n("group_settle_seconds", 0.5), time - float(man["since"]))
		var goal := _place(p, t) + ((man["off"] as Vector3) + (man["drift"] as Vector3) * (time - float(man["since"]))) * fades
		# The further he has to turn, the longer it takes him.
		var turning := maxf(_n("group_settle_seconds", 0.5), absf(float(man["turn"])) * _n("group_settle_turn", 0.28))
		var way := _way.rotated(Vector3.UP, _turn(p, t) + float(man["turn"]) * (1.0 - smoothstep(0.0, turning, time - float(man["since"]))))
		p.gesture = ""
		p.lead(Steering.flat(goal - p.position) / maxf(0.001, delta), way)


## One is still running to them when they would let go: they hold each other a little longer, once.
func _wait_for_the_last() -> void:
	var again := float(_setup.get("again", 0.0))
	if _longer > 0.0 or again <= 0.0 or time < seconds() - _n("group_tail_seconds", 1.2) - 0.1:
		return
	var came_late := func(p: Player) -> bool: return _men[p]["in"] and float(_men[p]["joined"]) > seconds() - _n("group_too_late", 1.7)
	if not _men.keys().any(_still_comes) and not _men.keys().any(came_late):
		return
	_longer = again
	for p: Player in _men:
		var man: Dictionary = _men[p]
		var t := time - float(man["began"]) if man["in"] else 0.0
		if t > again + 0.8:
			# Their movement sways or jumps with this rhythm: he does the same again.
			_go_to(p, man, t - again)


## He runs to them, and can still join them if they hold each other that little longer.
func _still_comes(p: Player) -> bool:
	var man: Dictionary = _men[p]
	if man["in"] or not man.has("run"):
		return false
	var there := time + (man["run"] as CelebrationRun).seconds - float(man["ran"])
	return there < _last_moment()


## Until when somebody can still join them (seconds; they can hold each other a little longer, once).
func _last_moment() -> float:
	return seconds() - _n("group_too_late", 1.7) + (float(_setup.get("again", 0.0)) if _longer <= 0.0 else 0.0)


func _go_to(p: Player, man: Dictionary, t: float) -> void:
	man["began"] = time - t
	_measure(p, man, t)
	p._animator.action_time = t
	p._animator.joins(-_n("group_tail_join", 0.25))


## All of them let go together: the one who came later goes to the end of his movement sooner.
func _go_out(p: Player, man: Dictionary) -> void:
	var track := _track(man["part"])
	var tail := _n("group_tail_seconds", 1.2)
	if man.get("out", false) or time < seconds() - tail or man["part"] in ["scorer", "first"]:
		return
	man["out"] = true
	_go_to(p, man, float(track["seconds"]) - tail)


## Too late to join them: he cheers beside, and does not come back to it.
func missed(p: Player) -> bool:
	var man: Dictionary = _men[p]
	if man.has("missed"):
		return true
	if time <= seconds() - _n("group_too_late", 1.7) or holds(p) or _still_comes(p):
		return false
	man["missed"] = true
	man.erase("run")
	p.led = false
	return true


## After everybody has his pose for this picture: the hands go where they belong.
func settle(delta: float) -> void:
	if time < 0.0 or done():
		return
	for p: Player in _men:
		var man: Dictionary = _men[p]
		if not man["in"] or p._animator.model == null:
			continue
		var t := time - float(man["began"])
		var room := TogetherRoom.new()
		for other: Player in _men:
			if other != p and bool(_men[other]["in"]):
				room.add(other, _n("group_arm_thick", 0.045))
		var held := {}
		man["elbows"]["delta"] = delta
		for hold: Dictionary in _track(man["part"])["hands"]:
			var from := float(hold["from"])
			var until := float(hold["until"])
			var weight := smoothstep(from - float(hold["in"]), from, t) * (1.0 - smoothstep(until, until + float(hold["out"]), t))
			var other := _man(hold["who"])
			if other == null or not holds(other):
				continue
			if hold.has("after"):
				# He reaches for the one who comes later when that one is there.
				weight *= smoothstep(float(hold["after"]) - float(hold["in"]), float(hold["after"]), time - float(_men[other]["joined"]))
			if weight > 0.0:
				held[hold["hand"]] = true
				_lay(p, other, hold, t, weight, room)
		for hand: String in ["left", "right"]:
			if not held.has(hand):
				TogetherHands.lay(p, _other_side(hand) if _hand < 0.0 else hand, p.position, Vector3.UP, 0.0, Vector3.DOWN, 0.0, room, Vector3.ZERO, man["elbows"])
		p._animator.model.rejoin()


func _lay(p: Player, other: Player, hold: Dictionary, t: float, weight: float, room: TogetherRoom) -> void:
	var mirrored := _hand < 0.0
	var spot := TogetherHands.place_of(other, _other_side(hold["place"]) if mirrored else str(hold["place"]))
	var at: Vector3 = spot[0]
	var out: Vector3 = spot[1]
	var off := 0.0
	for pat: float in hold.get("pats", []):
		var u := (t - pat) / _n("group_pat_seconds", 0.24)
		if u > 0.0 and u < 1.0:
			off = _n("group_pat_height", 0.05) * sin(PI * u)
	if hold.has("rubs"):
		# Round and round on that place.
		var along := Vector3.UP.slide(out).normalized() if absf(out.y) < 0.95 else _way.slide(out).normalized()
		var angle := t * TAU / float(hold["rubs"][1])
		at += (along * cos(angle) + out.cross(along) * sin(angle)) * float(hold["rubs"][0])
	var elbow := Vector3(hold["elbow"][0], hold["elbow"][1], hold["elbow"][2])
	# Not straight through him: over his shoulder, or out beside his ribs.
	var path := Vector3.ZERO
	if hold.has("path"):
		path = Vector3(hold["path"][0], hold["path"][1], hold["path"][2]) * sqrt(sin(PI * weight))
	if mirrored:
		elbow.x = -elbow.x
		path.x = -path.x
	TogetherHands.lay(p, _other_side(hold["hand"]) if mirrored else str(hold["hand"]), at, out, weight, elbow, off, room, path, _men[p]["elbows"])


static func _other_side(name: String) -> String:
	return name.replace("left", "right") if name.contains("left") else name.replace("right", "left")


## He takes his part from where he is.
func _join(p: Player, ago: float = 0.0) -> void:
	var man: Dictionary = _men[p]
	man["in"] = true
	man["elbows"] = {}
	man["joined"] = time
	man["began"] = time - ago
	p.held = true
	_measure(p, man, 0.0)
	man["since"] = time - ago
	p.animate("celebrate_%s_%s" % [_move, man["part"]], _hand)


## How far he is from where his movement has him at `t`, and how much faster he goes: both fade away.
func _measure(p: Player, man: Dictionary, t: float) -> void:
	man["since"] = time
	man["off"] = Steering.flat(p.position) - _place(p, t)
	man["drift"] = (Steering.flat(p.motion.velocity) - (_place(p, t + 0.02) - _place(p, t)) / 0.02).limit_length(_n("group_drift_most", 4.0))
	man["turn"] = wrapf(_way.signed_angle_to(p.motion.facing, Vector3.UP) - _turn(p, t), -PI, PI)


## Where his movement has him `t` seconds after it began (flat, world).
func _place(p: Player, t: float) -> Vector3:
	var row := _row(str(_men[p]["part"]), t)
	var ahead := row.y
	if _men[p]["part"] == "first" and float(_setup.get("chests", 0.0)) > 0.0:
		# Two broad chests need more room than the two of the movement.
		var room := TogetherHands.depth(p) + TogetherHands.depth(scorer) - float(_setup["chests"])
		ahead += room * smoothstep(0.2, 0.7, t)
	return _from + Vector3.UP.cross(_way) * _hand * row.x + _way * ahead


func _turn(p: Player, t: float) -> float:
	return deg_to_rad(_row(str(_men[p]["part"]), t).z) * _hand


## [aside, ahead, turned] at that moment.
func _row(part: String, t: float) -> Vector3:
	var track := _track(part)
	var rows: Array = track["root"]
	var at := clampf(t / float(track["every"]), 0.0, rows.size() - 1.0)
	var i := mini(int(at), rows.size() - 2)
	var a: Array = rows[i]
	var b: Array = rows[i + 1]
	return Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), at - i)


func _track(part: String) -> Dictionary:
	return Config.get_section("together")["%s_%s" % [_move, part]]


func _man(part: String) -> Player:
	for p: Player in _men:
		if _men[p]["part"] == part:
			return p
	return null


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("celebration", key, fallback))
