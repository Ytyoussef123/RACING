extends Node
## The films of the pack of five corrections (2026-12-29): the same start and the same finger, played by two versions of the
## game, so it only uses what both have.
##   xvfb-run -a -s "-screen 0 1200x540x24" godot --path . --rendering-driver opengl3 --resolution 1200x540 --fixed-fps 60 \
##     res://tests/pack_film.tscn -- out=/tmp/pack scene=wing
## moments=file.json scene=moment_12: moment 12 of real matches; he runs on in his lane and goes round who comes (Thumb.lane).
## scan=0-60 or scan=long,line: those without pictures, to measure and choose from (headless).
## scene: loose, line (buttons), wing, middle, press (tactics), long, long_far (long pass), court (the snow).
## Pictures 30 a second, and places.json: where everybody is in each of them.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
## me: his player (id), at: where, ball: who has it ("me", "foe" or a place), mates and foes: the outfield men, first the ones
## named; keys: [second, what, value]: stick (x, z), sprint, down / up (a button, "slide" with the finger up).
const SCENES := {
	"loose": {"me": "ilyes_benzerrak", "at": [-15.0, 2.0], "ball": [-9.0, -0.5], "roll": [-1.2, 0.3], "seconds": 3.6, "hud": true,
		"mates": [[4.0, -6.0], [5.0, 7.0], [10.0, 0.0]], "foes": [[1.0, 4.0], [3.0, -8.0], [12.0, 5.0], [14.0, -3.0]],
		"keys": [[0.0, "stick", [0.55, -0.2]], [0.45, "down", "shoot"], [0.6, "up", "shoot"]]},
	"line": {"me": "leon_achterbosch", "at": [-9.0, 3.0], "ball": "me", "seconds": 4.6, "hud": true,
		"mates": [[-16.0, -2.0], [6.0, -8.0], [10.0, 6.0]], "foes": [[10.0, -1.0], [12.0, -9.0], [15.0, 6.0], [18.0, 0.0]],
		"keys": [[0.0, "stick", [1.0, 0.0]]]},
	"wing": {"me": "leon_achterbosch", "at": [-9.0, 9.0], "ball": "me", "seconds": 6.0,
		"mates": [[-17.0, 0.0], [0.0, -8.0], [6.0, 1.0]], "foes": [[-1.0, 6.0], [1.0, -3.0], [4.5, 9.0], [11.0, 0.0]],
		"keys": [[0.0, "stick", [1.0, 0.0]], [0.6, "sprint", true], [2.6, "stick", [0.8, -0.6]], [3.2, "sprint", false], [4.2, "stick", [1.0, 0.0]]]},
	"middle": {"me": "leon_achterbosch", "at": [-10.0, 0.0], "ball": "me", "seconds": 5.5,
		"mates": [[-18.0, 1.0], [1.0, -9.0], [2.0, 9.0]], "foes": [[-1.0, 1.0], [2.0, -5.0], [3.0, 5.0], [12.0, 0.0]],
		"keys": [[0.0, "stick", [1.0, 0.1]], [1.4, "stick", [0.7, -0.7]], [2.4, "stick", [1.0, 0.2]], [3.6, "stick", [0.7, 0.7]]]},
	"press": {"me": "moussa_kandere", "at": [2.0, 2.0], "ball": "foe", "seconds": 5.5,
		"mates": [[-15.0, 0.0], [-1.0, 5.0], [-4.0, -5.0]], "foes": [[7.0, 5.0], [0.0, -9.0], [-6.0, 7.0], [14.0, -2.0]],
		"keys": [[0.0, "down", "sprint"]]},
	"long": {"me": "moussa_kandere", "at": [-15.0, 7.0], "ball": "me", "seconds": 5.2, "hud": true,
		"mates": [[-19.0, -4.0], [-5.0, 2.0], [7.0, -9.0]], "foes": [[-7.0, 6.0], [-2.0, 0.0], [5.0, 3.0], [10.0, -3.0]],
		"keys": [[0.0, "stick", [0.82, -0.57]], [0.35, "slide", "pass"], [0.87, "up", "pass"]]},
	"long_far": {"me": "moussa_kandere", "at": [-19.0, -6.0], "ball": "me", "seconds": 5.4, "hud": true,
		"mates": [[-20.0, 4.0], [-6.0, -8.0], [13.0, 8.0]], "foes": [[-9.0, -5.0], [-3.0, -2.0], [6.0, -4.0], [15.0, 1.0]],
		"keys": [[0.0, "stick", [0.92, 0.39]], [0.35, "slide", "pass"], [0.97, "up", "pass"]]},
}

var _out := "/tmp/pack"
var _name := "wing"
var _scan := ""
var _moments := ""
## whole=1: with their bodies, as when it is filmed (a kick waits for the foot, so the play is not quite the same without).
var _whole := false
var _setup: Dictionary = {}
var _places: Array = []


