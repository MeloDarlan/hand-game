class_name UpgradeTreeViewport
extends Control

## Viewport da árvore com zoom elástico nos limites e pan com resistência.
## Substitui o ScrollContainer: não há barras de rolagem.

signal background_clicked

const MIN_ZOOM := 0.50
const MAX_ZOOM := 1.70
const ZOOM_STEP := 1.12
const FIT_PADDING := 12.0
## Distância máxima percorrida para o release ainda contar como clique no fundo.
const CLICK_TOLERANCE := 6.0
const CENTER_DURATION := 0.28

## Fatia mínima da árvore que precisa continuar visível em cada eixo.
const PAN_VISIBLE := 120.0
## Esticão máximo além do limite do pan, em pixels.
const PAN_RUBBER_MAX := 140.0
## Overshoot máximo de zoom além dos limites, como fração do próprio limite.
const ZOOM_OVERSHOOT_RATIO := 0.12
## Tempo sem input antes do zoom esticado voltar ao limite.
const ZOOM_SETTLE_DELAY := 0.12
const PAN_SETTLE_DURATION := 0.35
const ZOOM_SETTLE_DURATION := 0.30

var _content: Control
var _zoom := 1.0
var _dragging := false
var _drag_distance := 0.0
var _reset_pending := false
var _reset_grace := 0
var _center_tween: Tween
var _pan_settle_tween: Tween
var _zoom_settle_tween: Tween


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	resized.connect(_on_resized)
	set_process_input(true)


func _process(_delta: float) -> void:
	if _reset_grace > 0:
		_reset_grace -= 1


func setup(content: Control) -> void:
	_content = content
	if _content == null:
		return
	_content.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_content)
	_content.scale = Vector2.ONE
	_content.position = Vector2.ZERO
	call_deferred("reset_view")


func reset_view() -> void:
	if _content == null:
		return
	if size.x <= 0.0 or size.y <= 0.0 or _content.size.x <= 0.0 or _content.size.y <= 0.0:
		_reset_pending = true
		return
	_reset_pending = false
	_reset_grace = 3
	_kill_all_tweens()
	var available := size - Vector2(FIT_PADDING, FIT_PADDING) * 2.0
	var fit := minf(available.x / _content.size.x, available.y / _content.size.y)
	_zoom = clampf(fit, MIN_ZOOM, 1.0)
	_content.scale = Vector2.ONE * _zoom
	_content.position = (size - _content.size * _zoom) * 0.5
	_clamp_pan()


## Centraliza um ponto do canvas no viewport, animando pan e zoom juntos.
## Usado pelo botão "Centralizar" para voltar ao slot raiz em 100%.
func center_on(content_point: Vector2, target_zoom := 1.0) -> void:
	if _content == null or size.x <= 0.0 or size.y <= 0.0:
		return
	_reset_pending = false
	_reset_grace = 0
	_kill_all_tweens()
	var start_zoom := _zoom
	var end_zoom := clampf(target_zoom, MIN_ZOOM, MAX_ZOOM)
	var start_focus := _viewport_focus()
	var step := func(progress: float) -> void:
		_zoom = lerpf(start_zoom, end_zoom, progress)
		_content.scale = Vector2.ONE * _zoom
		var focus := start_focus.lerp(content_point, progress)
		_content.position = size * 0.5 - focus * _zoom
	_center_tween = create_tween()
	_center_tween.tween_method(step, 0.0, 1.0, CENTER_DURATION) \
		.set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_OUT)
	_center_tween.tween_callback(func() -> void:
		_center_tween = null
	)


func _on_resized() -> void:
	if _reset_pending or _reset_grace > 0:
		reset_view()
	else:
		_kill_all_tweens()
		_snap_zoom_to_limits()
		_clamp_pan()


func cancel_drag() -> void:
	_dragging = false
	_drag_distance = 0.0
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_kill_all_tweens()
	_snap_zoom_to_limits()
	_clamp_pan()


