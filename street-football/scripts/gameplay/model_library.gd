class_name ModelLibrary
extends RefCounted
## Reads the 3D files of the skinned body (ModelBody): the GLB exported by MotionForge Studio, whose
## movements are found by name, and the moment each movement's ball ("Ballon") leaves the foot.
## Older single-movement files (FBX) are still read whole. Every file is read once for all players.

static var _animations: Dictionary = {}
## GLB path -> {movement name: Animation}, read once.
static var _libraries: Dictionary = {}
## Animation -> the time its ball leaves the foot (-1: no ball), found once.
static var _kicks: Dictionary = {}
## GLB path -> hips height of its skeleton, read once.
static var _hips: Dictionary = {}
## [Animation, degrees] -> the same movement turned (turned).
static var _turned: Dictionary = {}


static func find(node: Node, type: String) -> Node:
	if node.is_class(type):
		return node
	for child in node.get_children():
		var found := find(child, type)
		if found != null:
			return found
	return null


static func load_scene(path: String) -> PackedScene:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as PackedScene


## The animation of a file, loaded once for all players.
static func animation(path: String) -> Animation:
	if not _animations.has(path):
		_animations[path] = _load_animation(path)
	return _animations[path]


## The animation of an imported file with the most tracks (the real take).
static func _load_animation(path: String) -> Animation:
	var scene := load_scene(path)
	if scene == null:
		return null
	var node := scene.instantiate()
	var player := find(node, "AnimationPlayer") as AnimationPlayer
	var best: Animation = null
	if player != null:
		for anim_name in player.get_animation_list():
			var anim := player.get_animation(anim_name)
			if anim_name != "RESET" and (best == null or anim.get_track_count() > best.get_track_count()
					or (anim.get_track_count() == best.get_track_count() and str(anim_name).contains("mixamo"))):
				best = anim
	node.free()
	return best


## A movement of a GLB by its name (all of them read once per file).
static func animation_named(path: String, anim_name: String) -> Animation:
	if not _libraries.has(path):
		var found := {}
		var scene := load_scene(path)
		if scene != null:
			var node := scene.instantiate()
			var player := find(node, "AnimationPlayer") as AnimationPlayer
			if player != null:
				for full_name in player.get_animation_list():
					var anim := player.get_animation(full_name)
					var own := str(full_name).get_slice("/", str(full_name).get_slice_count("/") - 1)
					ClipCleaner.clean(anim, own)
					found[str(full_name)] = anim
					found[own] = anim
			node.free()
		_libraries[path] = found
	return _libraries[path].get(anim_name, null)


## The same movement facing another way: the hips turned by `degrees` (+ to his left). Made once.
static func turned(anim: Animation, degrees: float) -> Animation:
	if degrees == 0.0:
		return anim
	var key := [anim, degrees]
	if not _turned.has(key):
		var copy: Animation = anim.duplicate(true)
		var turn := Quaternion(Vector3.UP, deg_to_rad(degrees))
		for track in range(copy.get_track_count()):
			var path := copy.track_get_path(track)
			if copy.track_get_type(track) != Animation.TYPE_ROTATION_3D or path.get_subname_count() == 0 \
					or short(str(path.get_subname(0))) != "Hips":
				continue
			for i in range(copy.track_get_key_count(track)):
				copy.track_set_key_value(track, i, turn * (copy.track_get_key_value(track, i) as Quaternion))
		_turned[key] = copy
	return _turned[key]


## A movement that turns round, without its turn: `heading` ([moment, degrees to his left]...) is taken out of
## the hips, so that he always looks ahead; the game turns the body (TurnBack). Made once.
static func headed(anim: Animation, heading: Array) -> Animation:
	if not _turned.has(anim):
		var copy: Animation = anim.duplicate(true)
		for track in range(copy.get_track_count()):
			var path := copy.track_get_path(track)
			if copy.track_get_type(track) != Animation.TYPE_ROTATION_3D or path.get_subname_count() == 0 \
					or short(str(path.get_subname(0))) != "Hips":
				continue
			for i in range(copy.track_get_key_count(track)):
				var back := Quaternion(Vector3.UP, -deg_to_rad(heading_at(heading, copy.track_get_key_time(track, i))))
				copy.track_set_key_value(track, i, back * (copy.track_get_key_value(track, i) as Quaternion))
		_turned[anim] = copy
	return _turned[anim]


