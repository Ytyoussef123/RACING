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
## The hips and the bones of the legs.
var _below: Dictionary = {}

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
	for key: String in ["Hips", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]:
		if bones.has(key):
			_below[bones[key]] = true
	return true


## The hips or a bone of the legs.
func is_below(bone: int) -> bool:
	return _below.has(bone)


## Blends the clip's bone turns at `at` seconds into `locals` with weight w (mirrored left to
## right if asked). Returns the clip's hips height, times `ratio` (or `hips_y` when it has none).
## `below`: how much of that the hips and the legs take (0: they keep the steps they have). `upright`: then the
## hips turn and lean as in the clip all the same, under them the legs keep the way they had.
func blend(locals: Array[Quaternion], anim: Animation, at: float, w: float, mirror: bool, hips_y: float, ratio: float, below: float = 1.0, upright: bool = false) -> float:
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
	if w >= 1.0 and below >= 1.0:
		for bone: int in sampled:
			locals[bone] = sampled[bone]
		return height
	var hips := locals[_hips]
	for bone: int in sampled:
		locals[bone] = locals[bone].slerp(sampled[bone], w * below if _below.has(bone) else w)
	if upright and sampled.has(_hips):
		var legs := locals[_hips]
		locals[_hips] = hips.slerp(sampled[_hips], w)
		for key: String in ["LeftUpLeg", "RightUpLeg"]:
			locals[bones[key]] = (locals[_hips].inverse() * legs * locals[bones[key]]).normalized()
	return lerpf(hips_y, height, w * below)


## Where the clip's hips are beside where they stand at rest (x, z: skeleton units, not sized to this body): the game
## leaves it out, but for a movement on the spot his hips go over his feet (WarmUp).
func hips_beside(anim: Animation, at: float) -> Vector2:
	for entry in _tracks_of(anim):
		if entry[2] and entry[1] == _hips:
			var there := anim.position_track_interpolate(entry[0], at)
			return Vector2(there.x, there.z)
	return Vector2.ZERO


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


## A back bends and turns along its whole length: what one level does more than its part goes to the two others, beyond
## `free` (radians). The recordings folded the lowest joint alone, up to 86 degrees, and the belly was a corner.
## The chest keeps its direction. What the whole back does beyond a person's (`most`: back, front, turn, side; radians)
## the pelvis does with the chest: it tipped far forward under a chest that stayed up, and he had a hollow back. The
## legs keep their direction.
func share_spine(locals: Array[Quaternion], free: float, most: Vector4) -> void:
	var levels: Array[int] = []
	for key: String in ["Spine", "Spine1", "Spine2"]:
		if not bones.has(key):
			return
		levels.append(bones[key])
	# Each level's turn from the standing body, in its axes.
	var turns: Array[Vector3] = []
	var whole := Quaternion.IDENTITY
	var mean := Vector3.ZERO
	for bone in levels:
		var above := rest_global[parents[bone]].get_rotation_quaternion()
		var own := above * locals[bone] * rest_global[bone].get_rotation_quaternion().inverse()
		whole = whole * own
		var turn := PoseCarry._vector(own)
		turns.append(turn)
		mean += turn / 3.0
	var uneven := 0.0
	for turn in turns:
		uneven = maxf(uneven, (turn - mean).length())
	var asked := PoseCarry._vector(whole)
	var held := Vector3(JointLimits._soft(asked.x, most.x if asked.x < 0.0 else most.y), JointLimits._soft(asked.y, most.z), JointLimits._soft(asked.z, most.w))
	if uneven <= free * 0.7 and held.is_equal_approx(asked):
		return
	if not held.is_equal_approx(asked):
		var hips_above := rest_global[_hips].get_rotation_quaternion()
		var top := Quaternion.IDENTITY if parents[_hips] < 0 else rest_global[parents[_hips]].get_rotation_quaternion()
		var pelvis := top * locals[_hips] * hips_above.inverse()
		var now := PoseCarry._turn(held)
		var moved := (pelvis * whole * now.inverse()).normalized()
		var legs := moved.inverse() * pelvis
		for key: String in ["LeftUpLeg", "RightUpLeg"]:
			var thigh: int = bones[key]
			locals[thigh] = (hips_above.inverse() * legs * hips_above * locals[thigh]).normalized()
		locals[_hips] = (top.inverse() * moved * hips_above).normalized()
		whole = now
	var kept := JointLimits._soft(uneven, free) / maxf(uneven, 0.0001)
	var shared: Array[Quaternion] = []
	for turn in turns:
		shared.append(PoseCarry._turn(mean + (turn - mean) * kept))
	# What the sharing changed in the chest's direction, given back a third to each.
	for step in range(4):
		var now := shared[0] * shared[1] * shared[2]
		var gap := PoseCarry._vector(whole * now.inverse())
		if gap.length() < 0.001:
			break
		var above := Quaternion.IDENTITY
		for k in range(3):
			# The gap is seen from the hips: each level takes its third there.
			shared[k] = above.inverse() * PoseCarry._turn(gap / 3.0) * above * shared[k]
			above = above * shared[k]
	for k in range(3):
		var bone := levels[k]
		locals[bone] = (rest_global[parents[bone]].get_rotation_quaternion().inverse() * shared[k] * rest_global[bone].get_rotation_quaternion()).normalized()


## The collarbones go with the arms, as a person's do: down when the arm hangs, up when it is lifted. The recordings
## kept them up (he stood with his shoulders 3 cm too high, as if in a jacket on its hanger) and left them there when
## the arm went over the head (the shoulder folded). The arms keep their direction. `share`: how much of it (0..1),
## `hang`: how far the collarbone points down with the arm down (degrees, as on their models), `free`: degrees an arm goes
## out before its collarbone follows, `most`: degrees of the collarbone more with the arm straight up, `farthest`:
## degrees from where it rests, any way.
func carry_shoulders(locals: Array[Quaternion], share: float, hang: float, free: float, most: float, farthest: float) -> void:
	for side: String in ["Left", "Right"]:
		var shoulder := int(bones.get(side + "Shoulder", -1))
		if shoulder < 0:
			continue
		var arm: int = bones[side + "Arm"]
		var above := (rest_global[parents[shoulder]] as Basis).get_rotation_quaternion()
		var old := above * locals[shoulder]
		# In the axes of the standing chest.
		var bone := old * skeleton.get_bone_rest(arm).origin.normalized()
		var hand := old * locals[arm] * skeleton.get_bone_rest(int(bones[side + "ForeArm"])).origin.normalized()
		var out := rad_to_deg(acos(clampf(-hand.y, -1.0, 1.0)))
		var goal := deg_to_rad(most * smoothstep(free, 165.0, out) - hang)
		var axis := bone.cross(Vector3.UP)
		if axis.length() < 0.05:
			continue
		var by := (goal - asin(clampf(bone.y, -1.0, 1.0))) * share
		var turned := Quaternion(axis.normalized(), by) * old
		# Whatever the arm does, a collarbone goes no further than this from where it rests.
		var rest := (rest_global[shoulder] as Basis).get_rotation_quaternion()
		var away := PoseCarry._vector(turned * rest.inverse())
		if away.length() > 0.001:
			turned = PoseCarry._turn(away * JointLimits._soft(away.length(), deg_to_rad(farthest)) / away.length()) * rest
		locals[shoulder] = above.inverse() * turned
		locals[arm] = turned.inverse() * old * locals[arm]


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
