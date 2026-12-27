extends "res://tests/move_film.gd"
## Pictures of a model file (file=<path>) or of a man as the game shows him (man=man_1), standing, from the front, the back
## and the right (views=all: every 45 degrees), all at the same size: out= name=. light=match: in the light of the match; paint=model: with
## the plain colors of his model. (Audit of 2026-12-27.)

const TURNS := {"front": 0.0, "back": 180.0, "right": -90.0, "left": 90.0, "front_left": 45.0, "front_right": -45.0, "back_left": 135.0, "back_right": -135.0}

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		_opt[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_opt["dump"] = "none"
	_opt["body"] = str(_opt.get("man", ""))
	DirAccess.make_dir_recursive_absolute(str(_opt["out"]))
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.05
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.57, 0.62)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35.0, 25.0, 0.0)
	sun.light_energy = 0.9
	add_child(sun)
	if str(_opt.get("light", "")) == "match":
		# The sun, the sky and the film curve of the match; the sun stays behind the camera's left shoulder.
		CourtLight.apply(sun, env)
		sun.shadow_enabled = false
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.35, 0.38, 0.43)
	var subject: Node3D
	if str(_opt.get("file", "")) != "":
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		doc.append_from_file(str(_opt["file"]), state)
		subject = doc.generate_scene(state)
		add_child(subject)
		if str(_opt.get("photo", "")) != "":
			# A body of the game in the pose of its file, with the colors of his model file.
			for part: MeshInstance3D in subject.find_children("*", "MeshInstance3D", true, false):
				var skin := StandardMaterial3D.new()
				skin.albedo_texture = load(str(_opt["photo"])) if str(_opt["photo"]).begins_with("res:") else ImageTexture.create_from_image(Image.load_from_file(str(_opt["photo"])))
				skin.roughness = 0.65
				part.material_override = skin
				if str(_opt.get("pose", "")) != "rest":
					# As its skin was made on it: the pose of the model file.
					part.skin = null
					part.skeleton = NodePath("")
		var box := AABB()
		for m: Node in subject.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		var s := 1.75 / box.size.y
		subject.scale = Vector3.ONE * s
		subject.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z) * s
	else:
		var p: Player = load("res://scenes/player/player.tscn").instantiate()
		add_child(p)
		p.use_model_body("res://assets/art/players/bodies/%s.glb" % _opt["man"])
		p.reset_to(Vector3.ZERO, Vector3.BACK)
		for i in range(40):
			p.update_look(1.0 / 60.0)
		subject = p
		if str(_opt.get("paint", "")) == "model":
			# The colors of his model file, lit as any object: what his own shader should look like.
			for part: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
				var plain := StandardMaterial3D.new()
				plain.albedo_texture = load("res://assets/art/players/bodies/%s_photo.png" % _opt["man"])
				plain.roughness = 0.65
				plain.metallic_specular = 0.2
				part.material_override = plain
	var views: Array = ["front", "back", "right"]
	if str(_opt.get("views", "")) == "all":
		views += ["left", "front_left", "front_right", "back_left", "back_right"]
	for view: String in views:
		var from: Vector3 = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(float(TURNS[view]))) * 4.0
		cam.look_at_from_position(from + Vector3.UP * 0.92, Vector3.UP * 0.92, Vector3.UP)
		cam.current = true
		sun.rotation_degrees = Vector3(-40.0 if str(_opt.get("light", "")) == "match" else -35.0, 25.0 + float(TURNS[view]), 0.0)
		for i in range(3):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(str(_opt["out"]).path_join("%s_%s.jpg" % [_opt["name"], view]), 0.95)
	get_tree().quit()