## The real buttons and what they mean; only the thumb on the joystick and SPRINT are played.
class Thumb extends HumanInput:
	var way := Vector3.ZERO
	var runs := false
	## The z he runs along (INF: the keys say where).
	var lane := INF
	## He goes to the ball while the others have it.
	var chases := false
	var ctx: MatchContext
	var human: HumanControl

	func _move_vector() -> Vector3:
		if chases:
			return Steering.flat(ctx.ball.position + ctx.ball.velocity * 0.25 - human.controlled.position).limit_length(1.0)
		if lane == INF or ctx.possession.holder != human.controlled:
			return way if lane == INF else Vector3.ZERO
		var me := human.controlled
		var goal := Vector3(ctx.court.half_length, 0.0, 0.0)
		var to := (goal if me.flat_distance_to(goal) < 12.0 else Vector3(me.position.x + 7.0, 0.0, lane)) - me.position
		var wanted := Steering.flat(to).normalized()
		for foe in me.team.opponent.outfield():
			var off := Steering.flat(foe.position - me.position)
			if off.length() < 3.2 and off.normalized().dot(wanted) > 0.2:
				var side := Vector3(-wanted.z, 0.0, wanted.x)
				wanted = (wanted - side * (1.0 if off.dot(side) > 0.0 else -1.0) * 0.9).normalized()
		way = way.lerp(wanted, 0.12) if way != Vector3.ZERO else wanted
		return way.normalized()

	func read(attacking: bool, clearing: bool = false) -> PlayerIntent:
		var intent := super.read(attacking, clearing)
		if attacking and runs:
			intent.sprint = true
		return intent


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"scene": _name = parts[1]
			"scan": _scan = parts[1]
			"moments": _moments = parts[1]
			"whole": _whole = parts[1] == "1"
	DirAccess.make_dir_recursive_absolute(_out)
	SaveGame.in_memory = true
	SaveGame.start_new()
	TranslationServer.set_locale("fr")
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	MatchSetup.away_team_id = "rooftop_rebels"
	MatchSetup.difficulty = "normal"
	MatchSetup.test_match_seconds = 900.0
	MatchSetup.test_seed = 4
	if _name == "court":
		_film_court.call_deferred()
		return
	MatchSetup.test_mode = true
	if not _scan.is_empty():
		Engine.max_fps = 0
		_scan_all.call_deferred()
		return
	RenderingServer.render_loop_enabled = false
	_setup = _moment(int(_name.trim_prefix("moment_"))) if _name.begins_with("moment_") else SCENES[_name]
	_film.call_deferred()


func _scan_all() -> void:
	for part in _scan.split(","):
		if SCENES.has(part):
			await _measure(part, SCENES[part])
			continue
		for n in range(int(part.get_slice("-", 0)), int(part.get_slice("-", 1)) + 1):
			await _measure("moment_%d" % n, _moment(n))
	print("PACK FILM DONE: scan")
	get_tree().quit()


func _measure(what: String, setup: Dictionary) -> void:
	_name = what
	_setup = setup
	_places = []
	await _film()


## A moment of a real match (moments.json: where everybody stood and how fast he went, his man with the ball).
func _moment(n: int) -> Dictionary:
	var row: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_moments))[n]
	var men: Array = row["men"]
	var mine: Array = men[int(row["holder"])]
	if row.has("me"):
		# The computer has it: his man, the nearest, goes to the ball.
		return {"men": men, "holder": int(row["me"]), "ball": "foe", "by": int(row["holder"]), "seconds": 6.0, "chases": true, "keys": []}
	return {"men": men, "holder": int(row["holder"]), "ball": "me", "seconds": 6.0, "lane": float(mine[3]), "keys": [[0.5, "sprint", true]]}


func _film() -> void:
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	var ctx: MatchContext = game.ctx
	var home: Team = ctx.teams[0]
	var away: Team = ctx.teams[1]
	for p in home.players:
		p.motion.speed_factor = 1.0
	if not _scan.is_empty() and not _whole:
		for p: Player in ctx.all_players:
			p._animator.model = null
			p.set_process(false)
	await get_tree().physics_frame
	var me := _place_men(ctx)
	var human := HumanControl.new(home)
	human.select(me)
	var thumb := Thumb.new(game._touch)
	thumb.ctx = ctx
	thumb.human = human
	thumb.lane = float(_setup.get("lane", INF))
	thumb.chases = bool(_setup.get("chases", false))
	game.set("_input", thumb)
	game._human = human
	ctx.possession.reset(ctx.ball)
	var by: Variant = _setup["ball"]
	if by is Array:
		ctx.ball.place(_at(by) + Vector3.UP * ctx.ball.radius)
		ctx.ball.velocity = _at(_setup["roll"])
	else:
		var holder: Player = me if by == "me" else ctx.all_players[_setup["by"]] if _setup.has("by") else away.outfield()[0]
		ctx.ball.place(holder.position + holder.motion.facing * 0.5 + Vector3.UP * ctx.ball.radius)
		ctx.possession.take(holder, ctx.ball)
	game.flow.state = MatchFlow.State.PLAYING
	var hud := bool(_setup.get("hud", false))
	game._touch.visible = hud
	game._hud.visible = false
	game._camera.apply_preset("wide" if _name.begins_with("long") else "normal")
	var high := Camera3D.new()
	high.fov = 34.0
	add_child(high)
	if not hud:
		high.look_at_from_position(Vector3(2.0, 25.0, 33.0), Vector3(2.0, 0.0, 1.0))
		high.current = true
	else:
		game._camera.snap_to(ctx.ball.position, ctx.court)
	var keys: Array = _setup["keys"].duplicate(true)
	var shot := 0
	for f in range(int(float(_setup["seconds"]) * 60.0)):
		while not keys.is_empty() and f / 60.0 >= float(keys[0][0]):
			_play(keys.pop_front(), game._touch, thumb)
		await get_tree().physics_frame
		if f % 2 != 0:
			continue
		if _scan.is_empty():
			await get_tree().process_frame
			RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [_out, shot], 0.93)
		shot += 1
		var row := {"ball": [ctx.ball.position.x, ctx.ball.position.y, ctx.ball.position.z], "holder": ctx.all_players.find(ctx.possession.holder), "me": ctx.all_players.find(human.controlled),
			"button": tr(game._touch._buttons["shoot"].label_key), "men": []}
		for p in ctx.all_players:
			row["men"].append([p.team.index, int(p.is_keeper), p.position.x, p.position.z])
		_places.append(row)
	FileAccess.open("%s/%s.json" % [_out, "places" if _scan.is_empty() else _name], FileAccess.WRITE).store_string(JSON.stringify({"half": [ctx.court.half_length, ctx.court.half_width], "rows": _places}))
	if not _scan.is_empty():
		game.free()
		return
	print("PACK FILM DONE: %d pictures" % shot)
	get_tree().quit()


