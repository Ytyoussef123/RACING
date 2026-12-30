class_name ShadowTwin
extends RefCounted
## The shadow of a full model (body.json real_men): thrown by the lighter body of the same man, on the same
## bones, so that 213 000 triangles are drawn once a picture and not twice. The two skins are a few
## millimeters apart, a point of the shadow is 2 cm wide: nobody can see it. shadow_bodies in body.json.
## Only for a full model that has no lighter copies yet: with them the lightest one throws it (LighterCopy).


## `meshes`: what is seen of him, `body`: the scene they come from, `skeleton`: his bones.
static func wear(meshes: Array[MeshInstance3D], body: String, skeleton: Skeleton3D) -> void:
	var light := str((Config.get_value("body", "shadow_bodies", {}) as Dictionary).get(body.get_file().get_basename(), ""))
	var scene := ModelLibrary.load_scene(light)
	if scene == null:
		return
	var twin := scene.instantiate()
	for part: MeshInstance3D in twin.find_children("*", "MeshInstance3D", true, false):
		var shade := MeshInstance3D.new()
		shade.name = "shade_" + part.name
		shade.mesh = part.mesh
		shade.skin = part.skin
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		skeleton.add_child(shade)
		shade.skeleton = NodePath("..")
	twin.free()
	for mesh in meshes:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
