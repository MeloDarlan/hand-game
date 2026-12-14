extends Node
class_name FlickController

## Peteleco: segurar P toca o FLICK_in (wind-up do hand.glb); soltar toca o
## FLICK_out e atordoa os inimigos próximos do ponto do tabuleiro sob a pinça.
## Só funciona com a mão vazia — assim o gesto nunca mexe numa torre que está
## sendo posicionada.

@export_group("Charge")
@export_range(0.1, 3.0, 0.05) var charge_time := 0.75
@export_range(0.0, 5.0, 0.05) var cooldown := 2.5

@export_group("Stun")
## Atraso entre soltar o P e aplicar o stun. Com o FLICK_out em 2,5x o pico
## do gesto chega antes do valor antigo (0,2 s).
@export_range(0.0, 0.6, 0.01) var impact_delay := 0.09
## Raio, em unidades de mundo, em torno do ponto do tabuleiro sob a pinça.
@export var flick_radius := 2.0
@export var min_stun_duration := 0.9
@export var max_stun_duration := 2.6

var _charging := false
var _charge_ratio := 0.0
var _cooldown_left := 0.0
var _pending_impact := false
var _impact_left := 0.0
var _pending_ratio := 0.0
var _pending_center := Vector3.ZERO
var enabled := true
var _stun_multiplier := 1.0
var _radius_bonus := 0.0

@onready var _hand: HandController = %HandPlayer
@onready var _hud: GameHUD = %HUD
@onready var _game: GameManager = %GameManager


func _process(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(_cooldown_left - delta, 0.0)
		if _cooldown_left <= 0.0:
			_hud.set_flick_cooldown(0.0, false, Vector2.ZERO)
		elif enabled:
			_update_cooldown_bar()

	_tick_pending_impact(delta)

	if not enabled:
		if _charging:
			_cancel_charge()
		return

	if not _charging:
		return

	# Pegar uma torre troca o foco do gesto; game over não deve deixar a barra
	# presa na tela.
	if _game.state == RunState.State.GAME_OVER or _hand.is_catching() or _hand.get_held_body() != null:
		_cancel_charge()
		return

	_charge_ratio = minf(_charge_ratio + delta / maxf(charge_time, 0.01), 1.0)
	_hand.set_flick_charge(_charge_ratio)
	_update_bar()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return

	var key := event as InputEventKey
	if key.keycode != KEY_P and key.physical_keycode != KEY_P:
		return
	if key.echo:
		return

	if key.pressed:
		_begin_charge()
	else:
		_release_charge()
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_charge()


func _begin_charge() -> void:
	if not enabled or _charging or _cooldown_left > 0.0:
		return
	if _game.state == RunState.State.GAME_OVER:
		return
	if _hand.is_catching() or _hand.get_held_body() != null:
		return

	_charging = true
	_charge_ratio = 0.0
	_hand.set_flick_charge(0.0)
	_update_bar()


func _release_charge() -> void:
	if not _charging:
		return

	if not enabled:
		_cancel_charge()
		return

	_charging = false
	var ratio := _charge_ratio
	_charge_ratio = 0.0
	_cooldown_left = cooldown
	_hud.set_flick_charge(0.0, false, Vector2.ZERO)

	# O centro é lido antes do snap: a pose de carga desloca um pouco a pinça e
	# o golpe deve usar a posição em que o jogador soltou. O stun entra no
	# impacto do FLICK_out, não no frame do release.
	_pending_center = _hand.get_grab_region_position()
	_pending_ratio = ratio
	_impact_left = maxf(impact_delay, 0.0)
	_pending_impact = true
	_hand.release_flick(ratio)


func _cancel_charge() -> void:
	if not _charging:
		return

	_charging = false
	_charge_ratio = 0.0
	_hand.cancel_flick_charge()
	_hud.set_flick_charge(0.0, false, Vector2.ZERO)


## Cancelamento externo (ex.: abrir a pausa) sem deixar a barra presa.
func cancel_charge() -> void:
	_cancel_charge()


func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		_cancel_charge()
		_pending_impact = false
		_impact_left = 0.0
		_hud.set_flick_charge(0.0, false, Vector2.ZERO)
		_hud.set_flick_cooldown(0.0, false, Vector2.ZERO)


func apply_player_stats(stats: PlayerStats) -> void:
	if stats == null:
		return
	_stun_multiplier = stats.flick_stun_multiplier
	_radius_bonus = stats.flick_radius_bonus


func _update_bar() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var screen := camera.unproject_position(_hand.get_hold_position())
	_hud.set_flick_charge(_charge_ratio, true, screen)


func _update_cooldown_bar() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var progress := 1.0 - _cooldown_left / maxf(cooldown, 0.01)
	var screen := camera.unproject_position(_hand.get_hold_position())
	_hud.set_flick_cooldown(progress, true, screen)


func _tick_pending_impact(delta: float) -> void:
	if not _pending_impact:
		return

	_impact_left -= delta
	if _impact_left > 0.0:
		return

	_pending_impact = false
	_stun_at(_pending_center, _pending_ratio)


func _stun_at(center: Vector3, ratio: float) -> void:
	if not enabled:
		return
	var duration := lerpf(
		min_stun_duration,
		max_stun_duration,
		clampf(ratio, 0.0, 1.0)
	) * _stun_multiplier
	var radius := flick_radius + _radius_bonus
	var radius_squared := radius * radius

	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive:
			continue
		var dx := enemy.global_position.x - center.x
		var dz := enemy.global_position.z - center.z
		if dx * dx + dz * dz <= radius_squared:
			enemy.apply_stun(duration)
