class_name UpgradeInfoPanel
extends Control

## Painel lateral de informações do upgrade selecionado. O overlay monta o
## texto técnico; o componente cuida da apresentação, estado e botão.

signal buy_requested(id: StringName)

@onready var _title: Label = $Margin/Content/Title
@onready var _subtitle: Label = $Margin/Content/Subtitle
@onready var _icon_frame: Panel = $Margin/Content/IconFrame
@onready var _icon: TextureRect = $Margin/Content/IconFrame/Icon
@onready var _description: Label = $Margin/Content/Description
@onready var _details: RichTextLabel = $Margin/Content/DetailsScroll/Details
@onready var _cost: Label = $Margin/Content/Cost
@onready var _level: Label = $Margin/Content/Level
@onready var _status: Label = $Margin/Content/Status
@onready var _buy_button: Button = $Margin/Content/BuyButton
@onready var _error: Label = $Margin/Content/Error

var _current_id: StringName = &""
var _state := ProgressionManager.UpgradeState.LOCKED
var _error_tween: Tween


func _ready() -> void:
	_buy_button.pressed.connect(_on_buy_pressed)
	clear()


func show_upgrade(
	data: UpgradeData,
	state: int,
	credits: int,
	branch_name: String,
	details: String
) -> void:
	if data == null:
		clear()
		return
	_current_id = data.id
	_state = state
	_title.text = data.display_name.to_upper()
	_subtitle.text = branch_name
	_icon.texture = data.icon
	_icon_frame.visible = data.icon != null
	_description.text = data.description
	_details.text = details
	_cost.text = "%s créditos" % NumberFormat.credits(data.cost)
	_level.text = ("Nível: %d" % data.tier) if data.tier > 0 else "Raiz da árvore"
	_update_state(state, credits, data.cost)
	_clear_error()
	_details.scroll_to_line(0)


func clear() -> void:
	_current_id = &""
	_state = ProgressionManager.UpgradeState.LOCKED
	_title.text = "SELECIONE UM UPGRADE"
	_subtitle.text = ""
	_icon.texture = null
	_icon_frame.visible = false
	_description.text = "Clique em um nó para ver descrição, pré-requisitos e o efeito nos stats."
	_details.text = ""
	_cost.text = ""
	_level.text = ""
	_status.text = ""
	_status.add_theme_color_override("font_color", Color(0.4, 0.37, 0.33))
	_buy_button.text = "SELECIONE"
	_buy_button.disabled = true
	_clear_error()


func show_error(text: String) -> void:
	_error.text = text
	_error.visible = true
	_error.modulate.a = 1.0
	if _error_tween != null and _error_tween.is_valid():
		_error_tween.kill()
	_error_tween = create_tween()
	_error_tween.tween_interval(2.2)
	_error_tween.tween_property(_error, "modulate:a", 0.0, 0.35)
	_error_tween.tween_callback(func() -> void: _error.visible = false)


func _update_state(state: int, credits: int, cost: int) -> void:
	var status_color := Color(0.4, 0.37, 0.33)
	match state:
		ProgressionManager.UpgradeState.PURCHASED:
			_buy_button.text = "COMPRADO"
			_buy_button.disabled = true
			_status.text = "Já comprado."
			status_color = Color(0.12, 0.45, 0.2)
		ProgressionManager.UpgradeState.AVAILABLE:
			_buy_button.text = "COMPRAR"
			_buy_button.disabled = false
			_status.text = "Pronto para comprar."
			status_color = Color(0.12, 0.3, 0.52)
		ProgressionManager.UpgradeState.UNAFFORDABLE:
			_buy_button.text = "CRÉDITOS INSUFICIENTES"
			_buy_button.disabled = true
			_status.text = "Faltam %s créditos." % NumberFormat.credits(maxi(cost - credits, 0))
			status_color = Color(0.62, 0.26, 0.08)
		_:
			_buy_button.text = "BLOQUEADO"
			_buy_button.disabled = true
			_status.text = "Complete os pré-requisitos."
			status_color = Color(0.38, 0.35, 0.31)
	_status.add_theme_color_override("font_color", status_color)


func _on_buy_pressed() -> void:
	if _current_id == &"" or _state != ProgressionManager.UpgradeState.AVAILABLE:
		return
	buy_requested.emit(_current_id)


func _clear_error() -> void:
	if _error_tween != null and _error_tween.is_valid():
		_error_tween.kill()
	_error_tween = null
	_error.visible = false
	_error.modulate.a = 1.0
