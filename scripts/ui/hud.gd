extends CanvasLayer
class_name GameHUD

## HUD/toolbar. Não conhece regras: só emite intenções e recebe valores.

signal tower_selected(index: int)
signal start_wave_pressed
signal restart_pressed

const TOWER_BUTTON_SCENE := preload("res://scenes/ui/tower_hotbar_button.tscn")
const FLICK_BAR_OFFSET := Vector2(0.0, -78.0)
const FLICK_BAR_MARGIN := 12.0

@onready var _credits_label: Label = $Root/Margin/Layout/TopBar/CreditsLabel
@onready var _lives_label: Label = $Root/Margin/Layout/TopBar/LivesLabel
@onready var _wave_label: Label = $Root/Margin/Layout/TopBar/WaveLabel
@onready var _start_button: Button = $Root/Margin/Layout/TopBar/StartButton
@onready var _toolbar: HBoxContainer = $Root/Margin/Layout/Toolbar
@onready var _charge_bar: ProgressBar = $Root/ChargeBar
@onready var _game_over: CenterContainer = $Root/GameOver
@onready var _game_over_title: Label = $Root/GameOver/Panel/Layout/Title
@onready var _game_over_message: Label = $Root/GameOver/Panel/Layout/Message
@onready var _restart_button: Button = $Root/GameOver/Panel/Layout/RestartButton

var _tower_defs: Array = []
var _buttons: Array[TowerHotbarButton] = []
var _credits := 0
var _selected := -1


func _ready() -> void:
	_start_button.pressed.connect(_on_start_pressed)
	_restart_button.pressed.connect(_on_restart_pressed)
	_game_over.visible = false


func setup_towers(tower_defs: Array) -> void:
	_tower_defs = tower_defs
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	_selected = -1

	for i in _tower_defs.size():
		var tower := _tower_defs[i] as TowerData
		if tower == null:
			continue

		var button := TOWER_BUTTON_SCENE.instantiate() as TowerHotbarButton
		button.name = "Tower%d" % (i + 1)
		_toolbar.add_child(button)
		button.setup(i, tower)
		button.toggled.connect(_on_tower_button_toggled.bind(i))
		_buttons.append(button)

	_refresh_buttons()


func set_selected(index: int) -> void:
	if index == _selected:
		_refresh_buttons()
		return

	var previous := _selected
	if previous >= 0:
		var previous_button := _button_for_index(previous)
		if previous_button != null:
			previous_button.stop_inspect()

	_selected = index
	_refresh_buttons()

	# Cada troca de seleção (tecla, clique ou scroll) inicia a inspeção: a
	# miniatura gira continuamente até a torre ser desmarcada.
	if index < 0:
		return
	var button := _button_for_index(index)
	if button != null and not button.disabled:
		button.play_inspect()


func set_credits(value: int) -> void:
	_credits = value
	_credits_label.text = "Créditos: %d" % value
	_refresh_buttons()


func set_lives(value: int) -> void:
	_lives_label.text = "Vidas: %d" % value


func set_wave(current: int, total: int) -> void:
	if current <= 0:
		_wave_label.text = "Onda: —/%d" % total
	else:
		_wave_label.text = "Onda: %d/%d" % [current, total]


func set_start_enabled(enabled: bool) -> void:
	_start_button.disabled = not enabled


## Barra de carga do peteleco (segurar P). Segue a pinça em tela, presa às
## bordas do viewport, e muda de ciano para âmbar conforme enche.
func set_flick_charge(ratio: float, active: bool, screen_position: Vector2) -> void:
	_charge_bar.visible = active
	if not active:
		return

	var value := clampf(ratio, 0.0, 1.0)
	_charge_bar.value = value * 100.0

	var bar_size := _charge_bar.size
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
	_charge_bar.position = bar_position

	var fill := _charge_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill != null:
		fill.bg_color = Color(0.35, 0.9, 1.0).lerp(Color(1.0, 0.72, 0.2), value)


func show_game_over(victory: bool) -> void:
	_game_over_title.text = "Você defendeu o núcleo!" if victory else "O núcleo caiu"
	_game_over_message.text = (
		"Todas as ondas foram eliminadas."
		if victory
		else "Os inimigos chegaram ao núcleo. Tente outra vez."
	)
	_game_over.visible = true


func _refresh_buttons() -> void:
	for button in _buttons:
		var tower := button.tower
		if tower == null:
			continue
		var is_selected := button.index == _selected
		button.set_pressed_no_signal(is_selected)
		# O botão selecionado continua clicável mesmo que os créditos restantes
		# sejam menores que o custo (a peça já foi paga no CATCH), para o
		# jogador poder desmarcar e cancelar a colocação.
		button.disabled = tower.cost > _credits and not is_selected
		button.set_affordable(not button.disabled)


func _button_for_index(index: int) -> TowerHotbarButton:
	for button in _buttons:
		if button.index == index:
			return button
	return null


func _on_tower_button_toggled(_pressed: bool, index: int) -> void:
	# Emite nos dois estados: desmarcar o botão selecionado cancela a colocação.
	tower_selected.emit(index)


func _on_start_pressed() -> void:
	start_wave_pressed.emit()


func _on_restart_pressed() -> void:
	restart_pressed.emit()
