extends Button
class_name TowerHotbarButton

## Botão da hotbar: frame de contorno quadrado com uma miniatura 3D da torre.
## Enquanto a torre está selecionada, a miniatura gira continuamente no próprio
## eixo (inspeção); ao ser desmarcada, desacelera e volta à posição padrão.
##
## O preview é a peça real do jogo (TowerPiece) dentro de um SubViewport com
## world próprio, congelada e sem colisão. Ele só renderiza por frame durante o
## giro; parado usa UPDATE_ONCE para não custar draw calls.

const PREVIEW_RESOLUTION := Vector2i(192, 192)

@export var spin_speed_degrees := 120.0
## Tempo (s) para atingir a velocidade máxima e para parar ao desmarcar.
@export_range(0.01, 1.0, 0.01) var spin_smoothing := 0.18
## Duração máxima do retorno à posição padrão (frente para a câmera).
@export_range(0.0, 1.0, 0.01) var return_duration := 0.35
## Folga ao redor da torre no enquadramento da câmera.
@export_range(1.0, 2.0, 0.05) var camera_padding := 1.18
## Direção de onde a câmera da miniatura olha (3/4 parecido com o jogo).
@export var camera_direction := Vector3(1.0, 0.85, 1.0)

## Índice da torre em BuildController.tower_types.
var index := -1
var tower: TowerData

var _affordable := true
var _spin_pivot: Node3D
var _preview_piece: TowerPiece
var _spinning := false
## Velocidade angular atual em graus/s (suavizada no _process).
var _spin_velocity := 0.0
var _return_tween: Tween
var _render_token := 0

@onready var _preview: TextureRect = $Preview
@onready var _viewport: SubViewport = $Preview/SubViewport
@onready var _camera: Camera3D = $Preview/SubViewport/PreviewCamera
@onready var _key_light: DirectionalLight3D = $Preview/SubViewport/KeyLight
@onready var _fill_light: DirectionalLight3D = $Preview/SubViewport/FillLight
@onready var _number_badge: Label = $NumberBadge
@onready var _cost_badge: Label = $CostBadge


func _ready() -> void:
	_viewport.size = PREVIEW_RESOLUTION
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_preview.texture = _viewport.get_texture()
	_key_light.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	_fill_light.rotation_degrees = Vector3(-18.0, 148.0, 0.0)
	set_process(false)


func setup(tower_index: int, tower_def: TowerData) -> void:
	index = tower_index
	tower = tower_def
	if not is_node_ready():
		await ready

	_number_badge.text = str(index + 1)
	_cost_badge.text = str(tower.cost) if tower != null else ""
	if tower != null:
		tooltip_text = "%s — %d créditos\n%s" % [
			tower.display_name, tower.cost, tower.description
		]

	_build_preview()
	_apply_frame_tint()


## Esmaece a miniatura quando a torre não está acessível com os créditos atuais.
func set_affordable(value: bool) -> void:
	if _affordable == value:
		return
	_affordable = value
	modulate = Color.WHITE if value else Color(0.48, 0.52, 0.6, 0.85)


## Inspeção: gira a miniatura continuamente enquanto a torre está selecionada.
func play_inspect() -> void:
	if not is_inside_tree() or _spin_pivot == null:
		return
	_cancel_return()
	_spinning = true
	_render_token += 1
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	set_process(true)


## Desmarcada: desacelera e retorna à posição padrão (frente para a câmera).
func stop_inspect() -> void:
	_spinning = false


func _process(delta: float) -> void:
	if _spin_pivot == null:
		set_process(false)
		return

	var speed := maxf(spin_speed_degrees, 1.0)
	var ramp := speed / maxf(spin_smoothing, 0.01)
	var target := speed if _spinning else 0.0
	_spin_velocity = move_toward(_spin_velocity, target, ramp * delta)

	if absf(_spin_velocity) > 0.001:
		_spin_pivot.rotation.y = wrapf(
			_spin_pivot.rotation.y + deg_to_rad(_spin_velocity) * delta,
			-PI,
			PI
		)
	elif not _spinning and _return_tween == null:
		# Parou de girar: volta ao ângulo padrão e congela o preview.
		_start_return()


