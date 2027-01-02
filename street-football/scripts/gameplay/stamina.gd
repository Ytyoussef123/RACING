class_name Stamina
extends RefCounted
## Stamina of a player: sprinting uses it, the rest of the time it comes back (faster walking or
## standing). Below low_energy_threshold the top speed falls, down to low_energy_speed_mult when
## empty. Numbers: data/config/stat_effects.json.


static func update(player: Player, delta: float, sprinting: bool, resting: bool = false) -> void:
	var velocity := player.motion.velocity
	var moving := Vector2(velocity.x, velocity.z).length() > StatEffects.num("sprint_drain_min_speed", 1.0)
	if sprinting and moving:
		player.energy = maxf(0.0, player.energy - player.stat("stamina_drain", 0.06) * delta)
	else:
		var recover := StatEffects.num("energy_recover_per_second", 0.04)
		if resting:
			recover *= StatEffects.num("walk_recover_mult", 1.6)
		player.energy = minf(1.0, player.energy + recover * delta)
	var threshold := maxf(0.01, StatEffects.num("low_energy_threshold", 0.4))
	player.motion.energy_mult = lerpf(StatEffects.num("low_energy_speed_mult", 0.85), 1.0,
		clampf(player.energy / threshold, 0.0, 1.0))


## How tired he looks (0..1): nothing above the energy where his top speed begins to fall, all when he has none left.
static func tired(player: Player) -> float:
	return 1.0 - clampf(player.energy / maxf(0.01, StatEffects.num("low_energy_threshold", 0.4)), 0.0, 1.0)
