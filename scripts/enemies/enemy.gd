class_name Enemy
extends Node3D

## Inimigo que segue os waypoints do tabuleiro. Não usa física.
## Recebe multiplicadores do WaveDirector sem mutar o EnemyData compartilhado.

signal died(enemy: Enemy)
signal leaked(enemy: Enemy)

const HEALTH_BAR_WIDTH := 0.8
const HEALTH_BAR_HEIGHT := 0.09
const STUN_ALERT_OFFSET_Y := 0.62

var data: EnemyData
var is_alive := true
var reward_credits := 0

var _health := 0.0
var _max_health := 1.0
var _waypoints := PackedVector3Array()
var _index := 0
var _slow_time := 0.0
var _speed_multiplier := 1.0
var _base_speed_multiplier := 1.0
var _stun_time := 0.0
var _stun_phase := 0.0
var _freeze_time := 0.0
var _freeze_phase := 0.0

var _mesh: MeshInstance3D
var _material: StandardMaterial3D
var _base_color := Color.WHITE
var _bar: MeshInstance3D
var _bar_material: StandardMaterial3D
var _stun_alert: Label3D
var _stun_alert_tween: Tween
var _built := false


func setup(
	enemy_data: EnemyData,
	waypoints: PackedVector3Array,
	health_multiplier := 1.0,
	speed_multiplier := 1.0,
	reward_multiplier := 1.0,
	visual_scale := 1.0,
	tint := Color.WHITE
) -> void:
	data = enemy_data
	_waypoints = waypoints
	_base_speed_multiplier = maxf(speed_multiplier, 0.1)
	_max_health = maxf(data.max_health * health_multiplier, 1.0)
	_health = _max_health
	reward_credits = maxi(roundi(data.reward * reward_multiplier), 0)
	_base_color = data.color.lerp(tint, 0.65) if tint != Color.WHITE else data.color
	scale = Vector3.ONE * maxf(visual_scale, 0.1)
	_build()

	if _waypoints.size() > 0:
		global_position = _waypoints[0]
		_index = 1

	add_to_group("enemies")
	_update_bar()


func _build() -> void:
	if _built or data == null:
		return
	_built = true

	_material = StandardMaterial3D.new()
	_material.albedo_color = _base_color
	_material.roughness = 0.55
	_material.emission_enabled = true
	_material.emission = _base_color
	_material.emission_energy_multiplier = 0.25

	_mesh = MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = data.radius
	capsule.height = maxf(data.height, data.radius * 2.05)
	_mesh.mesh = capsule
	_mesh.material_override = _material
	_mesh.position.y = data.height * 0.5
	add_child(_mesh)

	_bar_material = StandardMaterial3D.new()
	_bar_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bar_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_bar_material.albedo_color = Color(0.35, 1.0, 0.45)

	var quad := QuadMesh.new()
	quad.size = Vector2(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT)
	_bar = MeshInstance3D.new()
	_bar.mesh = quad
	_bar.material_override = _bar_material
	_bar.position.y = data.height + 0.32
	add_child(_bar)

	_stun_alert = Label3D.new()
	_stun_alert.name = "StunAlert"
	_stun_alert.text = "!"
	_stun_alert.font_size = 96
	_stun_alert.pixel_size = 0.0032
	_stun_alert.modulate = Color(1.0, 0.82, 0.22)
	_stun_alert.outline_modulate = Color(0.08, 0.05, 0.02)
	_stun_alert.outline_size = 18
	_stun_alert.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_stun_alert.no_depth_test = true
	_stun_alert.position.y = data.height + STUN_ALERT_OFFSET_Y
	_stun_alert.visible = false
	add_child(_stun_alert)


func _process(delta: float) -> void:
	if not is_alive:
		return
	_tick_slow(delta)
	if _freeze_time > 0.0:
		_tick_freeze(delta)
		return
	if _stun_time > 0.0:
		_tick_stun(delta)
		return
	_follow_path(delta)


func _tick_slow(delta: float) -> void:
	if _slow_time <= 0.0:
		return
	_slow_time = maxf(_slow_time - delta, 0.0)
	if _slow_time <= 0.0:
		_speed_multiplier = 1.0


func apply_stun(duration: float) -> void:
	if not is_alive or duration <= 0.0:
		return
	_stun_time = maxf(_stun_time, duration)
	_stun_phase = 0.0
	_show_stun_alert()


func is_stunned() -> bool:
	return _stun_time > 0.0


