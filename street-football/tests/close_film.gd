extends Node
## Films a goal celebration from near (GoalCelebration, GroupHug, CelebrationCamera), without playing a match: the scorer and
## his teammates start from places as in an attack. From several sides at once, or with the camera of the game.
##   xvfb-run -a -s "-screen 0 640x480x24" godot --path . --rendering-driver opengl3 --resolution 640x480 \
##     res://tests/close_film.tscn -- out=/tmp/f way=celebrate who=moussa_kandere views=game,front,left,right,back from=60 to=400 every=6
## Headless with dump=<file.json>: every bone of the scorer and his teammates, 60 times a second, and what the camera sees.
## who: the scorer; spot: where he scores from (x,z; meters); mates: how far behind him they start (m); near: closer (2: twice);
## time=20: also draws each picture 20 times and prints how long one takes, to compare two versions (measures only).
## real=0: the light bodies (Settings, My players' models). copy=0: always the full models, 1, 2: always that lighter copy (LighterCopy).
## look: whom the side views follow (0: the scorer, 1..3: his teammates, g: the middle of the group); court; seed of the places: order.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0
const VIEWS := {"front": Vector3(0, 0, 1), "back": Vector3(0, 0, -1), "right": Vector3(1, 0, 0), "left": Vector3(-1, 0, 0),
	"front_right": Vector3(0.7, 0, 0.7), "front_left": Vector3(-0.7, 0, 0.7), "top": Vector3(0, 1, 0.01)}

var _opt := {"out": "", "way": "celebrate", "who": "moussa_kandere", "views": "game", "from": "0", "to": "100000", "every": "2", "spot": "16,3",
	"mates": "5", "near": "1", "look": "0", "dump": "", "court": "", "aim": "1.0", "team": "0", "order": "0", "set": "", "away": "", "after": "0", "real": "1", "time": "0", "copy": "-1"}
