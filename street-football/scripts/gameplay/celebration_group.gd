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
var _parts: GroupParts = GroupParts.new()
var _ways: GroupWays = GroupWays.new()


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
	return float(_parts._track(self, "scorer")["seconds"]) + _longer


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
	if who.is_down() or Steering.flat(who.position - _parts._place(self, who, 0.0)).length() > (1.6 if there else _n("group_begins_within", 0.45)):
		return false
	time = 0.0
	_parts._join(self, scorer)
	_parts._join(self, who)
	return true


## Moves those who hold each other, and lets the others in.
func update(delta: float) -> void:
	time += delta
	var beat := float(_setup.get("beat", 0.0))
	_wait_for_the_last()
	for p: Player in _men:
		var man: Dictionary = _men[p]
		if not man["in"]:
			var far := Steering.flat(p.position - _parts._place(self, p, 0.0)).length()
			if time < _n("group_%s_after" % man["part"], 0.6) or time > _last_moment() or p.is_down() or far > _n("group_begins_within", 0.45) \
					or beat > 0.0 and fposmod(time, beat) > delta:
				continue
			_parts._join(self, p, delta)
		_go_out(p, man)
		var t := time - float(man["began"])
		var fades := 1.0 - smoothstep(0.0, _n("group_settle_seconds", 0.5), time - float(man["since"]))
		var goal := _parts._place(self, p, t) + ((man["off"] as Vector3) + (man["drift"] as Vector3) * (time - float(man["since"]))) * fades
		# The further he has to turn, the longer it takes him.
		var turning := maxf(_n("group_settle_seconds", 0.5), absf(float(man["turn"])) * _n("group_settle_turn", 0.28))
		var way := _way.rotated(Vector3.UP, _parts._turn(self, p, t) + float(man["turn"]) * (1.0 - smoothstep(0.0, turning, time - float(man["since"]))))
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
	_parts._measure(self, p, man, t)
	p._animator.action_time = t
	p._animator.joins(-_n("group_tail_join", 0.25))


## All of them let go together: the one who came later goes to the end of his movement sooner.
func _go_out(p: Player, man: Dictionary) -> void:
	var track := _parts._track(self, man["part"])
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
		for hold: Dictionary in _parts._track(self, man["part"])["hands"]:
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
				_parts._lay(self, p, other, hold, t, weight, room)
		for hand: String in ["left", "right"]:
			if not held.has(hand):
				TogetherHands.lay(p, GroupParts._other_side(hand) if _hand < 0.0 else hand, p.position, Vector3.UP, 0.0, Vector3.DOWN, 0.0, room, Vector3.ZERO, man["elbows"])
		p._animator.model.rejoin()


func _man(part: String) -> Player:
	for p: Player in _men:
		if _men[p]["part"] == part:
			return p
	return null


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("celebration", key, fallback))
