class_name PauseMenu
extends CanvasLayer
## In-match pause: RESUME, REPLACEMENTS (when your crew has a bench), FORMATION (changes your
## formation) and QUIT MATCH.
## Works while the game is paused (process mode Always in the scene).

signal resume_pressed
signal formation_pressed
signal quit_pressed
## The five the person wants on the court (ReplacementsView).
signal replacements_confirmed(lineup: Array[String])

var _formation_button: Button
var _replace_button: Button
var _replacements: ReplacementsView
var _bench: MatchBench


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var card := UiBuild.card()
	center.add_child(card)
	var box := UiBuild.vbox(20)
	card.add_child(box)
	box.add_child(UiBuild.label("TITLE_PAUSE", "heading", "text", HORIZONTAL_ALIGNMENT_CENTER))
	var resume := UiBuild.button("BTN_RESUME", "AccentButton", 620.0)
	resume.pressed.connect(func() -> void: resume_pressed.emit())
	box.add_child(resume)
	_replace_button = UiBuild.button("TITLE_REPLACEMENTS", "", 620.0)
	_replace_button.pressed.connect(func() -> void: _replacements.open(_bench))
	box.add_child(_replace_button)
	_formation_button = UiBuild.button("", "", 620.0)
	_formation_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_formation_button.pressed.connect(func() -> void: formation_pressed.emit())
	box.add_child(_formation_button)
	var quit := UiBuild.button("BTN_QUIT_MATCH", "", 620.0)
	quit.pressed.connect(func() -> void: quit_pressed.emit())
	box.add_child(quit)
	_replacements = ReplacementsView.new()
	_replacements.confirmed.connect(func(lineup: Array[String]) -> void: replacements_confirmed.emit(lineup))
	root.add_child(_replacements)
	visible = false


func open(formation_id: String, bench: MatchBench) -> void:
	_bench = bench
	_replace_button.visible = bench.has_players()
	set_formation_name(formation_id)
	visible = true


func close() -> void:
	_replacements.hide()
	visible = false


## Android back: leaves the replacements first. False when there is only the pause itself to leave.
func go_back() -> bool:
	if not _replacements.visible:
		return false
	_replacements.hide()
	return true


func set_formation_name(formation_id: String) -> void:
	_formation_button.text = "%s: %s" % [tr("TITLE_FORMATION"), formation_id]
