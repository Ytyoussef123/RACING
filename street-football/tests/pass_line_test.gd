extends "res://tests/kick_power_test.gd"
## Headless checks of the pass line (PassPreview, PassLine) and the arrow of the circle, run by CI:
##   godot --headless --path street-football res://tests/pass_line_test.tscn
## Also the shot line and the green circle of a sprint. The main one: the teammate and the place shown just before the finger lifts are those of the real
## kick. Prints "TEST PASS" / "TEST FAIL" lines, then "PASS LINE TESTS DONE: N failure(s)".


func _ready() -> void:
	_test_shown_only_when_asked()
	_test_same_as_kick()
	_test_lands_where_shown()
	_test_stays_inside()
	_test_keeper_throw()
	_test_follows_stick()
	_test_line_fades()
	_test_arrow()
	_test_shot()
	_test_sprint_circle()
	print("PASS LINE TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _step(setup: Array, intent: PlayerIntent) -> void:
	setup[1].intent = intent
	setup[1].handling.update(DT, setup[1], setup[0])


static func _asking(kind: String, aim: Vector3, lofted: bool = false) -> PlayerIntent:
	var intent := PlayerIntent.new()
	intent.aim = aim
	intent.pass_held = kind == "pass"
	intent.through_held = kind == "through"
	intent.pass_lofted = lofted
	intent.through_lofted = lofted
	return intent


func _test_shown_only_when_asked() -> void:
	var setup := _setup(Vector3(10.0, 0.0, 0.0))
	_step(setup, _asking("", Vector3.RIGHT))
	var idle := PassPreview.plan(setup[1], setup[0])
	_step(setup, _asking("pass", Vector3.RIGHT))
	var held := PassPreview.plan(setup[1], setup[0])
	var cancel := _asking("", Vector3.RIGHT)
	cancel.kick_cancel = true
	_step(setup, cancel)
	var cancelled := PassPreview.plan(setup[1], setup[0])
	_check("line: nothing shown while no pass is asked", idle.is_empty())
	_check("line: shown on the first frame of the press", held.get("target") == setup[2], str(held))
	_check("line: gone when the kick is called off", cancelled.is_empty(), str(cancelled))
	_free(setup)


## Holds a button, keeps what is shown on the last held frame, lets go and compares with the kick.
func _test_same_as_kick() -> void:
	for kind: String in ["pass", "through"]:
		for frames: int in [4, 40]:
			for run: Vector3 in [Vector3.ZERO, Vector3(2.0, 0.0, 3.0)]:
				var setup := _setup(Vector3(9.0, 0.0, 4.0))
				var ctx: MatchContext = setup[0]
				# Another teammate, away from the aim, must not be chosen.
				var other := _spawn(setup[1].team, Vector3(2.0, 0.0, -9.0))
				ctx.all_players.append(other)
				setup[2].motion.velocity = run
				for i in range(frames):
					_step(setup, _asking(kind, Vector3.RIGHT))
				var shown := PassPreview.plan(setup[1], ctx)
				var from := ctx.ball.position
				for i in range(SWING_FRAMES):
					if ctx.possession.holder == setup[1]:
						_step(setup, _asking("", Vector3.RIGHT))
				var way := Steering.flat(ctx.ball.velocity).normalized()
				var to: Vector3 = Steering.flat(shown["end"] - from)
				var name := "line: %s, %d frames, receiver %s" % [kind, frames, "running" if run != Vector3.ZERO else "still"]
				_check(name + ": the teammate shown gets it", ctx.possession.pass_target != null and shown["target"] == ctx.possession.pass_target)
				_check(name + ": the ball goes along it", way.length() > 0.5 and way.angle_to(to) < deg_to_rad(4.0),
					"%.1f degrees" % rad_to_deg(way.angle_to(to)))
				other.free()
				_free(setup)


func _test_lands_where_shown() -> void:
	var setup := _setup(Vector3(16.0, 0.0, 3.0))
	var ctx: MatchContext = setup[0]
	for i in range(18):
		_step(setup, _asking("pass", Vector3.RIGHT, true))
	var shown := PassPreview.plan(setup[1], ctx)
	for i in range(SWING_FRAMES):
		if ctx.possession.holder == setup[1]:
			_step(setup, _asking("", Vector3.RIGHT))
	for i in range(240):
		var falling := ctx.ball.velocity.y < 0.0
		ctx.ball.step(DT)
		if falling and ctx.ball.velocity.y >= 0.0:
			break
	var miss := Steering.flat(ctx.ball.position - shown["end"]).length()
	_check("line: a ball in the air comes down at the dot", bool(shown["lofted"]) and miss < 1.5, "%.2f m away" % miss)
	_free(setup)


## A full bar would send it over the wall: the line stops at the edge, still in the same direction.
func _test_stays_inside() -> void:
	var setup := _setup(Vector3(8.0, 0.0, 6.0))
	for i in range(60):
		_step(setup, _asking("pass", Vector3(1.0, 0.0, 1.0).normalized(), true))
	var end: Vector3 = PassPreview.plan(setup[1], setup[0])["end"]
	var court: CourtData = setup[0].court
	var turned := Steering.flat(end - setup[0].ball.position).angle_to(Steering.flat(setup[2].position - setup[0].ball.position))
	_check("line: it stops at the edge of the court", absf(end.x) < court.half_length and absf(end.z) < court.half_width
		and absf(end.z) > court.half_width - 1.0 and turned < 0.02, str(end))
	_free(setup)


func _test_keeper_throw() -> void:
	var setup := _setup(Vector3(8.0, 0.0, 5.0))
	setup[1].ball_in_hands = true
	_step(setup, _asking("pass", Vector3.RIGHT))
	var throw := PassPreview.plan(setup[1], setup[0])
	_check("line: the keeper's throw is shown too", throw.get("target") == setup[2]
		and Steering.flat(throw["end"] - setup[2].position).length() < 0.5, str(throw))
	_free(setup)


## He turns the stick while holding: the line goes to the other teammate.
func _test_follows_stick() -> void:
	var setup := _setup(Vector3(6.0, 0.0, 8.0))
	var other := _spawn(setup[1].team, Vector3(6.0, 0.0, -8.0))
	_step(setup, _asking("pass", Vector3(1.0, 0.0, 1.0).normalized()))
	var first: Player = PassPreview.plan(setup[1], setup[0]).get("target")
	_step(setup, _asking("pass", Vector3(1.0, 0.0, -1.0).normalized()))
	var second: Player = PassPreview.plan(setup[1], setup[0]).get("target")
	_check("line: it changes teammate with the stick", first == setup[2] and second == other)
	other.free()
	_free(setup)


func _test_line_fades() -> void:
	var setup := _setup(Vector3(10.0, 0.0, 0.0))
	var line := PassLine.new()
	add_child(line)
	_step(setup, _asking("pass", Vector3.RIGHT))
	line.follow(setup[1], setup[0], DT, 1.0)
	var shown := line.visible
	line.follow(null, setup[0], DT, 1.0)
	var fading := line.visible
	for i in range(30):
		line.follow(null, setup[0], DT, 1.0)
	_check("line: drawn while held, then fades out", shown and fading and not line.visible)
	line.free()
	_free(setup)


func _test_arrow() -> void:
	var setup := _setup(Vector3(10.0, 0.0, 0.0))
	var ring: SelectionRing = setup[1].get_node("SelectionRing")
	setup[1].set_selected(true)
	ring.point(Vector3.RIGHT, DT)
	var at_once := ring.basis.z.angle_to(Vector3.RIGHT)
	for i in range(30):
		ring.point(Vector3.FORWARD, DT)
	_check("arrow: right at once on a new player, then turns with the stick",
		at_once < 0.01 and ring.basis.z.angle_to(Vector3.FORWARD) < 0.05)
	_free(setup)


## SHOOT held: the line goes to the point of the goal the real shot goes to, then fades out.
func _test_shot() -> void:
	for type: String in ["", "low", "curl"]:
		var setup := _setup(Vector3(6.0, 0.0, -5.0))
		var ctx: MatchContext = setup[0]
		var line := PassLine.new()
		add_child(line)
		for i in range(20):
			var hold := _asking("", Vector3.RIGHT)
			hold.shoot_held = true
			hold.shot_type = type
			_step(setup, hold)
		var shown := PassPreview.plan(setup[1], ctx)
		line.follow(setup[1], ctx, DT, 1.0)
		var drawn := line.visible
		var from := ctx.ball.position
		for i in range(SWING_FRAMES):
			if ctx.possession.holder == setup[1]:
				_step(setup, _asking("", Vector3.RIGHT))
		var turned := Steering.flat(ctx.ball.velocity).angle_to(Steering.flat(shown["end"] - from))
		var goal_x: float = setup[1].team.target_goal_x(ctx.court)
		# A curled shot starts beside the line and comes back to it.
		var most := deg_to_rad(20.0 if type == "curl" else 6.0)
		_check("shot line%s: to the goal, where the shot goes" % ("" if type.is_empty() else " (%s)" % type), drawn and bool(shown["shot"])
			and absf(shown["end"].x - goal_x) < 0.01 and ctx.possession.last_kick_kind == "shot" and turned < most, "%.1f degrees" % rad_to_deg(turned))
		line.free()
		_free(setup)


func _test_sprint_circle() -> void:
	var setup := _setup(Vector3(10.0, 0.0, 0.0))
	var player: Player = setup[1]
	var ring: SelectionRing = player.get_node("SelectionRing")
	player.set_selected(true)
	var seen: Array[bool] = []
	for sprint: bool in [false, true, false]:
		player.intent = PlayerIntent.new()
		player.intent.move = Vector3.RIGHT
		player.intent.sprint = sprint
		player.move(DT, setup[0].court, false)
		player._process(DT)
		seen.append(ring.material_override != null)
	_check("circle: green only while he sprints", seen == [false, true, false], str(seen))
	_free(setup)
