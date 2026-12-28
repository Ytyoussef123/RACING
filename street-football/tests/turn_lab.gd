extends Node
## How the person's man answers the stick: he sprints with the ball (or without), the stick is turned at once by
## `angle` degrees, let go, or pushed from a standstill. Prints his speed and how far he still is from the new way,
## every 0.1 s, to compare with the same moments in a film of another game.
##   godot --headless --fixed-fps 60 --path . res://tests/turn_lab.tscn -- try=player.sprint_speed:6.5
## Lines: "TURN <case> speed ... off ...", the average of six moments of the stride.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")


class Thumb extends HumanInput:
	var way := Vector3.ZERO
	var sprint := true

	func read(_attacking: bool, _clearing: bool = false) -> PlayerIntent:
		var intent := PlayerIntent.new()
		intent.move = way
		intent.sprint = sprint
		return intent


func _ready() -> void:
	ConfigTry.apply(OS.get_cmdline_user_args())
	SaveGame.in_memory = true
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = 900.0
	MatchSetup.test_seed = 1
	MatchSetup.difficulty = "normal"
	_all.call_deferred()


func _all() -> void:
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	await get_tree().physics_frame
	var ctx: MatchContext = game.ctx
	var home: Team = ctx.teams[0]
	var human := HumanControl.new(home)
	var thumb := Thumb.new(game._touch)
	game.set("_input", thumb)
	game._human = human
	var man: Player = home.outfield()[0]
	for one in [["start", 0.0, true, true], ["stop", 0.0, true, true], ["turn 45", 45.0, true, true], ["turn 90", 90.0, true, true],
			["turn 135", 135.0, true, true], ["turn 180", 180.0, true, true], ["turn 180 run", 180.0, false, true], ["turn 90 run", 90.0, false, true],
			["turn 180 no ball", 180.0, true, false], ["turn 90 no ball", 90.0, true, false]]:
		var speeds := PackedFloat32Array()
		var offs := PackedFloat32Array()
		speeds.resize(18)
		offs.resize(18)
		var lost := 0
		for k in range(6):
			game.flow.state = MatchFlow.State.PLAYING
			var i := 0
			for p in ctx.all_players:
				if p != man:
					p.reset_to(Vector3(lerpf(-0.42, 0.42, i / 8.0) * ctx.court.length, 0.0, -ctx.court.half_width + 0.6), Vector3.BACK)
					i += 1
			man.reset_to(Vector3(-12.0, 0.0, 3.0), Vector3.RIGHT)
			ctx.possession.reset(ctx.ball)
			ctx.ball.place(man.position + (Vector3.RIGHT * 0.5 if one[3] else Vector3(30.0, 0.0, -8.0)) + Vector3.UP * ctx.ball.radius)
			if one[3]:
				ctx.possession.take(man, ctx.ball)
			human.select(man)
			var lead := 90 + k * 4
			var fresh: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(float(one[1])))
			for f in range(lead + 104):
				if one[0] == "start":
					thumb.way = Vector3.RIGHT if f >= lead else Vector3.ZERO
				elif one[0] == "stop":
					thumb.way = Vector3.RIGHT if f < lead else Vector3.ZERO
				else:
					thumb.way = Vector3.RIGHT if f < lead else fresh
				thumb.sprint = one[2]
				for p in ctx.all_players:
					if p != man:
						p.lead(Vector3.ZERO)
				if not one[3]:
					# Without the ball his way is given straight to him: the game would send him to the ball.
					var go := PlayerIntent.new()
					go.move = thumb.way
					go.sprint = one[2]
					man.intent = go
				await get_tree().physics_frame
				var at := f - lead
				if at >= 0 and at % 6 == 0 and at / 6 < 18:
					var v := Vector3(man.motion.velocity.x, 0.0, man.motion.velocity.z)
					speeds[at / 6] += v.length() / 6.0
					offs[at / 6] += rad_to_deg(v.angle_to(thumb.way)) / 6.0 if v.length() > 0.1 and thumb.way != Vector3.ZERO else 0.0
			if one[3] and ctx.possession.holder != man:
				lost += 1
		print("TURN %-16s speed %s | off %s | ball lost %d" % [one[0], " ".join(Array(speeds).map(func(v: float) -> String: return "%.1f" % v)),
			" ".join(Array(offs).map(func(v: float) -> String: return "%.0f" % v)), lost])
	get_tree().quit()
