class_name PlayerCard
extends Control
## Full-screen page with one player's statistics: his picture, identity, and every attribute as a
## bar, grouped like eFootball. For a signed player it can also swap him and raise his level.

signal swap_pressed(player_id: String)
signal level_pressed(player_id: String)

const ATTACK := ["GROUP_ATTACK", ["finishing", "shot_power", "long_shots", "heading"]]
const CONTROL := ["GROUP_CONTROL", ["dribbling", "ball_control", "tight_possession"]]
const PASSING := ["GROUP_PASSING", ["low_pass", "lofted_pass", "vision"]]
const PHYSICAL := ["GROUP_PHYSICAL", ["speed", "acceleration", "stamina", "strength", "balance", "jump"]]
const DEFENSE := ["GROUP_DEFENSE", ["tackling", "interception", "marking", "aggression"]]
const KEEPING := ["GROUP_GOALKEEPING", ["gk_reflexes", "gk_diving", "gk_handling", "gk_positioning", "gk_kicking"]]
## Groups of each column.
const COLUMNS := [[ATTACK, CONTROL], [PHYSICAL], [PASSING, DEFENSE]]
const KEEPER_COLUMNS := [[KEEPING, CONTROL], [PHYSICAL], [PASSING, DEFENSE]]
const LEFT_PART := 0.355

var _hero: HeroView
var _head: HBoxContainer
var _groups: HBoxContainer
var _actions: HBoxContainer
var _coins: CoinsPill


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	add_child(ScreenBackground.new(0.35, 0.35))
	_hero = HeroView.new("", 0.98)
	_hero.anchor_right = LEFT_PART
	_hero.anchor_bottom = 1.0
	add_child(_hero)
	var margin_x := float(Config.get_value("ui", "screen_margin_x", 104))
	var margin_y := float(Config.get_value("ui", "screen_margin_y", 40))
	var back := UiBuild.round_button("back", hide)
	back.name = "BTN_CLOSE"
	back.position = Vector2(margin_x, margin_y)
	add_child(back)
	var column := UiBuild.vbox(24)
	column.anchor_left = LEFT_PART
	column.anchor_right = 1.0
	column.anchor_bottom = 1.0
	column.offset_top = margin_y
	column.offset_right = -margin_x
	column.offset_bottom = -margin_y
	add_child(column)
	_head = UiBuild.hbox(36)
	column.add_child(_head)
	var card := UiBuild.card()
	card.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(card)
	_groups = UiBuild.hbox(48)
	card.add_child(_groups)
	_actions = UiBuild.hbox(24)
	_actions.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(_actions)
	visible = false


## owned: one of your players, with the buttons to swap him and to raise his level.
func show_player(profile: PlayerProfile, number: int, owned: bool = false) -> void:
	for box: Node in [_head, _groups, _actions]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_hero.show_player(profile.id)
	_fill_head(profile, number)
	for groups: Array in (KEEPER_COLUMNS if profile.is_keeper() else COLUMNS):
		var column := UiBuild.vbox(22)
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		for group: Array in groups:
			column.add_child(_group(str(group[0]), group[1], profile))
		_groups.add_child(column)
	_actions.visible = owned
	if owned:
		_fill_actions(profile.id)
	visible = true


func _fill_head(profile: PlayerProfile, number: int) -> void:
	var rating := UiBuild.vbox(-30)
	rating.add_child(UiBuild.plain(str(Ratings.best_overall(profile)), "title", "accent_3", HORIZONTAL_ALIGNMENT_CENTER))
	var spot := UiBuild.plain(UiBuild.position_name(str(profile.positions[0])), "button", "text", HORIZONTAL_ALIGNMENT_CENTER)
	rating.add_child(spot)
	_head.add_child(rating)
	var words := UiBuild.vbox(-2)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	var title := UiBuild.plain(("%s   %d" % [profile.name, number] if number > 0 else profile.name).to_upper(), "heading")
	words.add_child(UiBuild.fit(title))
	for line in _info_lines(profile):
		var label := UiBuild.plain(line, "small", "text_dim")
		label.add_theme_font_size_override("font_size", UiTheme.font_size("small") - 4)
		words.add_child(UiBuild.fit(label))
	_head.add_child(words)
	_coins = CoinsPill.new()
	_coins.size_flags_vertical = SIZE_SHRINK_BEGIN
	_head.add_child(_coins)


func _info_lines(profile: PlayerProfile) -> Array[String]:
	var positions: Array[String] = []
	for pos in profile.positions:
		positions.append(UiBuild.position_name(str(pos)))
	var skills: Array[String] = []
	for skill in profile.special_skills:
		skills.append(tr("SKILL_" + str(skill).to_upper()))
	var foot := tr("CARD_FOOT_LEFT") if profile.preferred_foot == "left" else tr("CARD_FOOT_RIGHT")
	var style := tr("PLAYSTYLE_" + profile.playstyle.to_upper())
	if not skills.is_empty():
		style += " (%s)" % ", ".join(PackedStringArray(skills))
	return ["%s  ·  %s  ·  %s  ·  %s  ·  %s" % [profile.nationality, tr("CARD_AGE") % profile.age,
			tr("CARD_HEIGHT") % int(profile.height_cm), foot, " / ".join(PackedStringArray(positions))],
		"%s  ·  %s %d/4  ·  %s %d/5" % [style, tr("CARD_WEAK_FOOT"), profile.weak_foot, tr("CARD_SKILL_MOVES"), profile.skill_moves]]


func _fill_actions(player_id: String) -> void:
	var swap := UiBuild.button("BTN_SWAP")
	swap.pressed.connect(func() -> void:
		hide()
		swap_pressed.emit(player_id))
	_actions.add_child(swap)
	_actions.add_child(level_button(player_id, func() -> void: level_pressed.emit(player_id)))


## White button that raises a signed player's level, with its price; off at the maximum level or
## without enough coins.
static func level_button(player_id: String, on_press: Callable) -> Button:
	var cost := SaveGame.upgrade_cost(player_id)
	var b: Button
	if cost < 0:
		b = UiBuild.button("LABEL_MAX_LEVEL", "AccentButton")
		b.disabled = true
	else:
		b = UiBuild.price_button(TranslationServer.translate("BTN_LEVEL_UP") % (SaveGame.level_of(player_id) + 1), cost, "AccentButton")
		UiBuild.set_payable(b, SaveGame.coins >= cost)
	b.name = "Upgrade_" + player_id
	b.pressed.connect(on_press)
	return b


func _group(title_key: String, attributes: Array, profile: PlayerProfile) -> VBoxContainer:
	var box := UiBuild.vbox(1)
	var total := 0.0
	for attr in attributes:
		total += profile.attr(str(attr))
	var top := UiBuild.hbox(12)
	var title := UiBuild.label(title_key, "body")
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UiBuild.plain(str(roundi(total / attributes.size())), "body", "accent_3"))
	box.add_child(top)
	for attr in attributes:
		box.add_child(_attribute("ATTR_" + str(attr).to_upper(), profile.attr(str(attr))))
	return box


func _attribute(text_key: String, value: float) -> HBoxContainer:
	var row := UiBuild.hbox(16)
	var title := UiBuild.label(text_key, "small", "text_dim")
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.size_flags_stretch_ratio = 3.0
	row.add_child(UiBuild.fit(title))
	var bar := StatBar.new()
	bar.value = value
	row.add_child(bar)
	var number := UiBuild.plain(str(int(value)), "small", "text", HORIZONTAL_ALIGNMENT_RIGHT)
	number.custom_minimum_size.x = 44.0
	row.add_child(number)
	return row
