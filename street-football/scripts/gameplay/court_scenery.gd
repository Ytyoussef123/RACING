class_name CourtScenery
extends RefCounted
## What stands around a court ("scenery" in its file). "street": a row of brick buildings behind
## the far side and both ends (never the near side, where the camera is), always the same row.


static func build(court: CourtData, batch: CourtBatch) -> void:
	if court.text("scenery", "") != "street":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(CourtMaterials.number("street_seed", 5.0))
	var walls: Array[StandardMaterial3D] = []
	for hex: String in Config.get_value("court_look", "street_tints", ["#ffffff"]):
		walls.append(CourtMaterials.solid(Color.html(hex), "facade.png"))
	var roof := CourtMaterials.solid(Color(0.62, 0.59, 0.55), "ground.png")
	var gap := CourtMaterials.number("street_gap", 7.0)
	var depth := CourtMaterials.number("street_depth", 8.0)
	var reach := court.half_length + CourtMaterials.number("street_overhang", 24.0)
	var x := -reach
	while x < reach:
		var wide := _width(rng)
		_house(batch, Vector3(x + wide * 0.5, 0.0, -court.half_width - gap - depth * 0.5), Vector2(wide, depth), walls, roof, rng)
		x += wide
	for side: float in [-1.0, 1.0]:
		var z := -court.half_width - gap
		while z < court.half_width:
			var wide := _width(rng)
			_house(batch, Vector3(side * (court.half_length + gap + 3.0 + depth * 0.5), 0.0, z + wide * 0.5), Vector2(depth, wide), walls, roof, rng)
			z += wide


## Whole window bays, so no window is cut at a corner.
static func _width(rng: RandomNumberGenerator) -> float:
	var bay := _facade().x * 0.5
	return snappedf(rng.randf_range(CourtMaterials.number("street_width_min", 8.0), CourtMaterials.number("street_width_max", 14.0)), bay)


static func _facade() -> Vector2:
	var size: Array = Config.get_value("court_look", "facade_meters", [6.0, 3.0])
	return Vector2(float(size[0]), float(size[1]))


static func _house(batch: CourtBatch, at: Vector3, size: Vector2, walls: Array[StandardMaterial3D], roof: Material, rng: RandomNumberGenerator) -> void:
	var facade := _facade()
	var floors := rng.randi_range(int(CourtMaterials.number("street_floors_min", 3.0)), int(CourtMaterials.number("street_floors_max", 5.0)))
	var tall := floors * facade.y
	var wall := walls[rng.randi_range(0, walls.size() - 1)]
	batch.box(Vector3(size.x, tall, size.y), at + Vector3.UP * tall * 0.5, wall, false, facade)
	batch.box(Vector3(size.x + 0.3, 0.4, size.y + 0.3), at + Vector3.UP * tall, roof, false, Vector2.ONE * 4.0)