func get_zoom() -> float:
	return _zoom


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		# O clique que chega ao viewport é o que não foi consumido por um nó.
		if mouse_button.button_index == MOUSE_BUTTON_LEFT and mouse_button.pressed:
			_kill_center_tween()
			_kill_pan_settle_tween()
			_snap_zoom_to_limits()
			_dragging = true
			_drag_distance = 0.0
			mouse_default_cursor_shape = Control.CURSOR_MOVE
			accept_event()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _content == null:
		return

	if event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		var local_position: Vector2 = (
			get_global_transform_with_canvas().affine_inverse() * mouse_button.position
		)
		if (
			mouse_button.pressed
			and (mouse_button.button_index == MOUSE_BUTTON_WHEEL_UP
			or mouse_button.button_index == MOUSE_BUTTON_WHEEL_DOWN)
			and get_global_rect().has_point(mouse_button.position)
		):
			_kill_center_tween()
			_kill_pan_settle_tween()
			var factor := (
				ZOOM_STEP
				if mouse_button.button_index == MOUSE_BUTTON_WHEEL_UP
				else 1.0 / ZOOM_STEP
			)
			_zoom_at(local_position, factor)
			get_viewport().set_input_as_handled()
			return

		if _dragging and mouse_button.button_index == MOUSE_BUTTON_LEFT and not mouse_button.pressed:
			var was_click := _drag_distance <= CLICK_TOLERANCE
			_dragging = false
			_drag_distance = 0.0
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			_settle_pan()
			if was_click:
				background_clicked.emit()
			get_viewport().set_input_as_handled()
			return

	if _dragging and event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_drag_distance += motion.relative.length()
		_content.position += motion.relative
		_apply_pan_rubber()
		get_viewport().set_input_as_handled()


func _zoom_at(local_mouse: Vector2, factor: float) -> void:
	_kill_zoom_settle_tween()
	var old_zoom := _zoom
	var new_zoom := _elastic_zoom(old_zoom * factor)
	if not is_equal_approx(old_zoom, new_zoom):
		var content_point := (local_mouse - _content.position) / old_zoom
		_zoom = new_zoom
		_content.scale = Vector2.ONE * _zoom
		_content.position = local_mouse - content_point * _zoom
		_clamp_pan()
	if _zoom < MIN_ZOOM or _zoom > MAX_ZOOM:
		_schedule_zoom_settle()


## Mapeia o zoom pedido para a faixa com overshoot elástico.
func _elastic_zoom(requested: float) -> float:
	if requested > MAX_ZOOM:
		return MAX_ZOOM + _rubber(requested - MAX_ZOOM, MAX_ZOOM * ZOOM_OVERSHOOT_RATIO)
	if requested < MIN_ZOOM:
		return MIN_ZOOM - _rubber(MIN_ZOOM - requested, MIN_ZOOM * ZOOM_OVERSHOOT_RATIO)
	return requested


## Depois de um scroll além do limite, devolve o zoom ao valor real mantendo
## fixo o ponto que está no centro do viewport.
func _schedule_zoom_settle() -> void:
	_kill_zoom_settle_tween()
	if _zoom >= MIN_ZOOM and _zoom <= MAX_ZOOM:
		return
	var start_zoom := _zoom
	var end_zoom := clampf(start_zoom, MIN_ZOOM, MAX_ZOOM)
	var focus := _viewport_focus()
	var step := func(progress: float) -> void:
		_zoom = lerpf(start_zoom, end_zoom, progress)
		_content.scale = Vector2.ONE * _zoom
		_content.position = size * 0.5 - focus * _zoom
	_zoom_settle_tween = create_tween()
	_zoom_settle_tween.tween_interval(ZOOM_SETTLE_DELAY)
	_zoom_settle_tween.tween_method(step, 0.0, 1.0, ZOOM_SETTLE_DURATION) \
		.set_trans(Tween.TRANS_ELASTIC) \
		.set_ease(Tween.EASE_OUT)
	_zoom_settle_tween.tween_callback(func() -> void:
		_zoom_settle_tween = null
		_clamp_pan()
	)


