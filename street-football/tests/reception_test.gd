extends "res://tests/reception_film.gd"
## Headless check that every player of the crew controls a ball with the same movement in the same
## situation (tests/reception_film.gd): the user's recorded control on the ground, the raised foot for a
## cross; that his foot meets the ball, and that he still has it afterwards. Prints "TEST PASS/FAIL" lines and
## "RECEPTION TESTS DONE: N failure(s)".

const FOOT_MISS_MAX := 0.12


func _ready() -> void:
	_every_man = true
	super()


func _finish() -> void:
	var failures := 0
	for one in _seen:
		var clip := FirstTouch.movement()
		# From behind him it is already down at his foot when he takes it.
		if str(one["case"]).begins_with("cross") and one["case"] != "cross_behind":
			clip = "receive_air"
		var ok: bool = one["clips"] == [clip] and float(one["miss"]) < FOOT_MISS_MAX and one["kept"]
		failures += 0 if ok else 1
		print("TEST %s %s %s: %s, foot %.2f m from the ball, %s" % ["PASS" if ok else "FAIL", one["case"], one["man"], one["clips"], one["miss"], "kept" if one["kept"] else "lost"])
	if _seen.is_empty():
		failures += 1
	print("RECEPTION TESTS DONE: %d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)
