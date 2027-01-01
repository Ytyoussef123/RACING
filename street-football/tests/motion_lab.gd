extends Node3D
## Motion lab: plays one situation at a time with the real game code (a pass and its control, a shot,
## a standing tackle, a shoulder duel...), with only the players it needs, and writes what every bone
## and the ball do, 30 times a second, to a JSON file. The viewer page plays that file in 3D, so each
## movement can be looked at alone, slowly and from any side (see docs/features/motion-lab.md).
##
##   godot --headless --path . res://tests/motion_lab.tscn -- out=/tmp/lab.json [only=tackle_won,shot] [star=DEF]
##
## star=DEF, star=WING, star=moussa_kandere...: the man the user made for that role (body.json home_men) plays the part each
## situation is about.
##
## Situations with luck in them (tackles, duels, saves) are replayed with other seeds until they end
## the way their name says ("want").

const DT := 1.0 / 60.0
const EVERY := 2
## Whose name, size and number the user's men take here.
const STAR_PLAYERS := {"DEF": "malik_obadunmi", "WING": "jaylen_marchbanks", "moussa_kandere": "moussa_kandere"}
const STAR_NUMBERS := {"DEF": 4, "WING": 11, "moussa_kandere": 10}
const MAX_SEEDS := 80
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const BALL_SCENE := preload("res://scenes/ball/ball.tscn")

var _ctx: MatchContext
var _ball: Ball
var _cast: Dictionary = {}
var _cases: MotionLabCases = MotionLabCases.new()
var _events: Array = []
## Who is played by the user's man in this situation ("" = nobody), and the role of that man.
var _star := ""
var _star_role := ""


