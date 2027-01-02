class_name BodyBuild
extends RefCounted
## Makes the body of a player: loads it, finds its bones, sizes it, sets up all its parts, dresses it (ModelBody).


## Loads the model under `parent`, sized to `height` meters. `human`: the path of a human body
## (BodyDress.body_scene), empty for the plain character. `first_step`: where in his stride he begins (0..1): the
## moment a kick leaves waits for his stride, so the same match must begin with the same one. False when it cannot be used.
func build(b: ModelBody, parent: Node3D, height: float, human: String = "", first_step: float = 0.0) -> bool:
	var scene: PackedScene = ModelLibrary.load_scene(human)
	var is_human := scene != null
	var pack := str(ModelBody._cfg("model_scene", ""))
	if not is_human:
		scene = ModelLibrary.load_scene(pack)
	if scene == null:
		return false
	b._model = scene.instantiate()
	parent.add_child(b._model)
	b.worn = human.get_file().get_basename() if is_human else ""
	# The ball exported with the movements is not part of the player.
	var ball := b._model.find_child("Ballon", true, false)
	if ball != null:
		ball.get_parent().remove_child(ball)
		ball.free()
	b._skeleton = ModelLibrary.find(b._model, "Skeleton3D") as Skeleton3D
	if b._skeleton == null:
		b._model.queue_free()
		return false
	if not b._blender.setup(b._skeleton):
		b._model.queue_free()
		return false
	b._bones = b._blender.bones
	b._joints = JointHelpers.new()
	if not b._joints.setup(b._blender):
		b._joints = null
	b._five = BackJoints.new()
	if not b._five.setup(b._blender):
		b._five = null
	var most: Array = ModelBody._cfg("spine_most_degrees", [26.0, 70.0, 45.0, 32.0])
	b._spine_most = Vector4(deg_to_rad(most[0]), deg_to_rad(most[1]), deg_to_rad(most[2]), deg_to_rad(most[3]))
	b._arm_bones.clear()
	for arm: String in ["Left", "Right"]:
		b._arm_bones.append(["Shoulder", "Arm", "ForeArm", "Hand"].map(func(part: String) -> int: return int(b._bones.get(arm + part, -1))))
	b.limbs.setup(b._blender, BodyDress.is_photo(human))
	b.corrects.setup(b._blender, human.get_file().get_basename(), b._arm_bones, b.limbs.legs())
	b.ball_round = float(Config.get_value("ball", "radius", 0.11)) * float(ModelBody._anim_cfg("ball_visual_scale", 1.2))
	b._locals.resize(b._skeleton.get_bone_count())
	var top := float(b._skeleton.get_bone_global_rest(b._bones.get("HeadTop_End", b._bones["Neck"])).origin.y)
	var low := float(b._skeleton.get_bone_global_rest(b._bones.get("LeftToeBase", b._bones["LeftLeg"])).origin.y)
	var skeleton_scale := absf((b._model.global_transform.affine_inverse() * b._skeleton.global_transform).basis.get_scale().y)
	var tall := maxf(0.01, (top - low) * skeleton_scale)
	var factor := height / tall
	b._model.scale = Vector3.ONE * factor
	b._model.position = Vector3(0.0, -low * skeleton_scale * factor + float(ModelBody._cfg("human_foot_height" if is_human else "model_foot_height", 0.03)), 0.0)
	b._unit = maxf(0.0001, skeleton_scale * factor)
	b.shape.setup(b._blender, b.limbs.legs())
	b.corrects._ball_apart.setup(b._blender, b.shape)
	_collect_meshes(b, b._model)
	b._shoulders = ShoulderJoints.new()
	if b._meshes.is_empty() or not b._shoulders.setup(b._blender, b.worn, b._meshes[0].skin, b._five):
		b._shoulders = null
	if is_human:
		b.dress = BodyDress.new()
		b.dress.wear(b._meshes, human)
		if LighterCopy.wear(b._meshes, human, b._skeleton) == null:
			ShadowTwin.wear(b._meshes, human, b._skeleton)
	if bool(ModelBody._cfg("model_hide_joints", false)):
		for mesh in b._meshes:
			if mesh.name.to_lower().contains("joint"):
				mesh.visible = false
	b.recordings._load_clips(b, pack)
	b.stride._phase = fposmod(first_step, 1.0)
	b._clock = b.stride._phase * 10.0
	# Not everybody stands the same way, nor runs the same way.
	b.stride._ahead = GaitSet.new("model_gaits", int(b.stride._phase * 1000.0))
	b._idle = "idle_b" if b.stride._phase > 0.5 and b.recordings._clips.has("idle_b") else "idle"
	return true


func _collect_meshes(b: ModelBody, node: Node) -> void:
	if node is MeshInstance3D:
		b._meshes.append(node)
	for child in node.get_children():
		_collect_meshes(b, child)
