extends Node
## The user's men with their full models and with their lighter copies (LighterCopy), at the very same instants of a match: what
## changes on the screen. Each instant is drawn three times: full, copy, and full again with the camera a quarter of a pixel
## aside ("nudge": what his full model itself changes when he moves by a few millimeters).
##   xvfb-run -a -s "-screen 0 2400x1080x24" godot --path . --rendering-driver opengl3 --resolution 2400x1080 --fixed-fps 60 \
##     res://tests/copies_look.tscn -- out=/tmp/look place=city_night seed=1 at=6,9,12 [copy=2] [view=close] [near=8] [size=220]
## out: <n>_<man>_full.png, _copy.png, _nudge.png: a square of `size` pixels around each of his men in the picture, and one
## line of numbers for each: how far the copy and the nudge are from the full model (0..255, mean over the square), and how many
## points of the picture differ by more than 40. near=8: a camera so many meters from each man instead of the match camera. copy: which one (0: the one the game would choose).

const MATCH_SCENE := preload("res://scenes/match/match.tscn")

var _opt := {"out": "/tmp/look", "place": "cage_concrete", "seed": "1", "at": "6,9,12", "copy": "0", "view": "normal", "near": "0", "size": "220"}
var _sums := Vector4.ZERO
var _count := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		_opt[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	SaveGame.in_memory = true
	Settings.real_bodies = true
	MatchSetup.difficulty = "normal"
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = 180.0
	MatchSetup.test_seed = int(_opt["seed"])
	MatchSetup.away_team_id = "rooftop_rebels"
	MatchSetup.court_id = _opt["place"]
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute(_opt["out"])
	_look.call_deferred()


func _look() -> void:
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	var home: Team = game.ctx.teams[0]
	for p in home.players:
		p.motion.speed_factor = 1.0
	var human := HumanControl.new(home)
	human.select(RestartPlacer.most_attacking(home))
	var bot := BalanceBot.new(game._touch)
	bot.ctx = game.ctx
	bot.human = human
	bot.rng.seed = int(_opt["seed"])
	game._touch.visible = false
	game._hud.visible = false
	game.set("_input", bot)
	game._human = human
	game._camera.apply_preset(_opt["view"])
	var side := Camera3D.new()
	side.fov = 32.0
	add_child(side)
	var moments: Array = Array(str(_opt["at"]).split(",")).map(func(v: String) -> int: return int(float(v) * 60.0))
	var number := 0
	for f in range(int(moments.max()) + 1):
		await get_tree().physics_frame
		if not moments.has(f):
			continue
		await get_tree().process_frame
		for p: Player in home.players:
			if p._animator.model == null or p._animator.model._skeleton.find_children("*", "LighterCopy", false, false).is_empty():
				continue
			var middle: Vector3 = p._body.global_position + Vector3.UP * 0.9
			var camera: Camera3D = game._camera
			if float(_opt["near"]) > 0.0:
				camera = side
				side.look_at_from_position(middle + Vector3(0.3, 0.35, 1.0).normalized() * float(_opt["near"]), middle)
				# He is drawn before the tree tells the engine where the camera is.
				RenderingServer.camera_set_transform(side.get_camera_rid(), side.global_transform)
			camera.make_current()
			var half := int(_opt["size"]) / 2
			var on := Vector2i(camera.unproject_position(middle) * float(get_viewport().get("size").y) / get_viewport().get_visible_rect().size.y)
			var all := Rect2i(Vector2i.ZERO, get_viewport().get("size"))
			if camera.is_position_behind(middle) or not all.encloses(Rect2i(on - Vector2i(half, half), Vector2i(half, half) * 2)):
				continue
			_man("%s/%02d_%s" % [_opt["out"], number, p.profile.id], Rect2i(on - Vector2i(half, half), Vector2i(half, half) * 2), p)
		number += 1
	print("COPIES LOOK %s: %d men, copy to full %.3f, nudge to full %.3f; points off by more than 40: %.0f, %.0f" % [_opt["place"], _count,
		_sums.x / _count, _sums.y / _count, _sums.z / _count, _sums.w / _count])
	get_tree().quit()


func _man(name_to: String, square: Rect2i, p: Player) -> void:
	var chooser: LighterCopy = p._animator.model._skeleton.find_children("*", "LighterCopy", false, false)[0]
	var camera := get_viewport().get_camera_3d()
	var full := _picture(0, square)
	var copy := _picture(int(_opt["copy"]) if int(_opt["copy"]) > 0 else -1, square)
	var which := chooser.worn
	var there := camera.global_transform
	var meter := LighterCopy.meter_on_screen(camera, chooser._bones.global_position, get_viewport().get("size").y)
	RenderingServer.camera_set_transform(camera.get_camera_rid(), there.translated_local(Vector3(0.25, 0.25, 0.0) / meter))
	var nudge := _picture(0, square)
	RenderingServer.camera_set_transform(camera.get_camera_rid(), there)
	LighterCopy.forced = -1
	var a := _apart(copy, full)
	var b := _apart(nudge, full)
	_sums += Vector4(a.x, b.x, a.y, b.y)
	_count += 1
	full.save_png(name_to + "_full.png")
	copy.save_png(name_to + "_copy.png")
	nudge.save_png(name_to + "_nudge.png")
	print("COPIES LOOK %s copy %d, %.0f pixels a meter: copy to full %.3f, nudge to full %.3f; points off by more than 40: %d, %d" % [
		name_to.get_file(), which, meter, a.x, b.x, a.y, b.y])


func _picture(which: int, square: Rect2i) -> Image:
	LighterCopy.forced = which
	RenderingServer.force_draw(false)
	return get_viewport().get_texture().get_image().get_region(square)


## Two pictures: their mean difference (0..255), and how many points differ by more than 40.
func _apart(a: Image, b: Image) -> Vector2:
	a.convert(Image.FORMAT_RGB8)
	b.convert(Image.FORMAT_RGB8)
	var x := a.get_data()
	var y := b.get_data()
	var sum := 0
	var many := 0
	for i in range(0, x.size(), 3):
		var one := maxi(absi(x[i] - y[i]), maxi(absi(x[i + 1] - y[i + 1]), absi(x[i + 2] - y[i + 2])))
		sum += one
		many += int(one > 40)
	return Vector2(3.0 * sum / x.size(), many)
