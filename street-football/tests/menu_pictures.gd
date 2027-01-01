extends Node3D
## Makes the pictures of the menus (assets/art/ui) from the game itself: every player's bust and
## standing figure on a clear background, and the courts at night. Run again after a change to the
## bodies, the kits or the courts (rendered, not headless), one job at a time:
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/menu_pictures.tscn -- job=players part=0/3
##   ... -- job=court court=cage_concrete      (cage_concrete also makes the two backgrounds and the ball)
##   ... -- job=model id=moussa_kandere file=/path/model.glb     (a player made outside the game)
##   ... -- job=heads      (after new busts: where the head is in each, for the small cards; works without a display)
## Add out=/tmp/pictures to write somewhere else.

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0
const SETTLE_STEPS := 60
const WEBP_QUALITY := 0.9
const BUST_SIZE := Vector2i(768, 768)
const FIGURE_SIZE := Vector2i(440, 800)
const HERO_SIZE := Vector2i(1200, 1700)
const COURT_SIZE := Vector2i(800, 860)
const WIDE_SIZE := Vector2i(2400, 1350)
## The keeper bends his knees: his bust is taken lower.
const KEEPER_DROP := 0.2
## Free part above every head in a bust: a tall man is lowered to it.
const BUST_TOP := 0.17

var _args := {"job": "players", "part": "0/1", "court": "cage_concrete", "id": "", "file": "", "out": "res://assets/art/ui"}
var _view: SubViewport
var _camera: Camera3D


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair := arg.split("=")
		if pair.size() == 2:
			_args[pair[0]] = pair[1]
	SaveGame.in_memory = true
	SaveGame.start_new()
	_view = SubViewport.new()
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.own_world_3d = true
	add_child(_view)
	_camera = Camera3D.new()
	_view.add_child(_camera)
	_camera.make_current()
	match str(_args["job"]):
		"court":
			await _courts(str(_args["court"]))
		"model":
			_studio()
			await _outside_model(str(_args["id"]), str(_args["file"]))
		"heads":
			_heads()
		_:
			_studio()
			await _players()
	print("PICTURES DONE")
	get_tree().quit()


func _studio() -> void:
	_view.transparent_bg = true
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfd8ea")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_camera.environment = env
	_sun(Vector3(2.5, 3.0, 4.0), Color("fff6ea"), 1.15)
	_sun(Vector3(-4.0, 2.0, -2.5), Color("ffffff"), 1.1)
	_sun(Vector3(4.0, 2.5, -3.0), Color("cfe0ff"), 1.0)


