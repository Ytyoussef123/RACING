extends Node
## Films the person's player dribbling with a thumb that turns at a chosen moment, in the light of a real
## court, to compare two versions. The moments where he used to run past his own ball:
##   xvfb-run -a -s "-screen 0 1280x540x24" godot --path . --rendering-driver opengl3 --resolution 1280x540 \
##     res://tests/dribble_film.tscn -- out=/tmp/dribble only=bend every=2
## Headless, without out=: the numbers only ("DRIBBLE FILM" lines); search=1 tries every moment for the
## first turn and prints those where he goes back for his ball or leaves it behind.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0
## at: where he starts; way: the first direction (degrees, + toward the camera); then each turn: [seconds,
## direction, sprint]; round: instead of turns, he bends his run
## by that many degrees a second for a turn and a half; press: when the first turn starts; length: seconds.
const CASES := {
	"bend": {"at": Vector3(-14.0, 0.0, 3.0), "way": 0.0, "sprint": true, "turns": [[0.0, -24.0, true]], "press": 1.3, "length": 3.6},
	"bend_back": {"at": Vector3(-12.0, 0.0, 5.0), "way": 0.0, "sprint": true, "turns": [[0.0, -24.0, true], [0.75, -140.0, false]], "press": 1.2333, "length": 4.2},
	"run_round": {"at": Vector3(-8.0, 0.0, 5.0), "way": 0.0, "sprint": false, "turns": [], "round": 160.0, "press": 1.35, "length": 4.2},
}

var _out := ""
var _every := 2
var _game: Node
var _camera: Camera3D
var _who := ""


func _ready() -> void:
	var only: PackedStringArray = []
	var search := false
	var press := -1.0
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out":
				_out = parts[1]
			"only":
				only = parts[1].split(",")
			"every":
				_every = int(parts[1])
			"press":
				press = float(parts[1])
			"who":
				_who = parts[1]
			"search":
				search = true
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 3
	_game = MATCH_SCENE.instantiate()
	add_child(_game)
	for i in range(4):
		await get_tree().process_frame
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	for child in _game.get_children():
		if child is CanvasLayer:
			child.visible = false
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.fov = 34.0
	_camera.current = true
	for name: String in CASES:
		if not only.is_empty() and not only.has(name):
			continue
		var presses: Array = [press if press >= 0.0 else float(CASES[name]["press"])]
		if search:
			presses = range(60, 110).map(func(f: int) -> float: return f * DT)
		for at: float in presses:
			await _play(name, at)
	print("DRIBBLE FILM DONE")
	get_tree().quit()


func _play(name: String, press: float) -> void:
	var setup: Dictionary = CASES[name]
	var ctx: MatchContext = _game.ctx
	for p in ctx.all_players:
		p.reset_to(Vector3(-18.0 + p.slot_index, 0.0, 11.0 if p.team.index == 0 else -11.0), Vector3.RIGHT)
		p.set_selected(false)
	var me: Player = ctx.teams[0].outfield()[0]
	for p in ctx.teams[0].outfield():
		if p.profile.id == _who:
			me = p
	var facing := _way(float(setup["way"]))
	me.reset_to(setup["at"], facing)
	me.handling.reset()
	# As fresh as the first time: the same moment gives the same film, searched or filmed.
	me.energy = 1.0
	me.set_selected(true)
	ctx.ball.place(me.position + facing * 0.48 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(me, ctx.ball)
	var look := me.position
	var back := 0
	var farthest := 0.0
	var most_behind := 0.0
	var kept := true
	for i in range(int(float(setup["length"]) / DT)):
		var stick := facing
		var sprint := bool(setup["sprint"])
		for turn: Array in setup["turns"]:
			if i * DT >= press + float(turn[0]):
				stick = _way(float(turn[1]))
				sprint = bool(turn[2])
		if setup.has("round") and i * DT > press:
			stick = _way(-minf(540.0, (i * DT - press) * float(setup["round"])))
		me.intent = PlayerIntent.new()
		me.intent.move = stick
		me.intent.sprint = sprint
		DribbleAssist.adjust(me, ctx)
		var legs := Steering.flat(me.intent.move)
		me.move(DT, ctx.court, ctx.possession.holder == me)
		me.handling.update(DT, me, ctx)
		_game._ball.simulate(DT, ctx.court)
		_game._ball._show()
		ctx.events.clear()
		for p in ctx.all_players:
			p.update_look(DT)
		kept = kept and ctx.possession.holder == me
		var gap := Steering.flat(ctx.ball.position - me.position)
		if i * DT > press:
			back += 1 if rad_to_deg(legs.angle_to(stick)) > 60.0 else 0
			farthest = maxf(farthest, gap.length())
			most_behind = maxf(most_behind, -gap.dot(stick))
		look = look.lerp(me.position.lerp(Steering.flat(ctx.ball.position), 0.4), 0.12)
		if not _out.is_empty() and i % _every == 0:
			_camera.look_at_from_position(look + Vector3(0.0, 4.2, 8.5), look + Vector3(0.0, 0.6, 0.0), Vector3.UP)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(_out.path_join("%s_%03d.jpg" % [name, i / _every]), 0.9)
	print("DRIBBLE FILM %s, %s, thumb at %.2f s: legs away from the thumb %.2f s, ball %.2f m away at most, %.2f m behind at most%s" % [
		name, me.profile.id, press, back * DT, farthest, most_behind, "" if kept else ", BALL LOST"])


static func _way(degrees: float) -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(-degrees))
