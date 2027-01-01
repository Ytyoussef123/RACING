class_name BoneNames
extends RefCounted
## Which bone is which: the bones of any skeleton that is known (data/config/bones.json), by our own names. A body (ClipBlender) or a
## recording (ClipTracks) whose bones are called otherwise fits without special work.

## Animation -> our name for each of its tracks, found once.
static var _tracks: Dictionary = {}


## `names`: all the bones of a skeleton. Each of them -> our name for it; the ones we have no name for keep theirs.
static func ours(names: PackedStringArray) -> Dictionary:
	var plain := {}
	for name in names:
		plain[name] = bare(name)
	var back := {}
	var theirs := _skeleton(plain.values())
	for our: String in theirs:
		back[theirs[our]] = our
	var out := {}
	for name in names:
		out[name] = back.get(plain[name], plain[name])
	return out


## The same for an animation: our name for the bone that each track moves ("" when it moves none).
static func of_tracks(anim: Animation) -> PackedStringArray:
	if not _tracks.has(anim):
		var names: PackedStringArray = []
		for track in range(anim.get_track_count()):
			var path := anim.track_get_path(track)
			names.append(str(path.get_subname(0)) if path.get_subname_count() > 0 else "")
		var known := ours(names)
		_tracks[anim] = PackedStringArray(Array(names).map(func(name: String) -> String: return known[name]))
	return _tracks[anim]


## Our name for each bone of a skeleton.
static func of_skeleton(skeleton: Skeleton3D) -> PackedStringArray:
	var names: PackedStringArray = []
	for i in range(skeleton.get_bone_count()):
		names.append(skeleton.get_bone_name(i))
	var known := ours(names)
	return PackedStringArray(Array(names).map(func(name: String) -> String: return known[name]))


## Without what some programs write before every name.
static func bare(bone: String) -> String:
	var name := bone.substr(bone.rfind(":") + 1)
	for before: String in _list("prefixes"):
		if name.begins_with(before):
			name = name.substr(before.length()).lstrip("_0123456789")
	return name


## The bones a body must have to be worn.
static func needed() -> Array:
	return _list("needed")


## Finger and end bones, and the helper bones of the joints: left in their rest pose.
static func is_detail(name: String) -> bool:
	for part: String in _list("details"):
		if name.contains(part):
			return true
	return false


## The first skeleton of the list that is all there ({}: none).
static func _skeleton(there: Array) -> Dictionary:
	var known: Dictionary = Config.get_value("bones", "skeletons", {})
	for kind: String in known:
		var bones: Dictionary = known[kind]
		if bones.values().all(func(name: String) -> bool: return there.has(name)):
			return bones
	return {}


static func _list(key: String) -> Array:
	return Config.get_value("bones", key, [])
