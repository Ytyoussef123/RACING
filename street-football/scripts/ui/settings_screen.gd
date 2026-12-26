extends MenuScreen
## Settings: language, camera view, sound, size of the touch buttons, music, commentary, shadows, FPS counter.
## Saved on the device (Settings).

const LANGUAGES := [["en", "English"], ["fr", "Français"]]
const SIZES := [["small", "SIZE_SMALL"], ["normal", "SIZE_NORMAL"], ["large", "SIZE_LARGE"]]
const CAMERA_VIEWS := [["close", "CAMERA_CLOSE"], ["normal", "CAMERA_NORMAL"], ["wide", "CAMERA_WIDE"]]
const ON_OFF := [["on", "ON"], ["off", "OFF"]]

var _grid: GridContainer


func _ready() -> void:
	build_frame("MENU_SETTINGS")
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 28)
	_grid.add_theme_constant_override("v_separation", 28)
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


func _on_off(title_key: String, prefix: String, current: bool, apply: Callable) -> void:
	_row(title_key, UiBuild.segments(prefix, ON_OFF, "on" if current else "off", func(id: String) -> void: apply.call(id == "on")))


func _row(title_key: String, choices: Control) -> void:
	var card := UiBuild.card()
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	var row := UiBuild.hbox(20)
	card.add_child(row)
	var title := UiBuild.label(title_key, "body")
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(title)
	row.add_child(choices)
	_grid.add_child(card)
