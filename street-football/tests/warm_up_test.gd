extends Node
## Headless checks of the warm-up before the first kick-off (WarmUp), run by CI:
##   godot --headless --path street-football res://tests/warm_up_test.tscn
## Prints one "TEST PASS" / "TEST FAIL" line per check, then "WARM UP TESTS DONE: N failure(s)".
## Real matches, stepped by hand: everybody does something, neighbours not the same, on the spot, then ready; the
## person's stick, a tap or PASS starts the match at once and what he pressed counts.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0

var _failures := 0


## What the person does, written by the test.
class Hands extends HumanInput:
	var next := PlayerIntent.new()

	func read(_attacking: bool, _clearing: bool = false) -> PlayerIntent:
		var now := next
		next = PlayerIntent.new()
		return now


func _ready() -> void:
	SaveGame.in_memory = true
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = 60.0
	var plain := _match(1, false)
	_check("a test match without it starts at once", plain._warm_up == null and plain.flow.state == MatchFlow.State.PLAYING)
	plain.free()
	for started: int in [1, 2, 3]:
		_test_whole(started)
	_test_cut("the stick", func(hands: Hands, _game: Node) -> void: hands.next.move = Vector3(0.0, 0.0, 1.0))
	_test_cut("a tap anywhere", func(_hands: Hands, game: Node) -> void: game._touch._finger_down(3, Vector2(5000.0, -5000.0)))
	_test_cut("SPRINT", func(hands: Hands, _game: Node) -> void: hands.next.sprint = true)
	_test_pass()
	_test_plans()
	_test_backs()
	print("WARM UP TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


func _match(seed_number: int, warm: bool) -> Node:
	MatchSetup.test_seed = seed_number
	MatchSetup.test_warm_up = warm
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	game.process_mode = Node.PROCESS_MODE_DISABLED
	for p: Player in game.ctx.all_players:
		if p._animator.model == null:
			p.use_model_body()
	return game


func _hold(game: Node) -> Hands:
	var hands := Hands.new(game._touch)
	game.set("_input", hands)
	game._human = HumanControl.new(game.ctx.teams[0])
	game._human.select(RestartPlacer.most_attacking(game.ctx.teams[0]))
	return hands


func _step(game: Node) -> void:
	game._physics_process(DT)
	for p: Player in game.ctx.all_players:
		p.update_look(DT)


func _doing(p: Player) -> String:
	return p._animator.action if WarmUp.is_one(p._animator.action) else ""


func _test_whole(seed_number: int) -> void:
	var game := _match(seed_number, true)
	var ctx: MatchContext = game.ctx
	var name := "match %d: " % seed_number
	var clock: String = game.flow.clock_text()
	var spots := {}
	var seen := {}
	var begins := {}
	var same_beside := 0
	var together := 0
	var moved := 0.0
	var line := ctx.all_players.filter(func(p: Player) -> bool: return not p.is_keeper)
	line.sort_custom(func(a: Player, b: Player) -> bool: return a.position.x < b.position.x)
	for p: Player in ctx.all_players:
		spots[p] = p.position
		seen[p] = {}
	var steps := 0
	while game._warm_up != null and steps < 1200:
		steps += 1
		var was := {}
		for p: Player in ctx.all_players:
			was[p] = _doing(p)
		_step(game)
		var began := 0
		for p: Player in ctx.all_players:
			moved = maxf(moved, p.position.distance_to(spots[p]))
			var now := _doing(p)
			if now.is_empty():
				continue
			seen[p][now] = true
			if was[p] != now:
				began += 1
				if not begins.has(p):
					begins[p] = steps
		if steps > 1:
			together = maxi(together, began)
		for i in range(line.size() - 1):
			if not _doing(line[i]).is_empty() and _doing(line[i]) == _doing(line[i + 1]):
				same_beside += 1
		if game._warm_up != null and steps * DT > WarmUp.seconds() - 0.1:
			for p: Player in ctx.all_players:
				if not _doing(p).is_empty():
					_check(name + "nobody is still warming up at the whistle", false, "%s %s" % [p.display_name, _doing(p)])
	_check(name + "the whistle goes after %.1f s" % WarmUp.seconds(), absf(steps * DT - WarmUp.seconds()) < 0.1, "%.2f s" % (steps * DT))
	_check(name + "the match plays then", game.flow.state == MatchFlow.State.PLAYING)
	_check(name + "the clock has waited", game.flow.clock_text() == clock, "%s, %s" % [clock, game.flow.clock_text()])
	_check(name + "everybody has warmed up", seen.values().all(func(did: Dictionary) -> bool: return not did.is_empty()))
	var kinds := {}
	for p: Player in seen:
		for action: String in seen[p]:
			kinds[action] = true
	_check(name + "at least 5 different movements", kinds.size() >= 5, str(kinds.keys()))
	_check(name + "neighbours never do the same", same_beside == 0, "%d pictures" % same_beside)
	_check(name + "they do not begin together", together <= 2, "%d at once" % together)
	_check(name + "on the spot", moved < 0.05, "%.2f m" % moved)
	var off := 0.0
	for p: Player in ctx.all_players:
		off = maxf(off, rad_to_deg(p.motion.facing.angle_to(Steering.flat(ctx.ball.position - p.position))) if p != ctx.possession.holder else 0.0)
	_check(name + "all turned to the ball at the whistle", off < 30.0, "%.0f degrees" % off)
	var kicks: int = ctx.possession.kick_count
	for i in range(480):
		_step(game)
	_check(name + "the ball is played after it", ctx.possession.kick_count > kicks)
	game.free()


func _test_cut(what: String, does: Callable) -> void:
	var game := _match(2, true)
	var hands := _hold(game)
	for i in range(100):
		_step(game)
	_check(what + ": still warming up before it", game._warm_up != null and not _doing(game._human.controlled).is_empty() or game._warm_up != null)
	does.call(hands, game)
	_step(game)
	_check(what + " starts the match in the same step", game._warm_up == null and game.flow.state == MatchFlow.State.PLAYING)
	_check(what + ": nobody goes on warming up", game.ctx.all_players.all(func(p: Player) -> bool: return _doing(p).is_empty()))
	game.free()


## PASS during the warm-up is the first pass of the match, and the stick moves him at once.
func _test_pass() -> void:
	for seed_number in range(1, 9):
		var game := _match(seed_number, true)
		if game.ctx.possession.holder.team != game.ctx.teams[0]:
			game.free()
			continue
		var hands := _hold(game)
		for i in range(80):
			_step(game)
		var kicks: int = game.ctx.possession.kick_count
		hands.next.pass_pressed = true
		var steps := 0
		while game.ctx.possession.kick_count == kicks and steps < 60:
			_step(game)
			steps += 1
		_check("PASS during the warm-up is a pass", game.ctx.possession.kick_count > kicks and steps < 40, "%d steps" % steps)
		game.free()
		game = _match(seed_number, true)
		hands = _hold(game)
		for i in range(80):
			_step(game)
		var from: Vector3 = game._human.controlled.position
		for i in range(30):
			hands.next.move = Vector3(0.0, 0.0, 1.0)
			_step(game)
		var ran: float = game._human.controlled.position.distance_to(from)
		_check("the stick moves him at once", ran > 0.6, "%.2f m in half a second" % ran)
		game.free()
		return
	_check("PASS during the warm-up is a pass", false, "no seed gives the ball to the person")


## Every movement of a plan exists, begins before the one after it, and ends before everybody gets ready.
func _test_plans() -> void:
	var last := WarmUp.seconds() - float(Config.get_value("warm_up", "ready_seconds", 0.75))
	var plans: Array = (Config.get_value("warm_up", "plans", []) as Array) + (Config.get_value("warm_up", "keepers", []) as Array)
	plans.append(Config.get_value("warm_up", "taker", {}))
	for i in range(plans.size()):
		var ends := -10.0
		for part: Array in plans[i]["parts"]:
			_check("plan %d: %s is a movement" % [i, part[0]], WarmUp.ACTIONS.has(part[0]))
			_check("plan %d: %s begins when the one before has ended" % [i, part[0]], float(part[1]) >= ends, "%.2f s, %.2f s" % [part[1], ends])
			ends = float(part[1]) + float(Config.get_value("animation", str(part[0]) + "_seconds", 0.0))
		_check("plan %d ends in time" % i, ends <= last + 0.15, "%.2f s of %.2f" % [ends, last])


## His back stays straight: it leans forward little more than when he stands (the user's own rule for every movement).
func _test_backs() -> void:
	var game := _match(1, false)
	var p: Player = game.ctx.teams[0].players[2]
	for action: String in WarmUp.ACTIONS:
		p.reset_to(Vector3.ZERO, Vector3.RIGHT)
		p.intent = PlayerIntent.new()
		for i in range(40):
			_move(p, game)
		var stands := _lean(p)
		p.warm_up(action, 1.0, 0.0)
		var most := 0.0
		while not _doing(p).is_empty():
			_move(p, game)
			most = maxf(most, _lean(p) - stands)
		# Landing from a hop he bends a little.
		_check("%s: his back stays straight" % action, most < (16.0 if action == "warm_hops" else 11.0), "%.0f degrees forward" % most)
	game.free()


func _move(p: Player, game: Node) -> void:
	p.move(DT, game.ctx.court, false)
	p.update_look(DT)


## How far his neck is ahead of his hips (degrees).
func _lean(p: Player) -> float:
	var body: ModelBody = p._animator.model
	var skeleton: Skeleton3D = body._skeleton
	var up := skeleton.global_basis * (skeleton.get_bone_global_pose(body._bones["Neck"]).origin - skeleton.get_bone_global_pose(body._bones["Hips"]).origin)
	return rad_to_deg(atan2(up.dot(p.motion.facing), up.y))
