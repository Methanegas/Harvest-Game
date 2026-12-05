
extends Node3D

signal health_changed(current_health: float, maximum_health: float)
signal wizard_defeated_signal

const HAT_CHEESE_SCENE: PackedScene = preload("res://cheese_m.tscn")

@export_group("Ragdoll")
@export var start_simulation := true

@export_group("Muscles")
@export var muscle_strength := 5.0
@export var muscle_speed := 7.0
@export var max_angular_speed := 5.0
@export var waist_strength := 22.0
@export var spine_strength := 12.0
@export var angular_damping := 2.5

@export_group("Leg Separation")
@export var minimum_foot_distance := 0.45
@export var foot_separation_strength := 100.0
@export var foot_separation_damping := 12.0
@export var max_foot_separation_force := 150.0
@export var separation_smoothing := 5.0

@export_group("Waist Suspension")
@export var suspension_strength := 200.0
@export var suspension_damping := 20.0
@export_range(0.0, 1.0) var support_fraction := 0.6

@export_group("Spine Support")
@export var spine_suspension_strength := 90.0
@export var spine_suspension_damping := 18.0

@export_group("Walking")
@export var walking := true
@export var walk_speed := 2.5
@export var foot_swing := 24.0
@export var leg_motor_strength := 10.0
@export var leg_motor_speed := 12.0
@export var leg_motor_accel := 45.0

@export_group("Follow Player") 
@export var follow_enabled := true
@export var follow_target: SoftBody3D
@export var follow_distance := 3.0
@export var stop_distance := 1.5
@export var turn_speed := 5.0
@export var drunk_veer := 0.35

@export_group("Head Tracking")
@export var head_track_enabled := true
@export var head_turn_strength := 7.0
@export var head_turn_speed := 4.0
@export var head_max_angle := 65.0
@export var head_look_height := 0.3

@export_group("Hat Jiggle")
@export_range(0.0, 12.0) var hat_jiggle_speed := 4.5
@export_range(0.0, 0.5) var hat_jiggle_amount := 0.1

@export_group("Step Shape")
@export var lift_hip := 50.0
@export var lift_knee := 125
@export var step_reach := 55.0
@export var step_back := 25.0
@export_range(0.05, 0.3) var lift_fraction := 0.2
@export_range(0.05, 0.3) var step_fraction := 0.25

@export_group("Leg Axes")
@export var leg_swing_axis := Vector3.RIGHT
@export var knee_bend_axis := Vector3.RIGHT
@export var foot_swing_axis := Vector3.RIGHT

@export_group("Movement")
@export var foot_assist_side := 15.0
@export var forward_drive_force := 20.0
@export var foot_assist_forward := 15.0
@export var foot_assist_lift := 15.0
@export var stance_press := 25.0

@export_group("Drunkenness")
@export_range(0.0, 1.0) var drunkenness := 1.0
@export var wobble_strength := 3.0
@export var wobble_speed := 1.7
@export var stumble_chance := 0.3

@export_group("Attacks")
@export var attack_interval_min := 2.5
@export var attack_interval_max := 4.0
@export var kick_range := 3.0
@export var kick_damage := 36.0
@export var kick_knockback := 34.0
@export var kick_lift := 12.0
@export var kick_contact_distance := 0.8
@export var kick_drive_force := 150.0
@export var kick_windup_duration := 0.8
@export var grab_range := 3.0
@export var grab_duration := 0.9
@export var grab_hold_strength := 52.0
@export var throw_force := 24.0
@export var throw_lift := 13.0
@export var throw_damage := 15.0
@export var lunge_damage := 42.0
@export var lunge_body_impulse := 18.0
@export var lunge_takeoff_impulse := 16.0
@export var lunge_downward_impulse := 10.0
@export var lunge_drive_force := 55.0
@export var lunge_downward_force := 70.0
@export var lunge_max_speed := 8.5
@export var lunge_max_downward_speed := 12.0
@export var lunge_air_time := 0.7
@export var lunge_contact_range := 1.8
@export var lunge_max_range := 14.0
@export var lunge_windup_duration := 1.8
@export var lunge_charge_duration := 0.9
@export var lunge_slam_duration := 1.3
@export var lunge_bend_angle := 65.0
@export var beam_damage := 22.0
@export var beam_knockback := 3.0
@export var beam_range := 40.0
@export var beam_radius := 1.4
@export var fart_damage := 7.0
@export var fart_damage_interval := 0.8
@export var fart_radius := 1.6
@export var fart_duration := 3.5
@export var maximum_health := 100.0
@export var bite_damage := 14.0
@export var bite_contact_distance := 0.9
@export var bite_minimum_speed := 3.0
@export var eat_growth_threshold := 1.25
@export var eat_health_threshold := 30.0

enum Attack { NONE, KICK, GRAB_THROW, BACKBEND_LUNGE, CHEESE_BEAM, FART_CLOUD }

var skeleton: Skeleton3D
var simulator: PhysicalBoneSimulator3D
var hat_simulator: PhysicalBoneSimulator3D
var hat_armature: Node3D
var hat_skeleton: Skeleton3D
var hat_bone_ids: Array[int] = []
var hat_bone_rest_rotations: Array[Quaternion] = []
var hat_cheese_meshes: Array[Node3D] = []
var hat_cheese_origins: Array[Vector3] = []
var hat_cheese_motion := Vector3.ZERO
var hat_rest_transform := Transform3D.IDENTITY
var hat_elapsed := 0.0
var waist: PhysicalBone3D

var physical_bones: Dictionary = {}
var rest_rotations: Dictionary = {}

var spine_support_bones: Array[PhysicalBone3D] = []
var spine_target_offsets: Dictionary = {}

var legs: Dictionary = {}
var leg_bones: Dictionary = {}

var turn_intensity := 0.0

var waist_target_height := 0.0
var elapsed := 0.0
var walk_phase := 0.0

var head_bone: PhysicalBone3D
var head_rest_rotation := Quaternion.IDENTITY

var stumble_timer := 0.0
var stumble_offset := Vector3.ZERO

var initial_yaw := 0.0
var heading_yaw := 0.0
var heading_offset := Quaternion.IDENTITY
var active_attack: Attack = Attack.NONE
var attack_cooldown := 1.5
var attack_timer := 0.0
var requested_manual_attack: Attack = Attack.NONE
var beam_direction := Vector3.FORWARD
var throw_direction := Vector3.FORWARD
var grab_foot: PhysicalBone3D
var lunge_direction := Vector3.FORWARD
var lunge_target_position := Vector3.ZERO
var lunge_warning_radius := 1.0
var lunge_warning_ground_y := 0.0
var lunge_launched := false
var lunge_slam_started := false
var lunge_hit := false
var kick_hit := false
var beam_fired := false
var fart_tick_timer := 0.0
var beam_visual: MeshInstance3D
var beam_mesh: CylinderMesh
var beam_material: StandardMaterial3D
var lunge_warning: MeshInstance3D
var lunge_warning_mesh: CylinderMesh
var lunge_warning_material: StandardMaterial3D
var fart_clouds: Array[MeshInstance3D] = []
var body_gas_emitters: Array[GPUParticles3D] = []
var ground_gas_cloud: GPUParticles3D
var gas_particle_mesh: SphereMesh
var gas_particle_material: StandardMaterial3D
var current_health := 100.0
var wizard_defeated := false


