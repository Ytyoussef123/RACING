class_name CrewBadge
extends Control
## A crew's badge (CrewCrest) as a control, for the menus.

var _mark := ""
var _color := Color.WHITE


func _init(team: TeamData = null, side: float = 92.0) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(side, side)
	size_flags_vertical = SIZE_SHRINK_CENTER
	if team != null:
		show_team(team)


func show_team(team: TeamData) -> void:
	_mark = team.crest
	_color = team.color("kit", Color.WHITE)
	queue_redraw()


func _draw() -> void:
	if not _mark.is_empty():
		CrewCrest.paint(self, _mark, size * 0.5, minf(size.x, size.y) * 0.42, _color)


## Badge, name and team rating in a glass pill.
static func pill(team: TeamData) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "PillPanel"
	panel.size_flags_vertical = SIZE_SHRINK_CENTER
	panel.custom_minimum_size.y = UiBuild.ROUND_SIZE
	var row := UiBuild.hbox(16)
	panel.add_child(row)
	row.add_child(CrewBadge.new(team, 88.0))
	row.add_child(UiBuild.plain(team.name.to_upper(), "button"))
	row.add_child(UiBuild.plain(str(TeamCard.team_rating(team)), "button", "accent_3"))
	row.add_child(Control.new())
	return panel
