class_name ClipTracks
extends RefCounted
## Which track of a recording moves which bone (ClipBlender).


## The tracks of an animation that move a posed bone (found once per animation).
func _tracks_of(c: ClipBlender, anim: Animation) -> PackedInt32Array:
	var known: Variant = ClipBlender._tracks.get(anim)
	if known != null:
		return known
	var hips := -1
	var turns := {}
	for track in range(anim.get_track_count()):
		var path := anim.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var name_key := ModelLibrary.short(str(path.get_subname(0)))
		if not c.bones.has(name_key) or _is_detail(name_key):
			continue
		var kind := anim.track_get_type(track)
		if kind == Animation.TYPE_ROTATION_3D:
			turns[int(c.bones[name_key])] = track
		elif kind == Animation.TYPE_POSITION_3D and int(c.bones[name_key]) == c._hips:
			hips = track
	var list: PackedInt32Array = [hips]
	for bone: int in turns:
		list.append_array([turns[bone], bone])
	ClipBlender._tracks[anim] = list
	return list


## Finger and end bones: left in their rest pose. The helper bones of the joints ("...Half"): JointHelpers.
static func _is_detail(bone_name: String) -> bool:
	for part in ["Thumb", "Index", "Middle", "Ring", "Pinky", "_End", "End", "Half"]:
		if bone_name.contains(part):
			return true
	return false


## A copy of its parent bone (same name, no offset): skinned meshes exported by MotionForge
## (three.js) have one set of bones each, the second nested in the first.
func _is_alias(c: ClipBlender, bone: int) -> bool:
	var parent := c.skeleton.get_bone_parent(bone)
	if parent < 0:
		return false
	var rest := c.skeleton.get_bone_rest(bone)
	return c.skeleton.get_bone_name(bone).begins_with(c.skeleton.get_bone_name(parent)) \
		and rest.origin.length() < 0.001 and rest.basis.is_equal_approx(Basis.IDENTITY)
