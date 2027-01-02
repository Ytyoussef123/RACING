extends Node
## Which foot, and which part of his shoe, plays the ball in a dribble: hundreds of touches of a man whose stick moves like a person's (as in
## dribble_stress), alone or with an opponent near (rival=1). At each touch the ball is looked at from the shoe that is nearest to it.
##   godot --headless --path . res://tests/touch_lab.tscn -- trials=40 seed=1 [calm=1] [man=man_0] [foot=left] [rival=1] [list=1]
## Prints "TOUCH ..." lines: how many with the toes, the inside, the outside, the sole; how far the shoe was; what it had to do with the way
## he sent the ball. It measures only (touch_test checks).

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
## The ball made faster or sent another way by this much (m/s) in one step: somebody played it.
const PLAYED := 0.35
const PARTS: Array[String] = ["laces", "toes", "inside", "outside", "sole", "heel", "none"]

var _opt := {"trials": "40", "seed": "1", "calm": "", "man": "man_0", "foot": "right", "rival": "", "list": "", "seconds": "6"}
var _rng := RandomNumberGenerator.new()
## One dictionary a touch (see `_look`).
var touches: Array[Dictionary] = []


func _ready() -> void:
	# touch_test plays its own trials.
	if get_parent() != get_tree().root:
		return
	_read()
	for t in range(int(_opt["trials"])):
		_trial()
	report()
	get_tree().quit()


