extends Node
## How each man takes a pass on the ground and turns with it: a teammate sends him the ball from 12 m away, the stick asks for a way
## before it comes. Prints, from the moment the ball is his: when he looks that way, when he runs that way, how far he is after
## 1 s, his fastest in that second, how far the ball gets from him.
##   godot --headless --fixed-fps 60 --path . res://tests/receive_lab.tscn -- who=moussa_kandere,leon_achterbosch sprint=0 out=/tmp/r.json
## Filmed instead: out=/tmp/r asks=90,180 speed=14 view=near (or game), with xvfb-run and --rendering-driver opengl3: one folder
## <man>_<ask> each, 30 pictures a second, picture 100 is the one where the ball is his. early=0.8: the stick asks that long before.
## asks: degrees between the way back to the passer (0) and the way he wants to go (180: he goes on where the ball was going).

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const MEN := ["moussa_kandere", "leon_achterbosch", "arjun_malhovar", "ilyes_benzerrak"]
const ASKS := [0.0, 90.0, -90.0, 135.0, 180.0]
const SPEEDS := [11.0, 14.0, 17.0]


var _out := ""
var _view := "near"
var _early := 0.25
var _shot := 0
var _camera: Camera3D
var _asks: Array = ASKS
var _speeds: Array = SPEEDS
var _sides: Array = [-1.0, 0.0, 1.0]


class Thumb extends HumanInput:
	var way := Vector3.ZERO
	var sprint := false
	## Seconds after the ball is his when PASS is pressed (below 0: never).
	var passes := -1.0
	var since := -1.0

	func read(_attacking: bool, _clearing: bool = false) -> PlayerIntent:
		var intent := PlayerIntent.new()
		intent.move = way
		intent.sprint = sprint
		intent.pass_pressed = passes >= 0.0 and since >= passes and since < passes + 0.03
		return intent


func _ready() -> void:
	ConfigTry.apply(OS.get_cmdline_user_args())
	SaveGame.in_memory = true
	SaveGame.start_new()
	MatchSetup.test_mode = true
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	MatchSetup.test_match_seconds = 900.0
	Engine.max_fps = 0
	MatchSetup.test_seed = 1
	_all.call_deferred()


func _all() -> void:
	var who: Array = MEN
	var sprint := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("who="):
			who = Array(arg.trim_prefix("who=").split(","))
		elif arg == "sprint=1":
			sprint = true
		elif arg.begins_with("out="):
			_out = arg.trim_prefix("out=")
			_sides = [0.0]
			_speeds = [14.0]
		elif arg.begins_with("asks="):
			_asks = Array(arg.trim_prefix("asks=").split(",")).map(func(v: String) -> float: return float(v))
		elif arg.begins_with("early="):
			_early = float(arg.trim_prefix("early="))
		elif arg.begins_with("view="):
			_view = arg.trim_prefix("view=")
	var game: Node = await _open()
	var ctx: MatchContext = game.ctx
	var home: Team = ctx.teams[0]
	if not _out.is_empty():
		RenderingServer.render_loop_enabled = false
		_camera = Camera3D.new()
		_camera.fov = 26.0
		add_child(_camera)
		for child in game.get_children():
			if child is CanvasLayer:
				child.visible = false
	var human := HumanControl.new(home)
	var thumb := Thumb.new(game._touch)
	thumb.sprint = sprint
	game.set("_input", thumb)
	game._human = human
	for id: String in who:
		var man: Player = null
		for p in home.players:
			if p.profile != null and p.profile.id == id:
				man = p
		if man == null:
			continue
		for ask: float in _asks:
			var sum := {"looks": 0.0, "runs": 0.0, "far": 0.0, "fastest": 0.0, "ball": 0.0, "lost": 0, "take": 0.0, "open": 0.0, "speed": 0.0, "fast_at_first": 0.0}
			var n := 0
			for speed: float in _speeds:
				for side: float in _sides:
					var row := await _one(game, ctx, human, thumb, man, ask, speed, side)
					if row.is_empty():
						sum["lost"] += 1
						continue
					n += 1
					for key: String in row:
						sum[key] += row[key]
			for key: String in ["looks", "runs", "far", "fastest", "ball", "take", "open", "speed"]:
				sum[key] /= maxf(1.0, n)
			print("RECEIVE %-16s %4d deg: looks %.2f s, runs %.2f s, after 1 s %.1f m, fastest %.1f m/s, ball at most %.2f m, lost %d, taken turned %.0f deg from the ball at %.1f m/s" % [
				id, int(ask), sum["looks"], sum["runs"], sum["far"], sum["fastest"], sum["ball"], sum["lost"], sum["open"], sum["speed"]])
	print("RECEIVE LAB DONE")
	get_tree().quit()


