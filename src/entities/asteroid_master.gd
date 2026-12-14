# res://src/entities/asteroid_master.gd
extends BaseMasterPool
class_name AsteroidMaster

func _ready() -> void:
	add_to_group("asteroid_master")
	var config := GameManager.get_selected_level_config()
	if config.use_mass_enemies:
		return
	if config.swarm_variants:
		# Reserve a full peak of the timed wave with room for slowed stragglers.
		var average_rate := config.total_enemies / maxf(config.get_wave_spawn_duration(), 1.0)
		var peak_population := ceili(average_rate * 1.6 * (config.wave_cleanup_seconds + 5.0))
		pool_size = maxi(pool_size, mini(peak_population, 900))
	super._ready()

func spawn_asteroid(spawn_pos_3d: Vector3, dir_3d: Vector3, type: String = "small", hp_range: Vector2i = Vector2i.ZERO, swarm_variants: bool = false) -> Node3D:
	var instance = borrow_instance()
	if instance:
		if instance.has_method("set_asteroid_type"):
			instance.set_asteroid_type(type, hp_range, swarm_variants)
		if instance.has_method("on_pool_activate"):
			instance.on_pool_activate(spawn_pos_3d, dir_3d)
	return instance
