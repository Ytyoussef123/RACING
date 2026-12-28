extends Node
## Pictures and film frames of the My Team page, played with real touches on the screen (rendered, not
## headless). Options after --: lang=fr|en, out=<folder outside the project>, job=stills|film.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 2340x1080 res://tests/team_screen_film.tscn -- out=/tmp/team lang=fr
## For the film add --fixed-fps 30 before the scene and job=film after it.

var _args := {"lang": "fr", "out": "/tmp/team_screen", "job": "stills"}
var _screen: TeamScreen
var _count := 0
var _finger := Vector2(-300.0, -300.0)
var _dot: Control


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair := arg.split("=")
		if pair.size() == 2:
			_args[pair[0]] = pair[1]
	DirAccess.make_dir_recursive_absolute(str(_args["out"]))
	Screens.test_mode = true
	SaveGame.in_memory = true
	SaveGame.start_new()
	TranslationServer.set_locale(str(_args["lang"]))
	_like_his_crew()
	_run.call_deferred()


## The crew of the user's own pictures.
func _like_his_crew() -> void:
	SaveGame.coins = 1250
	SaveGame.levels["leon_achterbosch"] = 4
	SaveGame.levels["ilyes_benzerrak"] = 3
	SaveGame.levels["moussa_kandere"] = 3
	SaveGame._apply_levels()
	SaveGame.swap("arjun_malhovar", "rayan_ouaddi")
	SaveGame.set_formation("2-1-1")


func _run() -> void:
	if str(_args["job"]) == "film":
		await _film()
	else:
		await _stills()
	print("TEAM SCREEN PICTURES DONE")
	get_tree().quit()


func _open(screen_id: String) -> void:
	if _screen != null:
		_screen.free()
	_screen = load(str(Config.get_value("ui", "screens", {})[screen_id])).instantiate()
	add_child(_screen)
	await _wait(6)


func _stills() -> void:
	await _open("squad")
	for formation_id: String in FormationData.all_ids():
		_press("Formation_" + formation_id)
		await _wait(40)
		await _shot("men_" + formation_id)
		_press("BTN_VIEW")
		await _wait(40)
		await _shot("cards_" + formation_id)
		_press("BTN_VIEW")
		await _wait(40)
	_press("Formation_2-1-1")
	await _wait(40)
	await _tap(_screen._board.point_of("leon_achterbosch"))
	await _wait(6)
	await _shot("chosen")
	await _tap(_screen._board.point_of("leon_achterbosch"))
	await _wait(6)
	await _drag_start("ilyes_benzerrak", _screen._board.point_of("moussa_kandere") + Vector2(-20.0, 60.0))
	await _shot("carry_man")
	await _drag_end()
	await _wait(40)
	await _shot("after_drag")
	_press("BTN_VIEW")
	await _wait(40)
	await _drag_start("arjun_malhovar", _screen._board.point_of("rayan_ouaddi") + Vector2(10.0, 60.0))
	await _shot("carry_card")
	await _drag_end()
	await _wait(40)
	await _shot("after_card")
	MatchSetup.home_team_id = "concrete_kings"
	MatchSetup.formation_id = "1-2-1"
	await _open("formation_select")
	await _shot("quick_match_crew")
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	await _open("formation_select")
	await _shot("quick_match_mine")
	SaveGame.coins = 999999
	for id in Roster.free_agent_ids():
		SaveGame.buy_player(id)
	await _open("squad")
	await _shot("full_bench")


func _press(button_name: String) -> void:
	var button: Button = _screen.find_child(button_name, true, false)
	if button.toggle_mode:
		button.button_pressed = true
	button.pressed.emit()


func _touch(at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at * get_viewport().get_final_transform().get_scale()
	event.pressed = down
	Input.parse_input_event(event)
	_finger = at


func _slide_to(at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = at * get_viewport().get_final_transform().get_scale()
	event.relative = event.position - _finger * get_viewport().get_final_transform().get_scale()
	Input.parse_input_event(event)
	_finger = at


func _tap(at: Vector2) -> void:
	_touch(at, true)
	await _wait(3)
	_touch(at, false)
	await _wait(3)


func _drag_start(id: String, to: Vector2) -> void:
	var from := _screen._board.point_of(id)
	_touch(from, true)
	await _wait(2)
	for i in range(1, 21):
		_slide_to(from.lerp(to, smoothstep(0.0, 1.0, i / 20.0)))
		await _wait(1)
	await _wait(6)


func _drag_end() -> void:
	_touch(_finger, false)
	await _wait(2)


func _wait(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame
		if _dot != null:
			_dot.position = _finger
			await RenderingServer.frame_post_draw
			_save("f_%05d" % _count)
			_count += 1


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	_save(shot_name)


func _save(file_name: String) -> void:
	get_viewport().get_texture().get_image().save_jpg(str(_args["out"]).path_join(file_name + ".jpg"), 0.92)


## Played at 30 pictures a second (--fixed-fps 30): f_00000.jpg...
func _film() -> void:
	await _open("squad")
	_dot = _finger_dot()
	add_child(_dot)
	await _wait(26)
	await _slow_drag("ilyes_benzerrak", "moussa_kandere")
	await _slow_drag("arjun_malhovar", "rayan_ouaddi")
	await _film_press("BTN_VIEW")
	await _slow_drag("ilyes_benzerrak", "moussa_kandere")
	await _film_press("BTN_VIEW")
	await _film_press("Formation_1-2-1")
	await _wait(20)


func _slow_drag(id: String, onto: String) -> void:
	var from := _screen._board.point_of(id)
	var to := _screen._board.point_of(onto) + Vector2(0.0, 60.0)
	_touch(from, true)
	await _wait(9)
	for i in range(1, 37):
		var k := smoothstep(0.0, 1.0, i / 36.0)
		_slide_to(from.lerp(to, k) + Vector2(0.0, 90.0 * sin(PI * k)))
		await _wait(1)
	await _wait(14)
	_touch(to, false)
	_finger = Vector2(-300.0, -300.0)
	await _wait(38)


func _film_press(button_name: String) -> void:
	var button: Button = _screen.find_child(button_name, true, false)
	var at := button.get_global_rect().get_center()
	_touch(at, true)
	await _wait(5)
	_touch(at, false)
	await _wait(3)
	_finger = Vector2(-300.0, -300.0)
	await _wait(40)


func _finger_dot() -> Control:
	var dot := Control.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.draw.connect(func() -> void:
		HudDraw.disc(dot, Vector2.ZERO, 34.0, Color(1.0, 1.0, 1.0, 0.35))
		HudDraw.ring(dot, Vector2.ZERO, 34.0, Color.WHITE, 4.0))
	return dot