func _ready() -> void:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	var only: PackedStringArray = str(options.get("only", "")).split(",", false)
	_star_role = str(options.get("star", ""))
	var out := {"fps": 60 / EVERY, "bones": [], "looks": {}, "cases": {}}
	var failures := 0
	for name: String in MotionLabCases.ALL:
		if not only.is_empty() and not only.has(name):
			continue
		var setup: Dictionary = MotionLabCases.ALL[name]
		_star = MotionLabCases.about(name) if not _star_role.is_empty() else ""
		# The roulette is only for those who know it.
		if name == "roulette" and not _star.is_empty() and not Roster.player(STAR_PLAYERS[_star_role]).special_skills.has("roulette"):
			_star = ""
		var record := {}
		for number in range(MAX_SEEDS):
			record = _play(setup, number + 1, out)
			if not setup.has("want") or _seen(str(setup["want"])):
				break
			record = {}
		print("LAB %s: %s" % [name, "%d frames, events %s" % [(record["ball"] as Array).size(), _event_list()] if not record.is_empty() else "never happened"])
		if record.is_empty():
			failures += 1
		else:
			out["cases"][name] = record
	var file := FileAccess.open(str(options.get("out", "user://motion_lab.json")), FileAccess.WRITE)
	file.store_string(JSON.stringify(out))
	file.close()
	print("MOTION LAB DONE: %d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)


## Plays a situation from the start with this seed; returns its frames.
func _play(setup: Dictionary, number: int, out: Dictionary) -> Dictionary:
	_clear()
	_ctx = MatchContext.new()
	_ctx.court = CourtData.load_court("cage_concrete")
	_ctx.rng.seed = number
	_ball = BALL_SCENE.instantiate()
	add_child(_ball)
	_ctx.ball = _ball.physics
	var teams: Array[Team] = [Team.new(), Team.new()]
	for i in range(2):
		teams[i].index = i
		teams[i].attack_sign = 1.0 if i == 0 else -1.0
		teams[i].tuning = AiTuning.for_difficulty("normal")
		teams[i].opponent = teams[1 - i]
	for id: String in setup["cast"]:
		_cast[id] = _spawn(id, setup["cast"][id], teams, out)
	for team in teams:
		_ctx.add_team(team)
	var holder: Player = _cast.get("A")
	_ball.physics.place(holder.position + holder.motion.facing * 0.48 + Vector3.UP * _ball.physics.radius)
	_ctx.possession.take(holder, _ball.physics)
	var record := {"ball": [], "cast": {}, "events": []}
	for id: String in _cast:
		record["cast"][id] = {"at": [], "turn": [], "hips": [], "bones": []}
	_events = []
	var skip := int(setup.get("skip", 0))
	for i in range(skip + int(setup["frames"])):
		_step(setup["play"], i)
		if i >= skip and (i - skip) % EVERY == 0:
			_write(record)
	for event in _events:
		record["events"].append([snappedf((float(event[0]) - skip) * DT, 0.001), event[1]])
	return record


func _clear() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_cast.clear()


func _spawn(id: String, who: Dictionary, teams: Array[Team], out: Dictionary) -> Player:
	var index := int(who["team"])
	var data: TeamData = Roster.team(["concrete_kings", "harbor_hounds"][index])
	var keeper := bool(who.get("keeper", false))
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.set_process(false)
	p.team = teams[index]
	p.is_keeper = keeper
	var star := id == _star
	var name_id: String = STAR_PLAYERS[_star_role] if star else str(who["who"])
	p.wears.apply_profile(Roster.player(name_id), "GK" if keeper else "MID", STAR_NUMBERS[_star_role] if star else int(who["number"]))
	var human := BodyDress.home_man(_star_role) if star else p.wears.model_scene()
	p.use_model_body(human)
	teams[index].players.append(p)
	if keeper:
		teams[index].keeper = p
	p.reset_to(who["at"], who.get("facing", Vector3.RIGHT))
	# The same stride every time, so two versions can be compared.
	p._animator.model.stride._phase = float(who.get("phase", 0.0))
	p._animator.model._clock = 1.0
	p._animator.model._idle = "idle"
	p._animator._clock = 1.0
	var look := "star" if star else name_id
	p.set_meta("look", look)
	if not (out["looks"] as Dictionary).has(look):
		_describe(p, look, data.kit_style(false, keeper), out, human)
	return p


## What the viewer needs to dress him, and the bones' names (the same for every body).
func _describe(p: Player, key: String, kit: Dictionary, out: Dictionary, human: String = "") -> void:
	var id := p.profile.id
	var look := {"name": p.display_name, "number": p.number, "keeper": p.is_keeper, "height": p.height,
		"body": (human if not human.is_empty() else p.wears.model_scene()).get_file().get_basename(),
		"skin": BodyDress.lit_skin(p.wears._skin()).to_html(false), "hair": BodyDress.lit_hair(p.profile.look_color("hair", Color.BLACK)).to_html(false),
		"hair_style": str(p.profile.look.get("hair_style", "short")), "boots": PlayerRig.boot_color_for(id).to_html(false),
		"pattern": maxi(0, (Config.get_value("body", "kit_patterns", ["plain"]) as Array).find(str(kit.get("pattern", "plain"))))}
	for part in ["shirt", "trim", "shorts", "socks"]:
		look[part] = (kit[part] as Color).to_html(false)
	var scalps: Dictionary = Config.get_value("body", "human_scalp", {})
	look["scalp"] = float(scalps.get(look["hair_style"], 0.9))
	var beards: Array = Config.get_value("body", "human_beards", [0.0])
	look["beard"] = float(beards[absi(hash(id + "beard")) % beards.size()])
	var eye := BodyDress.eye_tint(id, p.wears._skin())
	look["eye"] = [eye.x, eye.y, eye.z]
	var face := BodyDress.face_shape(id)
	look["face"] = [face.x, face.y, face.z, face.w]
	look["build"] = BodyDress.build_of(p.strength)
	if BodyDress.is_photo(look["body"]):
		look["own"] = (Config.get_value("body", "photo_own", []) as Array).has(look["body"])
		look["tone"] = Config.get_value("body", "photo_tone", [])
		look["skin"] = BodyDress.lit_skin(BodyDress.photo_skin(id)).to_html(false)
	out["looks"][key] = look
	if (out["bones"] as Array).is_empty():
		var s := _skeleton(p)
		for i in range(s.get_bone_count()):
			out["bones"].append(ModelLibrary.short(s.get_bone_name(i)))


## One game step, in the order of match.gd: intents, moves, collisions, ball handling, ball, looks.
func _step(play: String, i: int) -> void:
	for id: String in _cast:
		(_cast[id] as Player).intent = PlayerIntent.new()
	_cases.call(play, _cast, _ctx, i)
	for p in _ctx.all_players:
		DribbleAssist.adjust(p, _ctx)
		p.reception.guide(p, _ctx, DT)
		p.move(DT, _ctx.court, _ctx.possession.holder == p)
	PlayerCollisions.resolve(_ctx)
	for team in _ctx.teams:
		if team.keeper != null:
			KeeperAI.try_save(team.keeper, _ctx)
	for p in _ctx.all_players:
		p.handling.update(DT, p, _ctx)
	_ball.simulate(DT, _ctx.court)
	for e in _ctx.events:
		_events.append([i, str(e["kind"]) + str(e.get("label", ""))])
	_ctx.events.clear()
	for p in _ctx.all_players:
		var before := p._animator.action
		p.update_look(DT)
		if not p._animator.action.is_empty() and p._animator.action_time <= DT * 1.5 and before == p._animator.action:
			_events.append([i, "%s:%s" % [_cast.find_key(p), before]])


func _write(record: Dictionary) -> void:
	var b := _ball.physics.position
	var q := (_ball.get_node("Visual") as Node3D).basis.get_rotation_quaternion()
	record["ball"].append(_round([b.x, b.y, b.z, q.x, q.y, q.z, q.w]))
	for id: String in _cast:
		var s := _skeleton(_cast[id])
		var to_world := s.global_transform
		var list: Dictionary = record["cast"][id]
		var turn := to_world.basis.get_rotation_quaternion()
		list["scale"] = to_world.basis.get_scale().y
		list["who"] = (_cast[id] as Player).get_meta("look")
		list["at"].append(_round([to_world.origin.x, to_world.origin.y, to_world.origin.z]))
		list["turn"].append(_round([turn.x, turn.y, turn.z, turn.w]))
		var hips := s.get_bone_pose_position(s.find_bone("mixamorig_Hips"))
		list["hips"].append(_round([hips.x, hips.y, hips.z]))
		var bones: Array = []
		for bone in range(s.get_bone_count()):
			var r := s.get_bone_pose_rotation(bone).normalized()
			bones.append_array([r.x, r.y, r.z, r.w])
		list["bones"].append(_round(bones))


func _seen(want: String) -> bool:
	if want.begins_with("!"):
		return not _seen(want.substr(1))
	return _events.any(func(e: Array) -> bool: return str(e[1]) == want)


func _event_list() -> String:
	return ", ".join(_events.map(func(e: Array) -> String: return "%.2f %s" % [float(e[0]) * DT, e[1]]))


static func _skeleton(p: Player) -> Skeleton3D:
	return ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D


static func _round(values: Array) -> Array:
	return values.map(func(v: float) -> float: return snappedf(v, 0.0001))