func _ready():
	randomize()
	add_to_group("cheese_wizard")
	current_health = maximum_health

	# Find skeleton.
	for candidate in find_children("*", "Skeleton3D", true, false):
		var candidate_skeleton := candidate as Skeleton3D

		if candidate_skeleton.find_bone("Waist") != -1:
			skeleton = candidate_skeleton
			break

	if skeleton == null:
		push_error("Wizard: Could not find skeleton containing Waist.")
		return

	attach_hat_to_bone()

	# Find simulator.
	for candidate in skeleton.find_children("*", "PhysicalBoneSimulator3D", true, false):
		simulator = candidate as PhysicalBoneSimulator3D
		break

	if simulator == null:
		for candidate in find_children("*", "PhysicalBoneSimulator3D", true, false):
			simulator = candidate as PhysicalBoneSimulator3D
			break

	if simulator == null:
		push_error("Wizard: Could not find PhysicalBoneSimulator3D.")
		return

	# Collect physical bones.
	for node in simulator.find_children("*", "PhysicalBone3D", true, false):
		var bone := node as PhysicalBone3D
		var bone_id := bone.get_bone_id()

		if bone_id < 0:
			continue

		var bone_name := skeleton.get_bone_name(bone_id)

		physical_bones[bone_name] = bone
		rest_rotations[bone_name] = bone.global_basis.get_rotation_quaternion()

		bone.can_sleep = false
		bone.angular_damp = angular_damping

	waist = physical_bones.get("Waist") as PhysicalBone3D

	if waist == null:
		push_error("Wizard: Could not find Waist physical bone.")
		return
	_setup_body_gas()

	waist_target_height = waist.global_position.y
	
	# Find and store the head physical bone.
	head_bone = physical_bones.get("head") as PhysicalBone3D

	if head_bone != null:
		head_rest_rotation = rest_rotations["head"]
	else:
		push_warning("Wizard: Could not find head physical bone.")

	# Starting orientation.
	var start_forward := -global_basis.z
	initial_yaw = atan2(-start_forward.x, -start_forward.z)
	heading_yaw = initial_yaw

	# Spine support.
	for bone_name in ["Spine1", "spine2", "neck", "head"]:
		var bone := physical_bones.get(bone_name) as PhysicalBone3D

		if bone != null:
			spine_support_bones.append(bone)
			spine_target_offsets[bone_name] = (
				bone.global_position.y - waist.global_position.y
			)

	# Legs.
	setup_leg("left", "Left_Leg", "Bone_L.001", "Bone_L.003")
	setup_leg("right", "Right_Leg", "Bone_R.001", "Bone_R.003")

	# Prevent leg-to-leg collisions.
	if legs.has("left") and legs.has("right"):
		for a in ["upper", "lower", "foot"]:
			for b in ["upper", "lower", "foot"]:
				var bone_a: PhysicalBone3D = legs["left"][a]
				var bone_b: PhysicalBone3D = legs["right"][b]

				bone_a.add_collision_exception_with(bone_b)
				bone_b.add_collision_exception_with(bone_a)

	# Find the blob.
	if follow_enabled and (follow_target == null or not is_instance_valid(follow_target)):
		follow_target = get_tree().get_first_node_in_group("blob") as SoftBody3D

	if start_simulation:
		simulator.physical_bones_start_simulation()

	print("Wizard initialized. Legs: ", legs.size())

	if follow_target == null:
		push_warning("Wizard: No SoftBody3D found in the 'blob' group.")


func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if key_event.keycode == KEY_KP_0 or key_event.physical_keycode == KEY_KP_0:
		requested_manual_attack = Attack.BACKBEND_LUNGE
	elif key_event.keycode == KEY_KP_1 or key_event.physical_keycode == KEY_KP_1:
		requested_manual_attack = Attack.KICK


func attach_hat_to_bone() -> void:
	var hat_bone_name := "hat_end"
	if skeleton.find_bone(hat_bone_name) == -1:
		hat_bone_name = "hat"
	if skeleton.find_bone(hat_bone_name) == -1:
		push_warning("Wizard: Could not find a hat bone.")
		return

	hat_armature = find_child("Armature", true, false) as Node3D
	if hat_armature == null:
		push_warning("Wizard: Could not find the hat Armature node.")
		return

	var attachment := BoneAttachment3D.new()
	attachment.name = "HatAttachment"
	attachment.bone_name = hat_bone_name
	skeleton.add_child(attachment)
	hat_armature.reparent(attachment, true)
	hat_rest_transform = hat_armature.transform
	add_hat_cheese()

	for candidate in hat_armature.find_children("*", "PhysicalBoneSimulator3D", true, false):
		hat_simulator = candidate as PhysicalBoneSimulator3D
		hat_simulator.active = false
		break

	hat_skeleton = hat_armature.find_child("Skeleton3D", true, false) as Skeleton3D
	if hat_skeleton == null or hat_simulator == null:
		push_warning("Wizard: Could not find the hat skeleton or its physics bones.")
		return

	for node in hat_simulator.find_children("*", "PhysicalBone3D", true, false):
		var hat_bone := node as PhysicalBone3D
		var bone_id := hat_bone.get_bone_id()
		if bone_id < 0:
			continue
		hat_bone_ids.append(bone_id)
		hat_bone_rest_rotations.append(hat_skeleton.get_bone_pose_rotation(bone_id))


func add_hat_cheese() -> void:
	var hat_mesh := hat_armature.find_child("Cylinder", true, false) as MeshInstance3D
	if hat_mesh == null or hat_mesh.mesh == null:
		push_warning("Wizard: Could not find the hat mesh for cheese placement.")
		return

	var hat_bounds := hat_mesh.get_aabb()
	var center := hat_bounds.get_center()
	var spread := hat_bounds.size * 0.12
	var cheese_offsets: Array[Vector3] = [
		Vector3(-0.6, -0.4, -0.2),
		Vector3(0.5, -0.15, 0.4),
		Vector3(-0.2, 0.45, 0.55),
		Vector3(0.35, 0.55, -0.5),
		Vector3(-0.75, 0.15, 0.35),
		Vector3(0.72, 0.3, -0.25),
		Vector3(-0.4, -0.65, 0.65),
		Vector3(0.25, -0.55, -0.7),
		Vector3(0.05, 0.72, -0.15),
		Vector3(-0.62, 0.65, -0.45),
		Vector3(0.68, -0.65, 0.12),
		Vector3(-0.15, -0.2, 0.75),
		Vector3(0.42, 0.05, -0.72),
		Vector3(-0.72, -0.1, -0.68),
		Vector3(0.12, 0.35, 0.05)
	]
	var cheese_scale := maxf(minf(hat_bounds.size.x, minf(hat_bounds.size.y, hat_bounds.size.z)) * 0.035, 0.0001)
	hat_cheese_motion = hat_bounds.size * 0.008

	for index in range(cheese_offsets.size()):
		var cheese_mesh := HAT_CHEESE_SCENE.instantiate() as Node3D
		if cheese_mesh == null:
			continue

		hat_armature.add_child(cheese_mesh)
		cheese_mesh.scale = Vector3.ONE * cheese_scale
		var mesh_position := center + spread * cheese_offsets[index]
		cheese_mesh.position = hat_armature.to_local(hat_mesh.to_global(mesh_position))
		cheese_mesh.rotation = Vector3(0.3 + index * 0.4, index * 1.7, 0.2 - index * 0.3)
		hat_cheese_meshes.append(cheese_mesh)
		hat_cheese_origins.append(cheese_mesh.position)


