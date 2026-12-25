extends MenuScreen
## First screen of the game: the name, two players on the night court. A tap anywhere opens the
## home page. Android back quits the app here.

const FACES: Array[String] = ["ilyes_benzerrak", "moussa_kandere"]


func _ready() -> void:
	build_frame("", ScreenBackground.new(0.0, 0.55))
	# Behind the texts: the second man stands in front of the first.
	var men := Control.new()
	men.mouse_filter = MOUSE_FILTER_IGNORE
	men.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(men)
	move_child(men, 1)
	for i in range(FACES.size()):
		var man := HeroView.new(FACES[i], 0.9 if i == 0 else 0.98)
		man.anchor_left = 0.685 if i == 0 else 0.46
		man.anchor_right = man.anchor_left + 0.32
		man.anchor_bottom = 1.0
		men.add_child(man)
	content.alignment = BoxContainer.ALIGNMENT_BEGIN
	var name_box := UiBuild.vbox(-70)
	name_box.mouse_filter = MOUSE_FILTER_IGNORE
	for key: String in ["TITLE_LINE_1", "TITLE_LINE_2"]:
		var line := UiBuild.label(key, "title")
		line.add_theme_font_size_override("font_size", UiTheme.font_size("title") * 2 + 30)
		name_box.add_child(line)
	content.add_child(name_box)
	footer.alignment = BoxContainer.ALIGNMENT_BEGIN
	var start := add_footer_button("OPEN_START", _start, true)
	start.custom_minimum_size = Vector2(440.0, 140.0)
	start.add_theme_font_size_override("font_size", UiTheme.font_size("heading") - 10)
	var version := UiBuild.plain("v" + str(ProjectSettings.get_setting("application/config/version", "")), "small", "text_dim")
	version.size_flags_vertical = SIZE_SHRINK_END
	footer.add_child(version)
	footer.add_child(UiBuild.spacer())
	gui_input.connect(_on_touch)


func go_back() -> void:
	get_tree().quit()


func _start() -> void:
	Screens.go("main_menu")


func _on_touch(event: InputEvent) -> void:
	if event is InputEventMouseButton and not (event as InputEventMouseButton).pressed:
		_start()