## The heading (degrees) at a moment of the movement.
static func heading_at(heading: Array, at: float) -> float:
	for i in range(1, heading.size()):
		if at < float(heading[i][0]):
			return remap(maxf(at, float(heading[i - 1][0])), float(heading[i - 1][0]), float(heading[i][0]), float(heading[i - 1][1]), float(heading[i][1]))
	return float(heading[-1][1])


## The movements of body.json model_clips: action -> its entry plus "animation". An entry has "anim"
## (movement name in the GLB) or "file" (in `folder`), "scene" (a GLB other than `pack`), "start" (s),
## "rate", "clock" ([seconds, moment of the recording]..., instead of start and rate), "turn_degrees" (turned),
## "heading" (headed), "out" (share of the action where it fades), "start_at_kick" (start when its ball leaves).
static func clips(entries: Dictionary, pack: String, folder: String) -> Dictionary:
	var found := {}
	for action: String in entries:
		var setup: Dictionary = (entries[action] as Dictionary).duplicate()
		var anim: Animation = animation_named(str(setup.get("scene", pack)), str(setup["anim"])) if setup.has("anim") \
			else animation(folder + str(setup.get("file", "")))
		if anim == null:
			continue
		if bool(setup.get("start_at_kick", false)) and kick_time(anim) >= 0.0:
			setup["start"] = kick_time(anim) - float(setup.get("before_kick", 0.0))
		setup["animation"] = headed(anim, setup["heading"]) if setup.has("heading") else turned(anim, float(setup.get("turn_degrees", 0.0)))
		found[action] = setup
	return found


## When the movement's ball ("Ballon") first moves fast (model_kick_speed m/s): the kick. -1
## when the movement has no ball.
static func kick_time(anim: Animation) -> float:
	if _kicks.has(anim):
		return _kicks[anim]
	var result := -1.0
	for track in range(anim.get_track_count()):
		var path := str(anim.track_get_path(track))
		if anim.track_get_type(track) != Animation.TYPE_POSITION_3D or not path.get_slice(":", 0).ends_with("Ballon"):
			continue
		var step := 1.0 / 60.0
		var fast := float(_cfg("model_kick_speed", 2.0))
		var before := anim.position_track_interpolate(track, 0.0)
		var t := step
		while t <= anim.length:
			var now := anim.position_track_interpolate(track, t)
			if Vector2(now.x - before.x, now.z - before.z).length() / step > fast:
				result = t - step
				break
			before = now
			t += step
		break
	_kicks[anim] = result
	return result


## "mixamorig:LeftArm", "mixamorig_LeftArm" or "mixamorigLeftArm" -> "LeftArm".
static func short(bone: String) -> String:
	var short_name := bone.substr(bone.rfind(":") + 1)
	if short_name.begins_with("mixamorig"):
		short_name = short_name.substr(9).lstrip("_0123456789")
	return short_name


## Hips height in the skeleton the movements were made for (its units): a body of another size
## scales the movements' hips heights by it.
static func hips_height(path: String) -> float:
	if not _hips.has(path):
		_hips[path] = 1.0
		var scene := load_scene(path)
		if scene != null:
			var node := scene.instantiate()
			var skeleton := find(node, "Skeleton3D") as Skeleton3D
			for i in range(skeleton.get_bone_count() if skeleton != null else 0):
				if short(skeleton.get_bone_name(i)) == "Hips":
					_hips[path] = maxf(0.001, skeleton.get_bone_rest(i).origin.y)
					break
			node.free()
	return _hips[path]


static func _cfg(key: String, fallback: Variant) -> Variant:
	return Config.get_value("body", key, fallback)