func _process(delta: float) -> void:
	if hat_armature == null or not is_instance_valid(hat_armature) or hat_skeleton == null:
		return

	var movement_strength := 0.0
	if waist != null and is_instance_valid(waist):
		var horizontal_speed := Vector2(waist.linear_velocity.x, waist.linear_velocity.z).length()
		movement_strength = clampf(horizontal_speed / 1.5, 0.0, 1.0)
	if walking:
		movement_strength = maxf(movement_strength, 0.3)

	hat_elapsed += delta * hat_jiggle_speed * (0.25 + movement_strength)
	var amount := hat_jiggle_amount * movement_strength
	var jiggle := Vector3(
		sin(hat_elapsed) * amount + sin(walk_phase * 2.0) * amount * 0.5,
		sin(hat_elapsed * 0.73 + 1.2) * amount * 0.45,
		sin(hat_elapsed * 1.17 + 2.4) * amount * 0.7 + sin(walk_phase * 2.0 + PI * 0.5) * amount * 0.3
	)
	hat_armature.transform = hat_rest_transform
	for index in range(hat_cheese_meshes.size()):
		var cheese_mesh := hat_cheese_meshes[index]
		if is_instance_valid(cheese_mesh):
			var origin := hat_cheese_origins[index]
			cheese_mesh.position = origin + Vector3(
				sin(hat_elapsed + float(index)) * hat_cheese_motion.x,
				sin(hat_elapsed * 0.8 + float(index) * 1.3) * hat_cheese_motion.y,
				cos(hat_elapsed * 0.9 + float(index) * 0.7) * hat_cheese_motion.z
			)
			cheese_mesh.rotate_y(delta * (0.25 + float(index) * 0.08))

	for index in range(hat_bone_ids.size()):
		var bone_weight := 0.7 + float(index) * 0.35
		var phase := float(index) * 0.65
		var bone_jiggle := Vector3(
			jiggle.x * bone_weight + sin(hat_elapsed + phase) * amount * 0.25,
			jiggle.y * bone_weight,
			jiggle.z * bone_weight + cos(hat_elapsed + phase) * amount * 0.2
		)
		var offset := Quaternion(Vector3.RIGHT, bone_jiggle.x) \
			* Quaternion(Vector3.UP, bone_jiggle.y) \
			* Quaternion(Vector3.FORWARD, bone_jiggle.z)
		hat_skeleton.set_bone_pose_rotation(
			hat_bone_ids[index],
		hat_bone_rest_rotations[index] * offset
		)



func get_blob_position() -> Vector3:
	if follow_target == null or not is_instance_valid(follow_target):
		return Vector3.ZERO

	var blob := follow_target as BlobBody

	if blob != null and blob.is_ready:
		return blob.center

	return follow_target.global_position


func setup_leg(side: String, upper_name: String, lower_name: String, foot_name: String):
	var upper := physical_bones.get(upper_name) as PhysicalBone3D
	var lower := physical_bones.get(lower_name) as PhysicalBone3D
	var foot := physical_bones.get(foot_name) as PhysicalBone3D

	if upper == null or lower == null or foot == null:
		push_warning("Wizard: Missing bones for " + side + " leg.")
		return

	leg_bones[upper] = true
	leg_bones[lower] = true
	leg_bones[foot] = true

	legs[side] = {
		"t": 1.0,
		"upper": upper,
		"lower": lower,
		"foot": foot,
		"upper_rest": rest_rotations[upper_name],
		"lower_rest": rest_rotations[lower_name],
		"foot_rest": rest_rotations[foot_name]
	}


func _physics_process(delta):
	if skeleton == null or simulator == null or waist == null:
		return

	elapsed += delta

	update_follow(delta)
	update_attacks(delta)
	_check_charged_bite()
	_update_ground_gas_cloud()

	if walking:
		walk_phase += delta * walk_speed * TAU

	update_stumbles(delta)
	var lunge_ragdoll_active := active_attack == Attack.BACKBEND_LUNGE and lunge_launched
	if not lunge_ragdoll_active:
		control_body_bones(delta)
		control_legs(delta)
		apply_leg_separation()
		apply_body_support()
		if active_attack == Attack.NONE:
			apply_forward_movement()




func update_attacks(delta: float) -> void:
	var blob := follow_target as BlobBody
	if blob == null or not is_instance_valid(blob) or not blob.is_ready:
		return

	if active_attack == Attack.NONE:
		if requested_manual_attack != Attack.NONE:
			var requested_attack := requested_manual_attack
			requested_manual_attack = Attack.NONE
			if requested_attack == Attack.BACKBEND_LUNGE:
				_start_lunge_attack(blob)
			else:
				_start_kick_attack(blob)
			return

		attack_cooldown -= delta
		if attack_cooldown <= 0.0:
			_start_random_attack(blob)
		return

	walking = false
	match active_attack:
		Attack.KICK:
			var right_leg: Dictionary = legs.get("right", {})
			var kick_foot := right_leg.get("foot") as PhysicalBone3D
			if kick_foot != null and is_instance_valid(kick_foot):
				var kick_target := blob.get_nearest_surface_point(kick_foot.global_position)
				var kick_direction := kick_target - kick_foot.global_position
				if kick_direction.length_squared() > 0.001:
					PhysicsServer3D.body_apply_central_force(
						kick_foot.get_rid(),
						kick_direction.normalized() * kick_drive_force * kick_foot.mass
					)
				if not kick_hit and kick_foot.global_position.distance_to(blob.center) <= blob.rest_radius + kick_contact_distance:
					kick_hit = true
					var fling_direction := blob.center - kick_foot.global_position
					fling_direction.y = 0.0
					if fling_direction.length_squared() < 0.001:
						fling_direction = -global_basis.z
					fling_direction = fling_direction.normalized()
					blob.take_damage(kick_damage)
					blob.apply_central_impulse(
						(fling_direction * kick_knockback + Vector3.UP * kick_lift) * blob.total_mass
					)
			attack_timer -= delta
			if attack_timer <= 0.0:
				_finish_attack()
		Attack.GRAB_THROW:
			if not blob.wizard_grabbed or grab_foot == null or not is_instance_valid(grab_foot):
				blob.wizard_grabbed = false
				grab_foot = null
				_finish_attack()
				return
			attack_timer -= delta
			var hold_position := grab_foot.global_position + Vector3.UP * 0.35
			var hold_error := hold_position - blob.center
			var hold_force := hold_error * grab_hold_strength - blob.center_velocity * 12.0
			blob.apply_central_force(hold_force * blob.total_mass)
			PhysicsServer3D.body_apply_central_force(
				grab_foot.get_rid(),
				Vector3.UP * grab_foot.mass * 4.0
			)
			if attack_timer <= 0.0:
				blob.wizard_grabbed = false
				blob.take_damage(throw_damage)
				blob.apply_central_impulse(
					(throw_direction * throw_force + Vector3.UP * throw_lift) * blob.total_mass
				)
				grab_foot = null
				_finish_attack()
		Attack.BACKBEND_LUNGE:
			if not lunge_launched:
				_update_lunge_warning(true)
				attack_timer -= delta
				if attack_timer <= lunge_charge_duration:
					lunge_launched = true
					lunge_slam_started = false
					_update_lunge_warning(false)
					attack_timer = lunge_air_time
					for bone_value in physical_bones.values():
						var body_part := bone_value as PhysicalBone3D
						if body_part != null and body_part.is_simulating_physics():
							PhysicsServer3D.body_apply_central_impulse(
								body_part.get_rid(),
								(lunge_direction * lunge_body_impulse + Vector3.UP * lunge_takeoff_impulse) * body_part.mass
							)
			elif not lunge_slam_started:
				attack_timer -= delta
				var target_error := lunge_target_position - waist.global_position
				target_error.y = 0.0
				if target_error.length_squared() > 0.01:
					var target_direction := target_error.normalized()
					for bone_value in physical_bones.values():
						var body_part := bone_value as PhysicalBone3D
						if body_part == null or not body_part.is_simulating_physics():
							continue
						var forward_speed := body_part.linear_velocity.dot(target_direction)
						if forward_speed < lunge_max_speed:
							PhysicsServer3D.body_apply_central_force(
								body_part.get_rid(),
								target_direction * lunge_drive_force * body_part.mass
							)
				if attack_timer <= 0.0:
					lunge_slam_started = true
					attack_timer = lunge_slam_duration
					for bone_value in physical_bones.values():
						var body_part := bone_value as PhysicalBone3D
						if body_part != null and body_part.is_simulating_physics():
							PhysicsServer3D.body_apply_central_impulse(
								body_part.get_rid(),
								Vector3.DOWN * lunge_downward_impulse * body_part.mass
							)
			else:
				attack_timer -= delta
				if not lunge_hit:
					var impact_distance := INF
					var impact_position := waist.global_position
					var target_error := lunge_target_position - waist.global_position
					target_error.y = 0.0
					var target_direction := target_error.normalized() if target_error.length_squared() > 0.01 else lunge_direction
					for bone_value in physical_bones.values():
						var body_part := bone_value as PhysicalBone3D
						if body_part == null or not body_part.is_simulating_physics():
							continue
						var body_distance := body_part.global_position.distance_to(blob.center)
						if body_distance < impact_distance:
							impact_distance = body_distance
							impact_position = body_part.global_position

						var forward_speed := body_part.linear_velocity.dot(target_direction)
						if forward_speed < lunge_max_speed:
							var drive_scale := clampf((lunge_max_speed - forward_speed) / lunge_max_speed, 0.0, 1.0)
							PhysicsServer3D.body_apply_central_force(
								body_part.get_rid(),
								target_direction * lunge_drive_force * drive_scale * body_part.mass
							)
						var downward_speed := -body_part.linear_velocity.y
						if downward_speed < lunge_max_downward_speed:
							var slam_scale := clampf((lunge_max_downward_speed - downward_speed) / lunge_max_downward_speed, 0.0, 1.0)
							PhysicsServer3D.body_apply_central_force(
								body_part.get_rid(),
								Vector3.DOWN * lunge_downward_force * slam_scale * body_part.mass
							)
					if impact_distance <= blob.rest_radius + lunge_contact_range:
						lunge_hit = true
						blob.take_damage(lunge_damage)
						_spawn_lunge_impact_effects(impact_position)
						var impact_direction := blob.center - impact_position
						impact_direction.y = 0.0
						if impact_direction.length_squared() < 0.001:
							impact_direction = -lunge_direction
						impact_direction = impact_direction.normalized()
						blob.apply_central_impulse(
							(impact_direction * 30.0 + Vector3.UP * 22.0) * blob.total_mass
						)
				if lunge_hit or attack_timer <= 0.0:
					_finish_attack()
		Attack.CHEESE_BEAM:
			if not beam_fired:
				_update_beam_visual(false)
				attack_timer -= delta
				if attack_timer <= 0.0:
					beam_fired = true
					attack_timer = 0.24
					_fire_cheese_beam(blob)
					_update_beam_visual(true)
			else:
				_update_beam_visual(true)
				attack_timer -= delta
				if attack_timer <= 0.0:
					beam_visual.visible = false
					_finish_attack()
		Attack.FART_CLOUD:
			attack_timer -= delta
			fart_tick_timer -= delta
			_update_fart_clouds()
			if fart_tick_timer <= 0.0:
				_damage_in_fart_cloud(blob)
				fart_tick_timer = fart_damage_interval
			if attack_timer <= 0.0:
				for cloud in fart_clouds:
					cloud.visible = false
				_finish_attack()

