class_name TowerPiece
extends Grabbable

const PROJECTILE_GROUP := "projectiles"
const INVALID_CELL := Vector2i(-999, -999)

var data: TowerData
var stats: TowerStats
var is_placed := false
var cell := INVALID_CELL

@export var grip_height := 0.9

@export_group("Held Motion")
@export var motion_enabled := true
@export var motion_stiffness := 90.0
@export var motion_damping := 8
@export var motion_velocity_gain := 0.06
@export_range(0.0, 45.0) var motion_max_tilt_degrees := 25.0

@export_group("Drop")
@export var drop_depth_offset := 16.0

var _head: Node3D
var _barrel_tip: Marker3D
var _squash_pivot: Node3D
var _rapid_module: Node3D
var _frost_module: Node3D
var _aura_ring: MeshInstance3D
var _aura_material: StandardMaterial3D
var _anticipation_tween: Tween
var _cooldown := 0.0
var _built := false

var _shots_fired := 0
var _burst_left := 0
var _burst_timer := 0.0
var _aura_clock := 0.0

var _swing := Vector2.ZERO
var _swing_velocity := Vector2.ZERO
var _prev_anchor := Vector3.ZERO
var _motion_initialized := false

var _drop_start_position := Vector3.ZERO
var _drop_start_basis := Basis.IDENTITY
var _drop_start_scale := Vector3.ONE
var _drop_down := Vector3.DOWN
var _drop_spin_axis := Vector3.BACK
var _drop_spin := 0.0
var _drop_distance := 0.0
var _drop_away := Vector3.FORWARD


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	apply_color_override = false
	super()
	if data != null:
		_build()
	if stats != null:
		apply_stats(stats)


func setup(tower_data: TowerData, tower_stats: TowerStats) -> void:
	data = tower_data
	stats = tower_stats
	if tower_data != null:
		grip_height = tower_data.grip_height
	if is_node_ready() and not _built:
		_build()
	if _built and stats != null:
		apply_stats(stats)


func apply_stats(new_stats: TowerStats) -> void:
	stats = new_stats
	if not _built or stats == null:
		return

	if _rapid_module != null:
		_rapid_module.visible = stats.has_ability(&"rapid")
	if _frost_module != null:
		_frost_module.visible = stats.has_ability(&"frost")
	if _aura_ring != null:
		_aura_ring.visible = stats.aura_radius > 0.0
		if stats.aura_radius > 0.0:
			_aura_ring.scale = Vector3(stats.aura_radius, 1.0, stats.aura_radius)


func get_grip_height() -> float:
	return grip_height


func get_tower_id() -> StringName:
	return data.id if data != null else &""


func sync_visual_to(world_transform: Transform3D) -> void:
	if _squash_pivot == null:
		return
	_squash_pivot.global_transform = world_transform


func reset_visual_transform() -> void:
	if _squash_pivot == null:
		return
	_squash_pivot.position = Vector3.ZERO
	_squash_pivot.rotation = Vector3.ZERO


func play_drop_off_board(duration := 0.7, fall_distance := 7.0, spin_degrees := 540.0) -> void:
	is_placed = false
	cell = INVALID_CELL
	_cancel_anticipation()
	_swing = Vector2.ZERO
	_swing_velocity = Vector2.ZERO
	_motion_initialized = false

	collision_layer = 0
	collision_mask = 0
	freeze = true
	sleeping = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

	reset_visual_transform()
	if _squash_pivot == null:
		queue_free()
		return

	var camera := get_viewport().get_camera_3d()
	_drop_down = Vector3.DOWN
	_drop_spin_axis = Vector3.BACK
	_drop_away = Vector3.FORWARD
	if camera != null:
		_drop_down = -camera.global_transform.basis.y.normalized()
		_drop_spin_axis = camera.global_transform.basis.z.normalized()
		_drop_away = -camera.global_transform.basis.z.normalized()

	_drop_start_position = (
		_squash_pivot.global_position
		+ _drop_away * maxf(drop_depth_offset, 0.0)
	)
	_drop_start_basis = _squash_pivot.global_transform.basis
	_drop_start_scale = _squash_pivot.scale
	_drop_distance = maxf(fall_distance, 0.1)
	_drop_spin = deg_to_rad(spin_degrees)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_method(_apply_drop_fall, 0.0, 1.0, duration)
	tween.tween_method(_apply_drop_scale, 0.0, 1.0, duration)
	tween.tween_method(_apply_drop_fade, 0.0, 1.0, duration * 0.55).set_delay(duration * 0.45)
	tween.chain().tween_callback(queue_free)


