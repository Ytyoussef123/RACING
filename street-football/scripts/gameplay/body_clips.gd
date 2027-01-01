class_name BodyClips
extends RefCounted
## The recorded movements a man can play, sized for his body (body.json model_clips): how long each is, what it keeps of its own, where its hips
## are beside his feet.

var _clips: Dictionary = {}
var _setups: Dictionary = {}


## The recorded movements, with this body's hips height over the one of their skeleton.
func _load_clips(b: ModelBody, pack: String) -> void:
	_setups = ModelLibrary.clips(ModelBody._cfg("model_clips", {}), pack, str(ModelBody._cfg("model_folder", "")))
	for action: String in _setups:
		var setup: Dictionary = _setups[action]
		_clips[action] = setup["animation"]
		b._blender.know(setup["animation"])
		setup["hips_ratio"] = b._skeleton.get_bone_rest(b._bones["Hips"]).origin.y / ModelLibrary.hips_height(str(setup.get("scene", pack)))
	if not (ModelBody._cfg("model_gaits", []) as Array).is_empty():
		b.stride._stride_size = float((_setups[str(ModelBody._cfg("model_gaits", [])[0]["clip"])] as Dictionary)["hips_ratio"]) * b._unit


func length_of(action: String) -> float:
	return (_clips[action] as Animation).length if _clips.has(action) else 0.0


func has_clip(action: String) -> bool:
	return _clips.has(action)


## The movement keeps something of its own that is held back in the others ("own_arms" in body.json: his arms as high as
## recorded, and no lean of the run added to his own).
func keeps(action: String, what: String) -> bool:
	return _setups.has(action) and bool((_setups[action] as Dictionary).get(what, false))


## His size beside the skeleton of `action`'s movement (m of the world for one of the movement).
func size_for(b: ModelBody, action: String) -> float:
	return float((_setups[action] as Dictionary)["hips_ratio"]) * b._unit if _setups.has(action) else 1.0


## How far his hips are from his place at this moment of a movement on the spot (world, flat): over the feet, as recorded.
func hips_beside(b: ModelBody, action: String, at: float, mirror: bool) -> Vector3:
	if not _clips.has(action):
		return Vector3.ZERO
	var there := b._blender.hips_beside(_clips[action], at) * float((_setups[action] as Dictionary)["hips_ratio"])
	return b._skeleton.global_basis * Vector3(-there.x if mirror else there.x, 0.0, there.y)


## The entry of a recorded movement (body.json model_clips).
func setup_of(action: String) -> Dictionary:
	return _setups[action]
