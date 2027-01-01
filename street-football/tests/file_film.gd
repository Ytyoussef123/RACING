extends "res://tests/kick_film.gd"
## Films a movement straight from its FBX (made on one of our men in Mixamo), with the light, the place and the cameras of
## kick_film, to set it beside the game: nothing of the game's own movement is in it.
##   xvfb-run -a -s "-screen 0 640x720x24" godot --path . --rendering-driver opengl3 --resolution 640x720 \
##     res://tests/file_film.tscn -- file=/tmp/shot.fbx contact=24.5 out=/tmp/file view=side,front from=-0.4 to=0.75 every=1
## contact: the picture (60 a second) at which the foot meets the ball; it has the number 499, as in kick_film (500: the ball has left).


func _film(name: String) -> void:
	if name != "shot":
		return
	var file := ""
	var contact := 24.5
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("file="):
			file = arg.get_slice("=", 1)
		elif arg.begins_with("contact="):
			contact = float(arg.get_slice("=", 1))
	var doc := FBXDocument.new()
	var state := FBXState.new()
	if doc.append_from_file(file, state) != OK:
		push_error("cannot read " + file)
		return
	var man := doc.generate_scene(state)
	add_child(man)
	var ours: Player = _game.ctx.teams[0].outfield()[0]
	for p: Player in _game.ctx.all_players:
		p.reset_to(Vector3(-18.0 + p.slot_index, 0.0, 11.0 if p.team.index == 0 else -11.0), Vector3.RIGHT)
	for p: Player in _game.ctx.teams[0].outfield():
		if BodyDress.is_photo(p.wears.model_scene().get_file().get_basename()):
			ours = p
			break
	_game.ctx.ball.place(Vector3(-15.0, _game.ctx.ball.radius, 12.5))
	_game._ball._show()
	var bones := ModelLibrary.find(man, "Skeleton3D") as Skeleton3D
	var hips := bones.find_bone("mixamorig_Hips")
	var player := ModelLibrary.find(man, "AnimationPlayer") as AnimationPlayer
	var anim := ""
	for one in player.get_animation_list():
		if anim.is_empty() or player.get_animation(one).get_track_count() > player.get_animation(anim).get_track_count():
			anim = one
	# As big as he is in the game.
	var tall := (bones.global_transform * bones.get_bone_global_rest(hips)).origin.y
	var body := ours._animator.model
	man.scale = Vector3.ONE * ((body._skeleton.global_transform * body._skeleton.get_bone_global_rest(body._bones["Hips"])).origin.y / tall)
	man.rotation.y = PI / 2.0
	# Only seek moves him: not the time the computer takes to draw.
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play(anim)
	print("FILE FILM %s: %s, %.2f s" % [file.get_file(), anim, player.get_animation(anim).length])
	var look := Vector3.INF
	var shift := Vector3.ZERO
	for off in range(roundi(_from * 60.0), roundi(_to * 60.0) + 1):
		player.seek(clampf((contact + off + 1.0) / 60.0, 0.0, player.get_animation(anim).length - 0.001), true)
		var at := bones.global_transform * bones.get_bone_global_pose(hips).origin
		if look == Vector3.INF:
			shift = Vector3(6.0 - at.x, 0.0, -at.z)
			man.position += shift
			at += shift
			look = Vector3(at.x, 0.0, 0.0)
		look = look.lerp(Vector3(at.x, 0.0, 0.0), 0.3)
		if off % _every == 0:
			for view in _views:
				await _picture(view, look, "file_%03d.jpg" % (500 + off))
