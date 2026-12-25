extends Node
## Photographs of the players in the light of a real court (rendered, not headless):
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 \
##     res://tests/look_lab.tscn -- out=/tmp/looks [home=concrete_kings away=harbor_hounds court=cage_concrete]
## Writes team.png (both teams standing), heads_0.png and heads_1.png (faces), side.png, back.png, legs.png, hands.png.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0

var _out := "/tmp/looks"
var _match: Node
var _camera: Camera3D


func _ready() -> void:
	MatchSetup.test_mode = true
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out":
				_out = parts[1]
			"home":
				MatchSetup.home_team_id = parts[1]
			"away":
				MatchSetup.away_team_id = parts[1]
			"court":
				MatchSetup.court_id = parts[1]
	DirAccess.make_dir_recursive_absolute(_out)
	_match = MATCH_SCENE.instantiate()
	add_child(_match)
	for i in range(4):
		await get_tree().process_frame
	_match.process_mode = Node.PROCESS_MODE_DISABLED
	for child in _match.get_children():
		if child is CanvasLayer:
			child.visible = false
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.current = true
	await _photograph()
	get_tree().quit()


func _photograph() -> void:
	var people: Array[Player] = _match.ctx.all_players
	for i in range(people.size()):
		people[i].reset_to(Vector3((i - 4.5) * 0.95, 0.0, 0.0), Vector3.BACK)
		people[i].intent = PlayerIntent.new()
	# Far ahead: they look at the camera.
	_match.ctx.ball.position = Vector3(0.0, 1.5, 60.0)
	for step in range(50):
		for p in people:
			p.update_look(DT)
	await _shot("team", Vector3(0.0, 1.25, 6.6), Vector3(0.0, 0.95, 0.0), 42.0)
	await _shot("heads_0", Vector3(-2.4, 1.72, 2.3), Vector3(-2.4, 1.6, 0.0), 36.0)
	await _shot("heads_1", Vector3(2.4, 1.72, 2.3), Vector3(2.4, 1.6, 0.0), 36.0)
	await _shot("face", Vector3(-2.35, 1.72, 1.1), Vector3(-2.35, 1.62, 0.0), 30.0)
	await _shot("legs", Vector3(-1.4, 0.6, 2.2), Vector3(-1.4, 0.45, 0.0), 40.0)
	await _shot("hands", Vector3(-1.4, 0.95, 1.4), Vector3(-1.4, 0.85, 0.0), 40.0)
	for p in people:
		p.reset_to(p.position, Vector3.RIGHT.lerp(Vector3.BACK, 0.35).normalized())
	for step in range(20):
		for p in people:
			p.update_look(DT)
	await _shot("side", Vector3(-2.4, 1.72, 2.3), Vector3(-2.4, 1.5, 0.0), 36.0)
	for p in people:
		p.reset_to(p.position, Vector3.FORWARD)
	for step in range(20):
		for p in people:
			p.update_look(DT)
	await _shot("back", Vector3(-1.9, 1.4, 3.6), Vector3(-1.9, 1.15, 0.0), 42.0)
	print("LOOK LAB DONE")


func _shot(label: String, from: Vector3, to: Vector3, fov: float) -> void:
	_camera.fov = fov
	_camera.look_at_from_position(from, to, Vector3.UP)
	for i in range(3):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(label + ".png"))