func _check_charged_bite() -> void:
	var blob := follow_target as BlobBody
	if wizard_defeated or blob == null or not is_instance_valid(blob):
		return
	if not blob.charged_bite_pending or blob.center_velocity.length() < bite_minimum_speed:
		return

	var nearest_distance := INF
	var nearest_position := waist.global_position
	for bone_value in physical_bones.values():
		var body_part := bone_value as PhysicalBone3D
		if body_part == null or not is_instance_valid(body_part):
			continue

		var distance := blob.center.distance_to(body_part.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_position = body_part.global_position

	if nearest_distance > blob.rest_radius + bite_contact_distance:
		return

	var toward_wizard := nearest_position - blob.center
	if toward_wizard.length_squared() > 0.001:
		if blob.center_velocity.normalized().dot(toward_wizard.normalized()) < 0.45:
			return

	var bite_strength := blob.charged_bite_strength
	blob.consume_charged_bite()
	blob.eat_cheese()
	current_health = maxf(current_health - bite_damage * bite_strength, 0.0)
	health_changed.emit(current_health, maximum_health)
	_spawn_bite_cheese(nearest_position)
	print("Player bit the wizard! Wizard health: ", current_health)

	if blob.current_growth >= eat_growth_threshold and current_health <= eat_health_threshold:
		wizard_defeated = true
		current_health = 0.0
		health_changed.emit(current_health, maximum_health)
		wizard_defeated_signal.emit()
		print("The Cheese Wizard is defeated!")
		_leave_ragdoll_on_floor()


func _leave_ragdoll_on_floor() -> void:
	walking = false
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	if simulator != null:
		simulator.active = true

	for bone_value in physical_bones.values():
		var body_part := bone_value as PhysicalBone3D
		if body_part == null:
			continue
		body_part.linear_velocity = Vector3.ZERO
		body_part.angular_velocity = Vector3.ZERO

	for particle_node in find_children("*", "GPUParticles3D", true, false):
		var particles := particle_node as GPUParticles3D
		particles.emitting = false
		particles.visible = false




func _spawn_bite_cheese(spawn_position: Vector3) -> void:
	var cheese_piece := RigidBody3D.new()
	cheese_piece.name = "WizardCheeseBite"
	cheese_piece.mass = 0.12
	cheese_piece.collision_layer = 0
	cheese_piece.collision_mask = 0
	cheese_piece.top_level = true
	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		scene_root = get_parent()
	scene_root.add_child(cheese_piece)
	cheese_piece.global_position = spawn_position

	var cheese_model := HAT_CHEESE_SCENE.instantiate() as Node3D
	if cheese_model != null:
		cheese_piece.add_child(cheese_model)
		cheese_model.scale = Vector3.ONE * 0.12

	var collision_shape := CollisionShape3D.new()
	var chunk_shape := SphereShape3D.new()
	chunk_shape.radius = 0.12
	collision_shape.shape = chunk_shape
	cheese_piece.add_child(collision_shape)
	cheese_piece.apply_central_impulse(
		(Vector3.UP * 1.5 + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))) * 2.5
	)
	get_tree().create_timer(1.5).timeout.connect(cheese_piece.queue_free)


func _start_random_attack(blob: BlobBody) -> void:
	var distance := waist.global_position.distance_to(blob.center)
	if distance <= grab_range and randf() < 0.35:
		var right_leg: Dictionary = legs.get("right", {})
		grab_foot = right_leg.get("foot") as PhysicalBone3D
		if grab_foot == null or not is_instance_valid(grab_foot):
			return
		active_attack = Attack.GRAB_THROW
		attack_timer = grab_duration
		blob.wizard_grabbed = true
		blob.take_damage(5.0)
		PhysicsServer3D.body_apply_central_impulse(
			grab_foot.get_rid(),
			Vector3.UP * grab_foot.mass * 5.0
		)
		throw_direction = blob.center - waist.global_position
		throw_direction.y = 0.0
		if throw_direction.length_squared() < 0.001:
			throw_direction = -global_basis.z
		throw_direction = throw_direction.normalized()
		return

	if distance <= lunge_max_range and randf() < 0.65:
		_start_lunge_attack(blob)
		return

	if distance <= kick_range and randf() < 0.55:
		_start_kick_attack(blob)
		return

	match randi_range(0, 1):
		0:
			active_attack = Attack.CHEESE_BEAM
			attack_timer = 1.0
			beam_fired = false
			var direction := blob.center - _beam_origin()
			beam_direction = direction.normalized() if direction.length_squared() > 0.001 else -global_basis.z
			_ensure_beam_visual()
			_update_beam_visual(false)
		1:
			active_attack = Attack.FART_CLOUD
			attack_timer = fart_duration
			fart_tick_timer = 0.45
			_ensure_fart_clouds()
			_update_fart_clouds()


