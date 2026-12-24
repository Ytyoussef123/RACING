class_name CourtLight
extends RefCounted
## Late afternoon light of the match: sun with real shadows (Settings can switch them off for slow
## phones), sky, ambient light and film-like tones. Numbers: data/config/court_look.json.


static func apply(sun: DirectionalLight3D, world: WorldEnvironment) -> void:
	sun.rotation_degrees = Vector3(CourtMaterials.number("sun_pitch_degrees", -40.0), CourtMaterials.number("sun_yaw_degrees", 38.0), 0.0)
	sun.light_color = CourtMaterials.tint("sun_color", "#ffe2bd")
	sun.light_energy = CourtMaterials.number("sun_energy", 1.45)
	sun.shadow_enabled = Settings.shadows_on
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = CourtMaterials.number("shadow_distance", 45.0)
	sun.shadow_blur = CourtMaterials.number("shadow_blur", 1.0)
	sun.shadow_opacity = CourtMaterials.number("shadow_opacity", 0.85)
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = CourtMaterials.tint("sky_top", "#4f7fb8")
	look.sky_horizon_color = CourtMaterials.tint("sky_horizon", "#f3cfa8")
	look.ground_horizon_color = CourtMaterials.tint("sky_ground_horizon", "#cdb79f")
	look.ground_bottom_color = CourtMaterials.tint("sky_ground", "#77706a")
	look.sky_energy_multiplier = CourtMaterials.number("sky_energy", 1.7)
	look.ground_energy_multiplier = look.sky_energy_multiplier
	var sky := Sky.new()
	sky.sky_material = look
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = CourtMaterials.number("ambient_sky", 0.7)
	env.ambient_light_color = CourtMaterials.tint("ambient_color", "#c9d0e4")
	env.ambient_light_energy = CourtMaterials.number("ambient_energy", 0.55)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = CourtMaterials.number("exposure", 1.0)
	world.environment = env
