class_name HoverTextButton
extends Button

## Botão só de texto: sem fundo, fonte alternativa do jogo e hover animado.
## A cor é tweenada em `modulate` (o texto e o outline são brancos/escuros;
## o outline preto permanece escuro quando o texto fica dourado).

const FONT := preload("res://resources/font/Font_Alternative.ttf")
const IDLE_COLOR := Color(1.0, 1.0, 1.0)
const OUTLINE_COLOR := Color(0.05, 0.035, 0.02, 1.0)
const COLOR_DURATION := 0.12
const SCALE_IN_DURATION := 0.18
const SCALE_OUT_DURATION := 0.14

@export var hover_color := Color(0.95, 0.78, 0.3)
@export var hover_scale := 1.07
@export var base_font_size := 24
@export var outline_size := 2

var _tween: Tween


func _ready() -> void:
	flat = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_text_only_style()
	add_theme_font_override("font", FONT)
	add_theme_font_size_override("font_size", base_font_size)
	add_theme_color_override("font_color", IDLE_COLOR)
	add_theme_color_override("font_hover_color", IDLE_COLOR)
	add_theme_color_override("font_pressed_color", IDLE_COLOR)
	add_theme_color_override("font_focus_color", IDLE_COLOR)
	add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	add_theme_constant_override("outline_size", outline_size)
	modulate = IDLE_COLOR
	resized.connect(_recenter_pivot)
	_recenter_pivot()
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	visibility_changed.connect(_on_visibility_changed)


func _apply_text_only_style() -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, empty)


func _recenter_pivot() -> void:
	pivot_offset = size * 0.5


func _set_hovered(hovered: bool, instant := false) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null

	var target_color := hover_color if hovered else IDLE_COLOR
	var target_scale := Vector2.ONE * (hover_scale if hovered else 1.0)
	if instant or not is_inside_tree():
		modulate = target_color
		scale = target_scale
		return

	_tween = create_tween().set_parallel(true)
	var scale_duration := SCALE_IN_DURATION if hovered else SCALE_OUT_DURATION
	var scale_trans := Tween.TRANS_BACK if hovered else Tween.TRANS_QUAD
	_tween.tween_property(self, "scale", target_scale, scale_duration) \
		.set_trans(scale_trans) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate", target_color, COLOR_DURATION) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_set_hovered(false, true)
