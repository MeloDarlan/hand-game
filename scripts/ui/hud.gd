class_name GameHUD
extends CanvasLayer

## HUD sem toolbar de torres. Só exibe estado e emite intenções.

signal start_wave_pressed
signal tree_pressed
signal retry_pressed
signal hotbar_slot_pressed(slot_index: int)
signal hotbar_store_requested
signal hotbar_drag_started(slot_index: int)
signal drag_released(slot_index: int, screen_position: Vector2)

const FLICK_BAR_OFFSET := Vector2(0.0, -78.0)
const FLICK_BAR_MARGIN := 12.0
const TOAST_DURATION := 3.2
const HOTBAR_SLOTS := 4

@onready var _credits_label: Label = $Root/Margin/Layout/TopBar/CreditsLabel
@onready var _lives_label: Label = $Root/Margin/Layout/TopBar/LivesLabel
@onready var _wave_label: Label = $Root/Margin/Layout/TopBar/WaveLabel
@onready var _start_button: Button = $Root/Margin/Layout/TopBar/StartButton
@onready var _tree_button: Button = $Root/Margin/Layout/TopBar/TreeButton
@onready var _build_summary: Label = $Root/Margin/Layout/BuildSummary
@onready var _hotbar: HBoxContainer = $Root/Margin/Layout/TowerHotbar
@onready var _hotbar_tooltip: PanelContainer = $Root/HotbarTooltip
@onready var _hotbar_tooltip_label: Label = $Root/HotbarTooltip/Label
@onready var _toast: Label = $Root/Toast
@onready var _charge_bar: ProgressBar = $Root/ChargeBar
@onready var _cooldown_bar: ProgressBar = $Root/CooldownBar
@onready var _game_over: CenterContainer = $Root/GameOver
@onready var _game_over_panel: PanelContainer = $Root/GameOver/Panel
@onready var _game_over_title: Label = $Root/GameOver/Panel/Layout/Title
@onready var _game_over_message: Label = $Root/GameOver/Panel/Layout/Message
@onready var _retry_button: Button = $Root/GameOver/Panel/Layout/RestartButton

var _toast_tween: Tween
var _hotbar_buttons: Array[TowerHotbarButton] = []
var _thumbnail_cache: TowerThumbnailCache
var _ui_mask_material: Material
var _hotbar_enabled := true
var _hotbar_holding := false
var _drag_active := false
var _tooltip_button: TowerHotbarButton
var _inspecting_button: TowerHotbarButton


func _ready() -> void:
	set_process_input(true)
	_thumbnail_cache = TowerThumbnailCache.new()
	_thumbnail_cache.name = "TowerThumbnailCache"
	add_child(_thumbnail_cache)

	_start_button.pressed.connect(_on_start_pressed)
	_tree_button.pressed.connect(_on_tree_pressed)
	_retry_button.pressed.connect(_on_retry_pressed)
	_hotbar.gui_input.connect(_on_hotbar_gui_input)
	_hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_over.visible = false
	_toast.visible = false
	_hotbar_tooltip.visible = false
	_charge_bar.visible = false
	_cooldown_bar.visible = false


func set_credits(value: int) -> void:
	_credits_label.text = "Créditos: %s" % NumberFormat.credits(value)


func set_lives(value: int, max_value: int) -> void:
	_lives_label.text = "Vidas: %d/%d" % [value, max_value]


func set_wave(wave_number: int) -> void:
	_wave_label.text = "Onda: %d" % maxi(wave_number, 1)


func set_start_enabled(enabled: bool) -> void:
	_start_button.disabled = not enabled


func set_tree_enabled(enabled: bool) -> void:
	_tree_button.disabled = not enabled
	if not enabled:
		var tree_hover := _tree_button as HoverButton
		if tree_hover != null:
			tree_hover.reset_hover()


func set_hotbar(entries: Array) -> void:
	_hide_hotbar_tooltip()
	for button in _hotbar_buttons:
		_hotbar.remove_child(button)
		button.queue_free()
	_hotbar_buttons.clear()

	var slot := 0
	for entry in entries:
		if slot >= HOTBAR_SLOTS:
			break
		if not (entry is Dictionary):
			continue
		var id := StringName(entry.get("id", ""))
		var button := TowerHotbarButton.new()
		if id != &"":
			button.setup(entry)
			button.mouse_entered.connect(_show_hotbar_tooltip.bind(button))
			button.mouse_exited.connect(_hide_hotbar_tooltip.bind(button))
			_request_thumbnail(button, entry.get("data"))
		else:
			button.setup_empty()
		button.pressed.connect(hotbar_slot_pressed.emit.bind(slot))
		button.button_down.connect(_on_hotbar_button_down.bind(slot))
		button.set_mask_material(_ui_mask_material)
		_hotbar.add_child(button)
		_hotbar_buttons.append(button)
		slot += 1

	while slot < HOTBAR_SLOTS:
		var empty_button := TowerHotbarButton.new()
		empty_button.setup_empty()
		empty_button.pressed.connect(hotbar_slot_pressed.emit.bind(slot))
		empty_button.button_down.connect(_on_hotbar_button_down.bind(slot))
		empty_button.set_mask_material(_ui_mask_material)
		_hotbar.add_child(empty_button)
		_hotbar_buttons.append(empty_button)
		slot += 1

	_apply_hotbar_interaction()


