extends MenuScreen
## Settings: pitch size, the model of the user's player, language, camera view, sound, size of the touch buttons, music, commentary,
## shadows, FPS counter.
## Saved on the device (Settings).

const LANGUAGES := [["en", "English"], ["fr", "Français"]]
const SIZES := [["small", "SIZE_SMALL"], ["normal", "SIZE_NORMAL"], ["large", "SIZE_LARGE"]]
const CAMERA_VIEWS := [["close", "CAMERA_CLOSE"], ["normal", "CAMERA_NORMAL"], ["wide", "CAMERA_WIDE"]]
const ON_OFF := [["on", "ON"], ["off", "OFF"]]
const MODELS := [["real", "MODEL_REAL"], ["light", "MODEL_LIGHT"]]
## Between two rows, and over and under the choices of a row: six of them fill the page.
const ROW_GAP := 14
const ROW_MARGIN := 10.0

var _grid: GridContainer


func _ready() -> void:
	build_frame("MENU_SETTINGS")
	footer.visible = false
	content.add_theme_constant_override("separation", ROW_GAP)
	# On their own rows: three sizes in meters are too wide for half a 16:9 screen.
	content.add_child(_card("SETTING_PITCH_SIZE", UiBuild.segments("Pitch", _pitch_sizes(), Settings.pitch_size, Settings.set_pitch_size, false)))
	content.add_child(_card("SETTING_MODEL", UiBuild.segments("Model", MODELS, "real" if Settings.real_bodies else "light",
		func(id: String) -> void: Settings.set_real_bodies(id == "real"))))
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 28)
	_grid.add_theme_constant_override("v_separation", ROW_GAP)
	content.add_child(_grid)
	_row("SETTING_LANGUAGE", UiBuild.segments("Lang", LANGUAGES, TranslationServer.get_locale().substr(0, 2), Settings.set_language, false))
	_row("SETTING_CAMERA", UiBuild.segments("Camera", CAMERA_VIEWS, Settings.camera_view, Settings.set_camera_view))
	_on_off("SETTING_SOUND", "Sound", Settings.sound_on, Settings.set_sound_on)
	_row("SETTING_CONTROLS_SIZE", UiBuild.segments("Size", SIZES, Settings.controls_size, Settings.set_controls_size))
	_on_off("SETTING_MUSIC", "Music", Settings.music_on, Settings.set_music_on)
	_on_off("SETTING_COMMENTARY", "Commentary", Settings.commentary_on, Settings.set_commentary_on)
	_on_off("SETTING_SHADOWS", "Shadows", Settings.shadows_on, Settings.set_shadows_on)
	_on_off("SETTING_SHOW_FPS", "Fps", Settings.show_fps, Settings.set_show_fps)


func go_back() -> void:
	Screens.go("main_menu")


## [key, "50 × 28 m"]
func _pitch_sizes() -> Array:
	var out: Array = []
	var sizes: Dictionary = Config.get_value("match", "pitch_sizes", {})
	for key: String in sizes:
		out.append([key, tr("COURT_SIZE_FMT") % [int(sizes[key][0]), int(sizes[key][1])]])
	return out


func _on_off(title_key: String, prefix: String, current: bool, apply: Callable) -> void:
	_row(title_key, UiBuild.segments(prefix, ON_OFF, "on" if current else "off", func(id: String) -> void: apply.call(id == "on")))


func _row(title_key: String, choices: Control) -> void:
	_grid.add_child(_card(title_key, choices))


func _card(title_key: String, choices: Control) -> PanelContainer:
	var card := UiBuild.card()
	var box: StyleBox = card.get_theme_stylebox("panel", "CardPanel").duplicate()
	box.content_margin_top = ROW_MARGIN
	box.content_margin_bottom = ROW_MARGIN
	card.add_theme_stylebox_override("panel", box)
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	var row := UiBuild.hbox(20)
	card.add_child(row)
	var title := UiBuild.label(title_key, "body")
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(title)
	row.add_child(choices)
	return card
