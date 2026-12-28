extends Node
## Films the person's man on a square way at a sprint with the ball, then back on himself, seen from the match camera's side,
## with a mark on the ground every 0.1 s: how round he turns and how fast he comes out of it. The thumb is the same for every
## version, so two versions can be shown one under the other.
##   xvfb-run -a -s "-screen 0 1200x540x24" godot --path . --rendering-driver opengl3 --resolution 1200x540 --fixed-fps 60 \
##     res://tests/turn_film.tscn -- out=/tmp/turns [every=2 seconds=8.6 try=player.turn_acceleration:16]

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
## Seconds and way of the stick.
const WAY := [[1.7, Vector3.RIGHT], [1.35, Vector3.BACK], [1.6, Vector3.LEFT], [1.35, Vector3.FORWARD], [1.4, Vector3.RIGHT], [1.2, Vector3.LEFT]]


class Thumb extends HumanInput:
	var way := Vector3.ZERO

	func read(_attacking: bool, _clearing: bool = false) -> PlayerIntent:
		var intent := PlayerIntent.new()
		intent.move = way
		intent.sprint = true
		return intent


var _out := "/tmp/turns"
var _every := 2
var _seconds := 8.6


func _ready() -> void:
	ConfigTry.apply(OS.get_cmdline_user_args())
	for arg in OS.get_cmdline_user_args():
		match arg.get_slice("=", 0):
			"out": _out = arg.get_slice("=", 1)
			"every": _every = int(arg.get_slice("=", 1))
			"seconds": _seconds = float(arg.get_slice("=", 1))
	SaveGame.in_memory = true
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = 900.0
	MatchSetup.test_seed = 1
	RenderingServer.render_loop_enabled = false
	_film.call_deferred()


func _film() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	await get_tree().physics_frame
	var ctx: MatchContext = game.ctx
	var human := HumanControl.new(ctx.teams[0])
	var thumb := Thumb.new(game._touch)
	game.set("_input", thumb)
	game._human = human
	game._touch.visible = false
	game._hud.visible = false
	game.flow.state = MatchFlow.State.PLAYING
	var man: Player = RestartPlacer.most_attacking(ctx.teams[0])
	var i := 0
	for p in ctx.all_players:
		if p != man:
			p.reset_to(Vector3(lerpf(-0.45, 0.45, i / 8.0) * ctx.court.length, 0.0, -ctx.court.half_width + 0.5), Vector3.BACK)
			i += 1
	man.reset_to(Vector3(-6.5, 0.0, -2.8), Vector3.RIGHT)
	ctx.possession.reset(ctx.ball)
	ctx.ball.place(man.position + Vector3(0.5, ctx.ball.radius, 0.0))
	ctx.possession.take(man, ctx.ball)
	human.select(man)
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 32.0
	eye.look_at_from_position(Vector3(-0.6, 10.4, 16.0), Vector3(-0.6, 0.0, 0.5), Vector3.UP)
	var dot := CylinderMesh.new()
	dot.top_radius = 0.09
	dot.bottom_radius = 0.09
	dot.height = 0.01
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(1.0, 0.95, 0.3)
	dot.material = paint
	var shot := 0
	for f in range(int(_seconds * 60.0)):
		var t := f / 60.0
		thumb.way = Vector3.ZERO
		for leg: Array in WAY:
			if t < leg[0]:
				thumb.way = leg[1]
				break
			t -= leg[0]
		for p in ctx.all_players:
			if p != man:
				p.lead(Vector3.ZERO)
		await get_tree().physics_frame
		if f % 6 == 0:
			var mark := MeshInstance3D.new()
			mark.mesh = dot
			add_child(mark)
			mark.global_position = Vector3(man.position.x, 0.02, man.position.z)
		if f % _every != 0:
			continue
		await get_tree().process_frame
		eye.current = true
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_jpg("%s/%05d.jpg" % [_out, shot], 0.92)
		shot += 1
	print("TURN FILM DONE: %d pictures" % shot)
	get_tree().quit()
