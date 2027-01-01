extends "res://tests/move_film.gd"
## One of his players goes along the way of a recorded person, twice: with the recording itself on his body (how=take), or moved by
## the game as it is today (how=now), the same way, speed and look at every moment. To choose which recordings are worth it.
##   python -I tools/players/style_moves.py <folder of the .bvh files> /tmp/style.json
##   godot ... res://tests/recording_film.tscn -- moves=/tmp/style.json case=side_left how=take body=man_0 out=/tmp/f views=right from=0 to=90 every=1
## fast=1.5: played so many times faster (the way too). guard=1: how=now with MATCH-UP held, as a defender. dump=x.json: the bones, for joints.py.
## Films and numbers only: nothing of it is in the game.

## Seconds over which the sway of his hips is taken out of his way.
const SMOOTH := 0.55


func _film(name: String) -> Dictionary:
	_opt.merge({"how": "take", "fast": "1", "guard": "0", "lead": "0.6", "moves": ""})
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(_opt["moves"])))
	var move: Dictionary = file["moves"][name]
	_clear()
	_ctx = MatchContext.new()
	_ctx.court = CourtData.load_court("cage_concrete")
	_ball = BALL_SCENE.instantiate()
	add_child(_ball)
	_ctx.ball = _ball.physics
	_ball.visible = false
	_ball.physics.place(Vector3(0.0, _ball.physics.radius, -40.0))
	var team := Team.new()
	team.attack_sign = 1.0
	team.tuning = AiTuning.for_difficulty("normal")
	var teams: Array[Team] = [team, Team.new()]
	teams[1].index = 1
	teams[1].tuning = team.tuning
	team.opponent = teams[1]
	teams[1].opponent = team
	var setup: Dictionary = MoveFilmCases.every()["run"]
	var id: String = setup["cast"].keys()[0]
	var p := _spawn(id, setup["cast"][id], teams, {"looks": {}, "bones": []})
	_cast[id] = p
	for one in teams:
		_ctx.add_team(one)
	if not str(_opt["body"]).is_empty():
		p._animator.model._model.free()
		p.use_model_body("res://assets/art/players/bodies/%s.glb" % _opt["body"])
	p.reset_to(Vector3.ZERO, Vector3.RIGHT)
	FrameRate.stop_watching()
	FrameRate.full_motion = true
	p.move(DT, _ctx.court, false)
	p.update_look(DT)
	var s := _skeleton(p)
	var hips := s.find_bone("mixamorig_Hips")
	if hips < 0:
		hips = p._animator.model._bones["Hips"]
	var ratio: float = s.get_bone_rest(hips).origin.y / float(file["rest"][1])
	var size := ratio * s.global_basis.get_scale().y
	# The way of the recorded person, at our man's size, seen from above: x ahead, z to his right.
	var fast := float(_opt["fast"])
	var count := int(floorf((move["hips"].size() - 1) / fast))
	var at: PackedVector2Array = []
	var yaw: PackedFloat32Array = []
	for i in range(count):
		var t := i * fast
		var k := int(t)
		var h := _triple(move["hips"][k]).lerp(_triple(move["hips"][k + 1]), t - k)
		at.append(Vector2(h.z, -h.x) * size)
		var q := _quad(move["turns"]["Hips"][k]) * p._animator.model._blender.rest_global[hips].get_rotation_quaternion().inverse()
		var look := q * Vector3.BACK
		yaw.append(atan2(look.x, look.z))
	for i in range(1, count):
		yaw[i] = yaw[i - 1] + wrapf(yaw[i] - yaw[i - 1], -PI, PI)
	var way := _smooth(at, int(SMOOTH / DT))
	var turned := _smooth_one(yaw, int(0.4 / DT))
	var record := {"bones": [], "frames": [], "ball": [], "action": [], "events": [], "facing": [], "speed": [], "inside": [], "held": []}
	for i in range(s.get_bone_count()):
		record["bones"].append(BoneNames.bare(s.get_bone_name(i)))
	var takes := str(_opt["how"]) == "take"
	# The game needs a moment to be on its way as the recording begins.
	var before := 0 if takes else int(float(_opt["lead"]) / DT)
	_look = Vector3(way[0].x, 0.0, way[0].y)
	_way = Vector3.RIGHT
	var soles := SoleMarks.new(s, p._animator.model._bones)
	var stood := []
	for n in range(before + count):
		var i := maxi(0, n - before)
		var v2 := (way[mini(i + 1, count - 1)] - way[maxi(i - 1, 0)]) / DT / float(maxi(1, mini(i + 1, count - 1) - maxi(i - 1, 0)))
		var v := Vector3(v2.x, 0.0, v2.y)
		var face := Vector3.RIGHT.rotated(Vector3.UP, turned[i])
		p.intent = PlayerIntent.new()
		if takes:
			p.position = Vector3(p.position.x, 0.0, p.position.z)
			for bone: String in move["turns"]:
				var b: int = p._animator.model._bones.get(bone, -1)
				if b < 0:
					continue
				var k := int(i * fast)
				s.set_bone_pose_rotation(b, _quad(move["turns"][bone][k]).slerp(_quad(move["turns"][bone][k + 1]), i * fast - k))
			var k := int(i * fast)
			var h := _triple(move["hips"][k]).lerp(_triple(move["hips"][k + 1]), i * fast - k)
			s.set_bone_pose_position(hips, Vector3(h.x * ratio, h.y * ratio, h.z * ratio))
			p._animator.model._bend_skin()
			if p._animator.model.dress != null:
				p._animator.model.dress.blow(DT, v, p._animator.model.way())
		else:
			p.position = Vector3(way[i].x, 0.0, way[i].y) + v * DT * float(n - before) * (1.0 if n < before else 0.0) - v * DT
			p.intent.move = v.normalized() * minf(1.0, v.length() / 4.0) if v.length() > 0.15 else Vector3.ZERO
			if v.length() > 0.3 and face.dot(v.normalized()) < 0.7 or str(_opt["guard"]) == "1":
				p.intent.face = face
				p.intent.match_up_held = str(_opt["guard"]) == "1"
			p.lead(v, face)
			p.move(DT, _ctx.court, false)
			p.update_look(DT)
		if n < before:
			continue
		_look = Vector3(way[i].x, 0.0, way[i].y)
		stood.append(soles.places())
		if not str(_opt["dump"]).is_empty():
			var row := []
			for bone in range(s.get_bone_count()):
				var g := s.global_transform * s.get_bone_global_pose(bone)
				var q := g.basis.get_rotation_quaternion()
				row.append_array([snappedf(g.origin.x, 0.00001), snappedf(g.origin.y, 0.00001), snappedf(g.origin.z, 0.00001), snappedf(q.x, 0.00001), snappedf(q.y, 0.00001), snappedf(q.z, 0.00001), snappedf(q.w, 0.00001)])
			record["frames"].append(row)
			record["ball"].append([0.0, -5.0, 0.0])
			record["held"].append(0)
			record["action"].append("")
			record["facing"].append(_round([face.x, face.z]))
			record["inside"].append(_inside(p))
			record["speed"].append(snappedf(v.length(), 0.001))
		if _camera != null and i >= int(_opt["from"]) and i <= int(_opt["to"]) and i % int(_opt["every"]) == 0:
			for view: String in str(_opt["views"]).split(","):
				_aim(view)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(str(_opt["out"]).path_join("%s_%s_%03d.jpg" % [name, view, i]), 0.92)
	# How fast the foot that carries him goes along the ground (the slower one: the other passes low over it), the middle one of all those
	# pictures, and how deep a sole goes into the ground.
	var goes: Array[float] = []
	for feet: Array in SoleMarks.judge(stood, 0.0, DT):
		var down := feet.filter(func(foot: Dictionary) -> bool: return foot["state"] in [SoleMarks.STANDS, SoleMarks.SLIDES_NOW])
		if not down.is_empty():
			goes.append(down.map(func(foot: Dictionary) -> float: return foot["slide"]).min())
	goes.sort()
	var deep := 0.0
	for feet: Array in stood:
		for foot: Array in feet:
			for part: Vector3 in foot:
				deep = maxf(deep, -part.y)
	print("RECORDING FILM %s %s %s: %d pictures, size %.3f, the foot on the ground goes %.2f m/s and sinks %.1f cm at most" % [name, _opt["how"], _opt["body"], count, size, goes[goes.size() / 2] if not goes.is_empty() else 0.0, deep * 100.0])
	return record


