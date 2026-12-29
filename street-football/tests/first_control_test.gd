extends "res://tests/receive_lab.gd"
## How each man takes a pass on the ground and turns with it (FirstControl, Reception, Dribbling), run by CI:
##   godot --headless --fixed-fps 60 --path street-football res://tests/first_control_test.tscn --quit-after 60000
## User, 2026-12-29: directed first touch for the winger and the first man he made, at normal speed, no sprint; the defender
## heavier, longer and slower. Prints "TEST PASS" / "TEST FAIL" lines, then "FIRST CONTROL TESTS DONE: N failure(s)".

var _failures := 0


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


func _all() -> void:
	_test_who()
	_test_others()
	var game: Node = await _open()
	var ctx: MatchContext = game.ctx
	var home: Team = ctx.teams[0]
	var human := HumanControl.new(home)
	var thumb := Thumb.new(game._touch)
	game.set("_input", thumb)
	game._human = human
	for p: Player in ctx.all_players:
		p._animator.model = null
		p.set_process(false)
	_early = 0.5
	var got := {}
	for id: String in MEN:
		var man: Player = home.players.filter(func(p: Player) -> bool: return p.profile.id == id)[0]
		for ask: float in [90.0, 135.0]:
			for sprint: bool in [false, true]:
				thumb.sprint = sprint
				got["%s %d %s" % [id, ask, sprint]] = await _one(game, ctx, human, thumb, man, ask, 14.0, 0.0)
	_check("nobody loses the ball", not got.values().any(func(row: Dictionary) -> bool: return row.is_empty()), str(got))
	if _failures > 0:
		_end()
		return
	for id: String in ["moussa_kandere", "leon_achterbosch"]:
		var usual: Dictionary = got["arjun_malhovar 135 false"]
		var his: Dictionary = got[id + " 135 false"]
		_check("%s waits for it half turned" % id, his["open"] > 65.0 and his["open"] > usual["open"] + 15.0, "%.0f degrees, usual %.0f" % [his["open"], usual["open"]])
		_check("%s goes with it in one movement" % id, his["looks"] < 0.35 and his["runs"] < 0.35 and his["ball"] < 1.0, str(his))
		var run := (home.players.filter(func(p: Player) -> bool: return p.profile.id == id)[0] as Player).motion.top_speed(false)
		_check("%s: SPRINT held, no sprint just after the control" % id, got[id + " 90 true"]["fast_at_first"] < run * 1.05, "%.1f m/s, run %.1f" % [got[id + " 90 true"]["fast_at_first"], run])
	for ask: String in ["90", "135"]:
		var slow: Dictionary = got["ilyes_benzerrak %s false" % ask]
		var usual: Dictionary = got["arjun_malhovar %s false" % ask]
		_check("the defender, %s degrees: much slower than the others" % ask, slow["far"] < usual["far"] * 0.7 and slow["runs"] > usual["runs"] + 0.2,
			"%.1f m after 1 s, usual %.1f; runs after %.2f s, usual %.2f" % [slow["far"], usual["far"], slow["runs"], usual["runs"]])
	await _test_pass_at_once(game, ctx, human, thumb)
	_end()


func _end() -> void:
	print("FIRST CONTROL TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_who() -> void:
	var directed: Array[String] = []
	var wrong: Array[String] = []
	for id: String in Roster.player_ids():
		var p := Player.new()
		p.profile = Roster.player(id)
		var kind := FirstControl.of(p)
		if kind == FirstControl.Kind.DIRECTED:
			directed.append(id)
		elif (kind == FirstControl.Kind.HEAVY) != (str(p.profile.positions[0]) == "DEF"):
			wrong.append(id)
		p.free()
	directed.sort()
	_check("directed: the winger and the first man only", directed == ["leon_achterbosch", "moussa_kandere"], str(directed))
	_check("heavy: every defender and nobody else", wrong.is_empty(), str(wrong))


func _test_others() -> void:
	_check("everybody else as before", FirstControl.turn(FirstControl.Kind.USUAL) == Reception._n("reception_turn_factor", 0.0)
		and FirstControl.opens(FirstControl.Kind.USUAL)[0] == Reception._n("reception_open_share", 0.0)
		and FirstControl.opens(FirstControl.Kind.USUAL)[1] == Reception._n("reception_open_degrees", 0.0))


## The defender may still play it at once: a pass asked just after the ball reaches him leaves, where the stick says.
func _test_pass_at_once(game: Node, ctx: MatchContext, human: HumanControl, thumb: Thumb) -> void:
	var man: Player = ctx.teams[0].players.filter(func(p: Player) -> bool: return p.profile.id == "ilyes_benzerrak")[0]
	thumb.sprint = false
	thumb.passes = 0.12
	var row := await _one(game, ctx, human, thumb, man, 90.0, 14.0, 0.0)
	thumb.passes = -1.0
	var way := Steering.flat(ctx.ball.velocity).normalized()
	_check("the defender can still pass it at once, where the stick says", row.is_empty() and ctx.possession.last_kicker == man and way.dot(Vector3.FORWARD) > 0.4,
		"%s %s" % [row, way])
