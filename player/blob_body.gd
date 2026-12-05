
class_name BlobBody
extends SoftBody3D

signal ready_to_drive
signal magma_launch_requested(direction: Vector3, force: float)
signal health_changed(current_health: float, maximum_health: float)
signal died

@export_group("Health")
@export var maximum_health := 100.0
var current_health := 100.0
var is_dead := false

@export_range(0.0, 1.0) var stiffness := 0.9
@export var pressure := 50.0
@export var precision := 5
@export var damping := 0.05

@export var pressure_per_cheese := 2.5
@export var max_pressure := 200.0
@export var pressure_growth_speed := 20.0

@export_group("Ice")
@export_range(0.0, 1.0) var ice_control_multiplier := 0.25
@export_range(0.0, 1.0) var ice_friction_multiplier := 0.15

var on_ice := false




@export_group("Magma")
@export var magma_heating_rate := 0.35
@export var magma_cooling_rate := 0.5
@export var magma_launch_threshold := 1.0
@export var magma_launch_force := 12.0
var on_magma := false

func set_on_magma(value: bool) -> void:
	on_magma = value


var magma_heat := 0.0
var touching_magma := false
var magma_surface_normal := Vector3.UP

var current_growth := 1.0
var target_growth := 1.0

var current_pressure := 100.0
var target_pressure := 100.0

var center := Vector3.ZERO
var center_velocity := Vector3.ZERO
var is_ready := false
var rest_radius := 0.0
var wizard_grabbed := false
var charged_bite_pending := false
var charged_bite_strength := 0.0
var charged_bite_time_left := 0.0

var _blob_material: ShaderMaterial
var _sample_points: Array[int] = []
var _last_center := Vector3.ZERO
var _magma_steam: GPUParticles3D
var _magma_steam_material: ParticleProcessMaterial


func _ready() -> void:
	add_to_group("blob")
	current_health = maximum_health

	linear_stiffness = stiffness
	pressure_coefficient = pressure
	simulation_precision = precision
	damping_coefficient = damping

	current_pressure = pressure
	target_pressure = pressure

	_blob_material = material_override as ShaderMaterial
	

	if _blob_material == null:
		_blob_material = get_active_material(0) as ShaderMaterial

	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]

	var step := maxi(ceili(verts.size() / 128.0), 1)

	for i in range(0, verts.size(), step):
		_sample_points.append(i)

	await get_tree().physics_frame

	center = _compute_center()
	_last_center = center

	var total := 0.0

	for i in _sample_points:
		total += to_global(get_point_transform(i)).distance_to(center)

	rest_radius = total / float(maxi(_sample_points.size(), 1))
	_setup_magma_steam()

	is_ready = true
	ready_to_drive.emit()


func eat_cheese() -> void:
	target_pressure = minf(
		target_pressure + pressure_per_cheese,
		max_pressure
	)

	target_growth = target_pressure / maxf(pressure, 0.001)

	print("Cheese collected!")
	print("Target pressure: ", target_pressure)


func take_damage(amount: float) -> void:
	if amount <= 0.0 or is_dead:
		return

	current_health = maxf(current_health - amount, 0.0)
	health_changed.emit(current_health, maximum_health)
	if current_health <= 0.0:
		_explode()


func _explode() -> void:
	if is_dead:
		return

	is_dead = true
	charged_bite_pending = false
	linear_stiffness = 0.0
	pressure_coefficient = 0.0
	current_pressure = 0.0
	target_pressure = 0.0
	damping_coefficient = 0.02
	died.emit()
	apply_central_impulse((Vector3.UP + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))) * total_mass * 4.0)
	_spawn_death_particles()
	_hide_after_explosion()


func _spawn_death_particles() -> void:
	var particle_root := get_tree().current_scene
	if particle_root == null:
		particle_root = get_parent()

	var particle_mesh := SphereMesh.new()
	particle_mesh.radius = 0.12
	particle_mesh.height = 0.24
	var particle_visual := StandardMaterial3D.new()
	particle_visual.albedo_color = Color(0.08, 0.38, 1.0, 0.92)
	particle_visual.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	particle_visual.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_mesh.material = particle_visual

	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process_material.emission_sphere_radius = maxf(rest_radius, 0.4)
	process_material.direction = Vector3.UP
	process_material.spread = 180.0
	process_material.initial_velocity_min = 4.0
	process_material.initial_velocity_max = 11.0
	process_material.gravity = Vector3.DOWN * 2.5
	process_material.scale_min = 0.6
	process_material.scale_max = 2.2
	process_material.color = Color(0.1, 0.45, 1.0, 0.95)

	var burst := GPUParticles3D.new()
	burst.name = "SlimeDeathBurst"
	burst.amount = 140
	burst.lifetime = 1.8
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.local_coords = true
	burst.process_material = process_material
	burst.draw_pass_1 = particle_mesh
	burst.top_level = true
	particle_root.add_child(burst)
	burst.global_position = center
	burst.emitting = true
	get_tree().create_timer(burst.lifetime + 0.3).timeout.connect(burst.queue_free)


func _hide_after_explosion() -> void:
	await get_tree().create_timer(0.08).timeout
	if is_instance_valid(self):
		visible = false


