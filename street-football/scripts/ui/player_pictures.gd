class_name PlayerPictures
extends RefCounted
## Pictures of the players for the menus (assets/art/ui, made by tests/menu_pictures.gd): the bust
## for the tiles, the standing figure for the formation page and, for some, a large hero picture.

const FOLDER := "res://assets/art/ui/"


static func bust(player_id: String) -> Texture2D:
	return _load("busts", player_id)


static func figure(player_id: String) -> Texture2D:
	return _load("figures", player_id)


static func has_hero(player_id: String) -> bool:
	return ResourceLoader.exists(_path("heroes", player_id))


## The large picture, or the bust for the players who have none.
static func hero(player_id: String) -> Texture2D:
	return _load("heroes", player_id) if has_hero(player_id) else bust(player_id)


static func court(court_id: String) -> Texture2D:
	return _load("courts", court_id)


## Who stands on the home page: the best starter with a large picture, or the best starter.
static func face_of(team: TeamData) -> String:
	var best := ""
	var best_score := -1
	for entry in team.players:
		var id := str(entry.get("id", ""))
		var profile: PlayerProfile = Roster.player(id)
		if profile == null:
			continue
		var score := Ratings.best_overall(profile) + (1000 if has_hero(id) else 0) - (100 if profile.is_keeper() else 0)
		if score > best_score:
			best_score = score
			best = id
	return best


static func _path(kind: String, id: String) -> String:
	return "%s%s/%s.webp" % [FOLDER, kind, id]


static func _load(kind: String, id: String) -> Texture2D:
	var path := _path(kind, id)
	return load(path) if ResourceLoader.exists(path) else null
