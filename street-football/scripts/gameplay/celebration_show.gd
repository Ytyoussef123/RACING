class_name CelebrationShow
extends Node
## What a goal celebration needs around it in the match (look only): the close camera, the hands that lie on a teammate once
## everybody has his pose for the picture, no buttons on the screen, and the tap that goes straight to the kick-off (SkipTap).
## The celebration itself is GoalCelebration.

var _party: GoalCelebration = null
var _touch: TouchControls
var _tap: SkipTap
## The buttons were there before it, and come back after it.
var _hidden: bool = false


func _init(touch: TouchControls) -> void:
	_touch = touch
	# After every player's own _process.
	process_priority = 100
	_tap = SkipTap.new()
	_touch.get_parent().add_child(_tap)
	_tap.tapped.connect(func() -> void:
		if _party != null:
			_party.skip())


func begin(party: GoalCelebration, camera: MatchCamera, court: CourtData, keep_off: Array[Control]) -> void:
	_party = party
	set_process(true)
	camera.party = CelebrationCamera.new(party, court)
	_hidden = _touch.visible
	# A match played by itself (the tests) has no buttons.
	if _hidden:
		_touch.release_all()
		_touch.hide()
		_touch.set_process_input(false)
		_tap.begin(float(Config.get_value("celebration", "skip_after", 0.8)), keep_off)


## The goal is shown again (GoalReplay): the celebration is over, only the tap still goes to the kick-off.
func rest() -> void:
	set_process(false)


func end() -> void:
	_party = null
	_tap.end()
	if _hidden:
		_hidden = false
		_touch.show()
		_touch.set_process_input(true)


func _process(delta: float) -> void:
	if _party != null:
		_party.settle(delta)
