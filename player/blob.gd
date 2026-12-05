
extends Node3D

@export_group("Ice Movement")
@export_range(0.0, 1.0) var ice_steering := 0.12
@export_range(0.0, 1.0) var ice_braking := 0.02
@export_range(0.0, 1.0) var ice_stick_multiplier := 0.50
@export_range(0.0, 1.0) var ice_bounce_damping := 0.25

@export_group("Magma Movement")
@export_range(0.0, 1.0) var magma_charge_gravity := 0.15
@export_range(0.0, 1.0) var magma_charge_adhesion := 0.4
@export var magma_slide_speed := 3.0
@export var magma_heat_time := 3.5
@export var magma_launch_impulse := 14.0
@export var magma_cooldown_speed := 1.5
var magma_heat := 0.0
@export var ground_speed := 2.0
@export var air_speed := 3.0
@export var control_gain := 8.0
@export var max_accel := 25.0

@export var jump_impulse := 6.5
@export var max_jump_impulse := 16.0
@export var jump_charge_time := 1.1
@export var jump_horizontal_impulse := 4.5
@export var jump_squash_force := 100.0
@export var forward_jump_impulse := 9.0

@export var jump_arrow_length := 1.25
@export var jump_arrow_shaft_radius := 0.045
@export var jump_arrow_head_radius := 0.13
@export var jump_arrow_color := Color(0.25, 0.85, 1.0)

@export var stick_accel := 20.0
@export var bounce_damping := 10.0
@export var detach_grace := 0.12
@export var surface_turn_speed := 8.0
@export var attach_lockout_time := 0.2
@export var new_surface_angle := 0.3


@export var radius := 0.0
@export var force_scale := 1.0
@export var forces_enabled := true
@export var debug_print := true


@export var goal: Node3D
@export var goal_radius := 1.0


var current_growth: float:
	get:
		return body.current_growth

var target_growth: float:
	get:
		return body.target_growth


@onready var body: BlobBody = $Body
@onready var camera: Camera3D = $Target/SpringArm3D/Camera3D
@onready var camera_rig: Node3D = $Target
@onready var gravity := float(
	ProjectSettings.get_setting("physics/3d/default_gravity")
)


var surface_normal := Vector3.UP
var is_attached := false
var attach_lockout := 0.0

var jump_charge_active := false
var jump_charge := 0.0
var attach_time := 0.0
var time_since_hit := 1.0
var debug_timer := 0.0

var jump_arrow: Node3D
var forward_jump_active := false
var death_screen_shown := false


func _ready() -> void:
	camera_rig.top_level = true

	if not body.is_ready:
		await body.ready_to_drive
	body.magma_launch_requested.connect(_on_magma_launch_requested)
	body.died.connect(_show_death_screen)
	camera_rig.global_position = body.center

	_setup_jump_arrow()


func _on_magma_launch_requested(direction: Vector3, force: float) -> void:
	var m := body.total_mass * force_scale if forces_enabled else 0.0
	var launch_direction := surface_normal if is_attached else direction
	if launch_direction.length_squared() < 0.001:
		launch_direction = direction
	launch_direction = launch_direction.normalized()

	body.apply_central_impulse(launch_direction * force * m)

	jump_charge_active = false
	jump_charge = 0.0
	forward_jump_active = false

	is_attached = false
	surface_normal = Vector3.UP

	attach_lockout = attach_lockout_time
	attach_time = 0.0


func _show_death_screen() -> void:
	if death_screen_shown:
		return
	death_screen_shown = true

	var overlay := CanvasLayer.new()
	overlay.name = "DeathScreen"
	overlay.layer = 20
	add_child(overlay)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.0)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(backdrop)

	var title := Label.new()
	title.text = "YOU DIED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var times_font := SystemFont.new()
	times_font.font_names = PackedStringArray(["Times New Roman"])
	title.add_theme_font_override("font", times_font)
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.0))
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 3)
	overlay.add_child(title)

	var fade := create_tween().set_parallel(true)
	fade.tween_property(backdrop, "color:a", 1.0, 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	fade.tween_method(
		Callable(self, "_set_death_title_alpha").bind(title),
		0.0,
		1.0,
		1.4
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_death_title_alpha(alpha: float, title: Label) -> void:
	title.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, alpha))
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, alpha))