func _tick_stun(delta: float) -> void:
	_stun_time = maxf(_stun_time - delta, 0.0)
	_stun_phase += delta

	if _stun_alert != null and _stun_alert.visible and data != null:
		_stun_alert.position.y = (
			data.height + STUN_ALERT_OFFSET_Y + sin(_stun_phase * 7.0) * 0.045
		)

	if _stun_time <= 0.0:
		_hide_stun_alert()


func _show_stun_alert() -> void:
	if _stun_alert == null:
		return
	if _stun_alert_tween and _stun_alert_tween.is_valid():
		_stun_alert_tween.kill()

	_stun_alert.visible = true
	_stun_alert.scale = Vector3.ONE * 0.2
	if data != null:
		_stun_alert.position.y = data.height + STUN_ALERT_OFFSET_Y

	_stun_alert_tween = create_tween()
	_stun_alert_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_stun_alert_tween.tween_property(_stun_alert, "scale", Vector3.ONE, 0.22)


func _hide_stun_alert() -> void:
	if _stun_alert == null:
		return
	if _stun_alert_tween and _stun_alert_tween.is_valid():
		_stun_alert_tween.kill()

	_stun_alert_tween = create_tween()
	_stun_alert_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_stun_alert_tween.tween_property(_stun_alert, "scale", Vector3.ZERO, 0.12)
	_stun_alert_tween.tween_callback(_hide_stun_alert_now)


func _hide_stun_alert_now() -> void:
	if _stun_alert != null:
		_stun_alert.visible = false
		_stun_alert.scale = Vector3.ONE


func apply_freeze(duration: float) -> void:
	if not is_alive or duration <= 0.0:
		return
	_freeze_time = maxf(_freeze_time, duration)
	_freeze_phase = 0.0
	if _material != null:
		_material.emission = Color(0.35, 0.85, 1.0)
		_material.emission_energy_multiplier = 0.9


func is_frozen() -> bool:
	return _freeze_time > 0.0


func _tick_freeze(delta: float) -> void:
	_freeze_time = maxf(_freeze_time - delta, 0.0)
	_freeze_phase += delta
	if _mesh != null:
		_mesh.rotation.y = sin(_freeze_phase * 18.0) * 0.04
	if _freeze_time <= 0.0:
		if _mesh != null:
			_mesh.rotation.y = 0.0
		if _material != null:
			_material.emission = _base_color
			_material.emission_energy_multiplier = 0.25


func _follow_path(delta: float) -> void:
	if data == null or _index >= _waypoints.size():
		_leak()
		return

	var remaining := data.speed * _base_speed_multiplier * _speed_multiplier * delta
	var last_direction := Vector3.ZERO
	while remaining > 0.0 and _index < _waypoints.size():
		var target := _waypoints[_index]
		var to := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
		var distance := to.length()
		if distance <= 0.0001:
			global_position = target
			_index += 1
			continue

		last_direction = to / distance
		if distance <= remaining:
			global_position = target
			remaining -= distance
			_index += 1
		else:
			global_position += last_direction * remaining
			remaining = 0.0

	if last_direction.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(last_direction.x, last_direction.z), minf(1.0, 12.0 * delta))

	if _index >= _waypoints.size():
		_leak()


func take_damage(amount: float) -> void:
	if not is_alive:
		return
	_health -= amount
	_update_bar()
	_flash()
	if _health <= 0.0:
		_die()


func apply_slow(factor: float, duration: float) -> void:
	if not is_alive or factor <= 0.0 or duration <= 0.0:
		return
	var new_multiplier := clampf(1.0 - factor, 0.1, 1.0)
	if _slow_time > 0.0:
		_speed_multiplier = minf(_speed_multiplier, new_multiplier)
	else:
		_speed_multiplier = new_multiplier
	_slow_time = maxf(_slow_time, duration)


func is_slowed() -> bool:
	return _slow_time > 0.0


func _update_bar() -> void:
	if _bar == null:
		return
	var ratio := clampf(_health / _max_health, 0.0, 1.0)
	_bar.scale.x = ratio
	_bar_material.albedo_color = Color(0.9, 0.2, 0.2).lerp(Color(0.35, 1.0, 0.45), ratio)


func _flash() -> void:
	if _material == null:
		return
	_material.emission_energy_multiplier = 1.2
	var tween := create_tween()
	tween.tween_property(_material, "emission_energy_multiplier", 0.25, 0.12)


func _die() -> void:
	if not is_alive:
		return
	is_alive = false
	if has_node("/root/AudioManager"):
		AudioManager.play_sfx("enemy_down", 0.75)
	died.emit(self)
	queue_free()


func _leak() -> void:
	if not is_alive:
		return
	is_alive = false
	leaked.emit(self)
	queue_free()
