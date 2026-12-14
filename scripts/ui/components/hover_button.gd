class_name HoverButton
extends Button

## Botão com hover animado: cresce em escala e, opcionalmente, tinge o conteúdo
## via `modulate`. Compartilhado entre HUD e menu para manter o mesmo feedback.
## Com `hover_color` branco (padrão) só a escala anima, então botões com fundo
## próprio continuam com as cores do tema.

const COLOR_DURATION := 0.12
const SCALE_IN_DURATION := 0.16
const SCALE_OUT_DURATION := 0.12
const HOVER_SCALE := 1.03

@export var hover_scale := HOVER_SCALE
@export var hover_color := Color(1.0, 1.0, 1.0, 1.0)
@export var idle_color := Color(1.0, 1.0, 1.0, 1.0)

var _tween: Tween


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(_recenter_pivot)
	_recenter_pivot()
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	visibility_changed.connect(_on_visibility_changed)
	set_process(false)


## Desabilitar o botão pode acontecer com o mouse ainda em cima (ex.: game
## over). Nesse caso o hover precisa voltar ao normal sem esperar o mouse sair.
func _process(_delta: float) -> void:
	if disabled:
		_set_hovered(false)


func reset_hover() -> void:
	_set_hovered(false, true)


func _recenter_pivot() -> void:
	pivot_offset = size * 0.5


func _set_hovered(hovered: bool, instant := false) -> void:
	if hovered and disabled:
		hovered = false
	set_process(hovered)

	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null

	var target_color := hover_color if hovered else idle_color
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