func _physics_process(delta: float) -> void:

	if Input.is_action_just_pressed(&"exit"):
		get_tree().quit()

	if not body.is_ready:
		return

	var center: Vector3 = body.center
	var vel: Vector3 = body.center_velocity

	if body.is_dead:
		jump_charge_active = false
		jump_charge = 0.0
		forward_jump_active = false
		is_attached = false
		surface_normal = Vector3.UP
		if jump_arrow != null:
			jump_arrow.visible = false
		camera_rig.global_position = camera_rig.global_position.lerp(
			center,
			minf(delta * 10.0, 1.0)
		)
		return

	if Input.is_action_just_pressed(&"reset_position") or center.y < -6.0:
		get_tree().reload_current_scene()
		return

	if body.wizard_grabbed:
		jump_charge_active = false
		jump_charge = 0.0
		forward_jump_active = false
		is_attached = false
		surface_normal = Vector3.UP
		camera_rig.global_position = camera_rig.global_position.lerp(
			center,
			minf(delta * 10.0, 1.0)
		)
		return

	attach_lockout = maxf(attach_lockout - delta, 0.0)

	var hit := _find_surface(center, _get_move_dir())

	if hit.is_empty():
		time_since_hit += delta
	else:
		time_since_hit = 0.0

	var can_stick := attach_lockout <= 0.0 and (
		not hit.is_empty()
		or (is_attached and time_since_hit < detach_grace)
	)

	if can_stick:
		is_attached = true

		if not hit.is_empty():
			var hit_normal: Vector3 = hit["normal"]

			surface_normal = _follow_normal(
				surface_normal,
				hit_normal,
				minf(delta * surface_turn_speed, 1.0)
			)
	else:
		is_attached = false
		surface_normal = Vector3.UP

	attach_time = attach_time + delta if is_attached else 0.0

	var m: float = (
		body.total_mass * force_scale
	) if forces_enabled else 0.0

	if is_attached and Input.is_action_just_pressed(&"jump"):
		jump_charge_active = true
		jump_charge = 0.0
		forward_jump_active = Input.is_key_pressed(KEY_SHIFT)

	if jump_charge_active and Input.is_action_pressed(&"jump"):
		forward_jump_active = Input.is_key_pressed(KEY_SHIFT)

		jump_charge = minf(
			jump_charge + delta,
			jump_charge_time
		)

	var dir := _get_move_dir()

	if dir.length_squared() > 1.0:
		dir = dir.normalized()

	if jump_charge_active and Input.is_action_just_released(&"jump"):

		var charge_ratio := 0.0

		if jump_charge_time > 0.0:
			charge_ratio = clampf(
				jump_charge / jump_charge_time,
				0.0,
				1.0
			)

		var launch_power := lerpf(
			jump_impulse,
			max_jump_impulse,
			charge_ratio
		)

		var launch_direction := dir.slide(surface_normal)

		if launch_direction.length_squared() > 1.0:
			launch_direction = launch_direction.normalized()

		if forward_jump_active and launch_direction.length_squared() < 0.01:
			launch_direction = (
				-camera.global_basis.z
			).slide(surface_normal)

		if launch_direction.length_squared() > 0.0001:
			launch_direction = launch_direction.normalized()

		var horizontal_power := jump_horizontal_impulse * charge_ratio

		if forward_jump_active:
			horizontal_power += forward_jump_impulse * charge_ratio

		var launch_velocity := (
			surface_normal * launch_power
			+ launch_direction * horizontal_power
		)

		body.apply_central_impulse(launch_velocity * m)
		body.register_charged_bite(charge_ratio)

		jump_charge_active = false
		jump_charge = 0.0
		forward_jump_active = false

		is_attached = false
		surface_normal = Vector3.UP

		attach_lockout = attach_lockout_time
		attach_time = 0.0

	_update_jump_arrow(center, dir)

	if is_attached:

		var adhesion_scale := 1.0
		var braking_scale := 1.0
		var steering_scale := 1.0

		if body.on_ice:
			adhesion_scale = ice_stick_multiplier
			braking_scale = ice_braking
			steering_scale = ice_steering

		# Normal surfaces counteract gravity to let the slime climb.
		# Ice does NOT counteract gravity, allowing it to slide down.
		if not body.on_ice:
			var gravity_compensation := 1.0

			if jump_charge_active:
				gravity_compensation = 1.0
				
			if body.on_magma and jump_charge_active:
				gravity_compensation = magma_charge_gravity

			body.apply_central_force(
				Vector3.UP * gravity * m * gravity_compensation
				)

		var stick_ramp := clampf(
			attach_time / 0.2,
			0.0,
			1.0
		)

