
extends Node3D

@export var cheese_scene: PackedScene
@export var cheese_count: int = 50
@export var cheese_hover_height: float = 0.5

@onready var terrain: StaticBody3D = $"../Terrain"


func _ready() -> void:
	await get_tree().physics_frame
	await get_tree().process_frame

	if terrain == null:
		push_error("Terrain node not found!")
		return

	if cheese_scene == null:
		push_error("Cheese scene has not been assigned!")
		return

	spawn_coins()


func spawn_coins() -> void:
	var space_state := get_world_3d().direct_space_state

	var meshes := terrain.get_meshes()

	if meshes.is_empty():
		print("No CSG meshes found!")
		return

	var combined_mesh: ArrayMesh = meshes[1]
	var aabb: AABB = combined_mesh.get_aabb()

	var min_bounds := terrain.to_global(aabb.position)
	var max_bounds := terrain.to_global(aabb.position + aabb.size)

	print("Terrain Bounds:")
	print("Min: ", min_bounds)
	print("Max: ", max_bounds)

	var spawned_count := 0
	var attempts := 0
	var max_attempts := cheese_count + 500

	while spawned_count < cheese_count and attempts < max_attempts:
		attempts += 1

		var random_x := randf_range(min_bounds.x, max_bounds.x)
		var random_z := randf_range(min_bounds.z, max_bounds.z)

		var ray_origin := Vector3(random_x, max_bounds.y + 10.0, random_z)
		var ray_end := Vector3(random_x, min_bounds.y - 10.0, random_z)

		var query := PhysicsRayQueryParameters3D.create(
			ray_origin,
			ray_end
		)

		var result := space_state.intersect_ray(query)

		if result:
			if result.position.y > 2.0:
				var new_cheese := cheese_scene.instantiate()

				add_child(new_cheese)

				new_cheese.global_position = (
					result.position +
					Vector3(0, cheese_hover_height, 0)
				)

				spawned_count += 1

	print("Attempts: ", attempts)
	print("Spawned ", spawned_count, " cheeses")

	if spawned_count < cheese_count:
		print("Could not find enough valid spawn locations.")


func _process(_delta: float) -> void:
	pass
