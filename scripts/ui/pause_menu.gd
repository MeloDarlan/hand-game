class_name PauseMenu
extends CanvasLayer

## Menu de pausa modal. Só cuida da apresentação: abre/fecha com slide de baixo
## para cima e emite intenções; o GameManager pausa o jogo e decide as ações.

signal resume_requested
signal retry_requested
signal menu_requested
signal closed

const SLIDE_IN_DURATION := 0.40
const SLIDE_OUT_DURATION := 0.32
## Overshoot do back-ease como fração do percurso, igual ao painel da árvore.
const SLIDE_OVERSHOOT := 0.9
const DIM_FADE_IN := 0.25
const DIM_FADE_OUT := 0.20
const OFFSCREEN_MARGIN := 8.0

@onready var _root: Control = $Root
@onready var _dim: ColorRect = $Root/Dim
@onready var _slide: Control = $Root/SlideArea
@onready var _resume_button: Button = $Root/SlideArea/Center/Panel/Margin/Layout/Buttons/ResumeButton
@onready var _retry_button: Button = $Root/SlideArea/Center/Panel/Margin/Layout/Buttons/RetryButton
@onready var _menu_button: Button = $Root/SlideArea/Center/Panel/Margin/Layout/Buttons/MenuButton

var _open := false
var _closing := false
var _slide_tween: Tween


func _ready() -> void:
	_resume_button.pressed.connect(_on_resume_pressed)
	_retry_button.pressed.connect(_on_retry_pressed)
	_menu_button.pressed.connect(_on_menu_pressed)
	_hide_now()


func is_open() -> bool:
	return _open


func set_retry_enabled(enabled: bool) -> void:
	_retry_button.disabled = not enabled


func open() -> void:
	if _open and not _closing:
		return
	var was_closing := _closing
	_open = true
	_closing = false
	_kill_slide_tween()
	_root.visible = true
	_resume_button.grab_focus()
	_play_slide_in(was_closing)


func close() -> void:
	if not _open or _closing:
		return
	_closing = true
	_play_slide_out()


## Usado por ações que trocam de cena e não precisam animar a saída.
func close_immediately() -> void:
	_hide_now()


func _play_slide_in(from_current: bool) -> void:
	var start := _slide_offset() if from_current else _offscreen_offset()
	_set_slide_offset(start)
	if not from_current:
		_dim.modulate.a = 0.0
	var step := func(progress: float) -> void:
		var eased := _ease_out_back(progress, SLIDE_OVERSHOOT)
		_set_slide_offset(lerpf(start, 0.0, eased))
	_slide_tween = create_tween()
	_slide_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_slide_tween.tween_method(step, 0.0, 1.0, SLIDE_IN_DURATION)
	_slide_tween.parallel().tween_property(_dim, "modulate:a", 1.0, DIM_FADE_IN) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)


func _play_slide_out() -> void:
	_kill_slide_tween()
	var start := _slide_offset()
	var end := _offscreen_offset()
	var step := func(progress: float) -> void:
		var eased := _ease_in_back(progress, SLIDE_OVERSHOOT)
		_set_slide_offset(lerpf(start, end, eased))
	_slide_tween = create_tween()
	_slide_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_slide_tween.tween_method(step, 0.0, 1.0, SLIDE_OUT_DURATION)
	_slide_tween.parallel().tween_property(_dim, "modulate:a", 0.0, DIM_FADE_OUT) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN)
	_slide_tween.tween_callback(_finish_close)


func _finish_close() -> void:
	_slide_tween = null
	_hide_now()
	closed.emit()


func _hide_now() -> void:
	_kill_slide_tween()
	_open = false
	_closing = false
	_root.visible = false
	_set_slide_offset(0.0)
	_dim.modulate.a = 1.0


func _kill_slide_tween() -> void:
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
	_slide_tween = null


func _slide_offset() -> float:
	return _slide.offset_top


func _set_slide_offset(offset: float) -> void:
	_slide.offset_top = offset
	_slide.offset_bottom = offset


func _offscreen_offset() -> float:
	return get_viewport().get_visible_rect().size.y + OFFSCREEN_MARGIN


# Back-ease com overshoot controlado, o mesmo do UpgradeTreeOverlay.
func _ease_out_back(progress: float, overshoot: float) -> float:
	var u := progress - 1.0
	return 1.0 + (overshoot + 1.0) * u * u * u + overshoot * u * u


func _ease_in_back(progress: float, overshoot: float) -> float:
	return (overshoot + 1.0) * progress * progress * progress - overshoot * progress * progress


func _unhandled_key_input(event: InputEvent) -> void:
	if not _open or _closing:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		resume_requested.emit()


func _on_resume_pressed() -> void:
	if _closing:
		return
	resume_requested.emit()


func _on_retry_pressed() -> void:
	if _closing:
		return
	retry_requested.emit()


func _on_menu_pressed() -> void:
	if _closing:
		return
	menu_requested.emit()


func _exit_tree() -> void:
	# Segurança: se a cena sair com a pausa aberta, o próximo scene tree não
	# pode herdar get_tree().paused = true.
	var tree := get_tree()
	if tree != null:
		tree.paused = false