func register_charged_bite(charge_strength: float) -> void:
	consume_charged_bite()
	if charge_strength < 0.65:
		return

	charged_bite_pending = true
	charged_bite_strength = charge_strength
	charged_bite_time_left = 1.4


func consume_charged_bite() -> void:
	charged_bite_pending = false
	charged_bite_strength = 0.0
	charged_bite_time_left = 0.0


func get_nearest_surface_point(world_position: Vector3) -> Vector3:
	var nearest_point := center
	var nearest_distance_squared := INF

	for point_index in _sample_points:
		var point_position := to_global(get_point_transform(point_index))
		var distance_squared := point_position.distance_squared_to(world_position)
		if distance_squared < nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_point = point_position

	return nearest_point


func set_on_ice(enabled: bool) -> void:
	on_ice = enabled


func get_movement_control_multiplier() -> float:
	if on_ice:
		return ice_control_multiplier

	return 1.0


func get_friction_multiplier() -> float:
	if on_ice:
		return ice_friction_multiplier

	return 1.0


func begin_magma_contact(surface_normal: Vector3) -> void:
	touching_magma = true
	magma_surface_normal = surface_normal.normalized()


func end_magma_contact() -> void:
	touching_magma = false


func update_magma(delta: float) -> void:
	if touching_magma:
		magma_heat += magma_heating_rate * delta
	else:
		magma_heat -= magma_cooling_rate * delta

	magma_heat = clampf(
		magma_heat,
		0.0,
		magma_launch_threshold
	)

	if magma_heat >= magma_launch_threshold and touching_magma:
		launch_from_magma()

func launch_from_magma() -> void:
	var direction := magma_surface_normal
	if direction.length_squared() < 0.001:
		direction = Vector3.UP

	magma_launch_requested.emit(
		direction,
		magma_launch_force
	)

	magma_heat = 0.0
	touching_magma = false


func _setup_magma_steam() -> void:
	_magma_steam = GPUParticles3D.new()

	_magma_steam.amount = 200
	_magma_steam.lifetime = 0.9
	_magma_steam.local_coords = false
	add_child(_magma_steam)

	_magma_steam_material = ParticleProcessMaterial.new()
	_magma_steam_material.direction = Vector3.UP
	_magma_steam_material.spread = 50.0
	_magma_steam_material.initial_velocity_min = 0.2
	_magma_steam_material.initial_velocity_max = 0.7
	_magma_steam_material.gravity = Vector3.DOWN * 0.15
	_magma_steam_material.scale_min = 0.7
	_magma_steam_material.scale_max = 2
	_magma_steam.process_material = _magma_steam_material

	var steam_mesh := QuadMesh.new()
	steam_mesh.size = Vector2(0.5, 0.5)
	var steam_visual := StandardMaterial3D.new()
	steam_visual.albedo_color = Color(0.78, 0.83, 0.84, 0.48)
	steam_visual.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_visual.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_visual.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	steam_mesh.material = steam_visual
	_magma_steam.draw_pass_1 = steam_mesh
	_magma_steam.emitting = false


func _update_magma_steam() -> void:
	if _magma_steam == null:
		return

	var normal := magma_surface_normal.normalized()
	var tangent := normal.cross(Vector3.FORWARD)
	if tangent.length_squared() < 0.001:
		tangent = normal.cross(Vector3.RIGHT)
	tangent = tangent.normalized()
	var bitangent := tangent.cross(normal).normalized()

	_magma_steam.global_basis = Basis(tangent, normal, bitangent)
	_magma_steam.global_position = center - normal * maxf(rest_radius * 0.8, 0.2)

	var heat_ratio := 0.0
	if magma_launch_threshold > 0.0:
		heat_ratio = clampf(magma_heat / magma_launch_threshold, 0.0, 1.0)

	_magma_steam.amount_ratio = heat_ratio
	_magma_steam.emitting = touching_magma and heat_ratio > 0.0
	_magma_steam_material.initial_velocity_min = lerpf(0.2, 0.8, heat_ratio)
	_magma_steam_material.initial_velocity_max = lerpf(0.7, 2.2, heat_ratio)


func _physics_process(delta: float) -> void:
	if not is_ready or is_dead:
		return

	if charged_bite_pending:
		charged_bite_time_left -= delta
		if charged_bite_time_left <= 0.0:
			consume_charged_bite()

	if on_ice:
		damping_coefficient = damping * ice_friction_multiplier
	else:
		damping_coefficient = damping

	current_pressure = move_toward(
		current_pressure,
		target_pressure,
		pressure_growth_speed * delta
	)

	pressure_coefficient = current_pressure

	current_growth = current_pressure / maxf(pressure, 0.001)
	target_growth = target_pressure / maxf(pressure, 0.001)

	update_magma(delta)

	center = _compute_center()
	_update_magma_steam()

	center_velocity = (
		center - _last_center
	) / maxf(delta, 0.0001)

	_last_center = center

	if _blob_material:
		_blob_material.set_shader_parameter("slime_center", center)


func _compute_center() -> Vector3:
	var sum := Vector3.ZERO

	for i in _sample_points:
		sum += to_global(get_point_transform(i))

	return sum / float(maxi(_sample_points.size(), 1))