func _start_lunge_attack(blob: BlobBody) -> void:
	active_attack = Attack.BACKBEND_LUNGE
	attack_timer = lunge_windup_duration
	lunge_launched = false
	lunge_slam_started = false
	lunge_hit = false
	print("Wizard: lunge started")
	var to_blob := blob.center - waist.global_position
	to_blob.y = 0.0
	lunge_direction = to_blob.normalized() if to_blob.length_squared() > 0.001 else -global_basis.z
	lunge_target_position = blob.center
	lunge_warning_radius = blob.rest_radius + lunge_contact_range
	lunge_warning_ground_y = _get_lunge_ground_height(blob)
	_ensure_lunge_warning()
	_update_lunge_warning(true)


func _get_lunge_ground_height(blob: BlobBody) -> float:
	var ray_start := Vector3(lunge_target_position.x, blob.center.y + 3.0, lunge_target_position.z)
	var ray_end := Vector3(lunge_target_position.x, blob.center.y - 12.0, lunge_target_position.z)
	var excluded_rids: Array[RID] = []
	for bone_value in physical_bones.values():
		var body_part := bone_value as PhysicalBone3D
		if body_part != null and is_instance_valid(body_part):
			excluded_rids.append(body_part.get_rid())

	var space_state := get_world_3d().direct_space_state
	for attempt in range(32):
		var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end)
		query.exclude = excluded_rids
		var result := space_state.intersect_ray(query)
		if result.is_empty():
			break
		if result.get("collider") == blob:
			ray_start = result["position"] + Vector3.DOWN * 0.15
			continue
		return (result["position"] as Vector3).y
	return blob.center.y - blob.rest_radius


func _ensure_lunge_warning() -> void:
	if lunge_warning != null:
		return

	lunge_warning_mesh = CylinderMesh.new()
	lunge_warning_mesh.top_radius = lunge_warning_radius
	lunge_warning_mesh.bottom_radius = lunge_warning_radius
	lunge_warning_mesh.height = 0.08
	lunge_warning = MeshInstance3D.new()
	lunge_warning.name = "MeteorImpactWarning"
	lunge_warning.mesh = lunge_warning_mesh
	lunge_warning.top_level = true
	lunge_warning_material = StandardMaterial3D.new()
	lunge_warning_material.albedo_color = Color(1.0, 0.08, 0.015, 0.9)
	lunge_warning_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lunge_warning_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lunge_warning_material.no_depth_test = true
	lunge_warning_material.emission_enabled = true
	lunge_warning_material.emission = Color(1.0, 0.08, 0.01)
	lunge_warning_material.emission_energy_multiplier = 2.0
	lunge_warning_material.render_priority = 2
	lunge_warning.material_override = lunge_warning_material
	add_child(lunge_warning)


func _update_lunge_warning(show_warning: bool) -> void:
	if lunge_warning == null:
		return

	lunge_warning.visible = show_warning
	if not show_warning:
		return

	lunge_warning_mesh.top_radius = lunge_warning_radius
	lunge_warning_mesh.bottom_radius = lunge_warning_radius
	lunge_warning_mesh.height = 0.08
	lunge_warning.global_position = Vector3(
		lunge_target_position.x,
		lunge_warning_ground_y + 0.06,
		lunge_target_position.z
	)
	var pulse := 0.75 + 0.2 * sin(elapsed * 12.0)
	lunge_warning_material.albedo_color.a = pulse


func _spawn_lunge_impact_effects(impact_position: Vector3) -> void:
	var dust_mesh := QuadMesh.new()
	dust_mesh.size = Vector2(0.7, 0.7)
	var dust_material := StandardMaterial3D.new()
	dust_material.albedo_color = Color(0.52, 0.43, 0.32, 0.7)
	dust_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dust_mesh.material = dust_material

	var dust_process := ParticleProcessMaterial.new()
	dust_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	dust_process.emission_sphere_radius = 0.35
	dust_process.direction = Vector3.UP
	dust_process.spread = 180.0
	dust_process.initial_velocity_min = 2.0
	dust_process.initial_velocity_max = 7.0
	dust_process.gravity = Vector3.DOWN * 3.0
	dust_process.scale_min = 1.2
	dust_process.scale_max = 3.5
	dust_process.color = Color(0.58, 0.48, 0.36, 0.65)

	var dust := GPUParticles3D.new()
	dust.name = "LungeImpactDust"
	dust.amount = 90
	dust.lifetime = 1.4
	dust.one_shot = true
	dust.explosiveness = 1.0
	dust.local_coords = true
	dust.process_material = dust_process
	dust.draw_pass_1 = dust_mesh
	dust.top_level = true
	add_child(dust)
	dust.global_position = impact_position
	dust.emitting = true
	_despawn_lunge_effect(dust, dust.lifetime + 0.3)

	for index in range(14):
		var cheese_chunk := RigidBody3D.new()
		cheese_chunk.name = "FlyingCheese"
		cheese_chunk.mass = 0.18
		cheese_chunk.collision_layer = 0
		cheese_chunk.collision_mask = 0
		cheese_chunk.linear_damp = 0.15
		cheese_chunk.angular_damp = 0.2
		cheese_chunk.top_level = true
		add_child(cheese_chunk)
		cheese_chunk.global_position = impact_position + Vector3(
			randf_range(-0.45, 0.45),
			randf_range(-0.1, 0.35),
			randf_range(-0.45, 0.45)
		)

		var cheese_visual := HAT_CHEESE_SCENE.instantiate() as Node3D
		if cheese_visual == null:
			cheese_chunk.queue_free()
			continue
		cheese_chunk.add_child(cheese_visual)
		cheese_visual.scale = Vector3.ONE * randf_range(0.08, 0.15)
		cheese_visual.rotation = Vector3(
			randf_range(0.0, TAU),
			randf_range(0.0, TAU),
			randf_range(0.0, TAU)
		)

		var collision_shape := CollisionShape3D.new()
		var chunk_shape := SphereShape3D.new()
		chunk_shape.radius = 0.12
		collision_shape.shape = chunk_shape
		cheese_chunk.add_child(collision_shape)

		var scatter_direction := Vector3(
			randf_range(-1.0, 1.0),
			randf_range(0.4, 1.4),
			randf_range(-1.0, 1.0)
		).normalized()
		cheese_chunk.apply_central_impulse(scatter_direction * randf_range(3.0, 8.0))
		cheese_chunk.angular_velocity = Vector3(
			randf_range(-12.0, 12.0),
			randf_range(-12.0, 12.0),
			randf_range(-12.0, 12.0)
		)
		_despawn_lunge_effect(cheese_chunk, randf_range(1.6, 2.6))


func _despawn_lunge_effect(effect: Node, lifetime: float) -> void:
	await get_tree().create_timer(lifetime).timeout
	if is_instance_valid(effect):
		effect.queue_free()


func _start_kick_attack(blob: BlobBody) -> void:
	active_attack = Attack.KICK
	attack_timer = kick_windup_duration
	kick_hit = false
	print("Wizard: kick started")
	_start_kick_windup(blob)


