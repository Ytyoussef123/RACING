extends "res://tests/speed_lab.gd"
## After a pass or a cross, in whole matches with the bodies: while the ball travels nobody turns his back on it and runs off,
## nobody sprints; when it has arrived everybody runs again; and no hand, foot or hip jumps on the way (user, 2026-12-29).
## Run: godot --headless --fixed-fps 60 --path street-football res://tests/watch_pass_test.tscn (-- seeds=60,61 for other matches)
## Prints the hardest moments, one line per check and a last line "WATCH PASS TESTS DONE: N failure(s)".

const SEEDS: Array[int] = [3, 8, 14, 21, 40, 51]
const SECONDS := 55.0
## From so many seconds after the kick he must have slowed down and turned: before, his run carries him on.
const LATE := 0.6
## m/s in one picture, while he watches (from the end of the kick on) and as he sets off. The rest of a match: up to 25 for a foot.
const PARTS := {"LeftHand": 14.0, "RightHand": 14.0, "LeftFoot": 20.0, "RightFoot": 20.0, "Hips": 8.0}

## Passes on their way: player -> {"since", "kick", "back", "fast", "clean"...}; the finished ones.
var _open: Dictionary = {}
var _done: Array[Dictionary] = []
var _kick := 0
## Player -> part -> [where, how fast].
var _parts: Dictionary = {}
var _jolts: Dictionary = {}
var _failures := 0


func _ready() -> void:
	super()
	if not Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("seeds=")):
		_seeds = SEEDS.duplicate()
	MatchSetup.test_match_seconds = SECONDS


func _next() -> void:
	_open.clear()
	_parts.clear()
	_kick = 0
	super()


func picture_done() -> void:
	if _match == null:
		return
	var ctx: MatchContext = _match.ctx
	if ctx.possession.kick_count != _kick:
		_kick = ctx.possession.kick_count
		var by := ctx.possession.last_kicker
		if ctx.possession.last_kick_kind == "pass" and by != null and not by.is_keeper and ctx.possession.pass_target != null:
			_open[by] = {"kick": _kick, "since": 0.0, "after": -1.0, "back": false, "fast": 0.0, "went": 0.0, "name": "seed %d, %s" % [_seeds[_index], by.display_name]}
	for p: Player in ctx.all_players:
		_see(p)
	for p: Player in _open.keys():
		var one: Dictionary = _open[p]
		one["since"] += 1.0 / 60.0
		if one["since"] < 0.05:
			# The control goes to the receiver in the next step.
			continue
		if one["after"] < 0.0 and (not p.ai.watch.active or p.selected):
			one["after"] = 0.0
			if ctx.possession.holder == null or ctx.possession.holder.team != p.team or p.selected:
				# Cut out, out of play, or the person plays him again: not looked at any more.
				_finish(p, one)
				continue
		if one["after"] >= 0.0:
			one["after"] += 1.0 / 60.0
			one["went"] = maxf(one["went"], Steering.flat(p.motion.velocity).length())
			if one["after"] > 0.9 or ctx.possession.holder != null and ctx.possession.holder.team != p.team or p.selected or ctx.possession.pass_target == p:
				_finish(p, one)
		elif one["since"] > LATE:
			var to := Steering.flat(ctx.ball.position - p.position)
			one["back"] = one["back"] or p.motion.facing.angle_to(to) > deg_to_rad(100.0) and p.motion.velocity.length() > 1.5
			one["fast"] = maxf(one["fast"], Steering.flat(p.motion.velocity).length())


func _finish(p: Player, one: Dictionary) -> void:
	_open.erase(p)
	_done.append(one)


## How much a part of him changes its speed in one picture, from the end of his kick on.
func _see(p: Player) -> void:
	var body := p._animator.model
	var s: Skeleton3D = body._skeleton
	var was: Dictionary = _parts.get(p, {})
	var now := {}
	if p._looks_skipped > 0 or p.look._out_of_sight():
		# Nobody sees him: his body is worked out at every third picture only.
		_parts.erase(p)
		return
	var looked: bool = _open.has(p) and _open[p]["since"] > 0.35 and p._animator.action in ["", "pass"]
	for part: String in PARTS:
		var at := s.global_transform * s.get_bone_global_pose(body._blender.bones[part]).origin
		var speed: Vector3 = (at - was[part][0]) * 60.0 if was.has(part) else Vector3.ZERO
		if looked and was.has(part) and was[part][1] != Vector3.ZERO:
			var jolt := speed.distance_to(was[part][1])
			if jolt > _jolts.get(part, [0.0])[0]:
				_jolts[part] = [jolt, "%s, %.2f s after the kick" % [_open[p]["name"], _open[p]["since"]]]
		now[part] = [at, speed]
	_parts[p] = now


func _report() -> void:
	var late := _done.filter(func(d: Dictionary) -> bool: return d["since"] - maxf(0.0, d["after"]) > LATE + 0.15)
	var backs := late.filter(func(d: Dictionary) -> bool: return d["back"])
	var fast := late.filter(func(d: Dictionary) -> bool: return d["fast"] > 4.6)
	var freed := _done.filter(func(d: Dictionary) -> bool: return d["after"] > 0.8)
	var ran := freed.filter(func(d: Dictionary) -> bool: return d["went"] > 2.6)
	_check("passes that travel were seen", late.size() >= 20 and freed.size() >= 20, "%d and %d" % [late.size(), freed.size()])
	_check("nobody runs off with his back to his pass", backs.size() <= late.size() * 0.06, "%d of %d: %s" % [backs.size(), late.size(), str(backs.map(func(d: Dictionary) -> String: return d["name"]))])
	_check("nobody sprints while it travels", fast.size() <= late.size() * 0.06, "%d of %d" % [fast.size(), late.size()])
	_check("the ball has arrived: they run again", ran.size() >= freed.size() * 0.5, "%d of %d within 0.9 s" % [ran.size(), freed.size()])
	for part: String in PARTS:
		var worst: Array = _jolts.get(part, [INF, "never seen"])
		_check("no jump: %s" % part, worst[0] < PARTS[part], "%.1f m/s in one picture (%s)" % worst)
	print("WATCH PASS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(what: String, ok: bool, detail: String) -> void:
	print("TEST %s %s (%s)" % ["PASS" if ok else "FAIL", what, detail])
	if not ok:
		_failures += 1
