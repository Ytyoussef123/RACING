class_name MenuScreen
extends Control
## Base for menu screens: the night court behind, a top bar (back button, title, what the screen
## adds on the right), a content area and a footer bar. The Android back button calls go_back().

var top_bar: HBoxContainer
var content: VBoxContainer
var footer: HBoxContainer
var coins_pill: CoinsPill


## behind: the background (the night court if none). A title "" makes a screen without back button.
func build_frame(title_key: String, behind: Control = null) -> void:
	Sfx.want_music(true)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(behind if behind != null else ScreenBackground.new())
	var margin := MarginContainer.new()
	margin.mouse_filter = MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var mx := int(Config.get_value("ui", "screen_margin_x", 104))
	var my := int(Config.get_value("ui", "screen_margin_y", 40))
	margin.add_theme_constant_override("margin_left", mx)
	margin.add_theme_constant_override("margin_right", mx)
	margin.add_theme_constant_override("margin_top", my)
	margin.add_theme_constant_override("margin_bottom", my)
	add_child(margin)
	var column := UiBuild.vbox(28)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	margin.add_child(column)
	top_bar = UiBuild.hbox(24)
	top_bar.mouse_filter = MOUSE_FILTER_IGNORE
	top_bar.custom_minimum_size.y = UiBuild.ROUND_SIZE
	column.add_child(top_bar)
	if not title_key.is_empty():
		var back := UiBuild.round_button("back", go_back)
		back.name = "BTN_BACK"
		top_bar.add_child(back)
		top_bar.add_child(UiBuild.label(title_key, "heading"))
	top_bar.add_child(UiBuild.spacer())
	content = UiBuild.vbox(24)
	content.mouse_filter = MOUSE_FILTER_IGNORE
	content.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(content)
	footer = UiBuild.hbox(24)
	footer.mouse_filter = MOUSE_FILTER_IGNORE
	footer.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(footer)


## The player's coins, on the right of the top bar.
func add_coins() -> void:
	coins_pill = CoinsPill.new()
	top_bar.add_child(coins_pill)


func add_footer_button(text_key: String, on_press: Callable, accent: bool = false) -> Button:
	var b := UiBuild.button(text_key, "AccentButton" if accent else "", 280.0)
	b.pressed.connect(on_press)
	footer.add_child(b)
	return b


## Back button / Android back. Override in screens.
func go_back() -> void:
	pass


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()