func _start_kick_windup(blob: BlobBody) -> void:
	var direction := blob.center - waist.global_position
	direction.y = 0.0
	if direction.length_squared() < 0.001:
		direction = -global_basis.z
	direction = direction.normalized()

	var right_leg: Dictionary = legs.get("right", {})
	var kick_foot := right_leg.get("foot") as PhysicalBone3D
	if kick_foot != null:
		PhysicsServer3D.body_apply_central_impulse(
			kick_foot.get_rid(),
			(direction * 2.5 + Vector3.UP * 1.5) * kick_foot.mass
		)


func _resolve_kick(blob: BlobBody) -> void:
	var right_leg: Dictionary = legs.get("right", {})
	var kick_foot := right_leg.get("foot") as PhysicalBone3D
	if kick_foot == null or not is_instance_valid(kick_foot):
		return

	var surface_point := blob.get_nearest_surface_point(kick_foot.global_position)
	if kick_foot.global_position.distance_to(surface_point) > kick_contact_distance:
		return

	var direction := blob.center - kick_foot.global_position
	direction.y = 0.0
	if direction.length_squared() < 0.001:
		direction = -global_basis.z
	direction = direction.normalized()
	blob.take_damage(kick_damage)
	blob.apply_central_impulse(
		(direction * kick_knockback + Vector3.UP * kick_lift) * blob.total_mass
	)


func _beam_origin() -> Vector3:
	if head_bone != null and is_instance_valid(head_bone):
		return head_bone.global_position + Vector3.UP * 0.15
	return waist.global_position + Vector3.UP * 0.8


func _ensure_beam_visual() -> void:
	if beam_visual != null:
		return

	beam_mesh = CylinderMesh.new()
	beam_mesh.top_radius = beam_radius
	beam_mesh.bottom_radius = beam_radius
	beam_mesh.height = beam_range
	beam_visual = MeshInstance3D.new()
	beam_visual.name = "CheeseBeam"
	beam_visual.mesh = beam_mesh
	beam_visual.top_level = true
	beam_visual.visible = false
	beam_material = StandardMaterial3D.new()
	beam_material.albedo_color = Color(1.0, 0.73, 0.12, 0.4)
	beam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_material.emission_enabled = true
	beam_material.emission = Color(1.0, 0.55, 0.05)
	beam_visual.material_override = beam_material
	add_child(beam_visual)


func _update_beam_visual(firing: bool) -> void:
	if beam_visual == null:
		return

	var origin := _beam_origin()
	beam_mesh.height = beam_range
	var beam_width := beam_radius if firing else beam_radius * 0.3
	beam_mesh.top_radius = beam_width
	beam_mesh.bottom_radius = beam_width
	beam_material.albedo_color.a = 0.9 if firing else 0.3
	beam_visual.global_position = origin + beam_direction * beam_range * 0.5
	beam_visual.global_basis = Basis(Quaternion(Vector3.UP, beam_direction))
	beam_visual.visible = true


func _fire_cheese_beam(blob: BlobBody) -> void:
	var origin := _beam_origin()
	var distance_along_beam := clampf((blob.center - origin).dot(beam_direction), 0.0, beam_range)
	var closest_point := origin + beam_direction * distance_along_beam
	if closest_point.distance_to(blob.center) > blob.rest_radius + beam_radius:
		return

	blob.take_damage(beam_damage)
	blob.apply_central_impulse(beam_direction * beam_knockback * blob.total_mass)


func _ensure_fart_clouds() -> void:
	if not fart_clouds.is_empty():
		for cloud in fart_clouds:
			cloud.visible = true
		return

	var cloud_mesh := SphereMesh.new()
	cloud_mesh.radius = 0.55
	cloud_mesh.height = 1.1
	var cloud_material := StandardMaterial3D.new()
	cloud_material.albedo_color = Color(0.55, 0.9, 0.18, 0.36)
	cloud_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for index in range(6):
		var cloud := MeshInstance3D.new()
		cloud.name = "FartCloud%d" % index
		cloud.mesh = cloud_mesh
		cloud.material_override = cloud_material
		cloud.top_level = true
		add_child(cloud)
		fart_clouds.append(cloud)


func _update_fart_clouds() -> void:
	var cloud_center := waist.global_position
	for index in range(fart_clouds.size()):
		var angle := TAU * float(index) / float(fart_clouds.size()) + elapsed * 0.35
		var height := 0.25 + float(index % 3) * 0.45
		var cloud := fart_clouds[index]
		cloud.global_position = cloud_center + Vector3(cos(angle) * 1.0, height, sin(angle) * 1.0)
		var puff := 0.8 + 0.15 * sin(elapsed * 2.0 + float(index))
		cloud.scale = Vector3.ONE * puff
		cloud.visible = true


func _damage_in_fart_cloud(blob: BlobBody) -> void:
	var offset := blob.center - waist.global_position
	if offset.length() > fart_radius + blob.rest_radius:
		return

	blob.take_damage(fart_damage)
	if offset.length_squared() > 0.001:
		blob.apply_central_impulse(offset.normalized() * 1.5 * blob.total_mass)


func _finish_attack() -> void:
	active_attack = Attack.NONE
	attack_cooldown = randf_range(attack_interval_min, attack_interval_max)
	if lunge_warning != null:
		lunge_warning.visible = false


func _setup_body_gas() -> void:
	gas_particle_mesh = SphereMesh.new()
	gas_particle_mesh.radius = 0.12
	gas_particle_mesh.height = 0.24
	gas_particle_material = StandardMaterial3D.new()
	gas_particle_material.albedo_color = Color(0.55, 0.88, 0.2, 0.72)
	gas_particle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gas_particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gas_particle_material.vertex_color_use_as_albedo = true
	gas_particle_mesh.material = gas_particle_material

	var gas_material := ParticleProcessMaterial.new()
	gas_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	gas_material.emission_sphere_radius = 0.12
	gas_material.direction = Vector3.UP
	gas_material.spread = 180.0
	gas_material.initial_velocity_min = 0.35
	gas_material.initial_velocity_max = 1.8
	gas_material.gravity = Vector3.DOWN * 3.2
	gas_material.scale_min = 0.35
	gas_material.scale_max = 1.1
	gas_material.color = Color(0.65, 0.95, 0.28, 0.8)

	for bone_value in physical_bones.values():
		var body_part := bone_value as PhysicalBone3D
		var emitter := GPUParticles3D.new()
		emitter.name = "GasEmitter"
		emitter.amount = 36
		emitter.lifetime = 2.4
		emitter.explosiveness = 0.0
		emitter.local_coords = false
		emitter.process_material = gas_material
		emitter.draw_pass_1 = gas_particle_mesh
		body_part.add_child(emitter)
		emitter.emitting = true
		body_gas_emitters.append(emitter)

	var cloud_material := ParticleProcessMaterial.new()
	cloud_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	cloud_material.emission_sphere_radius = 1.0
	cloud_material.direction = Vector3.UP
	cloud_material.spread = 180.0
	cloud_material.initial_velocity_min = 0.05
	cloud_material.initial_velocity_max = 0.35
	cloud_material.gravity = Vector3(0.0, -0.12, 0.0)
	cloud_material.scale_min = 0.35
	cloud_material.scale_max = 0.9
	cloud_material.color = Color(0.56, 0.85, 0.16, 0.26)

	ground_gas_cloud = GPUParticles3D.new()
	ground_gas_cloud.name = "GroundGasCloud"
	ground_gas_cloud.amount = 100
	ground_gas_cloud.lifetime = 5.0
	ground_gas_cloud.explosiveness = 0.0
	ground_gas_cloud.local_coords = false
	ground_gas_cloud.process_material = cloud_material
	ground_gas_cloud.draw_pass_1 = gas_particle_mesh
	ground_gas_cloud.top_level = true
	add_child(ground_gas_cloud)
	ground_gas_cloud.emitting = true


