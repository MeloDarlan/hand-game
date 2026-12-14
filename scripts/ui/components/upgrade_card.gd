class_name UpgradeCard
extends Button

## Cartão quadrado de um nó da árvore. O frame, o ícone e o nome são
## configurados a partir do UpgradeData; o canvas só posiciona e conecta.

const FRAME_SIZE := Vector2(100.0, 100.0)
## O corpo do frame_upgrade.png é verde sólido (#005100, luminância 0.227).
## 0.227 / 0.3176 (canal verde da arte de hoje, que o modulate usava) mantém a
## mesma luminosidade do card, mas no matiz do accent do ramo.
const FRAME_BASE_LUMINANCE := 0.7152
## 4 px entre o frame e o nome + 44 px do nome (duas linhas de 20 px) +
## 14 px de folga para a seta terminar abaixo do nome.
const NAME_HEIGHT := 62.0
const CARD_SIZE := Vector2(100.0, 162.0)
## Font_Alternative só tem A-Z, espaço e "!"; a label do card dobra para ASCII.
const ACCENT_FOLD := {
	"Á": "A", "À": "A", "Â": "A", "Ã": "A", "Ä": "A",
	"É": "E", "È": "E", "Ê": "E", "Ë": "E",
	"Í": "I", "Ì": "I", "Î": "I", "Ï": "I",
	"Ó": "O", "Ò": "O", "Ô": "O", "Õ": "O", "Ö": "O",
	"Ú": "U", "Ù": "U", "Û": "U", "Ü": "U",
	"Ç": "C", "Ñ": "N",
}

@export var frame_texture: Texture2D

@onready var _visual: Control = $Visual
@onready var _hover_frame: TextureRect = $Visual/HoverFrame
@onready var _frame: TextureRect = $Visual/Frame
@onready var _icon: TextureRect = $Visual/Icon
@onready var _name: Label = $Name

var upgrade: UpgradeData
var node_state := ProgressionManager.UpgradeState.LOCKED

var _accent := Color(0.85, 0.9, 1.0)
var _selected := false
var _hovered := false
var _hover_tween: Tween
var _frame_material: ShaderMaterial


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = CARD_SIZE
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual.pivot_offset = FRAME_SIZE * 0.5
	_hover_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_frame.visible = false
	_clear_button_styles()
	if frame_texture != null:
		_frame.texture = frame_texture
	# A arte do frame é verde; modulate multiplicativo não consegue virar rosa.
	# O shader recolore por luminância e mantém a sombra/borda da arte.
	_frame_material = TintableCanvasItem.make_material(
		_accent,
		1.0,
		FRAME_BASE_LUMINANCE
	)
	_frame.material = _frame_material
	_frame.modulate = Color.WHITE
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	_refresh_style()


func setup(data: UpgradeData, state: int) -> void:
	upgrade = data
	node_state = state
	if data != null:
		_accent = data.accent_color
		tooltip_text = "%s\n%s" % [data.display_name, data.description]
		_name.text = _break_words(_fold_accents(data.display_name.to_upper()))
		_icon.texture = data.icon
		_icon.visible = data.icon != null
	else:
		tooltip_text = ""
		_name.text = ""
		_icon.texture = null
		_icon.visible = false
	_refresh_style()


func set_node_state(state: int) -> void:
	if node_state == state:
		return
	node_state = state
	_refresh_style()


func set_selected(value: bool) -> void:
	if _selected == value:
		return
	_selected = value
	_refresh_style()


func get_frame_rect() -> Rect2:
	return Rect2(position, FRAME_SIZE)


func _fold_accents(text: String) -> String:
	var folded := text
	for accented in ACCENT_FOLD:
		folded = folded.replace(accented, ACCENT_FOLD[accented])
	return folded


## Nomes com duas ou mais palavras ocupam duas linhas para não alargar o card.
func _break_words(text: String) -> String:
	var words := text.split(" ", false, 1)
	if words.size() < 2:
		return text
	return words[0] + "\n" + words[1]


func _clear_button_styles() -> void:
	var empty := StyleBoxEmpty.new()
	for style_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(style_name, empty)
	add_theme_color_override("font_color", Color.TRANSPARENT)
	add_theme_color_override("font_hover_color", Color.TRANSPARENT)
	add_theme_color_override("font_pressed_color", Color.TRANSPARENT)
	add_theme_color_override("font_disabled_color", Color.TRANSPARENT)


func _refresh_style() -> void:
	if _frame == null:
		return
	var purchased := node_state == ProgressionManager.UpgradeState.PURCHASED
	var available := node_state == ProgressionManager.UpgradeState.AVAILABLE
	var unaffordable := node_state == ProgressionManager.UpgradeState.UNAFFORDABLE

	var frame_tint := _accent
	var name_color := Color(0.94, 0.97, 1.0)
	var icon_alpha := 1.0

	if purchased:
		frame_tint = Color(0.62, 1.0, 0.76)
		name_color = Color("#00d010")
	elif unaffordable:
		frame_tint = _accent.darkened(0.35)
		name_color = Color(0.78, 0.84, 0.92)
	elif not available:
		frame_tint = Color(0.38, 0.42, 0.48, 0.9)
		name_color = Color(1.0, 1.0, 1.0, 0.588)
		icon_alpha = 0.35

	_frame.modulate = Color.WHITE
	if _frame_material != null:
		_frame_material.set_shader_parameter("tint", frame_tint)
	_icon.modulate = Color(1.0, 1.0, 1.0, icon_alpha)
	_name.add_theme_color_override("font_color", name_color)
	_hover_frame.visible = _selected or _hovered


func _on_mouse_entered() -> void:
	_hovered = true
	_refresh_style()
	_kill_hover_tween()
	_hover_tween = create_tween()
	_hover_tween.tween_property(_visual, "scale", Vector2(1.045, 1.045), 0.12) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)


func _on_mouse_exited() -> void:
	_hovered = false
	_refresh_style()
	_kill_hover_tween()
	_hover_tween = create_tween()
	_hover_tween.tween_property(_visual, "scale", Vector2.ONE, 0.12) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)


func _kill_hover_tween() -> void:
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	_hover_tween = null