var _game: Node


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		_opt[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	for change in str(_opt["set"]).split(",", false):
		Config.get_section(change.get_slice(".", 0))[change.get_slice(".", 1).get_slice(":", 0)] = float(change.get_slice(":", 1))
	Settings.real_bodies = _opt["real"] == "1"
	LighterCopy.forced = int(_opt["copy"])
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 3
	MatchSetup.court_id = _opt["court"]
	MatchSetup.away_team_id = _opt["away"]
	var pictures := not str(_opt["out"]).is_empty()
	if pictures:
		DirAccess.make_dir_recursive_absolute(_opt["out"])
	_game = MATCH_SCENE.instantiate()
	add_child(_game)
	for i in range(3):
		await get_tree().process_frame
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	RenderingServer.render_loop_enabled = false
	for child in _game.get_children():
		if child is CanvasLayer:
			child.visible = false
	var ctx: MatchContext = _game.ctx
	for p in ctx.all_players:
		if p._animator.model == null:
			p.use_model_body()
		p.set_selected(false)
	await _film(ctx, ctx.teams[int(_opt["team"])], pictures)
	print("CLOSE FILM DONE")
	get_tree().quit()


func _film(ctx: MatchContext, team: Team, pictures: bool) -> void:
	RestartPlacer.kickoff(ctx, team.opponent)
	var spot := Vector3(float(str(_opt["spot"]).get_slice(",", 0)) * team.attack_sign, 0.0, float(str(_opt["spot"]).get_slice(",", 1)))
	var scorer: Player = RestartPlacer.most_attacking(team)
	for p in team.players:
		if p.profile.id == _opt["who"]:
			scorer = p
	var ahead := Vector3(team.attack_sign, 0.0, 0.0)
	scorer.reset_to(spot, ahead)
	scorer.motion.velocity = ahead * 3.0
	var mates := team.players.filter(func(p: Player) -> bool: return p != scorer and not p.is_keeper)
	for i in range(int(_opt["order"])):
		mates.append(mates.pop_front())
	var back := 1.0
	for p: Player in mates:
		back += float(_opt["mates"])
		p.reset_to(Vector3(spot.x - back * team.attack_sign, 0.0, -spot.z * 0.5 + (back - 7.0) * 0.8), ahead)
	ctx.ball.place(Vector3((ctx.court.half_length + 0.5) * team.attack_sign, 0.12, 0.5))
	var party := GoalCelebration.new(ctx, scorer, str(_opt["way"]))
	_game._celebration = party
	var camera: Camera3D = _game._camera
	var side := Camera3D.new()
	add_child(side)
	side.fov = 26.0
	camera.snap_to(ctx.ball.position, ctx.court)
	camera.party = CelebrationCamera.new(party, ctx.court)
	var cast: Array = [scorer] + mates
	var record := {"bones": [], "cast": [], "frames": [], "stage": [], "camera": [], "place": []}
	for p: Player in cast:
		record["cast"].append([p.profile.id, p.height, p.wears.model_scene()])
	for p: Player in cast:
		var bones := p._animator.model._skeleton
		record["bones"].append(range(bones.get_bone_count()).map(func(i: int) -> String: return ModelLibrary.short(bones.get_bone_name(i))))
	var frame := 0
	var look := scorer.position
	while frame < mini(int(_opt["to"]), 1500) and not party.over():
		frame += 1
		party.update(DT)
		for p in ctx.all_players:
			p.move(DT, ctx.court, false)
		PlayerCollisions.resolve(ctx)
		for p in ctx.all_players:
			p._show_at(Vector3.ZERO, p._yaw())
			p.update_look(DT)
		party.settle(DT)
		_game._follow(DT, 1.0)
		if not str(_opt["dump"]).is_empty():
			_record(record, cast, party, camera)
		if not pictures or frame < int(_opt["from"]) or (frame - int(_opt["from"])) % int(_opt["every"]) != 0:
			continue
		var at := scorer.position
		if str(_opt["look"]) == "g":
			at = (cast[0].position + cast[1].position) * 0.5
		elif int(_opt["look"]) > 0:
			at = (cast[int(_opt["look"])] as Player).position
		look = at
		for view in str(_opt["views"]).split(","):
			var from: Camera3D = camera
			if view != "game":
				from = side
				var eye := look + Vector3.UP * float(_opt["aim"])
				side.look_at_from_position(eye + ((VIEWS[view] as Vector3) + Vector3.UP * 0.12) * 5.6 / float(_opt["near"]), eye, Vector3.UP)
			from.make_current()
			# The places of this step reach the picture when the tree has gone round once.
			await get_tree().process_frame
			RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%04d.jpg" % [_opt["out"], view, frame], 0.9)
			var times: Array[float] = []
			for i in range(int(_opt["time"])):
				var began := Time.get_ticks_usec()
				RenderingServer.force_draw(false)
				get_viewport().get_texture().get_image()
				times.append((Time.get_ticks_usec() - began) / 1000.0)
			if not times.is_empty():
				times.sort()
				print("CLOSE FILM TIME %s %d: %.1f ms, %d triangles" % [view, frame, times[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	if not str(_opt["dump"]).is_empty():
		var file := FileAccess.open(_opt["dump"], FileAccess.WRITE)
		file.store_string(JSON.stringify(record))
		file.close()
	print("CLOSE FILM %s: %d pictures, stage %d, ran %.1f" % [_opt["way"], frame, party.stage, party.ran])


func _record(record: Dictionary, cast: Array, party: GoalCelebration, camera: Camera3D) -> void:
	var all := []
	var places := []
	for p: Player in cast:
		var s: Skeleton3D = p._animator.model._skeleton
		var row := []
		for bone in range(s.get_bone_count()):
			var g := s.global_transform * s.get_bone_global_pose(bone)
			var q := g.basis.get_rotation_quaternion()
			for v: float in [g.origin.x, g.origin.y, g.origin.z, q.x, q.y, q.z, q.w]:
				row.append(snappedf(v, 0.00001))
		all.append(row)
		places.append([snappedf(p.position.x, 0.0001), snappedf(p.position.z, 0.0001), snappedf(p._yaw(), 0.0001), p._animator.action, p.gesture])
	record["frames"].append(all)
	record["place"].append(places)
	record["stage"].append(party.stage)
	var c := camera.global_transform
	record["camera"].append([c.origin.x, c.origin.y, c.origin.z, -c.basis.z.x, -c.basis.z.y, -c.basis.z.z, camera.fov])
