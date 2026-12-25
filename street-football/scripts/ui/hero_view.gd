class_name HeroView
extends Control
## A player's large picture, standing on the bottom edge and centered in this control. It is never
## stretched and may be wider than the control.

## Height of the picture, as a part of the control's height.
var tall := 1.0

var _texture: Texture2D


func _init(player_id: String = "", height_part: float = 1.0) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	tall = height_part
	resized.connect(queue_redraw)
	if not player_id.is_empty():
		show_player(player_id)


func show_player(player_id: String) -> void:
	_texture = PlayerPictures.hero(player_id)
	queue_redraw()


func _draw() -> void:
	if _texture == null:
		return
	var drawn := _texture.get_size() * (size.y * tall / _texture.get_height())
	draw_texture_rect(_texture, Rect2(Vector2((size.x - drawn.x) * 0.5, size.y - drawn.y), drawn), false)
