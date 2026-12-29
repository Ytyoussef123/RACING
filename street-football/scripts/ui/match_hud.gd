class_name MatchHud
extends Control
## Match overlay: score card (ScoreCard, top-left), big messages (GOAL!, OUT, FULL TIME), power bar
## (shot, or a held pass, through pass or clearance) with its red end (player.json kick_red_zone),
## name tag with stamina above the human's player, court name at the start, formation and pause buttons
## (top-right). The top corners stay clear of the phone's camera hole.

signal pause_pressed
signal formation_pressed

@onready var _message: Label = $Message
@onready var _court_name: Label = $CourtName
@onready var _score_card: ScoreCard = $ScoreCard
@onready var _tag: Control = $PlayerTag
@onready var _tag_name: Label = $PlayerTag/Name
@onready var _energy_back: ColorRect = $PlayerTag/Energy/Back
@onready var _energy_fill: ColorRect = $PlayerTag/Energy/Back/Fill
@onready var _power_bar: Control = $PowerBar
@onready var _power_fill: ColorRect = $PowerBar/Fill
@onready var _menu_button: HudButton = $MenuButton
@onready var _formation_button: HudButton = $FormationButton

## Red end of the power bar (too much power), and the fill color below it.
var _red_zone: ColorRect
var _fill_color: Color
var _notice_tween: Tween


func _ready() -> void:
	_menu_button.pressed.connect(func() -> void: pause_pressed.emit())
	_formation_button.pressed.connect(func() -> void: formation_pressed.emit())
	_menu_button.accessibility_name = tr("BTN_PAUSE")
	resized.connect(_place_corners)
	_place_corners()
	hide_message()
	_power_bar.visible = false
	_fill_color = _power_fill.color
	_red_zone = ColorRect.new()
	_red_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_red_zone.color = UiTheme.color("power_red_zone")
	_power_bar.add_child(_red_zone)
	# Drawn above the background and under the fill.
	_power_bar.move_child(_red_zone, _power_fill.get_index())


## Score card on the left, pause and formation on the right, inside the screen's safe area.
func _place_corners() -> void:
	var margin := HudDraw.num("side_margin", 56.0)
	var top := HudDraw.num("top_margin", 24.0)
	var left := margin
	var right := margin
	var window := Vector2(DisplayServer.window_get_size())
	if OS.has_feature("mobile") and window.x > 0.0:
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var to_ui := size.x / window.x
		var gap := HudDraw.num("camera_hole_gap", 12.0)
		left = maxf(margin, safe.position.x * to_ui + gap)
		right = maxf(margin, (window.x - safe.end.x) * to_ui + gap)
	_score_card.position = Vector2(left, top)
	_menu_button.position = Vector2(size.x - right - _menu_button.size.x + HudDraw.num("pause_overhang", 18.0), 0.0)
	_formation_button.position = Vector2(_menu_button.position.x - _formation_button.size.x, 0.0)


## The buttons at the top: a tap on them is for them alone.
func corner_buttons() -> Array[Control]:
	return [_menu_button, _formation_button]


## Shows an already translated text in big letters.
func show_message(text: String) -> void:
	_message.text = text
	_message.visible = true
	# Pop: the text starts big and settles (look only).
	_message.pivot_offset = _message.size * 0.5
	_message.scale = Vector2.ONE * float(Config.get_value("animation", "message_pop_scale", 1.6))
	var tween := create_tween()
	tween.tween_property(_message, "scale", Vector2.ONE, float(Config.get_value("animation", "message_pop_seconds", 0.35))) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Short text near a player that fades out (skill move names).
func show_callout(text: String, screen_position: Vector2) -> void:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", 40)
	label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.1))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 12)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(label)
	label.position = screen_position - Vector2(label.size.x * 0.5, 0.0)
	var tween := create_tween()
	tween.tween_property(label, "position:y", label.position.y - 60.0, 0.9)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.9)
	tween.tween_callback(label.queue_free)


func hide_message() -> void:
	_message.visible = false


## Shown when the match starts, then it fades out.
func set_court_name(key: String) -> void:
	show_notice(tr(key))


## An already translated text at the top of the screen, for a few seconds.
func show_notice(text: String) -> void:
	if _notice_tween != null:
		_notice_tween.kill()
	_court_name.text = text
	_court_name.modulate.a = 1.0
	_court_name.show()
	var tween := create_tween()
	_notice_tween = tween
	tween.tween_interval(HudDraw.num("court_name_seconds", 3.0))
	tween.tween_property(_court_name, "modulate:a", 0.0, HudDraw.num("court_name_fade_seconds", 0.6))
	tween.tween_callback(_court_name.hide)


## side 0 = home, 1 = away.
func set_crew(side: int, short_name: String, crest: String, color: Color) -> void:
	_score_card.set_crew(side, short_name, crest, color)


func set_score(home: int, away: int) -> void:
	_score_card.set_score(home, away)


func set_clock(text: String) -> void:
	_score_card.set_clock(text)


func set_formation_name(formation_name: String) -> void:
	_formation_button.formation = formation_name


## charge 0..1; screen_position is the bottom of the name tag: the bar sits on top of the tag, clear of the name.
func update_power(charge: float, shown: bool, screen_position: Vector2) -> void:
	_power_bar.visible = shown
	if not shown:
		return
	_power_bar.position = screen_position - Vector2(_power_bar.size.x * 0.5, _tag.size.y + _power_bar.size.y + HudDraw.num("power_bar_gap", 4.0))
	var red_start := float(Config.get_value("player", "kick_red_zone", 0.85))
	_red_zone.position = Vector2(_power_bar.size.x * red_start, 0.0)
	_red_zone.size = Vector2(_power_bar.size.x * (1.0 - red_start), _power_bar.size.y)
	var fill := clampf(charge, 0.0, 1.0)
	_power_fill.size = Vector2(_power_bar.size.x * fill, _power_bar.size.y)
	_power_fill.color = UiTheme.color("power_fill_red") if fill > red_start else _fill_color


## Name tag above the human's player; energy 0..1 drawn as a bar (green, then orange, then red).
func update_player_tag(text: String, energy: float, shown: bool, screen_position: Vector2) -> void:
	_tag.visible = shown and not text.is_empty()
	if not _tag.visible:
		return
	_tag_name.text = text
	_tag.position = screen_position - Vector2(_tag.size.x * 0.5, _tag.size.y)
	var e := clampf(energy, 0.0, 1.0)
	_energy_fill.size = Vector2(_energy_back.size.x * e, _energy_back.size.y)
	_energy_fill.color = Color(0.4, 1.0, 0.55) if e > 0.5 else (Color(1.0, 0.7, 0.2) if e > 0.25 else Color(1.0, 0.3, 0.25))
