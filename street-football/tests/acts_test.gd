extends Node
## Headless check of the table of acts (ActTable, data/config/acts.json): every act is of one kind, and every pair of two acts is played in
## each part of the first one: the one that goes on is the one the table names. Prints "ACTS TESTS DONE: N failure(s)".

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const DT := 1.0 / 60.0
## The acts of the game: with a foot that meets a ball, and without.
const WITH_BALL: Array[String] = ["pass", "pass_long", "cross_stand", "cross_run", "cross_wing", "volley", "kick", "kick_power", "kick_hard", "kick_curl", "kick_placed", "kick_long",
	"chip", "chip_wing", "chip_ahead", "receive", "receive_air", "receive_chest", "tackle_stand", "kick_keeper", "throw", "throw_far"]
const WITHOUT: Array[String] = ["roulette", "feint", "dodge", "drag_back", "rainbow", "nutmeg", "elastico", "step_over", "heel_flick", "cut", "tackle", "tackle_run", "shoulder",
	"tackled", "stumble", "fall", "fall_light", "fall_back", "dive", "catch", "scoop", "place", "celebrate", "warm_hops"]
const LEAD := 0.28
## Moments of the first act: seconds from the ball, or shares of its length.
const MOMENTS_BALL := {"prepare": -0.15, "contact": 0.0, "follow": 0.05, "free": 0.6}

var _failures := 0


func _ready() -> void:
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.set_process(false)
	p.use_model_body("res://assets/art/players/bodies/man_0.glb")
	p.reset_to(Vector3.ZERO, Vector3.RIGHT)
	p.update_look(DT)
	var a := p._animator
	var all := WITH_BALL + WITHOUT
	for act in all:
		if ActTable.kind(act).is_empty():
			_failures += 1
			print("TEST FAIL %s is of no kind" % act)
	var pairs := 0
	var wrong := 0
	var kept := 0
	for first in all:
		for part: String in MOMENTS_BALL:
			for second in all:
				a.action = ""
				a.poke_left = 0.0
				a.play(first, 1.0, 0.0, LEAD if first in WITH_BALL else 0.0, Vector3.RIGHT)
				a.action_time = LEAD + float(MOMENTS_BALL[part]) if first in WITH_BALL else a.action_duration * {"prepare": 0.0, "contact": 0.05, "follow": 0.1, "free": 0.95}[part]
				var now := ActTable.part(first, a.action_time, a.lead, a.action_duration)
				var allowed := ActTable.allows(first, now, second)
				var begun := a.started
				var said := a.play(second, -1.0, 0.0, LEAD if second in WITH_BALL else 0.0, Vector3.LEFT)
				var took := a.action == second and a.started > begun and a.side < 0.0
				pairs += 1
				kept += 0 if allowed else 1
				if took != allowed or said != allowed or not allowed and a.action != first:
					wrong += 1
					if wrong < 8:
						print("  %s in its %s, then %s: allowed %s, took %s" % [first, now, second, allowed, took])
	_test("every pair of two acts goes as the table says (%d played, %d refused, %d wrong)" % [pairs, kept, wrong], wrong == 0 and kept > 100)
	_rules()
	print("ACTS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## What the plan asks of the table, whatever its rows say.
func _rules() -> void:
	for kick: String in ["kick_power", "pass", "chip", "volley"]:
		for other: String in ["receive", "cut", "feint", "pass"]:
			_quiet("nothing stops a leg that swings: %s by %s" % [kick, other], not ActTable.allows(kick, ActTable.PREPARE, other))
		_quiet("a fall stops %s" % kick, ActTable.allows(kick, ActTable.PREPARE, "tackled"))
	_quiet("a pass stops a turn", ActTable.allows("cut", ActTable.PREPARE, "pass"))
	_quiet("a pass stops a control", ActTable.allows("receive", ActTable.PREPARE, "pass"))
	# What the game itself has begun is shown, or his body does something else than he does: two men who slide at each other (the one who is
	# touched first slides on), a ball played by a man who was just touched, a tackle by one who has lost the ball he wanted to play.
	for pair: Array in [["tackled", "tackle_run"], ["tackled", "pass"], ["pass", "tackle"], ["receive", "step_over"], ["receive", "tackle_run"]]:
		_quiet("what the game began is shown: %s, then %s" % pair, ActTable.allows(pair[0], ActTable.PREPARE, pair[1]))
	_quiet("a man who falls does no trick", not ActTable.allows("tackled", ActTable.PREPARE, "step_over"))
	_test("the rules of the plan", true)


func _quiet(what: String, good: bool) -> void:
	if not good:
		_test(what, false)


func _test(what: String, good: bool) -> void:
	_failures += 0 if good else 1
	print("TEST %s %s" % ["PASS" if good else "FAIL", what])