## Everybody at his start; his man.
func _place_men(ctx: MatchContext) -> Player:
	var home: Team = ctx.teams[0]
	var away: Team = ctx.teams[1]
	if _setup.has("men"):
		for i in range(ctx.all_players.size()):
			var row: Array = _setup["men"][i]
			var going := Vector3(row[4], 0.0, row[5])
			ctx.all_players[i].reset_to(Vector3(row[2], 0.0, row[3]), going.normalized() if going.length() > 0.3 else Vector3(1.0 if int(row[0]) == 0 else -1.0, 0.0, 0.0))
			ctx.all_players[i].motion.velocity = going
		return ctx.all_players[_setup["holder"]]
	var me: Player = home.players.filter(func(p: Player) -> bool: return p.profile.id == _setup["me"])[0]
	me.reset_to(_at(_setup["at"]), Vector3.RIGHT)
	var others := home.outfield().filter(func(p: Player) -> bool: return p != me)
	for i in range(others.size()):
		(others[i] as Player).reset_to(_at(_setup["mates"][i]), Vector3.RIGHT)
	for i in range(away.outfield().size()):
		away.outfield()[i].reset_to(_at(_setup["foes"][i]), Vector3.LEFT)
	for team: Team in [home, away]:
		var side := -1.0 if team == home else 1.0
		team.players.filter(func(p: Player) -> bool: return p.is_keeper)[0].reset_to(Vector3(side * (ctx.court.half_length - 0.8), 0.0, 0.0), Vector3(-side, 0.0, 0.0))
	return me


func _play(key: Array, touch: TouchControls, thumb: Thumb) -> void:
	match str(key[1]):
		"stick":
			thumb.way = Vector3(key[2][0], 0.0, key[2][1]).limit_length(1.0)
		"sprint":
			thumb.runs = key[2]
		"down", "slide":
			var button: ActionButton = touch._buttons[key[2]]
			button.press(5, button.center)
			if str(key[1]) == "slide":
				button.drag(button.center + Vector2(4.0, -button.radius))
		"up":
			(touch._buttons[key[2]] as ActionButton).release()


static func _at(spot: Array) -> Vector3:
	return Vector3(spot[0], 0.0, spot[1])


## He chooses the snow, the phone closes the game, he opens it again and plays.
func _film_court() -> void:
	Screens.test_mode = true
	var page := await _page()
	await _still("1_opened")
	(page.find_child("Court_snow_peak", true, false) as Button).button_pressed = true
	(page.find_child("Court_snow_peak", true, false) as Button).pressed.emit()
	await _still("2_chosen")
	page.free()
	# Closed by the phone: what is only in memory is gone.
	MatchSetup.court_id = ""
	Settings._ready()
	page = await _page()
	await _still("3_opened_again")
	page.free()
	var court := MatchSetup.get_court_id()
	MatchSetup.test_mode = true
	MatchSetup.court_id = court
	RenderingServer.render_loop_enabled = false
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	game._human = null
	for i in range(100):
		await get_tree().physics_frame
	for i in range(45):
		await get_tree().physics_frame
		await get_tree().physics_frame
		await get_tree().process_frame
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_jpg("%s/match_%03d.jpg" % [_out, i], 0.93)
	print("PACK FILM DONE: court %s" % court)
	get_tree().quit()


func _page() -> Node:
	var page: Node = load("res://scenes/menus/court_select.tscn").instantiate()
	add_child(page)
	for i in range(6):
		await get_tree().process_frame
	return page


func _still(name_: String) -> void:
	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, name_], 0.95)
