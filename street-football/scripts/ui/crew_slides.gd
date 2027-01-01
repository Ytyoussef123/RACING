class_name CrewSlides
extends RefCounted
## The cards that slide from one place to the other on the crew's board (CrewBoard).

var _flights := CardFlights.new()


## Sends a player from `feet` to his place: a standing man walks over the court, a card flies.
func _slide(b: CrewBoard, id: String, feet: Vector2) -> void:
	var man := b.man_of(id)
	if man != null and b.standing:
		if feet.distance_to(man.feet) < 1.0:
			return
		man.from = feet
		man.way = 0.0
		man.stand(b._camera)
	elif man != null or b._bench.has_player(id):
		var place := man.card_box() if man != null else b._bench.box_of(id)
		if feet.distance_to(Vector2(place.get_center().x, place.end.y)) < 1.0:
			return
		_flights.send(_home_card(b, id), man.role if man != null else "", feet, place)
	b.set_process(true)


func _home_card(b: CrewBoard, id: String) -> MiniCard:
	for card: MiniCard in b._cards.get_children():
		if card.player_id == id:
			return card
	return b._bench.card_of(id)


func _end_slides(b: CrewBoard) -> void:
	for man in b._men.men:
		man.way = 1.0
		man.stand(b._camera)
	_flights.land_all()


## True while somebody is still on his way.
func _go_on(b: CrewBoard, delta: float) -> bool:
	var busy := false
	for man in b._men.men:
		if man.way < 1.0:
			man.way = minf(1.0, man.way + delta / CrewBoard.SLIDE_SECONDS)
			man.stand(b._camera)
			b._men.queue_redraw()
			busy = true
	return _flights.advance(delta / CrewBoard.SLIDE_SECONDS) or busy
