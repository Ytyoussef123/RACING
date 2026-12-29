extends "res://tests/move_film.gd"
## Films the user's Mixamo "Standing Up" beside the game (GetUp), from the same place in the same light:
##   ... res://tests/get_up_film.tscn -- file=/tmp/standing_up_2.fbx final=158 around=60 out=/tmp/file
##   ... res://tests/get_up_film.tscn -- case=up_duel_stand_left_stays pace=file final=158 around=60 out=/tmp/game
## final: the way he faces once he is up (degrees of the world, as in the dump of move_film; the file is turned to it);
## around: where the camera stands from there (0: in front of him, + to his left), far, high, aim: m; pace=file: the game as slow as
## the file, picture 100 + n is the picture n of the file. Pictures: film_<number>.jpg.


func _ready() -> void:
	for more: Array in [["file", ""], ["final", "0"], ["around", "60"], ["far", "5.2"], ["high", "1.15"], ["pace", ""], ["body", "man_0_real"], ["every", "1"]]:
		_opt[more[0]] = more[1]
	for arg in OS.get_cmdline_user_args():
		if arg == "pace=file":
			_as_slow_as_the_file()
	await super()


func _film(name: String) -> Dictionary:
	if str(_opt["file"]).is_empty():
		_opt["views"] = "film"
		return await super(name)
	return await _film_file(str(_opt["file"]))


## From the moment his file begins in the movement, one second is one second.
func _as_slow_as_the_file() -> void:
	for clip: String in ["fall_up", "fall_light_up", "fall_back_up"]:
		var clock: Array = GetUp._setup(clip)["clock"]
		var begins := 0.95 if clip == "fall_back_up" else 0.87
		var last: Array = clock[-1]
		var first: Array = clock[-2]
		clock[-1] = [float(first[0]) + (float(last[1]) - float(first[1])), last[1]]
		print("%s: the file begins at %.3f s" % [clip, float(first[0]) + begins - float(first[1])])
		Config.get_section("animation")[clip + "_seconds"] = float(clock[-1][0]) + 0.2


func _film_file(path: String) -> Dictionary:
	var doc := FBXDocument.new()
	var state := FBXState.new()
	if doc.append_from_file(path, state) != OK:
		push_error("cannot read " + path)
		return {}
	var man := doc.generate_scene(state)
	add_child(man)
	var bones := ModelLibrary.find(man, "Skeleton3D") as Skeleton3D
	var player := ModelLibrary.find(man, "AnimationPlayer") as AnimationPlayer
	var anim := ""
	for one in player.get_animation_list():
		if anim.is_empty() or player.get_animation(one).get_track_count() > player.get_animation(anim).get_track_count():
			anim = one
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play(anim)
	# As big as he is in the game, turned to the way he faces there at the end, his hips over the same place.
	var hips := bones.find_bone("mixamorig_Hips")
	man.scale = Vector3.ONE * float(_opt.get("tall", 0.955)) / (bones.global_transform * bones.get_bone_global_rest(hips)).origin.y
	player.seek(player.get_animation(anim).length - 0.001, true)
	var across := _of(bones, "LeftUpLeg") - _of(bones, "RightUpLeg")
	var ahead := across.cross(Vector3.UP)
	man.rotation.y += deg_to_rad(float(_opt["final"])) - atan2(ahead.x, ahead.z)
	var there := str(_opt.get("place", "-7.4:-0.4"))
	var off := Vector3(float(there.get_slice(":", 0)), 0.0, float(there.get_slice(":", 1))) - _of(bones, "Hips")
	man.position += Vector3(off.x, 0.0, off.z)
	for i in range(roundi(player.get_animation(anim).length * 60.0) + 1):
		player.seek(minf(i / 60.0, player.get_animation(anim).length - 0.001), true)
		var at := _of(bones, "Hips").slide(Vector3.UP)
		_look = at if i == 0 else _look.lerp(at, 0.35)
		if i % int(_opt["every"]) == 0:
			_aim("")
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(str(_opt["out"]).path_join("film_%03d.jpg" % (100 + i)), 0.92)
	return {}


func _of(bones: Skeleton3D, bone: String) -> Vector3:
	return bones.global_transform * bones.get_bone_global_pose(bones.find_bone("mixamorig_" + bone)).origin


func _aim(_view: String) -> void:
	_camera.current = true
	var angle := deg_to_rad(float(_opt["final"]) + float(_opt["around"]))
	_camera.fov = 26.0 / float(_opt["near"])
	_camera.look_at_from_position(_look + Vector3(sin(angle), 0.0, cos(angle)) * float(_opt["far"]) + Vector3.UP * float(_opt["high"]),
		_look + Vector3.UP * float(_opt["aim"]), Vector3.UP)
