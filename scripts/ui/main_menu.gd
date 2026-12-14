extends Control

## Menu inicial. O layout vive na cena/tema; aqui ficam foco, animação e navegação.

const GAME_SCENE := "res://scenes/main.tscn"
const INTRO_DURATION := 0.35
const INTRO_SCALE := 0.985
const NARROW_WIDTH := 1040.0
const NARROW_TITLE_SIZE := 52

@onready var _play_button: Button = %PlayButton
@onready var _new_game_button: Button = %NewGameButton
@onready var _quit_button: Button = %QuitButton
@onready var _hero: Control = %HeroColumn
@onready var _shortcuts: Control = %ShortcutsCard
@onready var _title: Label = %Title


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play_button.pressed.connect(_on_play_pressed)
	_new_game_button.pressed.connect(_on_new_game_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_refresh_save_state()
	resized.connect(_update_responsive)
	_update_responsive()
	_play_button.grab_focus()
	await get_tree().process_frame
	_play_intro()


func _refresh_save_state() -> void:
	var has_save := SaveManager.has_run()
	_play_button.text = "CONTINUAR" if has_save else "JOGAR"
	_new_game_button.visible = has_save


func _update_responsive() -> void:
	var width := size.x
	if width <= 0.0:
		width = get_viewport_rect().size.x
	var narrow := width < NARROW_WIDTH
	_shortcuts.visible = not narrow
	if narrow:
		_title.add_theme_font_size_override("font_size", NARROW_TITLE_SIZE)
	else:
		_title.remove_theme_font_size_override("font_size")


func _play_intro() -> void:
	_intro(_hero, 0.0)
	_intro(_shortcuts, 0.1)


func _intro(control: Control, delay: float) -> void:
	control.pivot_offset = control.size * 0.5
	control.modulate.a = 0.0
	control.scale = Vector2.ONE * INTRO_SCALE

	var tween := create_tween().set_parallel(true)
	tween.tween_property(control, "modulate:a", 1.0, INTRO_DURATION).set_delay(delay)
	tween.tween_property(control, "scale", Vector2.ONE, INTRO_DURATION) \
		.set_delay(delay) \
		.set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_OUT)


func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_new_game_pressed() -> void:
	SaveManager.delete_run()
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_quit_pressed() -> void:
	get_tree().quit()