## Recorta os botões do HUD onde a mão ou a peça segurada aparecem. O material
## vem do OcclusionOutline e cobre também os slots da hotbar criados em runtime.
func set_ui_mask_material(material: Material) -> void:
	_ui_mask_material = material
	for button in _hotbar_buttons:
		button.set_mask_material(material)
	_tree_button.material = material
	_start_button.material = material
	_retry_button.material = material
	# O painel e os textos do game over também são recortados: a mão 3D continua
	# por cima do modal, como na hotbar, em vez de sumir atrás dele.
	_game_over_panel.material = material
	_game_over_title.material = material
	_game_over_message.material = material


func set_hotbar_holding(holding: bool) -> void:
	_hotbar_holding = holding
	_apply_hotbar_interaction()


func set_drag_active(active: bool) -> void:
	_drag_active = active
	if active:
		_hide_hotbar_tooltip()


func _on_hotbar_button_down(slot_index: int) -> void:
	if not _hotbar_enabled or _drag_active:
		return
	hotbar_drag_started.emit(slot_index)


## Captura o release do arraste antes do GUI. Sem isso, o botão do slot (que
## tem foco do mouse desde o press) consumiria o evento e a torre ficaria presa
## na mão. Também permite soltar sobre a hotbar mesmo quando a torre veio do
## tabuleiro.
func _input(event: InputEvent) -> void:
	if not _drag_active or not _hotbar_enabled:
		return
	if not (event is InputEventMouseButton):
		return
	var mouse := event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_LEFT or mouse.pressed:
		return

	drag_released.emit(_hotbar_slot_at(mouse.position), mouse.position)
	get_viewport().set_input_as_handled()


func _hotbar_slot_at(screen_position: Vector2) -> int:
	for i in _hotbar_buttons.size():
		if _hotbar_buttons[i].get_global_rect().has_point(screen_position):
			return i
	return -1


func _apply_hotbar_interaction() -> void:
	var can_store := _hotbar_enabled and _hotbar_holding
	_hotbar.mouse_filter = (
		Control.MOUSE_FILTER_STOP if can_store else Control.MOUSE_FILTER_IGNORE
	)
	for button in _hotbar_buttons:
		if button.slot_empty:
			button.set_drop_target(can_store)
			button.disabled = not can_store
		else:
			button.disabled = not _hotbar_enabled


func _on_hotbar_gui_input(event: InputEvent) -> void:
	if not (_hotbar_enabled and _hotbar_holding):
		return
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			hotbar_store_requested.emit()
			get_viewport().set_input_as_handled()


func _show_hotbar_tooltip(button: TowerHotbarButton) -> void:
	if _drag_active:
		return
	if button == null or button.slot_empty or button.slot_tooltip.is_empty():
		return
	_tooltip_button = button
	_hotbar_tooltip_label.text = button.slot_tooltip
	_hotbar_tooltip.reset_size()
	var tooltip_size := _hotbar_tooltip.size
	var slot_rect := button.get_global_rect()
	var position := Vector2(
		slot_rect.position.x + (slot_rect.size.x - tooltip_size.x) * 0.5,
		slot_rect.position.y - tooltip_size.y - 8.0
	)
	var viewport_size := get_viewport().get_visible_rect().size
	position.x = clampf(
		position.x,
		8.0,
		maxf(8.0, viewport_size.x - tooltip_size.x - 8.0)
	)
	position.y = maxf(position.y, 8.0)
	_hotbar_tooltip.position = Vector2(roundf(position.x), roundf(position.y))
	_hotbar_tooltip.visible = true
	_start_hotbar_inspect(button)


func _hide_hotbar_tooltip(button: TowerHotbarButton = null) -> void:
	# O mouse_exited pode chegar depois do mouse_entered do próximo slot.
	# Ignora se quem saiu não é mais o dono do tooltip/inspeção atual.
	if button != null and button != _tooltip_button:
		return
	_tooltip_button = null
	_hotbar_tooltip.visible = false
	if button == null or button == _inspecting_button:
		_stop_hotbar_inspect()


