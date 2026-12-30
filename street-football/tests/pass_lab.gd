extends Node
## The passes on the ground of the person's player in moments of real matches, measured: the same moments, the same mate and the
## same finger for two versions of the game, so it only uses what both have (2026-12-30, the playmaker's passes).
##   godot --headless --fixed-fps 60 --path . res://tests/pass_lab.tscn -- record=/tmp/moments.json seeds=1,2,3 seconds=120
##   godot --headless --fixed-fps 60 --path . res://tests/pass_lab.tscn -- moments=/tmp/moments.json what=short part=0/4 out=/tmp/short_0.json
## what: short (a tap on PASS to a mate up to 13 m away), through (a tap on THROUGH to a mate in front), back (a mate behind him).
## held=0.5: the button that long instead of a tap. men=0: another man's passes (his place in the team). slide=1: PASS with the
## finger slid to a side (the back-heel, where the game has it). Prints "PASS LAB" lines, and writes one row for each pass.
## tell=12_3: only that one (moment 12, mate 3), told. film=/tmp/a with it (fov=22: nearer; near=left, right, front or back: from near him, alone; hud=1: the buttons and the stick, his fingers in fingers.json), under xvfb-run and without --headless: 60 pictures a
## second by the camera of the match, from 0.4 s before the button; left.txt: the picture in which the ball leaves, and the finger.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const HIM := "moussa_kandere"
const DT := 1.0 / 60.0

var _opt := {"what": "short", "part": "0/1", "seeds": "1,2,3", "seconds": "120", "held": "0.1", "slide": "0", "him": HIM, "most": "400"}
var _rows: Array = []
## near=: the camera beside him, and where it looks.
var _beside: Camera3D = null
var _filming := false
## Where his fingers are on the screen, for each picture: [stick x, y, button x, y] (-1: none).
var _fingers: Array = []
## marks=1, --headless, with the same other words as the film: where the ball and its way since the kick are in each picture (0..1).
var _marks: Dictionary = {}
var _ball_way: Array[Vector3] = []
var _kicks := -1
var _look := Vector3.ZERO
var _from := Vector3.ZERO