func _apply_drop_fall(progress: float) -> void:
	if not is_instance_valid(_squash_pivot):
		return
	var position := _drop_start_position + _drop_down * _drop_distance * progress * progress
	var basis := Basis(_drop_spin_axis, _drop_spin * progress) * _drop_start_basis
	_squash_pivot.global_transform = Transform3D(basis, position)


func _apply_drop_scale(progress: float) -> void:
	if not is_instance_valid(_squash_pivot):
		return
	_squash_pivot.scale = _drop_start_scale.lerp(Vector3.ONE * 0.3, progress)


func _apply_drop_fade(progress: float) -> void:
	var value := clampf(progress, 0.0, 1.0)
	for node in find_children("*", "GeometryInstance3D", true, false):
		var geometry := node as GeometryInstance3D
		if geometry != null:
			geometry.transparency = value


func _apply_hold_pose() -> void:
	if not is_instance_valid(_hold_point):
		return

	if _anticipation_tween != null:
		_cancel_anticipation()
	reset_visual_transform()
	var anchor := _hold_point.global_transform
	if not _motion_initialized:
		_prev_anchor = anchor.origin
		_swing = Vector2.ZERO
		_swing_velocity = Vector2.ZERO
		_motion_initialized = true

	_update_swing(anchor.origin)

	var visual_basis := anchor.basis
	if motion_enabled and _swing.length_squared() > 0.000001:
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			var camera_right := camera.global_transform.basis.x.normalized()
			var camera_back := camera.global_transform.basis.z.normalized()
			var swing_basis := Basis(camera_right, _swing.y) * Basis(camera_back, _swing.x)
			visual_basis = swing_basis * visual_basis

	var visual_base := anchor.origin + visual_basis * Vector3(0.0, -get_grip_height(), 0.0)
	global_transform = Transform3D(visual_basis, visual_base)


func _update_swing(anchor_origin: Vector3) -> void:
	var delta := maxf(get_process_delta_time(), 0.0001)
	var velocity := (anchor_origin - _prev_anchor) / delta
	_prev_anchor = anchor_origin

	if not motion_enabled:
		_swing = Vector2.ZERO
		_swing_velocity = Vector2.ZERO
		return

	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return

	var camera_right := camera.global_transform.basis.x.normalized()
	var camera_up := camera.global_transform.basis.y.normalized()
	var screen_velocity := Vector2(velocity.dot(camera_right), velocity.dot(camera_up))

	var max_tilt := deg_to_rad(motion_max_tilt_degrees)
	var target := (-screen_velocity * motion_velocity_gain).limit_length(max_tilt)

	var acceleration := (target - _swing) * motion_stiffness - _swing_velocity * motion_damping
	_swing_velocity += acceleration * delta
	_swing += _swing_velocity * delta
	_swing = _swing.limit_length(max_tilt)


func place(target_cell: Vector2i, world_position: Vector3) -> void:
	is_placed = true
	cell = target_cell
	freeze = false
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	sleeping = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_motion_initialized = false
	_swing = Vector2.ZERO
	_swing_velocity = Vector2.ZERO
	_cancel_anticipation()
	global_position = world_position
	rotation = Vector3.ZERO
	reset_visual_transform()
	PhysicsServer3D.body_set_state(
		get_rid(),
		PhysicsServer3D.BODY_STATE_TRANSFORM,
		global_transform
	)
	freeze = true
	_cooldown = 0.0


func _process(delta: float) -> void:
	if not is_placed or data == null or stats == null:
		return

	_cooldown = maxf(_cooldown - delta, 0.0)
	_update_burst(delta)
	_update_aura(delta)

	var target := _find_target()
	var aligned_to_target := true

	if target != null and _head != null:
		var to := target.global_position - global_position
		var local_to := global_transform.basis.orthonormalized().inverse() * to
		var desired := atan2(local_to.x, local_to.z) + deg_to_rad(data.aim_yaw_offset_degrees)
		var angular_error := absf(wrapf(desired - _head.rotation.y, -PI, PI))
		_head.rotation.y = lerp_angle(_head.rotation.y, desired, minf(1.0, 10.0 * delta))
		if stats.laser_enabled:
			aligned_to_target = angular_error <= deg_to_rad(9.0)

	if (
		target != null
		and _cooldown <= 0.0
		and aligned_to_target
		and _anticipation_tween == null
		and _burst_left <= 0
	):
		_fire(target)
		_cooldown = maxf(_effective_fire_interval(), 0.05)


