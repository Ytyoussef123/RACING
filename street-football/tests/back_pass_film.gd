extends "res://tests/back_pass_lab.gd"
## Films back passes to the keeper as the phone shows them, one case after the other:
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 \
##     --fixed-fps 30 --write-movie /tmp/film/now.avi res://tests/back_pass_film.tscn
## Prints "FILM <case> from <frame>" for each scene (SCENES, `seconds` long): cut the film there.

const SCENES := [
	{"case": "tap on the run, stick stays", "d": 14.0, "angle": 30.0},
	{"case": "tap, stick stays", "d": 12.0, "angle": -35.0},
	{"case": "held half, stick stays 0.4 s", "d": 8.0, "angle": 20.0},
]
const FILMED := 3.6

var _scene := -1
var _step := 0
var _passer: Player
var _frame := 0


func _ready() -> void:
	process_physics_priority = -100
	_open("concrete_kings", "cage_concrete")
	_game.process_mode = Node.PROCESS_MODE_INHERIT
	for p: Player in _game.ctx.all_players:
		if p._animator.model == null:
			p.use_model_body()
	_next()


func _next() -> void:
	_scene += 1
	_step = 0
	if _scene >= SCENES.size():
		print("BACK PASS FILM DONE")
		get_tree().quit()
		return
	var plan: Dictionary = SCENES[_scene]
	_passer = set_up(spot_at(plan["d"], plan["angle"]), CASES[plan["case"]], 1)
	_game._hud.hide_message()
	_game._camera.snap_to(_game.ctx.ball.position, _game.ctx.court)
	print("FILM %s from %d" % [plan["case"], _frame])


func _process(_delta: float) -> void:
	_frame += 1


func _physics_process(_delta: float) -> void:
	if _scene >= SCENES.size():
		return
	if _step * DT >= FILMED:
		_next()
		return
	_thumbs.next = thumbs_at(_step, CASES[SCENES[_scene]["case"]], _passer)
	_step += 1