func _snap_zoom_to_limits() -> void:
	_kill_zoom_settle_tween()
	if _content == null:
		return
	if _zoom >= MIN_ZOOM and _zoom <= MAX_ZOOM:
		return
	var focus := _viewport_focus()
	_zoom = clampf(_zoom, MIN_ZOOM, MAX_ZOOM)
	_content.scale = Vector2.ONE * _zoom
	_content.position = size * 0.5 - focus * _zoom


## Ponto do canvas que está no centro do viewport.
func _viewport_focus() -> Vector2:
	return (size * 0.5 - _content.position) / maxf(_zoom, 0.001)


func _apply_pan_rubber() -> void:
	var scaled := _content.size * _zoom
	var bounds_x := _axis_pan_bounds(size.x, scaled.x)
	var bounds_y := _axis_pan_bounds(size.y, scaled.y)
	_content.position.x = _rubber_axis(_content.position.x, bounds_x)
	_content.position.y = _rubber_axis(_content.position.y, bounds_y)


func _settle_pan() -> void:
	_kill_pan_settle_tween()
	if _content == null:
		return
	var scaled := _content.size * _zoom
	var bounds_x := _axis_pan_bounds(size.x, scaled.x)
	var bounds_y := _axis_pan_bounds(size.y, scaled.y)
	var target := Vector2(
		clampf(_content.position.x, bounds_x.x, bounds_x.y),
		clampf(_content.position.y, bounds_y.x, bounds_y.y)
	)
	if target.is_equal_approx(_content.position):
		return
	var start := _content.position
	var step := func(progress: float) -> void:
		_content.position = start.lerp(target, progress)
	_pan_settle_tween = create_tween()
	_pan_settle_tween.tween_method(step, 0.0, 1.0, PAN_SETTLE_DURATION) \
		.set_trans(Tween.TRANS_ELASTIC) \
		.set_ease(Tween.EASE_OUT)
	_pan_settle_tween.tween_callback(func() -> void:
		_pan_settle_tween = null
	)


func _clamp_pan() -> void:
	if _content == null:
		return
	var scaled := _content.size * _zoom
	var bounds_x := _axis_pan_bounds(size.x, scaled.x)
	var bounds_y := _axis_pan_bounds(size.y, scaled.y)
	_content.position.x = clampf(_content.position.x, bounds_x.x, bounds_x.y)
	_content.position.y = clampf(_content.position.y, bounds_y.x, bounds_y.y)


## Intervalo de posição que mantém ao menos PAN_VISIBLE px do conteúdo visível.
func _axis_pan_bounds(viewport_length: float, scaled_length: float) -> Vector2:
	var lo := PAN_VISIBLE - scaled_length
	var hi := viewport_length - PAN_VISIBLE
	if lo > hi:
		var centered := (viewport_length - scaled_length) * 0.5
		return Vector2(centered, centered)
	return Vector2(lo, hi)


func _rubber_axis(value: float, bounds: Vector2) -> float:
	if value < bounds.x:
		return bounds.x - _rubber(bounds.x - value, PAN_RUBBER_MAX)
	if value > bounds.y:
		return bounds.y + _rubber(value - bounds.y, PAN_RUBBER_MAX)
	return value


## Curva assintótica: acompanha o input perto de zero e satura em max_stretch.
func _rubber(delta: float, max_stretch: float) -> float:
	if delta <= 0.0 or max_stretch <= 0.0:
		return 0.0
	return max_stretch * delta / (delta + max_stretch)


func _kill_all_tweens() -> void:
	_kill_center_tween()
	_kill_pan_settle_tween()
	_kill_zoom_settle_tween()


func _kill_center_tween() -> void:
	if _center_tween != null and _center_tween.is_valid():
		_center_tween.kill()
	_center_tween = null


func _kill_pan_settle_tween() -> void:
	if _pan_settle_tween != null and _pan_settle_tween.is_valid():
		_pan_settle_tween.kill()
	_pan_settle_tween = null


func _kill_zoom_settle_tween() -> void:
	if _zoom_settle_tween != null and _zoom_settle_tween.is_valid():
		_zoom_settle_tween.kill()
	_zoom_settle_tween = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		cancel_drag()