func _read() -> void:
	for arg in OS.get_cmdline_user_args():
		if _opt.has(arg.get_slice("=", 0)):
			_opt[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_rng.seed = int(_opt["seed"])


## One man with the ball for some seconds, the stick going here and there.
func _trial() -> void:
	var ctx := MatchContext.new()
	ctx.court = CourtData.load_court("city_night")
	ctx.ball = BallPhysics.new()
	var p := _man(ctx, 0, "res://assets/art/players/bodies/%s.glb" % _opt["man"], Vector3(-6.0, 0.0, 0.0), Vector3.RIGHT)
	p.preferred_foot = _opt["foot"]
	var rival: Player = _man(ctx, 1, "", Vector3(2.0, 0.0, 1.0), Vector3.LEFT) if not str(_opt["rival"]).is_empty() else null
	if rival != null:
		p.team.opponent = rival.team
		rival.team.opponent = p.team
	ctx.ball.place(Vector3(-5.5, float(Config.get_value("ball", "radius", 0.11)), 0.0))
	ctx.possession.take(p, ctx.ball)
	var stick := Vector3.RIGHT
	var target := stick
	var rate := 20.0
	var sprint := false
	var left := 0.0
	var wait := 0.0
	var legs := _legs(p)
	for i in range(int(float(_opt["seconds"]) / DT)):
		left -= DT
		if left <= 0.0:
			left = _rng.randf_range(0.35, 1.3)
			var angle := _rng.randf_range(-25.0, 25.0) if _rng.randf() < 0.3 else _rng.randf_range(30.0, 180.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
			if absf(p.position.x) > 13.0 or absf(p.position.z) > 7.0:
				angle = rad_to_deg(stick.signed_angle_to(Steering.flat(-p.position).normalized(), Vector3.UP))
			target = stick.rotated(Vector3.UP, deg_to_rad(angle))
			rate = _rng.randf_range(6.0, 40.0)
			sprint = _rng.randf() < 0.35
		stick = stick.slerp(target, 1.0 - exp(-rate * DT)).normalized()
		var intent := PlayerIntent.new()
		intent.move = stick
		intent.sprint = sprint
		intent.calm = not str(_opt["calm"]).is_empty() and not sprint
		p.intent = intent
		if rival != null:
			# He comes, and stays a step away: he looks for the ball and does not take it.
			rival.intent = PlayerIntent.new()
			var to := Steering.flat(ctx.ball.position - rival.position)
			rival.intent.move = to.normalized() * clampf((to.length() - 1.3) * 1.5, -1.0, 1.0)
			rival.intent.face = to.normalized()
		var ball_was := Steering.flat(ctx.ball.velocity)
		DribbleAssist.adjust(p, ctx)
		for one: Player in ctx.all_players:
			one.move(DT, ctx.court, ctx.possession.holder == one)
		p.handling.update(DT, p, ctx)
		var ball := ctx.ball.position
		var sent := Steering.flat(ctx.ball.velocity)
		ctx.ball.step(DT)
		CourtBounds.resolve(ctx.ball, ctx.court)
		p.update_look(DT)
		if ctx.possession.holder != p:
			break
		wait -= DT
		if wait <= 0.0 and not ctx.ball.controlled and sent.distance_to(ball_was) > PLAYED and i > 5:
			wait = 0.1
			# The last picture before the ball goes another way is the one where the shoe is on it; or the one after.
			var one := _look(p, legs, ball, ball_was, sent, rival)
			var after := _look(p, _legs(p), ctx.ball.position, ball_was, sent, rival)
			touches.append(one if absf(one["far"]) <= absf(after["far"]) else after)
		legs = _legs(p)
	for one: Player in ctx.all_players:
		one.free()


## Both shoes as they are drawn now.
func _legs(p: Player) -> Array:
	return [p.shape().leg(0).slice(0, 2).duplicate(true), p.shape().leg(1).slice(0, 2).duplicate(true)]


func _man(ctx: MatchContext, side: int, body: String, at: Vector3, way: Vector3) -> Player:
	var team := Team.new()
	team.index = side
	team.attack_sign = 1.0 if side == 0 else -1.0
	team.tuning = AiTuning.for_difficulty("normal")
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.team = team
	team.players.append(p)
	if not body.is_empty():
		p.use_model_body(body)
	p.motion.speed_factor = 1.0
	p.reset_to(at, way)
	ctx.add_team(team)
	return p


## The ball seen from the shoe that plays it. "foot" (+1 right), "part", "far" (m, from the skin of the shoe to the skin of the ball), "out" and
## "ahead" (m: the ball's middle beside the line of the shoe, + to its outside, and along it from its middle), "turns" (degrees: the way he sends
## it from the way he goes, + to his right), "aside" (m: the ball to the right of his middle), "speed", "carries" (that foot stands and carries him).
func _look(p: Player, legs: Array, ball: Vector3, was: Vector3, sent: Vector3, rival: Player) -> Dictionary:
	# The ball as it is drawn, a little larger.
	var round: float = p._animator.model.ball_round
	ball.y += round - float(Config.get_value("ball", "radius", 0.11))
	var best := INF
	var foot := 0
	var near := Vector3.ZERO
	for i in range(2):
		for part: Array in legs[i]:
			var a: Vector3 = part[0]
			var along: Vector3 = part[1] - a
			var share := clampf((ball - a).dot(along) / maxf(0.000001, along.length_squared()), 0.0, 1.0)
			var far := ball.distance_to(a + along * share) - lerpf(part[2], part[3], share) - round
			if far < best:
				best = far
				foot = i
				near = (a + along * share - ball).normalized()
	var shoe: Array = legs[foot]
	var tip: Vector3 = shoe[0][0]
	var heel: Vector3 = shoe[1][1]
	var line := Steering.flat(tip - heel).normalized()
	var right := Vector3(-line.z, 0.0, line.x)
	var from := ball - (tip + heel) * 0.5
	var out := from.dot(right) * (1.0 if foot == 1 else -1.0)
	var ahead := from.dot(line)
	var run := Steering.flat(p.motion.velocity)
	var facing := p.motion.facing
	var side := Vector3(-facing.z, 0.0, facing.x)
	var push := sent - was
	var part := "none"
	if best < 0.08:
		if near.y > 0.72:
			part = "sole"
		elif ahead > tip.distance_to(heel) * 0.5 and absf(out) < 0.09:
			part = "toes"
		elif ahead < -tip.distance_to(heel) * 0.4:
			part = "heel"
		else:
			part = "outside" if out > 0.0 else "inside"
	# He hits it from behind: the shoe is on the other side of the ball than the way it goes (or on top of it), and it is not the one he stands on.
	var flat := Steering.flat(near)
	var sense := best < 0.08 and (part == "sole" or flat.length() > 0.01 and flat.normalized().dot(push.normalized()) < -0.35)
	return {"sense": sense, "foot": 1.0 if foot == 1 else -1.0, "part": part, "far": best, "out": out, "ahead": ahead, "speed": run.length(),
		"turns": rad_to_deg(atan2(push.dot(side), push.dot(facing))), "bends": rad_to_deg(atan2(sent.dot(side), sent.dot(facing))), "aside": Steering.flat(ball - p.position).dot(side),
		"before": Steering.flat(ball - p.position).dot(facing), "carries": p._animator.model.limbs.foot_down[foot],
		"kind": _part_of(p), "lead": p._animator.touch_lead, "since": p._animator.touch_time,
		"off": rad_to_deg(push.angle_to(p._animator.touch_push)) if p._animator.touch_push != Vector3.ZERO else -1.0, "share": p._animator.model.stride.touch_share, "weight": p._animator.model.limbs.foot_weight, "act": p._animator.action, "chosen": p._animator.touch_side, "turning": p._animator.touch_push != Vector3.ZERO,
		"rival": 0.0 if rival == null or rival.position.distance_to(p.position) > 2.0 else (1.0 if foot == 1 else -1.0) * Steering.flat(rival.position - p.position).normalized().dot(side)}


## The part that was chosen (a version of the game from before TouchChoice has none).
static func _part_of(p: Player) -> String:
	return str(p._animator._touches.get("part"))


func report() -> void:
	var ways := {"straight": [0.0, 25.0], "a little": [25.0, 60.0], "across": [60.0, 120.0], "back": [120.0, 181.0]}
	print("TOUCH %d touches, %.0f of 100 make sense" % [touches.size(), 100.0 * touches.filter(func(t: Dictionary) -> bool: return t["sense"]).size() / touches.size()])
	for way: String in ways:
		var some := touches.filter(func(t: Dictionary) -> bool: return absf(t["turns"]) >= ways[way][0] and absf(t["turns"]) < ways[way][1])
		if some.is_empty():
			continue
		var line := ""
		for part in PARTS:
			line += " %s %.0f" % [part, 100.0 * some.filter(func(t: Dictionary) -> bool: return t["part"] == part).size() / some.size()]
		var own := some.filter(func(t: Dictionary) -> bool: return t["foot"] * t["turns"] > 0.0).size()
		var carries := some.filter(func(t: Dictionary) -> bool: return t["carries"]).size()
		some.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["far"] < b["far"])
		print("TOUCH %s: %d, %.0f of 100 make sense; of 100:%s; foot of that side %.0f, a foot that stands %.0f; %.0f cm from the shoe in the middle case, %.0f at 90 of 100" % [way, some.size(), 100.0 * some.filter(func(t: Dictionary) -> bool: return t["sense"]).size() / some.size(), line,
			100.0 * own / some.size(), 100.0 * carries / some.size(), some[some.size() / 2]["far"] * 100.0, some[int(some.size() * 0.9)]["far"] * 100.0])
	_chosen()
	var beside := touches.filter(func(t: Dictionary) -> bool: return absf(t["rival"]) > 0.5)
	if not beside.is_empty():
		print("TOUCH with a defender at his side: %d, %.0f of 100 with the far foot" % [beside.size(), 100.0 * beside.filter(func(t: Dictionary) -> bool: return t["rival"] < 0.0).size() / beside.size()])
	if not str(_opt["list"]).is_empty():
		for t in touches:
			print("  ", t)


## What was chosen beside what was seen: how often the foot and the part are the ones of the choice, and how far the ball then is from the shoe.
func _chosen() -> void:
	for part in PARTS:
		var some := touches.filter(func(t: Dictionary) -> bool: return t["kind"] == part)
		if some.is_empty():
			continue
		var line := ""
		for seen in PARTS:
			line += " %s %.0f" % [seen, 100.0 * some.filter(func(t: Dictionary) -> bool: return t["part"] == seen).size() / some.size()]
		print("TOUCH chosen %s: %d, %.0f of 100 make sense; that foot %.0f; seen:%s; the push %.0f degrees off in the middle case" % [part, some.size(),
			100.0 * some.filter(func(t: Dictionary) -> bool: return t["sense"]).size() / some.size(), 100.0 * some.filter(func(t: Dictionary) -> bool: return t["foot"] == t["chosen"]).size() / some.size(), line, _middle(some, "off")])


static func _middle(some: Array[Dictionary], what: String) -> float:
	var all := some.map(func(t: Dictionary) -> float: return t[what])
	all.sort()
	return all[all.size() / 2]