func _update_ground_gas_cloud() -> void:
	if ground_gas_cloud == null or waist == null:
		return

	var ground_height := waist.global_position.y - 0.9
	for side in ["left", "right"]:
		var leg: Dictionary = legs.get(side, {})
		var foot := leg.get("foot") as PhysicalBone3D
		if foot != null and is_instance_valid(foot):
			ground_height = minf(ground_height, foot.global_position.y)

	ground_gas_cloud.global_position = Vector3(
		waist.global_position.x,
		ground_height + 0.12,
		waist.global_position.z
	)


func update_follow(delta):
	if not follow_enabled:
		return

	if follow_target == null or not is_instance_valid(follow_target):
		follow_target = get_tree().get_first_node_in_group("blob") as SoftBody3D

		if follow_target == null:
			walking = false
			return

	var to_target: Vector3 = get_blob_position() - waist.global_position
	to_target.y = 0.0

	var distance := to_target.length()

	# Always face the blob.
	if distance > 0.1:
		var desired_yaw: float = atan2(-to_target.x, -to_target.z)
		desired_yaw += sin(elapsed * 0.7) * drunk_veer * drunkenness

		var diff: float = angle_difference(heading_yaw, desired_yaw)
		var max_turn: float = turn_speed * delta

		var previous_yaw := heading_yaw

		heading_yaw += clampf(diff, -max_turn, max_turn)

# Measure how quickly the wizard is turning.
		var actual_turn := absf(angle_difference(previous_yaw, heading_yaw))

		var target_turn_intensity := clampf(
			actual_turn / maxf(max_turn, 0.001),
			0.0,
			1.0
		)

		turn_intensity = lerpf(
			turn_intensity,
			target_turn_intensity,
			clampf(delta * separation_smoothing, 0.0, 1.0)
		)

	heading_offset = Quaternion(Vector3.UP, heading_yaw - initial_yaw)

	# Keep walking whenever the blob is outside stopping distance.
	walking = distance > stop_distance


func update_stumbles(delta):
	stumble_timer -= delta

	stumble_offset = stumble_offset.lerp(
		Vector3.ZERO,
		delta * 0.8
	)

	if stumble_timer <= 0.0:
		stumble_timer = randf_range(1.5, 4.0)

		if randf() < stumble_chance * drunkenness:
			stumble_offset = Vector3(
				randf_range(-1.0, 1.0),
				0.0,
				randf_range(-1.0, 1.0)
			) * drunkenness




func get_gait_pose(t: float) -> Vector2:
	var lift_end := lift_fraction
	var step_end := lift_fraction + step_fraction

	if t < lift_end:
		var lift_k := smoothstep(0.0, 1.0, t / lift_end)

		return Vector2(
			lerpf(-step_back, lift_hip, lift_k),
			lerpf(0.0, lift_knee, lift_k)
		)

	if t < step_end:
		var step_k := (t - lift_end) / step_fraction
		var hip_k := smoothstep(0.0, 1.0, step_k)
		var knee_k := step_k * step_k

		return Vector2(
			lerpf(lift_hip, step_reach, hip_k),
			lerpf(lift_knee, 0.0, knee_k)
		)

	var return_k := (t - step_end) / (1.0 - step_end)

	return Vector2(
		lerpf(step_reach, -step_back, return_k),
		0.0
	)


func control_legs(delta):
	if not walking:
		for side in legs:
			var leg: Dictionary = legs[side]

			for part in ["upper", "lower", "foot"]:
				var bone: PhysicalBone3D = leg[part]

				if not bone.is_simulating_physics():
					continue

				apply_motor(
					bone,
					leg[part + "_rest"],
					delta,
					leg_motor_strength,
					leg_motor_speed
				)

		return

	for side in legs:
		var leg: Dictionary = legs[side]

		var upper: PhysicalBone3D = leg["upper"]
		var lower: PhysicalBone3D = leg["lower"]
		var foot: PhysicalBone3D = leg["foot"]

		if not upper.is_simulating_physics():
			continue
		if not lower.is_simulating_physics():
			continue
		if not foot.is_simulating_physics():
			continue

		var phase := walk_phase

		if side == "right":
			phase += PI

		var t := fposmod(phase, TAU) / TAU
		leg["t"] = t

		var pose := get_gait_pose(t)

		var wobble := (
			sin(elapsed * wobble_speed + phase)
			* drunkenness
			* 5.0
		)

		var hip_deg := pose.x + wobble
		var knee_deg := pose.y

		var foot_deg := -foot_swing * (
			pose.x / maxf(step_reach, 1.0)
		)

		var upper_desired: Quaternion = (
			leg["upper_rest"]
			* Quaternion(
				leg_swing_axis.normalized(),
				deg_to_rad(hip_deg)
			)
		)

		var lower_desired: Quaternion = (
			leg["lower_rest"]
			* Quaternion(
				knee_bend_axis.normalized(),
				deg_to_rad(knee_deg)
			)
		)

		var foot_desired: Quaternion = (
			leg["foot_rest"]
			* Quaternion(
				foot_swing_axis.normalized(),
				deg_to_rad(foot_deg)
			)
		)

		apply_motor(upper, upper_desired, delta, leg_motor_strength, leg_motor_speed)
		apply_motor(lower, lower_desired, delta, leg_motor_strength, leg_motor_speed)
		apply_motor(foot, foot_desired, delta, leg_motor_strength * 0.5, leg_motor_speed)


func apply_leg_separation():
	if not legs.has("left") or not legs.has("right"):
		return

	if not waist.is_simulating_physics():
		return

	var left_foot: PhysicalBone3D = legs["left"]["foot"]
	var right_foot: PhysicalBone3D = legs["right"]["foot"]

	if not left_foot.is_simulating_physics():
		return

	if not right_foot.is_simulating_physics():
		return

	# Character's local right direction.
	var character_forward := Vector3(
		-sin(heading_yaw),
		0.0,
		-cos(heading_yaw)
	).normalized()

	var character_right := character_forward.cross(
		Vector3.UP
	).normalized()

	# Desired distance of each foot from the center.
	var target_side_distance := minimum_foot_distance * 0.5

	# Correct the left foot.
	keep_foot_on_side(
		left_foot,
		-character_right,
		target_side_distance
	)

	# Correct the right foot.
	keep_foot_on_side(
		right_foot,
		character_right,
		target_side_distance
	)


func keep_foot_on_side(
	foot: PhysicalBone3D,
	side_direction: Vector3,
	target_distance: float
):
	var offset := foot.global_position - waist.global_position
	offset.y = 0.0

	var current_side := offset.dot(side_direction)

	var error := target_distance - current_side

	# Sideways velocity relative to the waist.
	var relative_velocity := (
		foot.linear_velocity - waist.linear_velocity
	)

	var sideways_velocity := relative_velocity.dot(side_direction)

	# Spring-damper correction.
	var force_strength := (
		error * foot_separation_strength
		- sideways_velocity * foot_separation_damping
	)

	force_strength = clampf(
		force_strength,
		-max_foot_separation_force,
		max_foot_separation_force
	)

	PhysicsServer3D.body_apply_central_force(
		foot.get_rid(),
		side_direction * force_strength
	)



func apply_body_support():
	if not waist.is_simulating_physics():
		return

	var gravity := float(
		ProjectSettings.get_setting("physics/3d/default_gravity")
	)

	apply_vertical_spring(
		waist,
		waist_target_height,
		suspension_strength,
		suspension_damping,
		gravity
	)

	for bone in spine_support_bones:
		if not bone.is_simulating_physics():
			continue

		var bone_name := skeleton.get_bone_name(bone.get_bone_id())
		var offset: float = spine_target_offsets[bone_name]

		apply_vertical_spring(
			bone,
			waist.global_position.y + offset,
			spine_suspension_strength,
			spine_suspension_damping,
			gravity
		)


