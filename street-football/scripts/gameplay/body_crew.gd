class_name BodyCrew
extends Node
## Works out the players' bodies of one picture side by side, on several cores of the phone (look only): each body is a
## work of its own, that reads the game and writes only his own bones. The game itself stays on the main core.
## Same bodies as one after the other, to the last number: tests/body_crew_test.
## What they share (numbers of data/config, tracks of the movements) is read by everybody and written by nobody: all of it is
## filled in _ready. A new class that keeps such a table goes in shared().
## Added by Match. Without it (tests, menus) each player works out his own body, one after the other.
## Numbers: data/config/performance.json (body_helpers: cores beside the main one; 0: one after the other).

## Pictures at the start of a match worked out one after the other: the men's coded bodies build what they share.
const FIRST := 5

static var _now: BodyCrew = null

## How many pictures were worked out on several cores (tests).
static var pictures_shared: int = 0

var _helpers: int = 0
var _men: Array[Player] = []
var _part: float = 1.0
var _next: int = 0
var _pictures: int = 0
## One after the other in this picture: somebody has the ball in his hands (it goes with them, and the others look at it), or
## comes on with a new body (what it is made of is shared).
var _in_turn: bool = false
var _lock: Mutex = Mutex.new()


func _enter_tree() -> void:
	# After the players, before the ball (a ball in a hand is drawn where that hand is).
	process_priority = 1
	_helpers = mini(int(Config.get_value("performance", "body_helpers", 0)), OS.get_processor_count() - 1)
	if _helpers > 0:
		_fill_tables()
		_now = self


func _exit_tree() -> void:
	if _now == self:
		_now = null


## This player's body will be worked out with the others of the picture. False: he does it now, by himself.
## `in_turn`: his body and the others' depend on each other in this picture.
static func takes(player: Player, part: float, in_turn: bool) -> bool:
	if _now == null:
		return false
	_now._men.append(player)
	_now._part = part
	_now._in_turn = _now._in_turn or in_turn
	return true


func _process(_delta: float) -> void:
	if _men.is_empty():
		return
	_next = 0
	_pictures += 1
	var helpers := 0 if _in_turn or _pictures <= FIRST else mini(_helpers, _men.size() - 1)
	if helpers > 0:
		pictures_shared += 1
		var work := WorkerThreadPool.add_group_task(_help, helpers, helpers, true, "bodies")
		_work()
		WorkerThreadPool.wait_for_group_task_completion(work)
	else:
		_work()
	_men.clear()
	_in_turn = false


func _help(_index: int) -> void:
	# Each body belongs to one core during this work: the engine's check that only the main one touches nodes is not for it.
	Thread.set_thread_safety_checks_enabled(false)
	_work()
	Thread.set_thread_safety_checks_enabled(true)


## Takes the next body that nobody has taken, until there is none.
func _work() -> void:
	while true:
		_lock.lock()
		var i := _next
		_next += 1
		_lock.unlock()
		if i >= _men.size():
			return
		_men[i].look_now(_part)


## The classes of the bodies that keep their part of data/config in `_numbers` (filled by their `_n`).
static func shared() -> Array:
	return [BallApart, BallStance, BodyShape, CutStance, FootHold, FootPlanter, FootSupport, Footing, HandsApart, HeadLook, JointLimits, KickStance, LegsApart,
		LimbPlacer, PoseCarry, PoseCarryPlace, Posture, WingLook]


func _fill_tables() -> void:
	for script: GDScript in shared():
		script.call("_n", "", 0.0)
	ModelBody._cfg("", 0.0)
	SidePass.know()
	for clip: String in ["kick", "pass", "chip"]:
		PoseClips.has(clip)