func _start_hotbar_inspect(button: TowerHotbarButton) -> void:
	_stop_hotbar_inspect()
	if _thumbnail_cache == null or button == null or button.tower_data == null:
		return
	var live_texture := _thumbnail_cache.start_inspect(button.tower_data)
	if live_texture == null:
		return
	_inspecting_button = button
	button.set_inspecting(true, live_texture)


func _stop_hotbar_inspect() -> void:
	if is_instance_valid(_inspecting_button):
		_inspecting_button.set_inspecting(false)
	_inspecting_button = null
	if _thumbnail_cache != null:
		_thumbnail_cache.stop_inspect()


func _request_thumbnail(button: TowerHotbarButton, data) -> void:
	var tower_data := data as TowerData
	if tower_data == null or _thumbnail_cache == null:
		return
	var button_id := button.get_instance_id()
	_thumbnail_cache.request(tower_data, func(texture: Texture2D) -> void:
		var target := instance_from_id(button_id) as TowerHotbarButton
		if target != null:
			target.set_thumbnail(texture)
	)


func set_hotbar_enabled(enabled: bool) -> void:
	_hotbar_enabled = enabled
	if not enabled:
		_hide_hotbar_tooltip()
	_apply_hotbar_interaction()


func set_build_summary(tower_name: String, stats: TowerStats, player: PlayerStats) -> void:
	if stats == null or player == null:
		_build_summary.text = ""
		return
	var abilities: Array[String] = []
	if stats.has_ability(&"rapid"):
		abilities.append("Rápida")
	if stats.has_ability(&"frost"):
		abilities.append("Gelo")
	if stats.laser_enabled:
		abilities.append("Olho Laser")
	var ability_text := "  •  ".join(abilities) if not abilities.is_empty() else "Sem habilidades"
	_build_summary.text = "%s\nDano %s   Cadência %s/s   Alcance %s\n%s   Créditos/abate x%s" % [
		tower_name,
		NumberFormat.compact(stats.damage),
		String.num(stats.fire_rate, 2),
		String.num(stats.attack_range, 1),
		ability_text,
		String.num(player.kill_credit_multiplier, 2),
	]


func show_wave_toast(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(TOAST_DURATION)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.45)
	_toast_tween.tween_callback(func() -> void: _toast.visible = false)


func show_game_over(wave_number: int, best_wave: int) -> void:
	_game_over_title.text = "O núcleo caiu"
	_game_over_message.text = "Você chegou à onda %d. Melhor onda: %d." % [
		maxi(wave_number, 1),
		maxi(best_wave, 1),
	]
	_game_over.visible = true
	set_start_enabled(false)
	set_tree_enabled(false)


func hide_game_over() -> void:
	_game_over.visible = false


func set_flick_charge(ratio: float, active: bool, screen_position: Vector2) -> void:
	_charge_bar.visible = active
	if not active:
		return

	var value := clampf(ratio, 0.0, 1.0)
	_charge_bar.value = value * 100.0
	_position_floating_bar(_charge_bar, screen_position)

	var fill := _charge_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill != null:
		fill.bg_color = Color(0.35, 0.9, 1.0).lerp(Color(1.0, 0.72, 0.2), value)


func set_flick_cooldown(progress: float, active: bool, screen_position: Vector2) -> void:
	_cooldown_bar.visible = active
	if not active:
		return
	var value := clampf(progress, 0.0, 1.0)
	_cooldown_bar.value = value * 100.0
	_position_floating_bar(_cooldown_bar, screen_position)
	var fill := _cooldown_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill != null:
		fill.bg_color = Color(0.38, 0.55, 0.72).lerp(Color(0.55, 0.85, 1.0), value)


func _position_floating_bar(bar: ProgressBar, screen_position: Vector2) -> void:
	var bar_size := bar.size
	var viewport_size := get_viewport().get_visible_rect().size
	var bar_position := screen_position + FLICK_BAR_OFFSET - Vector2(bar_size.x * 0.5, 0.0)
	bar_position.x = clampf(
		bar_position.x,
		FLICK_BAR_MARGIN,
		maxf(FLICK_BAR_MARGIN, viewport_size.x - bar_size.x - FLICK_BAR_MARGIN)
	)
	bar_position.y = clampf(
		bar_position.y,
		FLICK_BAR_MARGIN,
		maxf(FLICK_BAR_MARGIN, viewport_size.y - bar_size.y - FLICK_BAR_MARGIN)
	)
	bar.position = bar_position


func _on_start_pressed() -> void:
	start_wave_pressed.emit()


func _on_tree_pressed() -> void:
	tree_pressed.emit()


func _on_retry_pressed() -> void:
	retry_pressed.emit()
