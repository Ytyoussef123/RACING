extends Node
## Headless walk through the menus, run by CI:
##   godot --headless --path street-football res://tests/ui_flow_test.tscn
## Opens each screen, presses its buttons and checks where they lead (Screens.test_mode records the
## requested screen instead of changing scene) and that the choices are stored. Also checks that
## every translation key has an English and a French text.
## Prints "TEST PASS"/"TEST FAIL" lines, then "UI TESTS DONE: N failure(s)".

var _failures := 0


func _ready() -> void:
	Screens.test_mode = true
	MatchSetup.test_mode = false
	SaveGame.in_memory = true
	SaveGame.start_new()
	_test_translations_complete()
	_test_opening()
	_test_main_menu()
	_test_team_select()
	_test_formation_select()
	_test_court_select()
	_test_results()
	_test_squad_player_card()
	_test_squad_swap_and_upgrade()
	_test_shop()
	_test_settings()
	_test_touch_buttons()
	_test_match_hud()
	print("UI TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


func _open(screen_id: String) -> Node:
	var screens: Dictionary = Config.get_value("ui", "screens", {})
	var scene: PackedScene = load(str(screens[screen_id]))
	var screen := scene.instantiate()
	add_child(screen)
	return screen


func _close(screen: Node) -> void:
	remove_child(screen)
	screen.free()


## Presses the button whose text (translation key) or node name matches.
func _press(root: Node, text_or_name: String) -> bool:
	var button := _find_button(root, text_or_name)
	if button == null:
		_check("button '%s' exists" % text_or_name, false)
		return false
	if button.toggle_mode:
		button.button_pressed = true
	button.pressed.emit()
	return true


func _find_button(node: Node, text_or_name: String) -> Button:
	if node is Button and ((node as Button).text == text_or_name or node.name == text_or_name):
		return node
	for child in node.get_children():
		var found := _find_button(child, text_or_name)
		if found != null:
			return found
	return null


func _test_translations_complete() -> void:
	var file := FileAccess.open("res://locale/strings.csv", FileAccess.READ)
	var header := file.get_csv_line()
	var missing: Array[String] = []
	var keys := {}
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() < 2 or (line.size() == 1 and line[0].is_empty()):
			continue
		if line.size() < header.size():
			missing.append(line[0])
			continue
		for i in range(1, header.size()):
			if line[i].strip_edges().is_empty():
				missing.append("%s (%s)" % [line[0], header[i]])
		if keys.has(line[0]):
			missing.append("duplicate " + line[0])
		keys[line[0]] = true
	_check("translations: every key has English and French", missing.is_empty(), str(missing))
	var needed: Array[String] = ["MENU_QUICK_MATCH", "BTN_BACK", "TITLE_COURT", "RESULT_WIN", "ATTR_GK_KICKING",
		"POS_WING", "SETTING_CONTROLS_SIZE", "BTN_PRESS", "MSG_FULL_TIME", "STAT_POSSESSION"]
	var absent: Array[String] = []
	for key in needed:
		if not keys.has(key):
			absent.append(key)
	_check("translations: menu keys present", absent.is_empty(), str(absent))


func _test_opening() -> void:
	_check("opening: it is the first screen", str(ProjectSettings.get_setting("application/run/main_scene")) == str(Config.get_value("ui", "screens", {})["opening"]))
	var screen := _open("opening")
	_press(screen, "OPEN_START")
	_check("opening: the button opens the home page", Screens.last_requested == "main_menu")
	Screens.last_requested = ""
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	(screen as Control).gui_input.emit(tap)
	_check("opening: a tap anywhere too", Screens.last_requested == "main_menu")
	_close(screen)


func _test_main_menu() -> void:
	var menu := _open("main_menu")
	_press(menu, "MENU_QUICK_MATCH")
	_check("main menu: quick match opens the crew choice", Screens.last_requested == "team_select")
	_press(menu, "MENU_MY_CREW")
	_check("main menu: my crew", Screens.last_requested == "squad")
	_press(menu, "MENU_SETTINGS")
	_check("main menu: settings", Screens.last_requested == "settings")
	_press(menu, "MENU_SHOP")
	_check("main menu: shop", Screens.last_requested == "shop")
	_close(menu)


func _test_team_select() -> void:
	MatchSetup.home_team_id = ""
	MatchSetup.away_team_id = ""
	var screen := _open("team_select")
	var away_before := MatchSetup.get_away_team_id()
	_press(screen, "AwayNext")
	_check("crews: > changes the opponent", MatchSetup.get_away_team_id() != away_before)
	var always_different := true
	for i in range(7):
		_press(screen, "HomeNext")
		always_different = always_different and MatchSetup.get_home_team_id() != MatchSetup.get_away_team_id()
		_press(screen, "AwayPrev")
		always_different = always_different and MatchSetup.get_home_team_id() != MatchSetup.get_away_team_id()
	_check("crews: your crew and the opponent are never the same", always_different)
	var card := _find_type(screen, "PlayerCard") as Control
	var row := _first_player_row(screen)
	if row != null:
		row.pressed.emit()
	_check("crews: a tap on a player opens his statistics", row != null and card.visible)
	_press(screen, "BTN_CLOSE")
	_check("crews: the arrow closes them", not card.visible)
	_press(screen, "BTN_NEXT")
	_check("crews: NEXT opens the formation", Screens.last_requested == "formation_select")
	_press(screen, "BTN_BACK")
	_check("crews: BACK returns to the main menu", Screens.last_requested == "main_menu")
	_close(screen)


func _test_formation_select() -> void:
	var screen := _open("formation_select")
	_press(screen, "Formation_2-2")
	_check("formation: choice stored", MatchSetup.get_formation_id() == "2-2", MatchSetup.get_formation_id())
	_press(screen, "BTN_NEXT")
	_check("formation: NEXT opens the court", Screens.last_requested == "court_select")
	_close(screen)
	screen = _open("squad")
	_press(screen, "Formation_1-2-1")
	_check("formation: my crew keeps it", SaveGame.formation_id == "1-2-1")
	Screens.last_requested = ""
	_press(screen, "BTN_DONE")
	_check("my crew: DONE goes back to the home page", Screens.last_requested == "main_menu")
	_close(screen)
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	MatchSetup.formation_id = "2-2"
	screen = _open("formation_select")
	_check("formation: a quick match with my crew starts from its own", MatchSetup.get_formation_id() == "1-2-1")
	_press(screen, "Formation_1-1-2")
	_check("formation: chosen on the way, my crew keeps it too", MatchSetup.get_formation_id() == "1-1-2" and SaveGame.formation_id == "1-1-2")
	_close(screen)
	MatchSetup.home_team_id = ""


func _test_court_select() -> void:
	var screen := _open("court_select")
	_press(screen, "Court_city_night")
	_check("court: City Night can be chosen without coins", MatchSetup.get_court_id() == "city_night")
	_press(screen, "Court_snow_peak")
	_check("court: Mountain Snow can be chosen without coins", MatchSetup.get_court_id() == "snow_peak")
	_press(screen, "Court_open_lot")
	_check("court: choice stored", MatchSetup.get_court_id() == "open_lot")
	_press(screen, "Diff_hard")
	_check("court: difficulty stored", MatchSetup.get_difficulty() == "hard")
	_press(screen, "Minutes_5")
	_check("court: match length stored", is_equal_approx(MatchSetup.get_match_seconds(), 300.0),
		str(MatchSetup.get_match_seconds()))
	_press(screen, "BTN_PLAY")
	_check("court: PLAY starts the match", Screens.last_requested == "match")
	_close(screen)


func _test_results() -> void:
	MatchSetup.last_result = {
		"home_id": "concrete_kings", "away_id": "rooftop_rebels", "home_score": 3, "away_score": 2,
		"goals": [{"team": 0, "scorer": "T. Varmanetti", "own_goal": false, "time": "1:05"},
			{"team": 1, "scorer": "B. Lemoreau", "own_goal": false, "time": "2:40"}],
		"stats": {"shots": [9, 7], "saves": [3, 4], "passes_completed": [20, 15], "balls_won": [11, 9],
			"possession": [55, 45]},
	}
	var screen := _open("results")
	_check("results: shows the win", _has_label(screen, "RESULT_WIN"))
	_check("results: shows the score", _has_label(screen, "3 – 2"))
	_press(screen, "BTN_REMATCH")
	_check("results: REMATCH plays again", Screens.last_requested == "match")
	_press(screen, "BTN_MAIN_MENU")
	_check("results: MAIN MENU", Screens.last_requested == "main_menu")
	_close(screen)


func _test_squad_player_card() -> void:
	var screen := _open("squad")
	var card := _find_type(screen, "PlayerCard") as Control
	var board := screen.get("_board") as CrewBoard
	_check("squad: the five stand on the court", board.man_of("moussa_kandere") != null)
	board.touched.emit("moussa_kandere")
	_press(screen, "BTN_INFO")
	_check("squad: INFO opens the player card", card != null and card.visible)
	_press(screen, "BTN_SWAP")
	_check("squad: SWAP on the card closes it and waits for the other player", not card.visible and screen.get("_chosen") == "moussa_kandere")
	Screens.last_requested = ""
	_press(screen, "BTN_BACK")
	_check("squad: BACK", Screens.last_requested == "main_menu")
	_close(screen)


func _test_settings() -> void:
	var screen := _open("settings")
	_press(screen, "Lang_fr")
	_check("settings: French", TranslationServer.get_locale().begins_with("fr"))
	_press(screen, "Lang_en")
	_check("settings: English", TranslationServer.get_locale().begins_with("en"))
	_press(screen, "Fps_on")
	_check("settings: FPS on", Settings.show_fps)
	_press(screen, "Fps_off")
	_press(screen, "Sound_off")
	_check("settings: sound off", not Settings.sound_on)
	_press(screen, "Sound_on")
	_press(screen, "Music_off")
	_check("settings: music off", not Settings.music_on)
	_press(screen, "Music_on")
	_check("settings: sound and music back on", Settings.sound_on and Settings.music_on)
	_press(screen, "Commentary_off")
	_check("settings: commentary off", not Settings.commentary_on)
	_press(screen, "Commentary_on")
	_press(screen, "Size_large")
	_check("settings: large buttons", Settings.controls_size == "large" and Settings.controls_scale() > 1.0)
	_press(screen, "Size_normal")
	_press(screen, "Camera_close")
	_check("settings: close camera", Settings.camera_view == "close")
	_press(screen, "Camera_normal")
	_check("settings: the middle pitch size at first", Settings.pitch_size == "medium", Settings.pitch_size)
	_press(screen, "Pitch_large")
	_check("settings: the largest pitch", Settings.pitch_size == "large")
	_press(screen, "Pitch_medium")
	_check("settings: his players' full models at first", Settings.real_bodies and BodyDress.crew_man("moussa_kandere").contains("man_0_real")
		and BodyDress.crew_man("ilyes_benzerrak").contains("man_1_real") and BodyDress.crew_man("leon_achterbosch").contains("man_2_real"))
	_press(screen, "Model_light")
	_check("settings: the light models", not Settings.real_bodies and BodyDress.crew_man("moussa_kandere").get_file() == "man_0.glb")
	_press(screen, "Model_real")
	_check("settings: the full models again", Settings.real_bodies)
	_close(screen)


func _test_squad_swap_and_upgrade() -> void:
	var screen := _open("squad")
	var board := screen.get("_board") as CrewBoard
	board.touched.emit("moussa_kandere")
	board.touched.emit("rayan_ouaddi")
	_check("squad: two taps swap a starter and a bench player",
		SaveGame.starters.has("rayan_ouaddi") and not SaveGame.starters.has("moussa_kandere"))
	SaveGame.coins = 1000
	board.touched.emit("rayan_ouaddi")
	_press(screen, "Upgrade_rayan_ouaddi")
	_check("squad: upgrade raises the level and costs coins", SaveGame.level_of("rayan_ouaddi") == 2 and SaveGame.coins == 750,
		"level=%d coins=%d" % [SaveGame.level_of("rayan_ouaddi"), SaveGame.coins])
	_close(screen)


func _test_shop() -> void:
	SaveGame.coins = 5000
	var screen := _open("shop")
	_press(screen, "Buy_kaito_shimazu")
	_check("shop: buying a free agent signs him", SaveGame.owned.has("kaito_shimazu") and SaveGame.coins < 5000)
	_press(screen, "Unlock_beach_sand")
	_check("shop: unlocking a court", SaveGame.court_unlocked("beach_sand"))
	_press(screen, "BTN_BACK")
	_check("shop: BACK", Screens.last_requested == "main_menu")
	_close(screen)


func _has_label(node: Node, text: String) -> bool:
	if node is Label and (node as Label).text == text:
		return true
	for child in node.get_children():
		if _has_label(child, text):
			return true
	return false


func _find_type(node: Node, script_class: String) -> Node:
	var script: Script = node.get_script()
	if script != null and script.get_global_name() == script_class:
		return node
	for child in node.get_children():
		var found := _find_type(child, script_class)
		if found != null:
			return found
	return null


func _first_player_row(node: Node) -> Button:
	if node is Button and (node as Button).theme_type_variation == "BareButton" and node.get_parent() != null \
			and node.get_parent().get_parent() is TeamCard:
		return node
	for child in node.get_children():
		var found := _first_player_row(child)
		if found != null:
			return found
	return null


## The four buttons: inside the screen on narrow and wide phones and at every size, never on top of
## each other; every label has a pictogram; a finger between two buttons presses the nearest.
func _test_touch_buttons() -> void:
	var saved_size := Settings.controls_size
	var layout_ok := true
	for size_key: String in ["small", "normal", "large"]:
		Settings.controls_size = size_key
		for screen: Vector2 in [Vector2(1440.0, 1080.0), Vector2(1920.0, 1080.0), Vector2(2400.0, 1080.0)]:
			var controls := TouchControls.new()
			controls.size = screen
			add_child(controls)
			controls._layout()
			for id in TouchControls.BUTTON_IDS:
				var a: ActionButton = controls._buttons[id]
				layout_ok = layout_ok and Rect2(Vector2.ZERO, screen).grow(-a.radius).has_point(a.center)
				for other in TouchControls.BUTTON_IDS:
					var b: ActionButton = controls._buttons[other]
					if other != id and a.center.distance_to(b.center) <= a.radius + b.radius:
						layout_ok = false
			remove_child(controls)
			controls.free()
	Settings.controls_size = saved_size
	_check("touch buttons: on the screen and apart at every size", layout_ok)
	var icons_ok := true
	for labels: Dictionary in [TouchControls.ATTACK_LABELS, TouchControls.DEFENSE_LABELS, TouchControls.CLEAR_LABELS, TouchControls.HANDS_LABELS]:
		for label in labels.values():
			icons_ok = icons_ok and TouchControls.ICONS.has(label)
	_check("touch buttons: every label has a pictogram", icons_ok)
	var touch := TouchControls.new()
	touch.size = Vector2(2400.0, 1080.0)
	add_child(touch)
	touch._layout()
	var nearest_ok := true
	for id in TouchControls.BUTTON_IDS:
		for other in TouchControls.BUTTON_IDS:
			if id == other:
				continue
			var from: ActionButton = touch._buttons[id]
			var to: ActionButton = touch._buttons[other]
			var edge := from.center + from.center.direction_to(to.center) * from.radius
			nearest_ok = nearest_ok and touch._button_at(edge) == from
	_check("touch buttons: a finger on a button's edge presses that button", nearest_ok)
	# SPRINT pressed and slid with the ball: a side dodge or a roulette, once per press.
	var reader := HumanInput.new(touch)
	var sprint: ActionButton = touch._buttons["sprint"]
	var moves: Array[String] = []
	for slide in [Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(0.0, -1.0)]:
		touch._finger_down(3, sprint.center)
		var asked := reader.read(true).skill_move
		sprint.drag(sprint.center + slide * sprint.radius * 0.8)
		var first := reader.read(true)
		var again := reader.read(true).skill_move
		touch._finger_up(3)
		var after := reader.read(true).skill_move
		moves.append("%s|%s|%s|%s|%s" % [asked, first.skill_move, again, after, first.sprint])
	_check("touch buttons: SPRINT slid left / right = dodge, down = roulette, up = sprint only, once per press",
		moves == ["|dodge_left|||true", "|dodge_right|||true", "|roulette|||true", "||||true"], str(moves))
	touch._finger_down(3, sprint.center)
	reader.read(true)
	touch._finger_up(3)
	touch._finger_down(3, sprint.center)
	sprint.drag(sprint.center + Vector2(-1.0, 0.0) * sprint.radius * 0.8)
	touch._finger_up(3)
	_check("touch buttons: a very quick press and slide on SPRINT still counts", reader.read(true).skill_move == "dodge_left")
	remove_child(touch)
	touch.free()


## Score card, pause and formation at the top of the match.
func _test_match_hud() -> void:
	var hud: MatchHud = load("res://scenes/ui/match_hud.tscn").instantiate()
	add_child(hud)
	hud.size = Vector2(2400.0, 1080.0)
	hud.set_score(2, 1)
	hud.set_clock("1:24")
	hud.set_formation_name("2-1-1")
	_check("match hud: score and clock on the card", hud._score_card._scores == [2, 1] and hud._score_card._clock == "1:24")
	var screen := Rect2(Vector2.ZERO, hud.size)
	var card := hud._score_card.get_rect()
	var pause := hud._menu_button.get_rect()
	var formation := hud._formation_button.get_rect()
	_check("match hud: card, formation and pause are on the screen and apart", screen.encloses(card) and screen.encloses(pause)
		and screen.encloses(formation) and not card.intersects(formation) and not formation.intersects(pause),
		"%s %s %s" % [card, formation, pause])
	var pressed: Array[String] = []
	hud.pause_pressed.connect(func() -> void: pressed.append("pause"))
	hud.formation_pressed.connect(func() -> void: pressed.append("formation"))
	_press(hud, "MenuButton")
	_press(hud, "FormationButton")
	_check("match hud: pause and formation buttons answer", pressed == ["pause", "formation"], str(pressed))
	_close(hud)
