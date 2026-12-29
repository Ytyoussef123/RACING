extends Node
## Autoload "Settings": the player's preferences (language, FPS counter, touch button size, sound,
## camera view, pitch size, bodies), saved on the device in user://settings.cfg. Adds the FPS overlay on top of every screen.

const SAVE_PATH := "user://settings.cfg"
const FPS_OVERLAY := preload("res://scenes/ui/fps_overlay.tscn")

## "" = the phone's language.
var language: String = ""
var show_fps: bool = false
## Key in ui.json -> controls_scales: "small", "normal" or "large".
var controls_size: String = "normal"
var sound_on: bool = true
var music_on: bool = true
## The commentator's voice in the match (also silent when the sound is off).
var commentary_on: bool = true
## Real sun shadows in the match (off: only the soft disc under each player), for slow phones.
var shadows_on: bool = true
## Match camera view: a key of camera.json -> presets ("close", "normal", "wide").
var camera_view: String = ""
## Size of the pitch in the next matches: a key of match.json -> pitch_sizes ("small", "medium", "large").
var pitch_size: String = ""
## The court chosen last ("": the first one of the list). Kept on the phone: Android may close the game while it waits in the
## background, and it then began again on the first court (user, 2026-12-29: "la neige disparait").
var court: String = ""
## The user's players wear their full models (body.json real_men) in the next matches; off: the lighter bodies.
var real_bodies: bool = true

var _fps_overlay: CanvasLayer


func _ready() -> void:
	camera_view = str(Config.get_value("camera", "default_preset", "normal"))
	pitch_size = str(Config.get_value("match", "default_pitch_size", "medium"))
	real_bodies = bool(Config.get_value("body", "default_real_bodies", true))
	_load()
	if not language.is_empty():
		TranslationServer.set_locale(language)
	_fps_overlay = FPS_OVERLAY.instantiate()
	get_tree().root.add_child.call_deferred(_fps_overlay)
	_fps_overlay.visible = show_fps


func controls_scale() -> float:
	var scales: Dictionary = Config.get_value("ui", "controls_scales", {})
	return float(scales.get(controls_size, 1.0))


func set_language(locale: String) -> void:
	language = locale
	TranslationServer.set_locale(locale)
	save()


func set_show_fps(on: bool) -> void:
	show_fps = on
	_fps_overlay.visible = on
	save()


func set_controls_size(size_key: String) -> void:
	controls_size = size_key
	save()


func set_sound_on(on: bool) -> void:
	sound_on = on
	save()


func set_camera_view(view: String) -> void:
	camera_view = view
	save()


func set_pitch_size(size_key: String) -> void:
	pitch_size = size_key
	save()


func set_court(court_id: String) -> void:
	court = court_id
	save()


func set_real_bodies(on: bool) -> void:
	real_bodies = on
	save()


func set_music_on(on: bool) -> void:
	music_on = on
	Sfx.refresh_music()
	save()


func set_commentary_on(on: bool) -> void:
	commentary_on = on
	save()


func set_shadows_on(on: bool) -> void:
	shadows_on = on
	save()


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("display", "language", language)
	file.set_value("display", "show_fps", show_fps)
	file.set_value("controls", "size", controls_size)
	file.set_value("audio", "sound_on", sound_on)
	file.set_value("audio", "music_on", music_on)
	file.set_value("audio", "commentary_on", commentary_on)
	file.set_value("display", "camera", camera_view)
	file.set_value("display", "shadows", shadows_on)
	file.set_value("match", "pitch_size", pitch_size)
	file.set_value("match", "real_bodies", real_bodies)
	file.set_value("match", "court", court)
	file.save(SAVE_PATH)


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) != OK:
		return
	language = str(file.get_value("display", "language", ""))
	show_fps = bool(file.get_value("display", "show_fps", false))
	controls_size = str(file.get_value("controls", "size", "normal"))
	sound_on = bool(file.get_value("audio", "sound_on", true))
	music_on = bool(file.get_value("audio", "music_on", true))
	commentary_on = bool(file.get_value("audio", "commentary_on", true))
	shadows_on = bool(file.get_value("display", "shadows", true))
	camera_view = str(file.get_value("display", "camera", camera_view))
	real_bodies = bool(file.get_value("match", "real_bodies", real_bodies))
	var saved_court := str(file.get_value("match", "court", ""))
	if (Config.get_value("match", "courts", []) as Array).has(saved_court):
		court = saved_court
	var saved_size := str(file.get_value("match", "pitch_size", pitch_size))
	if (Config.get_value("match", "pitch_sizes", {}) as Dictionary).has(saved_size):
		pitch_size = saved_size
