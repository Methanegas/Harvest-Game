
extends Camera3D

@export var min_distance := 0.5
@export var max_distance := 5.0
@export var angle_v_adjust := 0.0
@export var mouse_sensitivity := 0.005

# Over-the-shoulder settings
@export var shoulder_offset := 0.8
@export var height_offset := 1.5

# Camera look limits
@export var min_pitch := -85.0
@export var max_pitch := 85.0

var yaw := 0.0
var pitch := 0.0

@onready var target_node: Node3D = get_parent()

func _ready() -> void:
	top_level = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * mouse_sensitivity
		pitch -= event.relative.y * mouse_sensitivity

		pitch = clamp(
			pitch,
			deg_to_rad(min_pitch),
			deg_to_rad(max_pitch)
		)

	if event.is_action_pressed("ui_cancel") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


@export_group("Camera Collision")
@export var collision_margin := 0.2
@export var collision_mask := 1


func _physics_process(_delta: float) -> void:
	var target_pos = target_node.global_position + Vector3.UP * height_offset

	var rot = Basis.from_euler(Vector3(pitch, yaw, 0.0))

	var backward = rot.z * max_distance
	var right = rot.x * shoulder_offset

	var desired_pos = target_pos + backward + right

	var space_state = get_world_3d().direct_space_state

	# Use a sphere instead of a thin ray.
	var query = PhysicsShapeQueryParameters3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = 0.25

	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, desired_pos)
	query.collision_mask = collision_mask
	var player = target_node.get_parent()
	if player is CollisionObject3D:
		query.exclude = [player.get_rid()]

	var results = space_state.intersect_shape(query, 8)

	var camera_pos = desired_pos

	# Move the camera closer if it overlaps something.
	if results.size() > 0:
		
		var direction = (desired_pos - target_pos).normalized()

		camera_pos = target_pos + direction * min_distance

	look_at_from_position(camera_pos, target_pos, Vector3.UP)
