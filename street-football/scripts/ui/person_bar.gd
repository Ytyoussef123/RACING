class_name PersonBar
extends PanelContainer
## About the player chosen on the My Team page, in place of the formations: his name, his level or what he is
## worth out of his position, STATISTICS and the next level with its price.

signal stats_pressed
signal level_pressed(player_id: String)

const HEIGHT := 120.0
const LETTERS := 40


func _init() -> void:
	theme_type_variation = "PillPanel"
	custom_minimum_size.y = HEIGHT


## role: his place on the court, "" on the bench.
func show_player(profile: PlayerProfile, role: String) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var row := UiBuild.hbox(16)
	add_child(row)
	var edge := Control.new()
	edge.custom_minimum_size.x = 18.0
	row.add_child(edge)
	var words := UiBuild.vbox(-10)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(words)
	words.add_child(UiBuild.fit(UiBuild.plain(profile.short_name, "body")))
	var lost := not role.is_empty() and not profile.positions.has(role)
	var line := tr("SQUAD_PLACE_" + role) % Ratings.overall(profile, role) if lost else tr("SQUAD_LEVEL_HINT") % SaveGame.level_of(profile.id)
	var hint := UiBuild.plain(line, "small", "bad" if lost else "text_dim")
	hint.add_theme_font_size_override("font_size", 34)
	words.add_child(UiBuild.fit(hint))
	var stats := UiBuild.button("BTN_STATS")
	stats.name = "BTN_INFO"
	stats.add_theme_font_size_override("font_size", LETTERS)
	stats.pressed.connect(func() -> void: stats_pressed.emit())
	row.add_child(stats)
	var level := PlayerCard.level_button(profile.id, func() -> void: level_pressed.emit(profile.id))
	level.add_theme_font_size_override("font_size", LETTERS)
	level.custom_minimum_size.x *= 0.86
	for label in level.find_children("*", "Label", true, false):
		(label as Label).add_theme_font_size_override("font_size", LETTERS)
	row.add_child(level)