## Volta ao ângulo 0 (o mesmo visual de 2π) pelo caminho mais curto.
func _start_return() -> void:
	if _spin_pivot == null:
		set_process(false)
		return

	var angle := _spin_pivot.rotation.y
	if absf(angle) < 0.0001:
		_finish_return()
		return

	set_process(false)
	var duration := clampf(
		return_duration * absf(angle) / PI,
		minf(0.12, return_duration),
		return_duration
	)
	_return_tween = create_tween()
	_return_tween.tween_property(
		_spin_pivot,
		"rotation:y",
		0.0,
		maxf(duration, 0.01)
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_return_tween.finished.connect(_finish_return)


func _finish_return() -> void:
	_return_tween = null
	if _spinning or _spin_pivot == null:
		return
	_spin_pivot.rotation.y = 0.0
	set_process(false)
	_request_render(1)


func _cancel_return() -> void:
	if _return_tween == null:
		return
	if _return_tween.is_valid():
		_return_tween.kill()
	_return_tween = null


func _build_preview() -> void:
	_cancel_return()
	_spin_velocity = 0.0
	_spin_pivot = null
	if _preview_piece != null:
		_preview_piece.queue_free()
		_preview_piece = null
	if tower == null:
		return

	var piece := TowerPiece.new()
	piece.name = "TowerPreview"
	_viewport.add_child(piece)
	_preview_piece = piece
	piece.setup(tower)
	# O offset de mira também define a frente do visual: a pupila do Olho Laser
	# aponta para -Z local, então girar a peça por ele deixa a miniatura de frente
	# para a câmera, alinhada ao cano das torres procedurais.
	piece.rotation.y = deg_to_rad(tower.aim_yaw_offset_degrees)
	# Preview é só visual: sem física, sem combate e sem colisão.
	piece.freeze = true
	piece.collision_layer = 0
	piece.collision_mask = 0
	piece.set_process(false)

	# O giro acontece só no visual (SquashPivot). Girar o RigidBody3D ou o pai
	# dele faz o physics server sincronizar/desfazer a rotação local da peça, e a
	# miniatura "perdia" parte do ângulo ao voltar para a posição padrão.
	_spin_pivot = piece.get_node_or_null("SquashPivot") as Node3D
	if _spin_pivot == null:
		return

	_frame_camera()
	_request_render()


## Enquadra a câmera ortográfica pela caixa dos meshes da torre, então as três
## torres procedurais e o Olho Laser (GLB) ficam compostos do mesmo jeito.
func _frame_camera() -> void:
	var bounds := _compute_bounds()
	if bounds.size.is_zero_approx():
		return

	var center := bounds.get_center()
	var direction := camera_direction.normalized()
	if direction.is_zero_approx():
		direction = Vector3(1.0, 0.85, 1.0).normalized()

	var distance := bounds.size.length() + 1.5
	_camera.global_position = center + direction * distance
	_camera.look_at(center, Vector3.UP)
	_camera.near = 0.05
	_camera.far = distance + bounds.size.length() * 2.0

	var camera_basis := _camera.global_transform.basis
	var half_width := 0.0
	var half_height := 0.0
	for i in 8:
		var offset := bounds.get_endpoint(i) - center
		half_width = maxf(half_width, absf(offset.dot(camera_basis.x)))
		half_height = maxf(half_height, absf(offset.dot(camera_basis.y)))

	var aspect := float(PREVIEW_RESOLUTION.x) / float(PREVIEW_RESOLUTION.y)
	var needed := maxf(half_height * 2.0, half_width * 2.0 / aspect)
	_camera.size = maxf(needed * camera_padding, 0.5)


func _compute_bounds() -> AABB:
	var bounds := AABB()
	var has_bounds := false
	for node in _spin_pivot.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var box := mesh_instance.global_transform * mesh_instance.get_aabb()
		if has_bounds:
			bounds = bounds.merge(box)
		else:
			bounds = box
			has_bounds = true
	return bounds


## Pede alguns frames de render e volta para UPDATE_ONCE (parado não renderiza).
func _request_render(hold_frames := 2) -> void:
	if not is_inside_tree():
		return
	_render_token += 1
	var token := _render_token
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in hold_frames:
		await get_tree().process_frame
	if not is_instance_valid(_viewport) or token != _render_token:
		return
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## O frame selecionado usa a cor da própria torre; hover ganha um leve tom.
func _apply_frame_tint() -> void:
	if tower == null:
		return

	var pressed := get_theme_stylebox("pressed")
	if pressed != null:
		var pressed_style := pressed.duplicate() as StyleBoxFlat
		if pressed_style != null:
			var fill := tower.color
			fill.a = 0.16
			pressed_style.bg_color = fill
			pressed_style.border_color = tower.color.lerp(Color.WHITE, 0.35)
			add_theme_stylebox_override("pressed", pressed_style)

	var hover := get_theme_stylebox("hover")
	if hover != null:
		var hover_style := hover.duplicate() as StyleBoxFlat
		if hover_style != null:
			var hover_fill := tower.color
			hover_fill.a = 0.1
			hover_style.bg_color = hover_fill
			var hover_border := tower.color.lerp(Color.WHITE, 0.35)
			hover_border.a = 0.75
			hover_style.border_color = hover_border
			add_theme_stylebox_override("hover", hover_style)
