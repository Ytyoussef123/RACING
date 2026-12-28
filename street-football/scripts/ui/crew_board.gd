class_name CrewBoard
extends Control
## The My Team court: the five standing at their places on the court seen from the side, the other players on
## the right. turn() changes each man into his card at the same place, and back. A touch chooses a player;
## a move or a short hold picks him up, his whole body follows the finger, and he changes places with the
## one he is dropped on (dropped elsewhere, he goes back). It only shows and asks: the page that owns it
## answers the signals and calls show_crew() again.

## A player was touched ("" = nobody).
signal touched(player_id: String)
## `a` was dropped on `b`.
signal dropped(a: String, b: String)
signal shop_pressed

const SLIDE_SECONDS := 0.34
## A player dropped this near another one takes his place.
const DROP_REACH := 185.0
const PLATE_ROOM := 20.0

## True: the standing men; false: their cards.
var standing := true
## Off for the street crews: their places are not the person's to choose.
var can_change := true
var hand := CarriedPlayer.new()

var _camera := PitchCamera.new()
var _backdrop := PitchBackdrop.new()
var _men := CrewMen.new()
var _cards := Control.new()
var _bench := BenchPanel.new()
var _flights := CardFlights.new()
var _bench_room := Rect2()
var _top_bar := Rect2()
var _chosen := ""
var _turning := 1.0
var _touch := BoardTouch.new()
var _target := ""
## {id: point} where he was let go: he slides to his new place from there.
var _dropped_at: Dictionary = {}


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	_cards.mouse_filter = MOUSE_FILTER_IGNORE
	_touch.find = _under
	_touch.can_carry = func(id: String) -> bool: return can_change and not id.is_empty() and id != "shop"
	_touch.can_scroll = func(at: Vector2) -> bool: return bench_scrolls() and _on_bench(at)
	_touch.tapped.connect(_on_tapped)
	_touch.lifted.connect(_pick_up)
	_touch.carried.connect(_carry)
	_touch.scrolled.connect(_bench.scroll_by)
	_touch.let_go.connect(_let_go)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for layer: Control in [_backdrop, _men, _cards, _bench, _flights]:
		add_child(layer)
	for layer: Control in [_backdrop, _men]:
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	set_process(false)


## bench_room: the part of the screen for the other players (no size = none). top_bar: what the page
## writes at the top, where no plate may go.
func arrange(bench_room: Rect2, top_bar: Rect2) -> void:
	_bench_room = bench_room
	_top_bar = top_bar
	var panel_left := bench_room.position.x if bench_room.has_area() else INF
	_camera.fit(size, panel_left, PitchBackdrop.PITCH)
	_backdrop.show_court(_camera.picture, panel_left)


## five: [{"id", "number"}] in the order of the formation's places. others: the bench.
## Everybody who changes place slides there from where he was.
func show_crew(five: Array, formation: FormationData, others: Array[String], chosen: String) -> void:
	_flights.land_all()
	var was := _where()
	_chosen = chosen
	# The old ones stay until the new ones are there, so that no picture is read from the phone again.
	var old_men := _men.men
	var old_cards := _cards.get_children()
	_men.men = []
	for slot in range(mini(five.size(), formation.slots.size())):
		_men.men.append(CrewMan.make(str(five[slot]["id"]), int(five[slot]["number"]), formation.slot(slot), _camera))
	_men.men.sort_custom(func(a: CrewMan, b: CrewMan) -> bool: return a.z < b.z)
	var right := _bench_room.position.x - 10.0 if _bench_room.has_area() else size.x - PLATE_ROOM
	PlatePlaces.place(_men.men, Rect2(PLATE_ROOM, 0.0, right - PLATE_ROOM, size.y), _top_bar)
	for man in _men.men:
		var card := MiniCard.new(man.id, man.role)
		card.position = man.card_box().position
		_cards.add_child(card)
	_bench.visible = _bench_room.has_area()
	if _bench.visible:
		_bench.show_players(others, _bench_room)
	old_men.clear()
	for card in old_cards:
		card.free()
	for id: String in was:
		_slide(id, was[id])
	_show_marks()
	_show_turn()


## The other look: each man becomes his card at the same place, or stands again.
func turn() -> void:
	_touch.stop()
	_end_slides()
	standing = not standing
	_turning = 0.0
	_show_turn()
	set_process(true)


func man_of(id: String) -> CrewMan:
	for man in _men.men:
		if man.id == id:
			return man
	return null


## The middle of a player on the screen, where a finger would touch him.
func point_of(id: String) -> Vector2:
	var man := man_of(id)
	if man != null:
		return man.middle
	return _bench.box_of(id).get_center() if _bench.has_player(id) else Vector2.ZERO


## Bigger than the panel: the others scroll.
func bench_scrolls() -> bool:
	return _bench.visible and _bench.scroll_room() > 0.0


func is_moving() -> bool:
	return _turning < 1.0 or _flights.get_child_count() > 0 or _men.men.any(func(man: CrewMan) -> bool: return man.way < 1.0)


# --- The finger ----------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if _touch.read(event):
		accept_event()
		set_process(true)


## A call, another app in front: the finger is lost.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_touch.stop()


func _on_tapped(on: String) -> void:
	if on == "shop":
		shop_pressed.emit()
	elif can_change:
		touched.emit(on)


func _on_bench(at: Vector2) -> bool:
	return _bench.visible and _bench_room.grow(20.0).has_point(at)