func _effective_fire_interval() -> float:
	var interval := stats.fire_interval
	if stats.overclock_threshold > 0 and _count_enemies_in_range() >= stats.overclock_threshold:
		interval /= 1.0 + stats.overclock_bonus
	return maxf(interval, 0.05)


func _count_enemies_in_range() -> int:
	var count := 0
	var range_squared := stats.attack_range * stats.attack_range
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive:
			continue
		var dx := enemy.global_position.x - global_position.x
		var dz := enemy.global_position.z - global_position.z
		if dx * dx + dz * dz <= range_squared:
			count += 1
	return count


func _find_target() -> Enemy:
	var targets := _find_targets(1)
	return targets[0] if not targets.is_empty() else null


func _find_targets(max_count: int) -> Array[Enemy]:
	var candidates: Array[Enemy] = []
	var range_squared := stats.attack_range * stats.attack_range
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive:
			continue
		var dx := enemy.global_position.x - global_position.x
		var dz := enemy.global_position.z - global_position.z
		if dx * dx + dz * dz <= range_squared:
			candidates.append(enemy)

	candidates.sort_custom(
		func(a: Enemy, b: Enemy) -> bool:
			return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)
	)
	if candidates.size() > max_count:
		candidates.resize(max_count)
	return candidates


func _fire(target: Enemy) -> void:
	if data.anticipation_enabled and _squash_pivot != null:
		_play_anticipation()
		return
	_shoot(target)


func _shoot(target: Enemy, allow_burst := true) -> void:
	if not is_placed or stats == null:
		return
	if target == null or not is_instance_valid(target) or not target.is_alive:
		return

	_shots_fired += 1

	if stats.laser_enabled:
		_fire_laser(target)
	else:
		var targets := _find_targets(stats.projectile_count)
		if targets.is_empty():
			targets.append(target)
		while targets.size() < stats.projectile_count:
			targets.append(target)
		for shot_target in targets:
			_fire_projectile(shot_target)

	if allow_burst and stats.burst_every > 0 and _shots_fired % stats.burst_every == 0:
		_burst_left = maxi(stats.burst_count - 1, 0)
		_burst_timer = stats.burst_interval


func _update_burst(delta: float) -> void:
	if _burst_left <= 0:
		return
	_burst_timer -= delta
	if _burst_timer > 0.0:
		return
	var target := _find_target()
	if target != null and is_instance_valid(target) and target.is_alive:
		_shoot(target, false)
	_burst_left -= 1
	_burst_timer = stats.burst_interval


func _fire_projectile(target: Enemy) -> void:
	var container := get_tree().get_first_node_in_group(PROJECTILE_GROUP)
	if container == null:
		container = get_tree().current_scene
	if container == null:
		return

	var damage := stats.damage
	if stats.crit_chance > 0.0 and randf() < stats.crit_chance:
		damage *= stats.crit_multiplier

	if has_node("/root/AudioManager"):
		AudioManager.play_sfx("shot_pew", 0.8)
	var projectile := Projectile.new()
	container.add_child(projectile)
	var muzzle := _barrel_tip.global_position if _barrel_tip != null else global_position + Vector3(0.0, 0.85, 0.0)
	projectile.setup(muzzle, target, stats, damage, data.color)


func _fire_laser(primary: Enemy) -> void:
	var max_targets := maxi(1 + stats.laser_pierce + stats.laser_chain, stats.projectile_count)
	var targets := _find_targets(max_targets)
	if targets.is_empty():
		if primary == null or not is_instance_valid(primary) or not primary.is_alive:
			return
		targets.append(primary)
	while targets.size() < stats.projectile_count:
		targets.append(targets[0])

	if has_node("/root/AudioManager"):
		AudioManager.play_sfx("laser", 0.85)

	var muzzle := _barrel_tip.global_position if _barrel_tip != null else _head.global_position
	for i in targets.size():
		var enemy := targets[i]
		if enemy == null or not is_instance_valid(enemy) or not enemy.is_alive:
			continue
		var target_point := enemy.global_position
		if enemy.data != null:
			target_point.y += enemy.data.height * 0.55

		var damage := stats.damage * (1.0 if i == 0 else 0.5)
		if stats.crit_chance > 0.0 and randf() < stats.crit_chance:
			damage *= stats.crit_multiplier
		if enemy.is_slowed() or enemy.is_frozen():
			damage *= 1.0 + stats.shatter_bonus

		_create_laser_segment(muzzle, target_point, 0.065, Color(0.12, 1.0, 0.18, 0.38))
		_create_laser_segment(muzzle, target_point, 0.024, Color(0.72, 1.0, 0.72, 1.0))
		enemy.take_damage(damage)
		if stats.slow_factor > 0.0 and stats.slow_duration > 0.0:
			enemy.apply_slow(stats.slow_factor, stats.slow_duration)
		if stats.freeze_chance > 0.0 and stats.freeze_duration > 0.0 and randf() < stats.freeze_chance:
			enemy.apply_freeze(stats.freeze_duration)


