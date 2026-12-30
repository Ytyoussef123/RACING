extends Node
func _ready() -> void:
	for t in [-0.4, -0.3, -0.2, -0.1, 0.0, 0.1, 0.3, 0.6]:
		print("%.1f heel %s  side %s" % [t, SidePass.hips(180.0, t, 1.0, 0.0, 1.0), SidePass.hips(0.0, t, 1.0, 0.0, 1.0)])
	print(SidePass.place("ball", 180.0, 1.0, 0.0, 1.0), SidePass.place("stand", 180.0, 1.0, 0.0, 1.0), SidePass.place("stand", 180.0, -1.0, 0.0, 1.0))
	get_tree().quit()