func _open() -> Node:
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	await get_tree().physics_frame
	return game


func _one(game: Node, ctx: MatchContext, human: HumanControl, thumb: Thumb, man: Player, ask: float, speed: float, side: float) -> Dictionary:
	game.flow.state = MatchFlow.State.PLAYING
	var i := 0
	for p in ctx.all_players:
		if p != man:
			p.reset_to(Vector3(lerpf(-0.42, 0.42, i / 8.0) * ctx.court.length, 0.0, -ctx.court.half_width + 0.6), Vector3.BACK)
			i += 1
	var mate: Player = ctx.teams[0].outfield().filter(func(p: Player) -> bool: return p != man)[0]
	man.reset_to(Vector3(0.0, 0.0, 3.0), Vector3.RIGHT)
	mate.reset_to(Vector3(12.0, 0.0, 3.0 + side), Vector3.LEFT)
	for p in ctx.all_players:
		p.energy = 1.0
	human.select(man)
	var way := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(ask))
	thumb.way = way
	ctx.possession.reset(ctx.ball)
	ctx.ball.place(mate.position + Vector3.LEFT * 0.5 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(mate, ctx.ball)
	ctx.possession.kicked(mate, man, ctx.ball, "pass")
	mate.handling.block_control(2.0)
	ctx.ball.kick((man.position + Vector3(0.0, 0.0, side * 0.3) - ctx.ball.position).normalized() * speed, 0.0)
	# The stick still rests while the ball travels; asked 0.25 s before it comes.
	thumb.way = Vector3.ZERO
	var t := 0.0
	thumb.since = -1.0
	var row := {}
	var pictures: Array[Image] = []
	var taken := -1
	var from := Vector3.ZERO
	for f in range(240):
		if FirstTouch.seconds_to_foot(man, ctx) >= 0.0 and FirstTouch.seconds_to_foot(man, ctx) < _early or ctx.possession.holder == man:
			thumb.way = way
		await get_tree().physics_frame
		for p in ctx.all_players:
			if p.team != man.team or p != man:
				p.intent = PlayerIntent.new()
				p.position.z = -ctx.court.half_width + 0.6
		if OS.get_cmdline_user_args().has("debug") and f % 10 == 0:
			print(f, " ball ", ctx.ball.position, " man ", man.position, " holder ", ctx.possession.holder, " target ", ctx.possession.pass_target == man, " state ", game.flow.state)
		if not _out.is_empty() and f % 2 == 0:
			pictures.append(await _picture(man, ctx))
		if row.is_empty():
			if ctx.possession.holder == man:
				row = {"looks": -1.0, "runs": -1.0, "far": 0.0, "fastest": 0.0, "ball": 0.0, "take": f / 60.0,
					"open": rad_to_deg(man.motion.facing.angle_to(Vector3.RIGHT)), "speed": man.motion.velocity.length(), "fast_at_first": 0.0}
				from = man.position
				taken = pictures.size() - 1
			continue
		t += 1.0 / 60.0
		thumb.since = t
		if t < 0.6:
			row["fast_at_first"] = maxf(row["fast_at_first"], man.motion.velocity.length())
		if ctx.possession.holder != man:
			return {}
		var along := man.motion.velocity.dot(way)
		if row["looks"] < 0.0 and rad_to_deg(man.motion.facing.angle_to(way)) < 20.0:
			row["looks"] = t
		if row["runs"] < 0.0 and along > 2.0:
			row["runs"] = t
		row["fastest"] = maxf(row["fastest"], man.motion.velocity.length())
		row["ball"] = maxf(row["ball"], man.flat_distance_to(ctx.ball.position))
		if t >= (1.0 if _out.is_empty() else 1.5):
			_save(pictures, taken, "%s_%d" % [man.profile.id, int(ask)])
			row["far"] = (man.position - from).dot(way)
			for key: String in ["looks", "runs"]:
				if row[key] < 0.0:
					row[key] = 1.0
			return row
	return {}


func _picture(man: Player, ctx: MatchContext) -> Image:
	await get_tree().process_frame
	if _view == "near":
		_camera.current = true
		_camera.look_at_from_position(Vector3(0.0, 2.4, 3.0 + 9.0), Vector3(0.0, 0.8, 3.0))
	RenderingServer.force_draw(false)
	return get_viewport().get_texture().get_image()


func _save(pictures: Array[Image], taken: int, name_: String) -> void:
	if _out.is_empty():
		return
	DirAccess.make_dir_recursive_absolute("%s/%s" % [_out, name_])
	for i in range(pictures.size()):
		if i > taken - 24:
			pictures[i].save_jpg("%s/%s/%03d.jpg" % [_out, name_, 100 + i - taken], 0.92)