# Reduce adhesion while charging so gravity can pull the slime down.
		var charge_adhesion := 1.0   		

		if jump_charge_active:
			charge_adhesion = 0.65   
			
		if body.on_magma and jump_charge_active:
			charge_adhesion = magma_charge_adhesion
		  
		body.apply_central_force(
			-surface_normal
			* stick_accel
			* m
			* stick_ramp
			* adhesion_scale
			* charge_adhesion
)

		# Jump squash
		if jump_charge_active:
			var squash_ratio := 0.0

			if jump_charge_time > 0.0:
				squash_ratio = clampf(
					jump_charge / jump_charge_time,
					0.0,
					1.0
				)

			body.apply_central_force(
				-surface_normal
				* jump_squash_force
				* squash_ratio
				* m
			)

		# Bounce damping
		var away: float = vel.dot(surface_normal)

		if away > 0.0:
			var damping_scale := 1.0

			if body.on_ice:
				damping_scale = ice_bounce_damping

			body.apply_central_force(
				-surface_normal
				* minf(
					away * bounce_damping * damping_scale,
					max_accel
				)
				* m
			)

		if not jump_charge_active:

			var along: Vector3 = vel.slide(surface_normal)

			if body.on_ice:

				# Preserve momentum and reduce steering.
				var target_velocity := (
					dir * ground_speed * steering_scale
				)

				var accel := (
					target_velocity - along
				) * control_gain * braking_scale

				# Gentle steering while sliding.
				accel += (
					dir * ground_speed * control_gain * steering_scale
				)

				body.apply_central_force(
					accel.limit_length(max_accel) * m
				)

			else:

				var accel: Vector3 = (
					dir * ground_speed - along
				) * control_gain

				body.apply_central_force(
					accel.limit_length(max_accel) * m
				)

	else:

		var flat := Vector3(
			vel.x,
			0.0,
			vel.z
		)

		var accel: Vector3 = (
			dir * air_speed - flat
		) * control_gain * 0.3

		body.apply_central_force(
			accel.limit_length(max_accel) * m
		)

	camera_rig.global_position = camera_rig.global_position.lerp(
		center,
		minf(delta * 10.0, 1.0)
	)

	if goal and center.distance_to(goal.global_position) < goal_radius:

		var win_text := get_node_or_null("WinText")

		if win_text:
			win_text.show()

	if debug_print:
		debug_timer += delta

		if debug_timer > 0.5:
			debug_timer = 0.0

			print(
				"attached=", is_attached,
				" ice=", body.on_ice,
				" growth=", current_growth,
				" target growth=", target_growth,
				" jump charge=", jump_charge,
				" center=", center
			)


func _setup_jump_arrow() -> void:

	jump_arrow = Node3D.new()
	jump_arrow.name = "JumpDirectionArrow"
	jump_arrow.top_level = true
	jump_arrow.visible = false

	add_child(jump_arrow)

	var arrow_material := StandardMaterial3D.new()

	arrow_material.albedo_color = jump_arrow_color
	arrow_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	arrow_material.emission_enabled = true
	arrow_material.emission = jump_arrow_color
	arrow_material.emission_energy_multiplier = 0.8
	arrow_material.roughness = 0.35

	var shaft_mesh := CylinderMesh.new()

	shaft_mesh.top_radius = jump_arrow_shaft_radius
	shaft_mesh.bottom_radius = jump_arrow_shaft_radius
	shaft_mesh.height = jump_arrow_length * 0.68

	var shaft := MeshInstance3D.new()

	shaft.name = "ArrowShaft"
	shaft.mesh = shaft_mesh
	shaft.material_override = arrow_material
	shaft.rotation.x = -PI * 0.5
	shaft.position.z = -jump_arrow_length * 0.34

	jump_arrow.add_child(shaft)

	var head_mesh := CylinderMesh.new()

	head_mesh.top_radius = 0.0
	head_mesh.bottom_radius = jump_arrow_head_radius
	head_mesh.height = jump_arrow_length * 0.32

	var head := MeshInstance3D.new()

	head.name = "ArrowHead"
	head.mesh = head_mesh
	head.material_override = arrow_material
	head.rotation.x = -PI * 0.5
	head.position.z = -jump_arrow_length * 0.84

	jump_arrow.add_child(head)


