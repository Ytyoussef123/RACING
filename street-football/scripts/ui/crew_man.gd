class_name CrewMan
extends RefCounted
## One of the five on the My Team court: who he is, his place, and where he is drawn now.

var id := ""
var name := ""
var number := 0
## His place in the formation, and what he is worth: at his best, and there.
var role := ""
var best := 0
var here := 0
## True in a position that is his.
var natural := true
var figure: Texture2D
## His place on the screen: feet, middle of his picture, height, distance (z of the court).
var feet := Vector2.ZERO
var middle := Vector2.ZERO
var tall := 0.0
var z := 0.0
## Name plate; `plate_name` = width of the name.
var plate := Rect2()
var plate_name := 0.0
## A man on his way to his place: where he left from, and how far he is (1 = there).
var from := Vector2.ZERO
var way := 1.0
## Drawn now.
var now_feet := Vector2.ZERO
var now_tall := 0.0
var now_soles := 0.5


static func make(player_id: String, shirt: int, place: Dictionary, camera: PitchCamera) -> CrewMan:
	var man := CrewMan.new()
	var profile: PlayerProfile = Roster.player(player_id)
	man.id = player_id
	man.name = profile.short_name
	man.number = shirt
	man.role = str(place.get("role", "MID"))
	man.best = Ratings.best_overall(profile)
	man.here = Ratings.overall(profile, man.role)
	man.natural = profile.positions.has(man.role)
	man.figure = PlayerPictures.figure(player_id)
	var spot := camera.spot(float(place.get("x", 0.5)), float(place.get("z", 0.0)))
	man.z = spot.z
	man.feet = _flat(camera.on_picture(spot))
	man.middle = _flat(camera.middle_of(spot))
	man.tall = camera.tall_of(spot)
	man.stand(camera)
	return man


## Works out where he is drawn, on his way or at his place.
func stand(camera: PitchCamera) -> void:
	now_feet = feet
	now_tall = tall
	now_soles = 0.5 + (feet.y - middle.y) / tall
	if way < 1.0:
		var k := 1.0 - pow(1.0 - way, 3.0)
		now_feet = from.lerp(feet, k)
		now_tall = camera.tall_at(now_feet.y) * (1.08 - 0.08 * k)
		now_soles = camera.soles_at(now_feet.y)


## His body on the screen, without the empty sides of the picture.
func body() -> Rect2:
	return Rect2(middle.x - tall * 0.19, middle.y - tall * 0.46, tall * 0.38, tall * 0.95)


## Where a finger touches him.
func touch_box() -> Rect2:
	var top := middle.y - tall * 0.48
	return Rect2(feet.x - tall * 0.25, top, tall * 0.5, feet.y + 20.0 - top)


func card_box() -> Rect2:
	return Rect2(middle - MiniCard.SIZE * 0.5, MiniCard.SIZE)


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.y)