static func _triple(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _quad(a: Array) -> Quaternion:
	return Quaternion(a[0], a[1], a[2], a[3]).normalized()


## Each place, the mean of those around it (a bell `wide` pictures wide); the ends go on as they went.
static func _smooth(row: PackedVector2Array, wide: int) -> PackedVector2Array:
	var x: PackedFloat32Array = []
	var y: PackedFloat32Array = []
	for one in row:
		x.append(one.x)
		y.append(one.y)
	x = _smooth_one(x, wide)
	y = _smooth_one(y, wide)
	var out: PackedVector2Array = []
	for i in range(row.size()):
		out.append(Vector2(x[i], y[i]))
	return out


static func _smooth_one(row: PackedFloat32Array, wide: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = []
	var last := row.size() - 1
	for i in range(row.size()):
		var sum := 0.0
		var all := 0.0
		for k in range(-wide, wide + 1):
			var w := pow(cos(PI * 0.5 * k / float(wide + 1)), 2.0)
			var j := i + k
			var one := row[clampi(j, 0, last)]
			if j < 0:
				one = 2.0 * row[0] - row[mini(-j, last)]
			elif j > last:
				one = 2.0 * row[last] - row[maxi(2 * last - j, 0)]
			sum += one * w
			all += w
		out.append(sum / all)
	return out
