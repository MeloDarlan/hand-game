class_name TowerThumbnailCache
extends Node

## Renderiza a miniatura 3D de cada torre uma única vez e mantém em cache.
## As imagens são geradas fora do HUD, então continuam válidas quando a hotbar
## é reconstruída ou o HUD é ocultado pela árvore. Também mantém um SubViewport
## ao vivo reutilizável para o giro de inspeção no hover da hotbar.

const THUMBNAIL_SIZE := Vector2i(128, 128)
const CAMERA_POSITION := Vector3(1.45, 1.2, 2.1)
const CAMERA_TARGET := Vector3(0.0, 0.55, 0.0)
const CAMERA_ORTHO_SIZE := 1.55
const INSPECT_TURN_SECONDS := 2.0

var _cache: Dictionary[StringName, Texture2D] = {}
var _pending: Dictionary[StringName, Array] = {}

var _inspect_viewport: SubViewport
var _inspect_pivot: Node3D
var _inspect_id: StringName = &""
var _inspect_spinning := false


## Entrega a miniatura quando estiver pronta. O callback só é chamado uma vez.
func request(data: TowerData, callback: Callable) -> void:
	if data == null or data.id == &"" or not callback.is_valid():
		return

	var id := data.id
	if _cache.has(id):
		callback.call(_cache[id])
		return

	if _pending.has(id):
		_pending[id].append(callback)
		return

	_pending[id] = [callback]
	_render(id, data)


## Cria/reaproveita o viewport 3D ao vivo e inicia o giro contínuo de inspeção.
## O mesmo palco/câmera do thumbnail estático mantém o frame 0° idêntico.
func start_inspect(data: TowerData) -> Texture2D:
	if data == null or data.id == &"":
		return null

	if _inspect_viewport == null:
		_create_inspect_viewport()
	if _inspect_pivot == null:
		return null

	if _inspect_id != data.id:
		_set_inspect_tower(data)
		_inspect_id = data.id

	_inspect_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_inspect_pivot.rotation.y = 0.0
	_inspect_spinning = true
	return _inspect_viewport.get_texture()


## Para o giro e deixa o último frame na pose original. O HUD troca para a
## textura estática imediatamente depois.
func stop_inspect() -> void:
	_inspect_spinning = false

	if is_instance_valid(_inspect_pivot):
		_inspect_pivot.rotation.y = 0.0
	if _inspect_viewport != null:
		_inspect_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Giro contínuo enquanto o hover estiver ativo. Feito no _process em vez de
## tween para não depender do loop do tween nem parar após uma volta.
func _process(delta: float) -> void:
	if not _inspect_spinning or not is_instance_valid(_inspect_pivot):
		return
	_inspect_pivot.rotation.y = wrapf(
		_inspect_pivot.rotation.y + TAU * delta / INSPECT_TURN_SECONDS,
		0.0,
		TAU
	)


func _create_inspect_viewport() -> void:
	_inspect_viewport = SubViewport.new()
	_inspect_viewport.name = "TowerInspectViewport"
	_inspect_viewport.size = THUMBNAIL_SIZE
	_inspect_viewport.transparent_bg = true
	_inspect_viewport.own_world_3d = true
	_inspect_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_inspect_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	add_child(_inspect_viewport)

	_build_stage(_inspect_viewport)

	_inspect_pivot = Node3D.new()
	_inspect_pivot.name = "InspectPivot"
	_inspect_viewport.add_child(_inspect_pivot)


func _set_inspect_tower(data: TowerData) -> void:
	for child in _inspect_pivot.get_children():
		_inspect_pivot.remove_child(child)
		child.queue_free()

	var piece := TowerPiece.new()
	piece.setup(data, null)
	piece.freeze = true
	_inspect_pivot.add_child(piece)
	_face_preview_front(piece, data)


## A miniatura mostra a frente do modelo voltada para a câmera (que fica no
## eixo +Z). Modelos GLB declaram a frente em `aim_yaw_offset_degrees` — a
## pupila do Olho Laser aponta para -Z local, então gira 180°. Torres
## procedurais têm offset 0 e já nascem com o cano para +Z.
func _face_preview_front(piece: Node3D, data: TowerData) -> void:
	piece.rotation.y = deg_to_rad(data.aim_yaw_offset_degrees)


func _render(id: StringName, data: TowerData) -> void:
	var viewport := SubViewport.new()
	viewport.size = THUMBNAIL_SIZE
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS

	var camera := _build_stage(viewport)

	var piece := TowerPiece.new()
	piece.setup(data, null)
	piece.freeze = true
	viewport.add_child(piece)
	_face_preview_front(piece, data)

	var host := get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child.call_deferred(viewport)
	await viewport.tree_entered
	camera.make_current()

	var image: Image = await _capture(viewport)
	viewport.queue_free()

	if image == null or image.is_empty():
		_finish(id, null)
		return

	var texture := ImageTexture.create_from_image(image)
	_cache[id] = texture
	_finish(id, texture)


func _build_stage(viewport: SubViewport) -> Camera3D:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.68, 0.85)
	environment.ambient_light_energy = 0.55

	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	key_light.light_color = Color(1.0, 0.96, 0.88)
	key_light.light_energy = 1.45
	key_light.shadow_enabled = false
	viewport.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-18.0, 145.0, 0.0)
	rim_light.light_color = Color(0.62, 0.78, 1.0)
	rim_light.light_energy = 0.75
	rim_light.shadow_enabled = false
	viewport.add_child(rim_light)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CAMERA_ORTHO_SIZE
	camera.position = CAMERA_POSITION
	camera.look_at_from_position(CAMERA_POSITION, CAMERA_TARGET, Vector3.UP)
	viewport.add_child(camera)
	camera.current = true
	return camera


func _capture(viewport: SubViewport) -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty():
		await RenderingServer.frame_post_draw
		image = viewport.get_texture().get_image()
	return image


func _finish(id: StringName, texture: Texture2D) -> void:
	var callbacks: Array = _pending.get(id, [])
	_pending.erase(id)
	for callback in callbacks:
		var callable := callback as Callable
		if callable.is_valid():
			callable.call(texture)
