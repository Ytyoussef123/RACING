class_name ClipBlender
extends RefCounted
## Puts recorded movements on a skeleton's pose: reads a movement at a time, mirrors it left to
## right if asked, and blends it into the bones' local turns (ModelBody).

var skeleton: Skeleton3D
## Bone short name -> index.
var bones: Dictionary = {}
## Bones posed every frame (no fingers, no end bones: not seen at match distance), parents first.
var active: Array[int] = []
var rest_local: Array[Basis] = []
var rest_global: Array[Basis] = []
var parents: Array[int] = []

var _opposite: Array[int] = []
var _hips: int = -1

## Animation -> its tracks for the posed bones: [[track, bone, is_position]...], found once.
static var _tracks: Dictionary = {}


## False when the skeleton is not a full Mixamo body.
func setup(new_skeleton: Skeleton3D) -> bool:
	skeleton = new_skeleton
	for i in range(skeleton.get_bone_count()):
		var key := ModelLibrary.short(skeleton.get_bone_name(i))
		# A second copy of a bone (one per skinned mesh, nested in the first): it follows the first.
		if not _is_alias(i) and not bones.has(key):
			bones[key] = i
	for key in ["Hips", "Spine", "Neck", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg",
			"RightFoot", "RightToeBase", "LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]:
		if not bones.has(key):
			return false
	_hips = bones["Hips"]
	for i in range(skeleton.get_bone_count()):
		rest_local.append(skeleton.get_bone_rest(i).basis.orthonormalized())
		rest_global.append(skeleton.get_bone_global_rest(i).basis.orthonormalized())
		parents.append(skeleton.get_bone_parent(i))
		var bone_name := ModelLibrary.short(skeleton.get_bone_name(i))
		var other := bone_name.replace("Left", "Right") if bone_name.contains("Left") else bone_name.replace("Right", "Left")
		_opposite.append(int(bones.get(other, i)))
		if not _is_detail(bone_name) and not _is_alias(i):
			active.append(i)
	return true


## Blends the clip's bone turns at `at` seconds into `locals` with weight w (mirrored left to
## right if asked). Returns the clip's hips height, times `ratio` (or `hips_y` when it has none).
func blend(locals: Array[Quaternion], anim: Animation, at: float, w: float, mirror: bool, hips_y: float, ratio: float) -> float:
	var height := hips_y
	var sampled := {}
	for entry in _tracks_of(anim):
		if entry[2]:
			# Only the height: the player's place on the court is the game's.
			if entry[1] == _hips:
				height = anim.position_track_interpolate(entry[0], at).y * ratio
		else:
			sampled[entry[1]] = anim.rotation_track_interpolate(entry[0], at)
	if mirror:
		sampled = _mirrored(sampled)
	if w >= 1.0:
		for bone: int in sampled:
			locals[bone] = sampled[bone]
		return height
	for bone: int in sampled:
		locals[bone] = locals[bone].slerp(sampled[bone], w)
	return lerpf(hips_y, height, w)


## Brings the collarbones down by `angle` (radians), the arms keeping their direction: the bodies are
## modelled with level arms, and hanging arms would leave square, padded shoulders.
func slope_shoulders(locals: Array[Quaternion], angle: float, back: float = 0.0) -> void:
	for side in ["Left", "Right"]:
		var shoulder := int(bones.get(side + "Shoulder", -1))
		if shoulder < 0:
			continue
		var axis: Vector3 = rest_global[shoulder].inverse() * Vector3(0.0, 0.0, -1.0 if side == "Left" else 1.0)
		var down := Quaternion(axis.normalized(), angle)
		if back != 0.0:
			var up: Vector3 = rest_global[shoulder].inverse() * Vector3(0.0, 1.0 if side == "Left" else -1.0, 0.0)
			down = Quaternion(up.normalized(), back) * down
		locals[shoulder] = locals[shoulder] * down
		locals[bones[side + "Arm"]] = down.inverse() * locals[bones[side + "Arm"]]


## The same pose seen in a mirror: each bone takes the mirrored turn of its opposite bone.
func _mirrored(sampled: Dictionary) -> Dictionary:
	var flip := Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
	var turned := {}
	var globals := {}
	for i in active:
		var parent_basis: Basis = globals.get(parents[i], Basis.IDENTITY)
		globals[i] = parent_basis * (Basis(sampled[i] as Quaternion) if sampled.has(i) else rest_local[i])
		turned[i] = (globals[i] as Basis) * rest_global[i].inverse()
	var out := {}
	var mirrored_globals := {}
	for i in active:
		var parent_basis: Basis = mirrored_globals.get(parents[i], Basis.IDENTITY)
		var global_basis: Basis = (flip * (turned.get(_opposite[i], Basis.IDENTITY) as Basis) * flip) * rest_global[i]
		mirrored_globals[i] = global_basis
		out[i] = (parent_basis.inverse() * global_basis).get_rotation_quaternion()
	return out


## The tracks of an animation that move a posed bone (found once per animation).
func _tracks_of(anim: Animation) -> Array:
	if _tracks.has(anim):
		return _tracks[anim]
	var list: Array = []
	for track in range(anim.get_track_count()):
		var path := anim.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var name_key := ModelLibrary.short(str(path.get_subname(0)))
		if not bones.has(name_key) or _is_detail(name_key):
			continue
		var kind := anim.track_get_type(track)
		if kind == Animation.TYPE_ROTATION_3D or kind == Animation.TYPE_POSITION_3D:
			list.append([track, int(bones[name_key]), kind == Animation.TYPE_POSITION_3D])
	_tracks[anim] = list
	return list


## Finger and end bones: left in their rest pose. The helper bones of the joints ("...Half"): JointHelpers.
static func _is_detail(bone_name: String) -> bool:
	for part in ["Thumb", "Index", "Middle", "Ring", "Pinky", "_End", "End", "Half"]:
		if bone_name.contains(part):
			return true
	return false


## A copy of its parent bone (same name, no offset): skinned meshes exported by MotionForge
## (three.js) have one set of bones each, the second nested in the first.
func _is_alias(bone: int) -> bool:
	var parent := skeleton.get_bone_parent(bone)
	if parent < 0:
		return false
	var rest := skeleton.get_bone_rest(bone)
	return skeleton.get_bone_name(bone).begins_with(skeleton.get_bone_name(parent)) \
		and rest.origin.length() < 0.001 and rest.basis.is_equal_approx(Basis.IDENTITY)
