class_name FormationPreview
extends Control
## The court at night with a crew standing in its formation (SlotAssigner): each player's picture
## with his number, name and rating. Own goal on the left, attacking to the right. The players are
## placed with the camera that took the picture (ui.json -> formation_view).

const PITCH: Texture2D = preload("res://assets/art/ui/night_pitch.webp")
const COURT_ID := "cage_concrete"
## The figures' pictures show this many meters from top to bottom, around this height.
const FIGURE_METERS := 2.08
const FIGURE_MIDDLE := 0.94
const TAG_HEIGHT := 60.0

## Per player: spot on the court, picture, number, name, rating, color of the number.
var _men: Array[Dictionary] = []
var _view: Dictionary = {}


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_view = Config.get_value("ui", "formation_view", {})
	resized.connect(queue_redraw)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func show_formation(team: TeamData, formation: FormationData) -> void:
	var court := CourtData.load_court(COURT_ID)
	var profiles: Array[PlayerProfile] = []
	var numbers: Array[int] = []
	for entry in team.players:
		profiles.append(Roster.player(str(entry.get("id", ""))))
		numbers.append(int(entry.get("number", 0)))
	_men.clear()
	var order := SlotAssigner.assign(profiles, formation)
	for slot in range(order.size()):
		var place := formation.slot(slot)
		var profile := profiles[order[slot]]
		_men.append({
			"spot": Vector3((float(place.get("x", 0.5)) - 0.5) * court.length * _num("spread_x", 0.92), 0.0,
				float(place.get("z", 0.0)) * court.width * 0.5 * _num("spread_z", 0.95) + _num("shift_z", 1.0)),
			"picture": PlayerPictures.figure(profile.id), "number": numbers[order[slot]], "name": profile.short_name,
			"rating": Ratings.best_overall(profile),
		})
	# The far players first, so the near ones stand in front.
	_men.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["spot"] as Vector3).z < (b["spot"] as Vector3).z)
	queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	var picture := UiDraw.cover(PITCH, box)
	draw_texture_rect(PITCH, picture, false)
	var dark := UiTheme.color("background")
	UiDraw.fade(self, box, 0.0, [[0.0, Color(dark, 0.85)], [0.26, Color(dark, 0.0)], [0.68, Color(dark, 0.0)], [0.97, Color(dark, 0.95)], [1.0, Color(dark, 0.95)]])
	for man in _men:
		_draw_man(man, picture)
	for man in _men:
		_draw_tag(man, picture)


func _draw_man(man: Dictionary, picture: Rect2) -> void:
	var texture: Texture2D = man["picture"]
	if texture == null:
		return
	var spot: Vector3 = man["spot"]
	var scale_up := _num("figure_scale", 2.8)
	var middle := _on_picture(spot + Vector3.UP * FIGURE_MIDDLE * scale_up, picture)
	var tall := FIGURE_METERS * scale_up * middle.z
	var feet := _on_picture(spot, picture)
	draw_set_transform(Vector2(feet.x, feet.y), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, tall * 0.17, Color(0.0, 0.0, 0.05, 0.45), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	var drawn := Vector2(tall * texture.get_width() / texture.get_height(), tall)
	draw_texture_rect(texture, Rect2(Vector2(middle.x, middle.y) - drawn * 0.5, drawn), false)


func _draw_tag(man: Dictionary, picture: Rect2) -> void:
	var feet := _on_picture(man["spot"], picture)
	var letters := UiTheme.font_size("small")
	var name_width := UiTheme.FONT.get_string_size(str(man["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var width := name_width + 140.0
	var tag := Rect2(clampf(feet.x - width * 0.5, 16.0, maxf(16.0, size.x - width - 16.0)), feet.y + 22.0, width, TAG_HEIGHT)
	var middle := tag.get_center().y
	HudDraw.box(self, tag, Color(UiTheme.color("tile_shade"), 0.93), TAG_HEIGHT * 0.5)
	HudDraw.disc(self, Vector2(tag.position.x + 31.0, middle), 23.0, UiTheme.color("accent"))
	HudDraw.text(self, UiTheme.FONT, str(man["number"]), Vector2(tag.position.x + 31.0, middle), 34, UiTheme.color("text"), 34.0)
	UiDraw.text_left(self, UiTheme.FONT, str(man["name"]), Vector2(tag.position.x + 66.0, middle), letters, UiTheme.color("text"))
	UiDraw.text_left(self, UiTheme.FONT_STRONG, str(man["rating"]), Vector2(tag.position.x + 80.0 + name_width, middle), letters, UiTheme.color("accent_3"))


## A point of the court on the drawn picture: x, y, and z = pixels per meter there.
func _on_picture(point: Vector3, picture: Rect2) -> Vector3:
	var from := _vector("from", Vector3(-1.0, 17.0, 27.0))
	var eye := Transform3D(Basis.IDENTITY, from).looking_at(_vector("to", Vector3(-1.0, 0.0, 1.2)), Vector3.UP)
	var seen := eye.affine_inverse() * point
	var zoom := picture.size.y * 0.5 / tan(deg_to_rad(_num("fov", 44.2)) * 0.5)
	var per_meter := zoom / maxf(0.1, -seen.z)
	var center := picture.get_center()
	return Vector3(center.x + seen.x * per_meter, center.y - seen.y * per_meter, per_meter)


func _num(key: String, fallback: float) -> float:
	return float(_view.get(key, fallback))


func _vector(key: String, fallback: Vector3) -> Vector3:
	var values: Array = _view.get(key, [])
	return Vector3(float(values[0]), float(values[1]), float(values[2])) if values.size() == 3 else fallback
