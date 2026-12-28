class_name BenchPanel
extends Control
## The other signed players, on the right of the My Team court: two cards side by side, and free places that
## open the shop. It scrolls up and down; CrewBoard gives it the finger.

const GAP := 16.0
## Room around the cards for their frames.
const EDGE := Vector2(30.0, 8.0)
## Places shown when the bench is short.
const PLACES := 6

var ids: Array[String] = []
var _cards: Dictionary = {}
var _cells: Array[Rect2] = []
var _list := Control.new()
## Dark at the bottom while there is more to see.
var _more := Control.new()
var _scroll := 0.0
## Card on its way or in the hand: its place shows as empty.
var _away := ""
var _card_width := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	_list.mouse_filter = MOUSE_FILTER_IGNORE
	_more.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_list)
	add_child(_more)
	_list.draw.connect(_paint_places)
	_more.draw.connect(func() -> void:
		var dark := UiTheme.color("background")
		UiDraw.fade(_more, Rect2(EDGE.x - 6.0, size.y - 96.0, size.x - EDGE.x * 2.0 + 12.0, 96.0), 0.0, [[0.0, Color(dark, 0.0)], [1.0, Color(dark, 0.9)]]))


## room: the part of the screen for the cards.
func show_players(player_ids: Array[String], room: Rect2) -> void:
	ids = player_ids
	position = room.position - EDGE
	size = room.size + EDGE * 2.0
	_card_width = (room.size.x - GAP) * 0.5 - 4.0
	var old := _cards.values()
	_cards.clear()
	_cells.clear()
	var for_sale := Roster.free_agent_ids().any(func(id: String) -> bool: return not SaveGame.owned.has(id))
	var count := ids.size() + (maxi(1, PLACES - ids.size()) if for_sale else 0)
	var card_size := MiniCard.SIZE * _card_width / MiniCard.SIZE.x
	for i in range(count):
		var at := EDGE + Vector2((i % 2) * (card_size.x + GAP), floori(i / 2.0) * (card_size.y + GAP))
		_cells.append(Rect2(at, card_size))
		if i < ids.size():
			var card := MiniCard.new(ids[i], "", _card_width)
			card.position = at
			_list.add_child(card)
			_cards[ids[i]] = card
	for card: MiniCard in old:
		card.free()
	scroll_by(0.0)
	_list.queue_redraw()


func scroll_by(pixels: float) -> void:
	_scroll = clampf(_scroll + pixels, 0.0, scroll_room())
	_list.position.y = -_scroll
	_more.visible = _scroll < scroll_room() - 4.0


## How far the list can go up; 0 when everything is seen.
func scroll_room() -> float:
	return maxf(0.0, _cells[-1].end.y + EDGE.y - size.y) if not _cells.is_empty() else 0.0


func has_player(id: String) -> bool:
	return _cards.has(id)


func card_of(id: String) -> MiniCard:
	return _cards.get(id)


## His card's place on the screen.
func box_of(id: String) -> Rect2:
	var cell := _cells[ids.find(id)]
	cell.position += position + _list.position
	return cell


## What is under the finger: a player's id, "shop" for a free place, or "".
func at_point(point: Vector2) -> String:
	if not Rect2(position, size).has_point(point):
		return ""
	for i in range(_cells.size()):
		if _cells[i].has_point(point - position - _list.position):
			return ids[i] if i < ids.size() else "shop"
	return ""


## Marks on the cards: the chosen one, those who can be chosen next, the one under the finger.
func mark(chosen: String, target: String) -> void:
	for id: String in _cards:
		(_cards[id] as MiniCard).mark = MiniCard.Mark.TARGET if id == target else (MiniCard.Mark.CHOSEN if id == chosen else MiniCard.Mark.NONE)


func hide_card(id: String) -> void:
	_away = id
	for other: String in _cards:
		(_cards[other] as MiniCard).visible = other != id
	_list.queue_redraw()


func _paint_places() -> void:
	for i in range(_cells.size()):
		if i >= ids.size():
			paint_hole(_list, _cells[i], "", 0.4)
			var middle := _cells[i].get_center()
			HudDraw.text(_list, UiTheme.font_strong, "+", middle - Vector2(0.0, _cells[i].size.y * 0.1), 84, UiTheme.color("accent_3"))
			HudDraw.text(_list, UiTheme.font, tr("SQUAD_SHOP"), middle + Vector2(0.0, _cells[i].size.y * 0.26), 34, UiTheme.color("text_dim"), _cells[i].size.x - 20.0)
		elif ids[i] == _away:
			paint_hole(_list, _cells[i], UiBuild.position_name(str((Roster.player(_away) as PlayerProfile).positions[0])))


## An empty place: a dashed frame, with the position of the one who left it.
static func paint_hole(ci: CanvasItem, box: Rect2, label: String, strength: float = 0.9) -> void:
	var inside := box.grow(-2.0)
	HudDraw.box(ci, inside, Color(UiTheme.color("tile_shade"), 0.5), 24.0)
	var outline := UiDraw.rounded(inside, 24.0)
	outline.append(outline[0])
	var ink := Color(UiTheme.color("accent_3"), strength)
	for i in range(outline.size() - 1):
		var length := outline[i].distance_to(outline[i + 1])
		if length < 20.0:
			if i % 2 == 0:
				ci.draw_line(outline[i], outline[i + 1], ink, 4.0, true)
		else:
			ci.draw_dashed_line(outline[i], outline[i + 1], ink, 4.0, 13.0, true, true)
	if not label.is_empty():
		HudDraw.text(ci, UiTheme.font_strong, label, box.get_center(), 48, UiTheme.color("accent_3"))