func apply_vertical_spring(
	bone: PhysicalBone3D,
	target_height: float,
	spring_strength: float,
	damping: float,
	gravity: float
):
	var height_error := target_height - bone.global_position.y

	var total_force := (
		maxf(height_error * spring_strength, 0.0)
		- bone.linear_velocity.y * damping
		+ bone.mass * gravity * support_fraction
	)

	PhysicsServer3D.body_apply_central_force(
		bone.get_rid(),
		Vector3.UP * total_force
	)


func control_body_bones(delta):
	for bone_name in physical_bones:
		if bone_name in [
			"Left_Leg",
			"Right_Leg",
			"Bone_L.001",
			"Bone_R.001",
			"Bone_L.003",
			"Bone_R.003"
		]:
			continue

		var bone: PhysicalBone3D = physical_bones[bone_name]
		var rest: Quaternion = rest_rotations[bone_name]

		if not bone.is_simulating_physics():
			continue

		var desired := rest
		var strength := muscle_strength
		var speed_limit := max_angular_speed

		if bone_name == "Waist":
			var lunge_pose_active := active_attack == Attack.BACKBEND_LUNGE
			strength = waist_strength * (2.5 if lunge_pose_active else 1.0)
			speed_limit = 14.0 if lunge_pose_active else 8.0

			var sway := 0.0
			if not lunge_pose_active:
				sway = sin(elapsed * wobble_speed) * wobble_strength * drunkenness

			var lean := Vector3(
				0.0 if lunge_pose_active else stumble_offset.z * 0.2,
				0.0,
				sway * 0.12 + (0.0 if lunge_pose_active else stumble_offset.x * 0.2)
			)
			lean.x -= deg_to_rad(lunge_bend_angle) * _lunge_bend_weight() * 0.25

			desired = rest * Quaternion.from_euler(lean)

		elif bone_name == "Spine1" or bone_name == "spine2":
			var lunge_pose_active := active_attack == Attack.BACKBEND_LUNGE
			strength = spine_strength * (2.5 if lunge_pose_active else 1.0)
			if lunge_pose_active:
				speed_limit = 14.0

			var sway := 0.0 if lunge_pose_active else sin(elapsed * wobble_speed)
			var bend_weight := _lunge_bend_weight()
			var bend_multiplier := 0.55 if bone_name == "Spine1" else 0.9
			var backbend_angle := minf(lunge_bend_angle * bend_multiplier, 42.0)
			var backbend := deg_to_rad(backbend_angle) * bend_weight
			desired = rest * Quaternion(
				Vector3.RIGHT,
				sway * 0.1 * drunkenness + backbend
			)

		elif bone_name == "head":
			strength = head_turn_strength
			speed_limit = head_turn_speed

			var nod := sin(elapsed * 1.1) * 0.08 * drunkenness

			desired = head_rest_rotation

			if (
				head_track_enabled
				and head_bone != null
				and follow_target != null
				and is_instance_valid(follow_target)
			):
				var target_position := get_blob_position()
				target_position.y += head_look_height

				var direction := target_position - head_bone.global_position

				if direction.length_squared() > 0.001:
					direction = direction.normalized()

					# Convert the direction into the wizard's facing space.
					var heading_rotation := Quaternion(
						Vector3.UP,
						heading_yaw
					)

					var local_direction := (
						heading_rotation.inverse() * direction
					)

					# The negative sign makes the head turn toward
					# the target instead of turning away.
					var yaw := -atan2(
						local_direction.x,
						-local_direction.z
					)

					var pitch := atan2(
						local_direction.y,
						Vector2(
							local_direction.x,
							local_direction.z
						).length()
					)

					var max_angle := deg_to_rad(head_max_angle)

					yaw = clampf(
						yaw,
						-max_angle,
						max_angle
					)

					pitch = clampf(
						pitch,
						-max_angle * 0.6,
						max_angle * 0.6
					)

					desired = (
						head_rest_rotation
						* Quaternion(Vector3.UP, yaw)
						* Quaternion(Vector3.RIGHT, pitch)
					)

			# Add a little drunken head movement.
			desired = desired * Quaternion(Vector3.RIGHT, nod)

		# Actually apply the motor to this bone.
		apply_motor(
			bone,
			desired,
			delta,
			strength,
			speed_limit
		)


func _lunge_bend_weight() -> float:
	if active_attack != Attack.BACKBEND_LUNGE:
		return 0.0
	if lunge_slam_started:
		return -0.8
	if not lunge_launched:
		return 1.0
	return clampf(attack_timer / lunge_charge_duration, 0.0, 1.0)

func apply_forward_movement():
	if not waist.is_simulating_physics():
		return

	if not follow_enabled or follow_target == null:
		return

	if not is_instance_valid(follow_target):
		return

	var to_target: Vector3 = get_blob_position() - waist.global_position
	to_target.y = 0.0

	var distance := to_target.length()

	if distance <= stop_distance:
		return

	var forward := to_target.normalized()
	var right := Vector3.UP.cross(forward).normalized()

	# Smoothly reduce speed near the player.
	var speed_factor: float = clampf(
		(distance - stop_distance) / maxf(follow_distance - stop_distance, 0.1),
		0.25,
		1.0
	)

	var desired_speed: float = walk_speed * speed_factor

	var velocity := waist.linear_velocity
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)

	var target_velocity := forward * desired_speed
	var acceleration := (target_velocity - horizontal_velocity) * 5.0

	PhysicsServer3D.body_apply_central_force(
		waist.get_rid(),
		acceleration * waist.mass
	)

	# Drive the feet.
	var swing_end := lift_fraction + step_fraction

	for side in legs:
		var leg: Dictionary = legs[side]
		var foot: PhysicalBone3D = leg["foot"]
		var t: float = leg["t"]

		if not foot.is_simulating_physics():
			continue

		if t < swing_end:
			var force := forward * foot_assist_forward
			var offset := foot.global_position - waist.global_position

			force += right * signf(right.dot(offset)) * foot_assist_side

			if t < lift_fraction:
				force += Vector3.UP * foot_assist_lift

			PhysicsServer3D.body_apply_central_force(
				foot.get_rid(),
				force
			)
		else:
			PhysicsServer3D.body_apply_central_force(
				foot.get_rid(),
				Vector3.DOWN * stance_press
			)

			PhysicsServer3D.body_apply_central_force(
				waist.get_rid(),
				Vector3.UP * stance_press
			)


func apply_motor(
	bone: PhysicalBone3D,
	desired: Quaternion,
	delta: float,
	strength: float,
	speed_limit: float
):

	desired = heading_offset * desired

	var current := bone.global_basis.get_rotation_quaternion()
	var error := desired * current.inverse()

	if error.w < 0.0:
		error = Quaternion(-error.x, -error.y, -error.z, -error.w)

	var angle := 2.0 * acos(clampf(error.w, -1.0, 1.0))

	var axis := Vector3(error.x, error.y, error.z)

	if axis.length_squared() < 0.00001:
		return

	axis = axis.normalized()

	var target_velocity := axis * minf(
		angle * strength,
		speed_limit
	)

	target_velocity -= bone.angular_velocity * angular_damping
	target_velocity = target_velocity.limit_length(speed_limit)

	var accel := muscle_speed

	if leg_bones.has(bone):
		accel = leg_motor_accel

	bone.angular_velocity = bone.angular_velocity.move_toward(
		target_velocity,
		accel * delta
	)
