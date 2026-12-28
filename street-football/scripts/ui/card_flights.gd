class_name CardFlights
extends Control
## Cards on their way to another place, above everything else of the My Team page. The card at the place they
## go to stays hidden until they land.

var _trips: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## home: the hidden card. feet: the middle of the bottom edge where the trip starts. place: where it ends.
func send(home: MiniCard, role: String, feet: Vector2, place: Rect2) -> void:
	var card := MiniCard.new(home.player_id, role, place.size.x)
	var from := feet - Vector2(place.size.x * 0.5, place.size.y)
	card.position = from
	add_child(card)
	home.hide()
	_trips.append({"card": card, "home": home, "from": from, "to": place.position, "way": 0.0})


## part: how much of the way since the last picture. False when nobody is flying.
func advance(part: float) -> bool:
	for trip in _trips.duplicate():
		trip["way"] = minf(1.0, float(trip["way"]) + part)
		(trip["card"] as MiniCard).position = (trip["from"] as Vector2).lerp(trip["to"], 1.0 - pow(1.0 - float(trip["way"]), 3.0))
		if float(trip["way"]) >= 1.0:
			_land(trip)
	return not _trips.is_empty()


func land_all() -> void:
	for trip in _trips.duplicate():
		_land(trip)


func _land(trip: Dictionary) -> void:
	_trips.erase(trip)
	if is_instance_valid(trip["home"]):
		(trip["home"] as MiniCard).show()
	(trip["card"] as MiniCard).free()
