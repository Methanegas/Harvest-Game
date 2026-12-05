
extends Area3D

@export var spin_speed: float = 2.0
@export var collect_radius: float = 0.5


@export var embed_depth: float = 1
@export var collected_scale: float = 0.35
@export var shrink_speed: float = 10.0

var _blob: BlobBody
var _collected := false
var _attached_point := -1

var _original_scale: Vector3


func _ready() -> void:
	_original_scale = scale
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:

	# Find the blob.
	if _blob == null:
		_blob = get_tree().get_first_node_in_group("blob") as BlobBody
		return

	# Collected cheese follows the slime and shrinks.
	if _collected:
		_follow_blob()

		scale = scale.lerp(
			_original_scale * collected_scale,
			clampf(delta * shrink_speed, 0.0, 1.0)
		)

		return

	# Only rotate before collection.
	rotate_y(spin_speed * delta)

	# Check collection distance.
	if _blob.is_ready:
		var distance := global_position.distance_to(_blob.center)

		if distance < collect_radius + _blob.rest_radius:
			_collect()


func _on_body_entered(body: Node3D) -> void:
	if body is SoftBody3D and body.is_in_group("blob"):
		_collect()


func _collect() -> void:
	if _collected or _blob == null:
		return

	if not _blob.is_ready:
		return

	_collected = true

	print("Cheese collected!")

	_attached_point = _find_nearest_vertex()

	if _attached_point == -1:
		_collected = false
		return

	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0) 

	# Grow the player.

	_blob.eat_cheese()

	# Update score.
	ScoreCounter.add_score(1)

	_follow_blob()


func _find_nearest_vertex() -> int:

	var arrays := _blob.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]

	var closest_index := -1
	var closest_distance := INF

	for i in range(vertices.size()):

		var point_position: Vector3 = _blob.to_global(
			_blob.get_point_transform(i)
		)

		var distance := global_position.distance_squared_to(
			point_position
		)

		if distance < closest_distance:
			closest_distance = distance
			closest_index = i

	return closest_index


func _follow_blob() -> void:

	if _attached_point < 0:
		return

	var surface_position: Vector3 = _blob.to_global(
		_blob.get_point_transform(_attached_point)
	)

	var outward := (
		surface_position - _blob.center
	).normalized()

	global_position = surface_position - outward * embed_depth
