class_name RoomPanel
extends CanvasLayer
## The lists of the test room: the movement (with a word to look for), the man, the side, the speed, the marks, and a bar for the picture.

signal chosen(what: String, value: String)

## Under the words of the marks (RoomMarks).
const TOP := 130.0
const WIDE := 330.0

var _names: Array = []
var _found: ItemList = ItemList.new()
var _word: LineEdit = LineEdit.new()
var _bar: HSlider = HSlider.new()
var _told: Label = Label.new()
var _moving: bool = false


func fill(names: Array, men: Array[String], views: Array, marks: Array[String], on: Dictionary) -> void:
	_names = names
	var back := PanelContainer.new()
	add_child(back)
	back.position = Vector2(0.0, TOP)
	back.size = Vector2(WIDE, back.get_viewport_rect().size.y - TOP)
	var dark := StyleBoxFlat.new()
	dark.bg_color = Color(0.05, 0.06, 0.08, 0.85)
	dark.set_content_margin_all(8.0)
	back.add_theme_stylebox_override("panel", dark)
	var box := VBoxContainer.new()
	back.add_child(box)
	_word.placeholder_text = "movement"
	_word.text_changed.connect(_look_for)
	box.add_child(_word)
	_found.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_found.item_selected.connect(func(i: int) -> void: chosen.emit("case", _found.get_item_text(i)))
	box.add_child(_found)
	_pick(box, "body", men)
	_pick(box, "foot", ["right", "left"])
	_pick(box, "view", views)
	_pick(box, "speed", ["1", "0.5", "0.25", "0.125"])
	for mark in marks:
		var tick := CheckBox.new()
		tick.text = mark
		tick.button_pressed = on.get(mark, false)
		tick.toggled.connect(func(_on: bool) -> void: chosen.emit("mark", mark))
		box.add_child(tick)
	box.add_child(_told)
	_bar.value_changed.connect(func(at: float) -> void:
		if not _moving:
			chosen.emit("at", str(at)))
	box.add_child(_bar)
	_look_for("")


func _pick(box: Control, what: String, values: Array) -> void:
	var list := OptionButton.new()
	for value: String in values:
		list.add_item(value)
	list.item_selected.connect(func(i: int) -> void: chosen.emit(what, list.get_item_text(i)))
	box.add_child(list)


func _look_for(word: String) -> void:
	_found.clear()
	for name: String in _names:
		if word.is_empty() or name.contains(word):
			_found.add_item(name)


func tell(name: String, at: int, of: int, speed: float, view: String) -> void:
	_told.text = "%s  %d / %d\n%s, speed %s" % [name, at, of - 1, view, speed]
	_moving = true
	_bar.max_value = of - 1
	_bar.value = at
	_moving = false