func _sun(from: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	_view.add_child(light)
	light.look_at_from_position(from, Vector3.ZERO, Vector3.UP)
	light.light_color = color
	light.light_energy = energy


func _players() -> void:
	var part := str(_args["part"]).split("/")
	var crew_of := {}
	var numbers := {}
	for entry in SaveGame.my_crew_data().players:
		numbers[str(entry.get("id", ""))] = int(entry.get("number", 0))
	for team_id in Roster.team_ids():
		for entry in Roster.team(team_id).players:
			crew_of[str(entry.get("id", ""))] = Roster.team(team_id)
			numbers[str(entry.get("id", ""))] = int(entry.get("number", 0))
	var next_number := 6
	for id in Roster.free_agent_ids():
		if not numbers.has(id):
			numbers[id] = 1 if Roster.player(id).is_keeper() else next_number
			next_number += 0 if Roster.player(id).is_keeper() else 1
	# Far ahead: they look at the camera.
	var ball := BallPhysics.new()
	ball.position = Vector3(0.0, 1.6, 60.0)
	var ids := Roster.player_ids()
	for i in range(ids.size()):
		if i % int(part[1]) != int(part[0]):
			continue
		var id := str(ids[i])
		# His pictures come from job=model.
		if PlayerPictures.has_hero(id):
			continue
		var crew: TeamData = crew_of.get(id, SaveGame.my_crew_data())
		var player: Player = PLAYER_SCENE.instantiate()
		_view.add_child(player)
		player.profile = Roster.player(id)
		player.is_keeper = player.profile.is_keeper()
		player.wears.apply_profile(player.profile, str(player.profile.positions[0]), int(numbers[id]))
		player.ball = ball
		player.use_model_body()
		player.wears.set_kit(crew.color("keeper" if player.is_keeper else "kit", Color.WHITE), crew.kit_style(false, player.is_keeper))
		player.get_node("Shadow").visible = false
		player.set_selected(false)
		player.reset_to(Vector3.ZERO, Vector3(0.22, 0.0, 1.0).normalized())
		for step in range(SETTLE_STEPS):
			player.update_look(DT)
		await _bust(id, KEEPER_DROP if player.is_keeper else 0.0)
		await _figure(id)
		player.free()


## data/config/busts.json: {player id: [top of his head, height from there to the neck]}, as parts of the picture.
func _heads() -> void:
	var out := {"_note": "Where the head is in each bust picture: [top, height down to the neck], parts of the picture. Made by tests/menu_pictures.gd job=heads, read by MiniCard."}
	var ids := Roster.player_ids()
	ids.sort()
	for id: String in ids:
		var image := PlayerPictures.bust(id).get_image()
		if image.is_compressed():
			image.decompress()
		var side := image.get_height()
		var top := image.get_used_rect().position.y
		var neck := top
		var least := side
		for y in range(top + int(side * 0.18), mini(side, top + int(side * 0.3))):
			var width := 0
			for x in range(side):
				width += 1 if image.get_pixel(x, y).a > 0.5 else 0
			if width < least:
				least = width
				neck = y
		out[id] = [snappedf(float(top) / side, 0.001), snappedf(float(neck - top) / side, 0.001)]
	var file := FileAccess.open("res://data/config/busts.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(out, "\t", false) + "\n")


func _bust(id: String, drop: float) -> void:
	await _shot("busts/" + id, BUST_SIZE, Vector3(0.0, 1.62 - drop, 3.2), Vector3(0.0, 1.45 - drop, 0.0), 19.0, BUST_TOP)


## Seen from above like the formation page's court.
func _figure(id: String) -> void:
	await _shot("figures/" + id, FIGURE_SIZE, Vector3(0.0, 5.75, 7.4), Vector3(0.0, 0.94, 0.0), 13.4)


func _outside_model(id: String, file: String) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(file, state) != OK:
		push_error("menu_pictures: cannot read %s" % file)
		return
	var man: Node3D = document.generate_scene(state)
	_view.add_child(man)
	man.position.y = 0.952
	man.rotation_degrees.y = 16.0
	await _bust(id, 0.0)
	await _shot("heroes/" + id, HERO_SIZE, Vector3(0.0, 1.45, 3.4), Vector3(0.0, 1.42, 0.0), 18.3)
	man.rotation_degrees.y = 24.0
	await _figure(id)


func _courts(court_id: String) -> void:
	MatchSetup.test_mode = true
	MatchSetup.court_id = court_id
	# My Team puts the men on the lines of night_pitch.webp with the size in the court's file (PitchCamera).
	Settings.pitch_size = str(Config.get_value("match", "pitch_sizes_from", "small"))
	var stage := MATCH_SCENE.instantiate()
	_view.add_child(stage)
	await get_tree().process_frame
	stage.process_mode = PROCESS_MODE_DISABLED
	for child in stage.get_children():
		if child is CanvasLayer:
			child.visible = false
	stage.get_node("Players").visible = false
	stage.get_node("Effects").visible = false
	_camera.make_current()
	# A court with its own light keeps it.
	if stage._night == null and not SnowMatch.wanted(stage.ctx.court):
		_night(stage)
	var ball: Node3D = stage.get_node("Ball")
	ball.position = Vector3(0.0, 0.11, 0.0)
	await _shot("courts/" + court_id, COURT_SIZE, Vector3(-9.0, 3.4, 11.0), Vector3(3.0, 0.2, -2.0), 46.0)
	if court_id != "cage_concrete":
		return
	ball.position = Vector3(3.2, 0.11, 2.2)
	await _shot("night_court", WIDE_SIZE, Vector3(7.0, 1.0, 6.0), Vector3(-10.0, 1.7, -3.0), 50.0)
	ball.visible = false
	var view: Dictionary = Config.get_value("ui", "formation_view", {})
	await _shot("night_pitch", WIDE_SIZE, _vector(view["from"]), _vector(view["to"]), float(view["fov"]))


func _night(stage: Node) -> void:
	var env: Environment = stage.get_node("WorldEnvironment").environment
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	sky.sky_top_color = Color("070b18")
	sky.sky_horizon_color = Color("1c2a4a")
	sky.ground_horizon_color = Color("10131c")
	sky.ground_bottom_color = Color("0a0b10")
	sky.sky_energy_multiplier = 0.8
	env.ambient_light_energy = 0.5
	env.ambient_light_sky_contribution = 0.2
	env.ambient_light_color = Color("5a74b0")
	var sun: DirectionalLight3D = stage.get_node("Sun")
	sun.light_color = Color("7f9be0")
	sun.light_energy = 0.12
	for corner: Vector3 in [Vector3(-16.0, 15.0, 14.0), Vector3(16.0, 15.0, 14.0), Vector3(-16.0, 15.0, -14.0), Vector3(16.0, 15.0, -14.0)]:
		var lamp := SpotLight3D.new()
		_view.add_child(lamp)
		lamp.look_at_from_position(corner, Vector3(corner.x * 0.35, 0.0, 0.0), Vector3.UP)
		lamp.light_color = Color("5f8aff")
		lamp.light_energy = 44.0 if corner.z > 0.0 else 34.0
		lamp.spot_range = 50.0
		lamp.spot_angle = 55.0


func _vector(values: Array) -> Vector3:
	return Vector3(float(values[0]), float(values[1]), float(values[2]))


func _shot(label: String, size: Vector2i, from: Vector3, to: Vector3, fov: float, free_top: float = 0.0) -> void:
	_view.size = size
	_camera.fov = fov
	_camera.look_at_from_position(from, to, Vector3.UP)
	for i in range(3):
		await RenderingServer.frame_post_draw
	var path := str(_args["out"]).path_join(label + ".webp")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var image := _view.get_texture().get_image()
	var lower := int(size.y * free_top) - image.get_used_rect().position.y
	if free_top > 0.0 and lower > 0:
		var moved := Image.create_empty(size.x, size.y, false, image.get_format())
		moved.blit_rect(image, Rect2i(0, 0, size.x, size.y - lower), Vector2i(0, lower))
		image = moved
	image.save_webp(path, true, WEBP_QUALITY)