## The player under a point ("shop" for a free place, "" for nobody).
func _under(at: Vector2) -> String:
	if _bench.visible:
		var found := _bench.at_point(at)
		if not found.is_empty():
			return found
	for i in range(_men.men.size() - 1, -1, -1):
		var man := _men.men[i]
		if (standing and (man.touch_box().has_point(at) or man.plate.has_point(at))) or (not standing and man.card_box().has_point(at)):
			return man.id
	return ""


# --- Drag and drop -------------------------------------------------------------------------------

func _pick_up(id: String) -> void:
	_end_slides()
	Sfx.play("ui_click")
	var man := man_of(id)
	var from := man.feet if man != null else Vector2.ZERO
	if man == null or not standing:
		var box := man.card_box() if man != null else _bench.box_of(id)
		from = Vector2(box.get_center().x, box.end.y)
	hand.pick_up(id, man.role if man != null else "", from, not standing, _camera)
	if man == null:
		_bench.hide_card(id)
	hand.say_place(man.role if man != null else "", false)
	_carry(_touch.point)
	_show_marks()
	_show_turn()


func _carry(finger: Vector2) -> void:
	hand.move_to(finger)
	var next := _place_under(finger)
	if next == _target:
		return
	_target = next
	var there := man_of(next)
	var own := man_of(hand.id)
	hand.say_place(there.role if there != null else (own.role if own != null and next.is_empty() else ""), there == null and not next.is_empty())
	_show_marks()


## The player he would change places with: the one under the finger, or under his feet.
func _place_under(at: Vector2) -> String:
	if _on_bench(at) or (_bench.visible and at.x > _bench_room.position.x - 10.0):
		var found := _bench.at_point(at)
		# Two on the bench have nothing to exchange.
		return found if found != "shop" and not _bench.has_player(hand.id) else ""
	var nearest := ""
	var least := DROP_REACH
	for man in _men.men:
		var feet := at - Vector2(0.0, CarriedPlayer.ABOVE) - man.feet
		var gap := minf(Vector2(feet.x, feet.y * 1.2).length(), at.distance_to(man.middle))
		if gap < least:
			least = gap
			nearest = man.id
	return nearest if nearest != hand.id else ""


## The finger is gone: he changes places with the one under him, or goes back.
func _let_go(canceled: bool) -> void:
	var id := hand.id
	var onto := _target if not canceled else ""
	var feet := hand.at
	hand.put_down()
	_target = ""
	if onto.is_empty():
		_bench.hide_card("")
		_slide(id, feet)
	else:
		_dropped_at = {id: feet}
		dropped.emit(id, onto)
		_dropped_at = {}
	_show_marks()
	_show_turn()


# --- Movement ------------------------------------------------------------------------------------

## Where everybody's feet are now: {id: point}.
func _where() -> Dictionary:
	var out := {}
	for man in _men.men:
		var box := man.card_box()
		out[man.id] = man.now_feet if standing else Vector2(box.get_center().x, box.end.y)
	if _bench.visible:
		for id in _bench.ids:
			var box := _bench.box_of(id)
			out[id] = Vector2(box.get_center().x, box.end.y)
	out.merge(_dropped_at, true)
	return out


## Sends a player from `feet` to his place: a standing man walks over the court, a card flies.
func _slide(id: String, feet: Vector2) -> void:
	var man := man_of(id)
	if man != null and standing:
		if feet.distance_to(man.feet) < 1.0:
			return
		man.from = feet
		man.way = 0.0
		man.stand(_camera)
	elif man != null or _bench.has_player(id):
		var place := man.card_box() if man != null else _bench.box_of(id)
		if feet.distance_to(Vector2(place.get_center().x, place.end.y)) < 1.0:
			return
		_flights.send(_home_card(id), man.role if man != null else "", feet, place)
	set_process(true)


func _home_card(id: String) -> MiniCard:
	for card: MiniCard in _cards.get_children():
		if card.player_id == id:
			return card
	return _bench.card_of(id)


func _end_slides() -> void:
	for man in _men.men:
		man.way = 1.0
		man.stand(_camera)
	_flights.land_all()


func _process(delta: float) -> void:
	var busy := _touch.wait(delta)
	if _touch.is_carrying():
		busy = hand.rise(delta) or busy
	for man in _men.men:
		if man.way < 1.0:
			man.way = minf(1.0, man.way + delta / SLIDE_SECONDS)
			man.stand(_camera)
			_men.queue_redraw()
			busy = true
	busy = _flights.advance(delta / SLIDE_SECONDS) or busy
	if _turning < 1.0:
		_turning = minf(1.0, _turning + delta / SLIDE_SECONDS)
		_show_turn()
		busy = true
	set_process(busy)


# --- What is seen --------------------------------------------------------------------------------

func _show_marks() -> void:
	var chosen := _chosen if hand.id.is_empty() else ""
	_men.chosen = chosen
	_men.held = hand.id
	_men.target = _target
	_men.queue_redraw()
	for card: MiniCard in _cards.get_children():
		if card.player_id == _target:
			card.mark = MiniCard.Mark.TARGET
		elif card.player_id == chosen:
			card.mark = MiniCard.Mark.CHOSEN
		else:
			card.mark = MiniCard.Mark.ASKED if not chosen.is_empty() else MiniCard.Mark.NONE
	_bench.mark(chosen, _target)


## The turn from man to card: narrower until the middle, then the other one opens.
func _show_turn() -> void:
	var open := absf(cos(PI * _turning))
	var men_now := standing if _turning >= 0.5 else not standing
	_men.standing = men_now
	_men.wide = open
	_men.queue_redraw()
	_cards.visible = not men_now
	for card: MiniCard in _cards.get_children():
		card.scale.x = maxf(0.001, open)
		card.self_modulate.a = 0.0 if card.player_id == hand.id else 1.0
