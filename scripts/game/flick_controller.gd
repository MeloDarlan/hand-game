extends Node
class_name FlickController

## Peteleco: segurar P toca o FLICK_in (wind-up do hand.glb); soltar toca o
## FLICK_out e atordoa os inimigos próximos do ponto do tabuleiro sob a pinça.
## Só funciona com a mão vazia — assim o gesto nunca mexe numa torre que está
## sendo posicionada.

@export_group("Charge")
@export_range(0.1, 3.0, 0.05) var charge_time := 0.75
@export_range(0.0, 2.0, 0.05) var cooldown := 0.5

@export_group("Stun")
## Atraso entre soltar o P e aplicar o stun; o FLICK_out atinge o pico de
## velocidade do pulso/dedo por volta de 0,2 s.
@export_range(0.0, 0.6, 0.01) var impact_delay := 0.2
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

@onready var _hand: HandController = %HandPlayer
@onready var _hud: GameHUD = %HUD
@onready var _game: GameManager = %GameManager


func _process(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(_cooldown_left - delta, 0.0)

	_tick_pending_impact(delta)

	if not _charging:
		return

	# Pegar uma torre troca o foco do gesto; game over não deve deixar a barra
	# presa na tela.
	if _game.state == GameManager.State.GAME_OVER or _hand.is_catching() or _hand.get_held_body() != null:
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
	if _charging or _cooldown_left > 0.0:
		return
	if _game.state == GameManager.State.GAME_OVER:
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


func _update_bar() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var screen := camera.unproject_position(_hand.get_hold_position())
	_hud.set_flick_charge(_charge_ratio, true, screen)


func _tick_pending_impact(delta: float) -> void:
	if not _pending_impact:
		return

	_impact_left -= delta
	if _impact_left > 0.0:
		return

	_pending_impact = false
	_stun_at(_pending_center, _pending_ratio)


func _stun_at(center: Vector3, ratio: float) -> void:
	var duration := lerpf(
		min_stun_duration,
		max_stun_duration,
		clampf(ratio, 0.0, 1.0)
	)
	var radius_squared := flick_radius * flick_radius

	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive:
			continue
		var dx := enemy.global_position.x - center.x
		var dz := enemy.global_position.z - center.z
		if dx * dx + dz * dz <= radius_squared:
			enemy.apply_stun(duration)