func _play_anticipation() -> void:
	_cancel_anticipation()
	var squash := maxf(data.anticipation_squash, 0.0)
	var stretch := maxf(data.anticipation_stretch, 0.0)
	var duration := maxf(data.anticipation_duration, 0.1)
	var squashed := Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash)
	var stretched := Vector3(1.0 - stretch * 0.5, 1.0 + stretch, 1.0 - stretch * 0.5)

	_anticipation_tween = create_tween()
	_anticipation_tween.tween_property(_squash_pivot, "scale", squashed, duration * 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_anticipation_tween.tween_property(_squash_pivot, "scale", stretched, duration * 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anticipation_tween.tween_callback(_shoot_after_anticipation)
	_anticipation_tween.tween_property(_squash_pivot, "scale", Vector3.ONE, duration * 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_anticipation_tween.finished.connect(_on_anticipation_finished)


func _shoot_after_anticipation() -> void:
	var target := _find_target()
	if target != null and is_instance_valid(target) and target.is_alive:
		_shoot(target)


func _on_anticipation_finished() -> void:
	_anticipation_tween = null


func _cancel_anticipation() -> void:
	if _anticipation_tween != null and _anticipation_tween.is_valid():
		_anticipation_tween.kill()
	_anticipation_tween = null
	if _squash_pivot != null:
		_squash_pivot.scale = Vector3.ONE


func _create_laser_segment(start: Vector3, finish: Vector3, radius: float, color: Color) -> void:
	var distance := start.distance_to(finish)
	if distance <= 0.01:
		return

	var beam := MeshInstance3D.new()
	beam.name = "LaserBeam"
	beam.add_to_group("laser_beams")
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = distance
	cylinder.radial_segments = 8
	beam.mesh = cylinder
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if color.a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = Color(color.r, color.g, color.b)
	material.emission_energy_multiplier = 2.5
	beam.material_override = material

	var scene_root := get_tree().current_scene
	if scene_root == null:
		beam.queue_free()
		return
	scene_root.add_child(beam)
	var direction := (finish - start).normalized()
	beam.global_position = (start + finish) * 0.5
	beam.global_basis = Basis(Quaternion(Vector3.UP, direction))

	var timer := get_tree().create_timer(0.11)
	timer.timeout.connect(beam.queue_free)


func _update_aura(delta: float) -> void:
	if _aura_ring == null:
		return
	if stats == null or stats.aura_radius <= 0.0 or stats.aura_slow <= 0.0:
		_aura_ring.visible = false
		return

	_aura_ring.visible = true
	_aura_ring.scale = Vector3(stats.aura_radius, 1.0, stats.aura_radius)
	_aura_clock += delta
	if _aura_clock < 0.5:
		return
	_aura_clock = 0.0

	var range_squared := stats.aura_radius * stats.aura_radius
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive:
			continue
		var dx := enemy.global_position.x - global_position.x
		var dz := enemy.global_position.z - global_position.z
		if dx * dx + dz * dz <= range_squared:
			enemy.apply_slow(stats.aura_slow, 0.7)


func _build() -> void:
	if _built or data == null:
		return
	_built = true

	var body_material := StandardMaterial3D.new()
	body_material.albedo_color = data.color
	body_material.roughness = 0.5
	body_material.metallic = 0.15
	body_material.emission_enabled = true
	body_material.emission = data.color
	body_material.emission_energy_multiplier = 0.18

	_squash_pivot = Node3D.new()
	_squash_pivot.name = "SquashPivot"
	add_child(_squash_pivot)

	var base := MeshInstance3D.new()
	base.name = "Base"
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.34
	base_mesh.bottom_radius = 0.4
	base_mesh.height = 0.22
	base_mesh.radial_segments = 12
	base.mesh = base_mesh
	base.material_override = body_material
	base.position.y = 0.11
	_squash_pivot.add_child(base)

	_head = Node3D.new()
	_head.name = "Head"
	_head.position.y = 0.82
	_squash_pivot.add_child(_head)

	if data.visual_scene != null:
		var visual := data.visual_scene.instantiate() as Node3D
		if visual != null:
			visual.name = "TowerVisual"
			visual.scale = Vector3.ONE * data.visual_scale
			_head.add_child(visual)
	else:
		var column := MeshInstance3D.new()
		var column_mesh := CylinderMesh.new()
		column_mesh.top_radius = 0.17
		column_mesh.bottom_radius = 0.24
		column_mesh.height = 0.5
		column_mesh.radial_segments = 10
		column.mesh = column_mesh
		column.material_override = body_material
		column.position.y = 0.47
		_squash_pivot.add_child(column)

		var head_mesh := MeshInstance3D.new()
		var head_box := BoxMesh.new()
		head_box.size = Vector3(0.34, 0.26, 0.34)
		head_mesh.mesh = head_box
		head_mesh.material_override = body_material
		_head.add_child(head_mesh)

		var barrel := MeshInstance3D.new()
		var barrel_box := BoxMesh.new()
		barrel_box.size = Vector3(0.12, 0.12, 0.42)
		barrel.mesh = barrel_box
		barrel.material_override = body_material
		barrel.position = Vector3(0.0, 0.0, 0.3)
		_head.add_child(barrel)

	_barrel_tip = Marker3D.new()
	_barrel_tip.name = "Muzzle"
	_barrel_tip.position = data.muzzle_offset if data.visual_scene != null else Vector3(0.0, 0.0, 0.52)
	_head.add_child(_barrel_tip)

	_build_rapid_module(body_material)
	_build_frost_module()
	_build_aura_ring()

	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.45
	collision.shape = shape
	collision.position.y = 0.45
	add_child(collision)


func _build_rapid_module(body_material: StandardMaterial3D) -> void:
	_rapid_module = Node3D.new()
	_rapid_module.name = "RapidModule"
	_rapid_module.visible = false
	_head.add_child(_rapid_module)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.95, 0.22, 0.65)
	material.emission_enabled = true
	material.emission = Color(0.95, 0.22, 0.65)
	material.emission_energy_multiplier = 1.4
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for side in [-1.0, 1.0]:
		var tube := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.055
		cylinder.bottom_radius = 0.055
		cylinder.height = 0.34
		cylinder.radial_segments = 8
		tube.mesh = cylinder
		tube.material_override = material
		tube.position = Vector3(0.22 * side, 0.02, 0.2)
		tube.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rapid_module.add_child(tube)

	var small_box := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.42, 0.12, 0.12)
	small_box.mesh = box
	small_box.material_override = body_material
	small_box.position = Vector3(0.0, 0.15, 0.05)
	_rapid_module.add_child(small_box)


func _build_frost_module() -> void:
	_frost_module = Node3D.new()
	_frost_module.name = "FrostModule"
	_frost_module.visible = false
	_head.add_child(_frost_module)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.45, 0.85, 1.0, 0.45)
	material.emission_enabled = true
	material.emission = Color(0.35, 0.75, 1.0)
	material.emission_energy_multiplier = 1.6
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var torus := TorusMesh.new()
	torus.inner_radius = 0.4
	torus.outer_radius = 0.48
	torus.rings = 32
	torus.ring_segments = 6
	var ring := MeshInstance3D.new()
	ring.name = "FrostRing"
	ring.mesh = torus
	ring.material_override = material
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_frost_module.add_child(ring)


func _build_aura_ring() -> void:
	_aura_material = StandardMaterial3D.new()
	_aura_material.albedo_color = Color(0.35, 0.75, 1.0, 0.22)
	_aura_material.emission_enabled = true
	_aura_material.emission = Color(0.35, 0.75, 1.0)
	_aura_material.emission_energy_multiplier = 0.8
	_aura_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	var torus := TorusMesh.new()
	torus.inner_radius = 0.96
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 6
	_aura_ring = MeshInstance3D.new()
	_aura_ring.name = "AuraRing"
	_aura_ring.mesh = torus
	_aura_ring.material_override = _aura_material
	_aura_ring.position.y = 0.05
	_aura_ring.visible = false
	_aura_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_squash_pivot.add_child(_aura_ring)