func _update_jump_arrow(center: Vector3, move_dir: Vector3) -> void:

	if jump_arrow == null:
		return

	if not jump_charge_active or not is_attached:
		jump_arrow.visible = false
		return

	var charge_ratio := 0.0

	if jump_charge_time > 0.0:
		charge_ratio = clampf(
			jump_charge / jump_charge_time,
			0.0,
			1.0
		)

	var launch_power := lerpf(
		jump_impulse,
		max_jump_impulse,
		charge_ratio
	)

	var launch_direction := move_dir.slide(surface_normal)

	if forward_jump_active and launch_direction.length_squared() < 0.01:
		launch_direction = (
			-camera.global_basis.z
		).slide(surface_normal)

	if launch_direction.length_squared() > 0.0001:
		launch_direction = launch_direction.normalized()

	var horizontal_power := jump_horizontal_impulse * charge_ratio

	if forward_jump_active:
		horizontal_power += forward_jump_impulse * charge_ratio

	var predicted_launch := (
		surface_normal * launch_power
		+ launch_direction * horizontal_power
	)

	if predicted_launch.length_squared() < 0.0001:
		predicted_launch = surface_normal

	var direction := predicted_launch.normalized()

	var arrow_origin := center + surface_normal * (_radius() * 0.65)

	var up_direction := surface_normal

	if absf(up_direction.dot(direction)) > 0.95:
		up_direction = camera.global_basis.x.normalized()

	jump_arrow.global_position = arrow_origin
	jump_arrow.look_at(
		arrow_origin + direction,
		up_direction
	)

	jump_arrow.visible = true


func _radius() -> float:

	var base_radius := (
		radius if radius > 0.0
		else maxf(body.rest_radius, 0.1)
	)

	return base_radius * body.current_growth


func _find_surface(center: Vector3, move_dir: Vector3) -> Dictionary:

	var reach := _radius() * 1.6

	var moving := move_dir.length_squared() > 0.01
	var heading := move_dir.normalized()

	if moving and attach_lockout <= 0.0:

		var ahead := _cast(
			center,
			center + heading * reach
		)

		if not ahead.is_empty():

			var ahead_normal: Vector3 = ahead["normal"]

			if ahead_normal.angle_to(surface_normal) > new_surface_angle:
				return ahead

	var below := _cast(
		center,
		center - surface_normal * reach
	)

	if not below.is_empty():
		return below

	if moving and is_attached and attach_lockout <= 0.0:

		var under := center - surface_normal * reach

		var wrapped := _cast(
			under,
			under - heading * reach * 1.5
		)

		if not wrapped.is_empty():
			return wrapped

	return {}


func _cast(from: Vector3, to: Vector3) -> Dictionary:

	var query := PhysicsRayQueryParameters3D.create(
		from,
		to,
		body.collision_mask,
		[body.get_physics_rid()]
	)

	var result := get_world_3d().direct_space_state.intersect_ray(query)

	if result.is_empty():
		return {}

	return {
		"point": result["position"],
		"normal": result["normal"]
	}



func _follow_normal(from: Vector3, to: Vector3, t: float) -> Vector3:
	var a := from.normalized()
	var b := to.normalized()

	if a.length_squared() < 0.0001:
		return b

	if b.length_squared() < 0.0001:
		return a

	var dot := clampf(a.dot(b), -1.0, 1.0)

	# Already pointing in nearly the same direction.
	if dot > 0.9999:
		return a.lerp(b, t).normalized()

	# Opposite directions: avoid Vector3.slerp's unstable rotation axis.
	if dot < -0.9999:
		var axis := a.cross(Vector3.RIGHT)

		if axis.length_squared() < 0.0001:
			axis = a.cross(Vector3.FORWARD)

		axis = axis.normalized()

		return a.rotated(axis, PI * t).normalized()

	# Normal interpolation.
	return a.slerp(b, t).normalized()


func _get_move_dir() -> Vector3:

	var input_x := Input.get_axis(
		&"move_left",
		&"move_right"
	)

	var input_z := Input.get_axis(
		&"move_forward",
		&"move_back"
	)

	var cam := camera.global_basis
	var n := surface_normal

	var right := cam.x.slide(n).normalized()
	var forward := (-cam.z).slide(n).normalized()
	var climb := cam.y.slide(n).normalized()

	var facing := absf(cam.z.dot(n))

	forward = forward.lerp(
		climb,
		smoothstep(0.55, 0.9, facing)
	)

	return right * input_x + forward * -input_z



func _update_magma(delta: float, m: float) -> void:

	if body.on_magma and is_attached:

		# Heat builds up while touching magma.
		magma_heat += delta

	else:

		# Cool down after leaving magma.
		magma_heat = move_toward(
			magma_heat,
			0.0,
			magma_cooldown_speed * delta
		)

	magma_heat = clampf(
		magma_heat,
		0.0,
		magma_heat_time
	)

	# Maximum temperature: launch!
	if magma_heat >= magma_heat_time:

		body.apply_central_impulse(
			surface_normal * magma_launch_impulse * m
		)

		# Reset movement state.
		magma_heat = 0.0
		jump_charge_active = false
		jump_charge = 0.0
		forward_jump_active = false

		is_attached = false
		surface_normal = Vector3.UP

		attach_lockout = attach_lockout_time
		attach_time = 0.0
