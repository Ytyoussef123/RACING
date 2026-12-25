extends MenuScreen
## Main menu: quick match, my crew, shop, settings, and the coins. Android back quits the app here.


func _ready() -> void:
	build_frame("")
	title_label.visible = false
	var hero := UiBuild.vbox(4)
	hero.add_child(UiBuild.label("TITLE", "title", "text"))
	hero.add_child(UiBuild.label("MENU_TAGLINE", "body", "accent_2"))
	content.add_child(hero)
	var buttons := UiBuild.vbox(18)
	buttons.size_flags_horizontal = SIZE_SHRINK_BEGIN
	buttons.size_flags_vertical = SIZE_EXPAND_FILL
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu_button(buttons, "MENU_QUICK_MATCH", "team_select", true)
	_menu_button(buttons, "MENU_MY_CREW", "squad", false)
	_menu_button(buttons, "MENU_SHOP", "shop", false)
	_menu_button(buttons, "MENU_SETTINGS", "settings", false)
	content.add_child(buttons)
	footer.alignment = BoxContainer.ALIGNMENT_BEGIN
	_add_tag()
	_add_coins()
	var info := UiBuild.label(_device_info(), "small", "text_dim")
	info.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	footer.add_child(info)


func go_back() -> void:
	get_tree().quit()


func _add_coins() -> void:
	var coins := UiBuild.label(tr("COINS_FMT") % SaveGame.coins, "heading", "accent_2", HORIZONTAL_ALIGNMENT_RIGHT)
	coins.name = "Coins"
	coins.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	coins.anchor_left = 1.0
	coins.anchor_right = 1.0
	coins.offset_left = -700.0
	coins.offset_right = -72.0
	coins.offset_top = 40.0
	coins.offset_bottom = 120.0
	add_child(coins)


## Big tilted "5v5" on the right, like a spray-painted tag on a wall.
func _add_tag() -> void:
	var tag := Label.new()
	tag.text = "5v5"
	tag.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	tag.mouse_filter = MOUSE_FILTER_IGNORE
	tag.add_theme_font_size_override("font_size", 340)
	tag.add_theme_color_override("font_color", UiTheme.color("accent"))
	tag.add_theme_color_override("font_outline_color", UiTheme.color("background"))
	tag.add_theme_constant_override("outline_size", 40)
	tag.anchor_left = 0.58
	tag.anchor_top = 0.28
	tag.rotation_degrees = -9.0
	add_child(tag)


func _menu_button(parent: Container, text_key: String, screen_id: String, accent: bool) -> void:
	var b := UiBuild.button(text_key, "AccentButton" if accent else "", 680.0)
	b.pressed.connect(func() -> void: Screens.go(screen_id))
	parent.add_child(b)


func _device_info() -> String:
	var screen := DisplayServer.screen_get_size()
	return "%s  ·  %s" % ["v" + str(ProjectSettings.get_setting("application/config/version", "")), tr("DEVICE_INFO") % [screen.x, screen.y, OS.get_name(),
		Engine.get_version_info().get("string", "?")]]
