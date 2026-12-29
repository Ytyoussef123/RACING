class_name DrawnOnce
extends Control
## A part of the match overlay that is drawn into a picture of its own, and shown as that picture until something in it
## changes (again): one drawing order a picture for the phone instead of dozens. The same pixels as drawn directly: the
## picture lies pixel on pixel on the screen, and is drawn again when it moves or when the screen changes.

var _paint: Callable
var _area: Rect2
var _view := SubViewport.new()
var _canvas := Node2D.new()
var _due: bool = false


## `paint` draws on the canvas it is given, in this control's own space, inside `area`.
func _init(paint: Callable, area: Rect2) -> void:
	_paint = paint
	_area = area
	mouse_filter = MOUSE_FILTER_IGNORE
	_view.disable_3d = true
	_view.transparent_bg = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.add_child(_canvas)
	add_child(_view)
	_canvas.draw.connect(func() -> void: _paint.call(_canvas))
	# Colors in the picture are already multiplied by how much they cover.
	var over := CanvasItemMaterial.new()
	over.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = over


func _ready() -> void:
	set_notify_transform(true)
	get_viewport().size_changed.connect(again)
	again()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED or what == NOTIFICATION_APPLICATION_RESUMED:
		again()


## Something in it has changed: it is drawn again, once, for the next picture.
func again(area: Rect2 = _area) -> void:
	_area = area
	if not _due and is_inside_tree():
		_due = true
		_draw_again.call_deferred()


func _draw_again() -> void:
	_due = false
	if not is_inside_tree():
		return
	var to_screen := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	var on_screen := to_screen * _area
	var from := on_screen.position.floor()
	var size_there := (on_screen.end.ceil() - from).max(Vector2.ONE)
	_view.size = Vector2i(size_there)
	_view.oversampling_override = to_screen.get_scale().y
	_canvas.transform = Transform2D(0.0, -from) * to_screen
	_canvas.queue_redraw()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


func _draw() -> void:
	var back := (get_viewport().get_final_transform() * get_global_transform_with_canvas()).affine_inverse()
	var from := (back.affine_inverse() * _area).position.floor()
	draw_texture_rect(_view.get_texture(), back * Rect2(from, Vector2(_view.size)), false)