## The thumb on the stick and one button.
class Finger extends HumanInput:
	var way := Vector3.ZERO
	var button := ""
	var slides := false
	var runs := false

	func read(attacking: bool, _clearing: bool = false) -> PlayerIntent:
		var intent := PlayerIntent.new()
		intent.move = way
		if attacking:
			intent.sprint = runs
			intent.pass_held = button == "pass"
			intent.through_held = button == "through"
			if slides and "pass_heel" in intent:
				intent.set("pass_heel", true)
		return intent


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		_opt[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	# set=expert_time_cost:1.5,... : other numbers of player.json to try.
	for change in str(_opt.get("set", "")).split(",", false):
		Config.get_section("player")[change.get_slice(":", 0)] = float(change.get_slice(":", 1))
	Engine.max_fps = 0
	MatchSetup.test_mode = true
	SaveGame.in_memory = true
	SaveGame.start_new()
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	MatchSetup.away_team_id = "rooftop_rebels"
	MatchSetup.difficulty = str(_opt.get("difficulty", "normal"))
	if _opt.has("record"):
		_record.call_deferred()
	else:
		_play_all.call_deferred()


## Where everybody stands and how he goes, each time one of the person's side has had the ball for a moment.
func _record() -> void:
	MatchSetup.test_match_seconds = float(_opt["seconds"])
	var moments: Array = []
	for seed_ in str(_opt["seeds"]).split(","):
		MatchSetup.test_seed = int(seed_)
		var game: Node = MATCH_SCENE.instantiate()
		add_child(game)
		var home: Team = game.ctx.teams[0]
		for p in home.players:
			p.motion.speed_factor = 1.0
		var human := HumanControl.new(home)
		human.select(RestartPlacer.most_attacking(home))
		var bot := RunnerBot.new(game._touch)
		bot.ctx = game.ctx
		bot.human = human
		bot.rng.seed = int(seed_)
		game.set("_input", bot)
		game._human = human
		for p: Player in game.ctx.all_players:
			p._animator.model = null
			p.set_process(false)
		var had := 0.0
		var wait := 0.0
		for f in range(int(float(_opt["seconds"]) * 60.0)):
			await get_tree().physics_frame
			wait -= DT
			var holder: Player = game.ctx.possession.holder
			had = had + DT if holder != null and holder.team == home and not holder.is_keeper else 0.0
			if had < 0.5 or wait > 0.0 or game.flow.state != MatchFlow.State.PLAYING:
				continue
			var near := INF
			for foe in home.opponent.outfield():
				near = minf(near, holder.flat_distance_to(foe.position))
			if near < 1.3 or absf(holder.position.x) > game.ctx.court.half_length - 4.0:
				continue
			wait = 1.5
			var men: Array = []
			for p: Player in game.ctx.all_players:
				men.append([p.team.index, int(p.is_keeper), snappedf(p.position.x, 0.01), snappedf(p.position.z, 0.01), snappedf(p.motion.velocity.x, 0.01), snappedf(p.motion.velocity.z, 0.01)])
			moments.append({"holder": game.ctx.all_players.find(holder), "men": men})
		game.free()
	FileAccess.open(str(_opt["record"]), FileAccess.WRITE).store_string(JSON.stringify(moments))
	print("PASS LAB DONE: %d moments" % moments.size())
	get_tree().quit()


func _play_all() -> void:
	var moments: Array = JSON.parse_string(FileAccess.get_file_as_string(str(_opt["moments"])))
	var asked: Array = []
	for n in range(moments.size()):
		for mate in _mates(moments[n]):
			asked.append([n, mate])
	var part := int(str(_opt["part"]).get_slice("/", 0))
	var parts := int(str(_opt["part"]).get_slice("/", 1))
	MatchSetup.test_match_seconds = 300.0 if _opt.has("tell") else 100000.0
	MatchSetup.test_seed = 4
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	# As on the phone: the person's side is not slowed down.
	for p: Player in game.ctx.teams[0].players:
		p.motion.speed_factor = 1.0
	for i in range(4):
		await get_tree().physics_frame
	for k in range(mini(asked.size(), int(_opt["most"]))):
		if k % parts == part and (not _opt.has("tell") or str(_opt["tell"]).split(",").has("%d_%d" % asked[k])):
			await _play(game, moments[asked[k][0]], int(asked[k][0]), int(asked[k][1]))
	FileAccess.open(str(_opt.get("out", "/tmp/pass_lab.json")), FileAccess.WRITE).store_string(JSON.stringify(_rows))
	print("PASS LAB DONE: %d passes" % _rows.size())
	get_tree().quit()


## The mates (their place among all) a person would play that pass to from there.
func _mates(moment: Dictionary) -> Array:
	var men: Array = moment["men"]
	var me: Array = men[int(moment["holder"])]
	var run := Vector2(me[4], me[5])
	var out: Array = []
	for i in range(men.size()):
		var him: Array = men[i]
		if i == int(moment["holder"]) or int(him[0]) != 0 or int(him[1]) == 1:
			continue
		var to := Vector2(him[2], him[3]) - Vector2(me[2], me[3])
		var far := to.length()
		var turn := absf(rad_to_deg(run.angle_to(to))) if run.length() > 0.5 else 0.0
		match str(_opt["what"]):
			"short":
				if far > 3.0 and far < 13.0 and turn < 110.0:
					out.append(i)
			"through":
				if far > 3.0 and far < 16.0 and to.x > 0.5 and turn < 90.0:
					out.append(i)
			"back":
				if far > 3.0 and far < 12.0 and turn > 135.0 and run.length() > 1.0:
					out.append(i)
	return out


func _play(game: Node, moment: Dictionary, n: int, mate_i: int) -> void:
	var ctx: MatchContext = game.ctx
	var home: Team = ctx.teams[0]
	var men: Array = (moment["men"] as Array).duplicate(true)
	var me: Player = home.players.filter(func(p: Player) -> bool: return p.profile.id == str(_opt["him"]))[0]
	var at := ctx.all_players.find(me)
	var there := int(moment["holder"])
	var row: Array = men[at]
	men[at] = men[there]
	men[there] = row
	if mate_i == at:
		mate_i = there
	ctx.rng.seed = n * 100 + mate_i
	game.flow.play()
	game._celebration = null
	ctx.foul = {}
	for team in ctx.teams:
		for p in team.players:
			p.handling.reset()
	ctx.possession.reset(ctx.ball)
	for i in range(ctx.all_players.size()):
		var r: Array = men[i]
		var going := Vector3(r[4], 0.0, r[5])
		ctx.all_players[i].reset_to(Vector3(r[2], 0.0, r[3]), going.normalized() if going.length() > 0.3 else Vector3(1.0 if int(r[0]) == 0 else -1.0, 0.0, 0.0))
		ctx.all_players[i].motion.velocity = going
	for team in ctx.teams:
		if team.brain.has_method("reset"):
			team.brain.call("reset")
	if _opt.has("tell"):
		print("PASS LAB %d_%d, %s" % [n, mate_i, ctx.all_players[mate_i].name])
	var human := HumanControl.new(home)
	human.select(me)
	var finger := Finger.new(game._touch)
	game.set("_input", finger)
	game._human = human
	ctx.ball.place(me.position + me.motion.facing * 0.5 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(me, ctx.ball)
	var what := str(_opt["what"])
	var mate: Player = ctx.all_players[mate_i]
	var run := me.motion.facing
	var stray := RandomNumberGenerator.new()
	stray.seed = n * 7 + mate_i
	var off := deg_to_rad(stray.randf_range(-10.0, 10.0))
	finger.way = run
	var slides := str(_opt["slide"]) == "1"
	var press := 24
	var lifts := press + int(float(_opt["held"]) * 60.0)
	var kicks := -1
	var left := -1
	var out := {"moment": n, "mate": mate_i, "what": what}
	var faced := run
	var gone := 0.0
	for f in range(press + 260):
		if f == press - 6 and not slides:
			finger.way = Steering.flat(mate.position + mate.motion.velocity * 0.3 - me.position).normalized().rotated(Vector3.UP, off)
		if f == press:
			if ctx.possession.holder != me:
				# He lost it before: nothing to measure.
				print("PASS LAB %d: no ball, %s" % [n, "nobody" if ctx.possession.holder == null else ctx.possession.holder.name])
				return
			kicks = ctx.possession.kick_count
			out["far"] = me.flat_distance_to(mate.position)
			out["pace"] = Steering.flat(me.motion.velocity).length()
			# The opponent nearest the straight way to him: how far from it, and how far along.
			var line := Steering.flat(mate.position - me.position)
			var block := 9.0
			for foe: Player in home.opponent.players:
				var to := Steering.flat(foe.position - me.position)
				var along := to.dot(line.normalized())
				if along > 0.0 and along < line.length():
					block = minf(block, (to - line.normalized() * along).length())
			out["block"] = block
			run = Steering.flat(me.motion.velocity).normalized() if float(out["pace"]) > 0.5 else me.motion.facing
			faced = me.motion.facing
			finger.button = "through" if what == "through" else "pass"
			finger.slides = slides
		if f == lifts:
			finger.button = ""
		if f == lifts + 1:
			finger.slides = false
		var before := ctx.ball.position
		await get_tree().physics_frame
		if _opt.has("film") and f >= press - 45:
			if _opt.has("hud"):
				_show_fingers(game._touch, finger, f, lifts)
			await _shoot(game, f - press + 45, me)
		if _opt.has("tell") and f % 6 == 0 and left >= 0:
			var foe: Player = home.opponent.closest_outfield_to(ctx.ball.position)
			print("  holder ", ctx.possession.holder.name if ctx.possession.holder != null else "none", " target ", ctx.possession.pass_target.name if ctx.possession.pass_target != null else "none", " kicks ", ctx.possession.kick_count, " state ", game.flow.state)
			print("  %.1f ball %.1f %.1f (%.1f m/s) him %.1f %.1f (%.1f) foe %.1f %.1f (%.1f)" % [(f - left) / 60.0, ctx.ball.position.x, ctx.ball.position.z, Steering.flat(ctx.ball.velocity).length(), mate.position.x, mate.position.z, Steering.flat(mate.motion.velocity).length(), foe.position.x, foe.position.z, Steering.flat(foe.motion.velocity).length()])
		if left < 0:
			if kicks >= 0 and ctx.possession.kick_count > kicks and ctx.possession.last_kicker == me:
				left = f
				if _opt.has("film"):
					FileAccess.open(str(_opt["film"]) + "/left.txt", FileAccess.WRITE).store_string("%d %d" % [f - press + 45, lifts - press + 45])
				var target := ctx.possession.pass_target
				out["leaves"] = (f - lifts) / 60.0
				out["to_him"] = target == mate
				out["speed"] = Steering.flat(ctx.ball.velocity).length()
				out["turned"] = rad_to_deg(me.motion.facing.angle_to(faced))
				out["keeps"] = Steering.flat(me.motion.velocity).dot(run)
				out["clip"] = me.movement_shown()
				if target != null:
					mate = target
				_foresee(out, me, target, ctx)
				# How near the ball passes to where he would be if he just ran on.
				var ball := ctx.ball.copy()
				var him := mate.position
				var going := Steering.flat(mate.motion.velocity)
				out["runs"] = going.length()
				var near := INF
				for t in range(180):
					ball.step(DT)
					him += going * DT
					near = minf(near, Steering.flat(ball.position - him).length())
				out["miss"] = near
				finger.way = Vector3.ZERO
			elif f > press and ctx.possession.holder != null and ctx.possession.holder != me:
				out["end"] = "lost before"
				break
			continue
		var holder := ctx.possession.holder
		if out.has("end"):
			gone += DT
			if gone >= float(_opt.get("after", "1.0")):
				out["later"] = ctx.possession.last_touch_team == 0
				break
			continue
		if game.flow.state != MatchFlow.State.PLAYING:
			out["end"] = "out"
			break
		if holder != null or ctx.possession.last_touch_team == 1:
			out["end"] = "him" if holder == mate else "own" if holder != null and holder.team == home else "cut"
			out["seconds"] = (f - left) / 60.0
			out["rolled"] = Steering.flat(ctx.ball.position - me.position).length()
			if holder != null and holder.team == home:
				out["arrives"] = Steering.flat(ctx.ball.velocity).length() if holder == null else (ctx.ball.position - before).length() * 60.0
				out["taken_pace"] = Steering.flat(holder.motion.velocity).length()
				out["gain"] = holder.position.x - float(me.position.x)
				var beaten := 0
				for foe in home.opponent.outfield():
					if foe.position.x < holder.position.x:
						beaten += 1
				out["beaten"] = beaten
				var room := INF
				for foe in home.opponent.outfield():
					room = minf(room, foe.flat_distance_to(holder.position))
				out["room"] = room
				finger.way = Vector3.RIGHT
			elif not _opt.has("film"):
				break
		elif f - left > 230:
			out["end"] = "nobody"
			break
	if not out.has("end"):
		out["end"] = "never left" if left < 0 else "nobody"
	_rows.append(out)


func _shoot(game: Node, n: int, me: Player) -> void:
	if not _filming:
		_filming = true
		DirAccess.make_dir_recursive_absolute(str(_opt["film"]))
		RenderingServer.render_loop_enabled = false
		game._touch.visible = _opt.has("hud")
		game._camera.apply_preset("normal")
		# fov=22: nearer than in the game (32).
		game._camera._view_fov = float(_opt.get("fov", game._camera._view_fov))
		game._camera.fov = game._camera._view_fov
		game._camera.snap_to(game.ctx.ball.position, game.ctx.court)
		if _opt.has("near"):
			_beside = Camera3D.new()
			_beside.fov = 30.0
			add_child(_beside)
			_look = me.position
			var turn: float = {"left": 90.0, "right": -90.0, "front": 12.0, "back": 170.0}[_opt["near"]]
			_from = me.motion.facing.rotated(Vector3.UP, deg_to_rad(turn)) * float(_opt.get("away", 6.4)) + Vector3.UP * 1.5
	if _beside != null:
		_look = _look.lerp(me.position, 0.3)
		_beside.look_at_from_position(_look + _from, _look + Vector3.UP * 0.85, Vector3.UP)
	await get_tree().process_frame
	if _beside != null:
		_beside.make_current()
		game._hud.visible = false
		for p: Player in game.ctx.all_players:
			p.visible = p == me
	if _opt.has("marks"):
		_mark(game, n)
		return
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [_opt["film"], n], 0.93)


func _mark(game: Node, n: int) -> void:
	var ctx: MatchContext = game.ctx
	var eye: Camera3D = _beside if _beside != null else game._camera
	var size := get_viewport().get_visible_rect().size
	if _kicks < 0:
		_kicks = ctx.possession.kick_count
	if ctx.possession.kick_count > _kicks and ctx.possession.holder == null:
		_ball_way.append(ctx.ball.position)
	var row: Array = []
	for at: Vector3 in _ball_way + ([ctx.ball.position] as Array[Vector3]):
		var on := eye.unproject_position(at)
		# Without a screen the window is square: as wide as the film (1200x540) is.
		row.append([snappedf(0.5 + (on.x / size.x - 0.5) * (size.x / size.y) / (1200.0 / 540.0), 0.0001), snappedf(on.y / size.y, 0.0001)])
	_marks[n] = row
	if n % 100 == 0:
		print("PASS LAB size ", size)
	FileAccess.open(str(_opt["film"]) + "/marks.json", FileAccess.WRITE).store_string(JSON.stringify(_marks))


## The buttons and the stick as his fingers hold them (to be seen: `finger` plays them).
func _show_fingers(touch: TouchControls, finger: Finger, f: int, lifts: int) -> void:
	var stick: FloatingStick = touch._joystick
	if stick.finger < 0:
		stick.begin(1, stick.rest_position, 0.0)
	stick.drag(stick._base + Vector2(finger.way.x, finger.way.z) * stick.radius * 0.95)
	if finger.way == Vector3.ZERO:
		stick.cancel()
	var row := [stick.knob().x, stick.knob().y, -1.0, -1.0] if stick.finger >= 0 else [-1.0, -1.0, -1.0, -1.0]
	var button: ActionButton = touch._buttons["through" if str(_opt["what"]) == "through" else "pass"]
	if finger.button.is_empty():
		button.release()
	else:
		if not button.is_held():
			button.press(5, button.center)
		if finger.slides:
			var held := float(_opt["held"]) * 60.0
			button.drag(button.center + Vector2(-button.radius * 0.95 * smoothstep(0.25, 0.85, 1.0 - (lifts - f) / held), 0.0))
		row[2] = button._finger_pos.x
		row[3] = button._finger_pos.y
	_fingers.append(row)
	FileAccess.open(str(_opt["film"]) + "/fingers.json", FileAccess.WRITE).store_string(JSON.stringify(_fingers))


## What the game itself expects of that ball (0: as in ThroughLane.clear, where the version has it): the margin, and how long it goes.
func _foresee(out: Dictionary, me: Player, target: Player, ctx: MatchContext) -> void:
	var lanes: GDScript = load("res://scripts/gameplay/through_lane.gd")
	if target == null or not lanes.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "clear"):
		return
	var way := Steering.flat(ctx.ball.velocity)
	var far := Steering.flat(target.position - ctx.ball.position).length()
	var rolls: Array = lanes.call("clear", Steering.flat(ctx.ball.position), way.normalized(), far, way.length(), me.team, ctx.ball, 0.0, 0.0, -INF, 0.8)
	out["margin"] = float(rolls[0]) if not rolls.is_empty() else -9.0
