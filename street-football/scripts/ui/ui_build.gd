class_name UiBuild
extends RefCounted
## Small helpers to build menu layouts in code with the street theme (UiTheme autoload).
## Texts that are translation keys are translated automatically by Godot.


const ROUND_SIZE := 104.0
const COIN_SIZE := 48
const SEGMENT_HEIGHT := 88.0


static func label(text: String, size_key: String = "body", color_key: String = "text",
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", UiTheme.font_size(size_key))
	if size_key == "title" or size_key == "heading":
		l.add_theme_font_override("font", UiTheme.FONT_STRONG)
	l.add_theme_color_override("font_color", UiTheme.color(color_key))
	return l


static func button(text: String, variation: String = "", min_width: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variation
	b.custom_minimum_size = Vector2(min_width, float(Config.get_value("ui", "button_min_height", 104)))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: Sfx.play("ui_click"))
	return b


## Text that must not be translated (names, numbers).
static func plain(text: String, size_key: String = "body", color_key: String = "text",
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := label(text, size_key, color_key, align)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


## Makes the letters of a one-line label smaller when its box is too narrow (long French words).
static func fit(l: Label) -> Label:
	l.clip_text = true
	var wanted := l.get_theme_font_size("font_size")
	l.resized.connect(func() -> void:
		var width := l.get_theme_font("font").get_string_size(l.tr(l.text) if l.can_auto_translate() else l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, wanted).x
		l.add_theme_font_size_override("font_size", mini(wanted, maxi(1, floori(wanted * l.size.x / maxf(1.0, width + 2.0))))))
	return l


## A round glass button with a picture (assets/art/ui/icons).
static func round_button(icon_name: String, on_press: Callable) -> Button:
	var b := button("", "RoundButton")
	b.custom_minimum_size = Vector2(ROUND_SIZE, ROUND_SIZE)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.icon = icon(icon_name)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(on_press)
	return b


static func icon(icon_name: String) -> Texture2D:
	return load("res://assets/art/ui/icons/%s.svg" % icon_name)


## A button that shows a price: a text if there is one, a coin, the number.
static func price_button(text: String, price: int, variation: String, min_width: float = 0.0) -> Button:
	var b := button("", variation, min_width)
	var row := hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ink := "go_ink" if variation == "AccentButton" else "text"
	if not text.is_empty():
		row.add_child(_strong(text, ink))
	row.add_child(coin())
	row.add_child(_strong(str(price), ink))
	b.add_child(row)
	var letters := UiTheme.FONT_STRONG.get_string_size(text + str(price), HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.font_size("button")).x
	b.custom_minimum_size.x = maxf(min_width, letters + COIN_SIZE + (128.0 if text.is_empty() else 144.0))
	return b


static func _strong(text: String, ink: String) -> Label:
	var words := plain(text, "button", ink)
	words.add_theme_font_override("font", UiTheme.FONT_STRONG)
	return words


## Off when it cannot be paid: the texts fade too.
static func set_payable(b: Button, payable: bool) -> void:
	b.disabled = not payable
	(b.get_child(0) as Control).modulate.a = 1.0 if payable else 0.5


static func coin() -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = icon("coin")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(COIN_SIZE, COIN_SIZE)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


## Choices side by side in a glass pill, one selected. options: [[id, text], ...]; every button is
## named <prefix>_<id>. on_pick receives the id.
static func segments(prefix: String, options: Array, current: String, on_pick: Callable, translate: bool = true) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.theme_type_variation = "PillPanel"
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := hbox(0)
	pill.add_child(row)
	var group := ButtonGroup.new()
	for option: Array in options:
		var id := str(option[0])
		var b := button(str(option[1]), "SegmentButton")
		b.name = "%s_%s" % [prefix, id]
		b.custom_minimum_size.y = SEGMENT_HEIGHT
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = id == current
		if not translate:
			b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.pressed.connect(on_pick.bind(id))
		row.add_child(b)
	return pill


## A toggle chip; chips in the same group behave like radio buttons.
static func chip(text: String, group: ButtonGroup, min_width: float = 0.0) -> Button:
	var b := button(text, "ChipButton", min_width)
	b.toggle_mode = true
	b.button_group = group
	return b


static func vbox(separation: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	return box


static func hbox(separation: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	return box


static func card() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "CardPanel"
	return panel


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


## "GK" -> translated short position name.
static func position_name(position_id: String) -> String:
	return TranslationServer.translate("POS_" + position_id)
