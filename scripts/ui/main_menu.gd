extends Control

## Menu inicial. O layout vive na cena/tema; aqui ficam foco, animação e navegação.

const GAME_SCENE := "res://scenes/main.tscn"
const INTRO_DURATION := 0.35
const INTRO_SCALE := 0.985
const HOVER_DURATION := 0.12
const HOVER_SCALE := 1.03
const NARROW_WIDTH := 1040.0
const NARROW_TITLE_SIZE := 52

@onready var _play_button: Button = %PlayButton
@onready var _quit_button: Button = %QuitButton
@onready var _hero: Control = %HeroColumn
@onready var _shortcuts: Control = %ShortcutsCard
@onready var _title: Label = %Title

var _button_tweens: Dictionary = {}


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play_button.pressed.connect(_on_play_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_setup_hover(_play_button)
	_setup_hover(_quit_button)
	resized.connect(_update_responsive)
	_update_responsive()
	_play_button.grab_focus()
	# Espera o primeiro layout dos containers para animar a partir do tamanho real.
	await get_tree().process_frame
	_play_intro()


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


func _setup_hover(button: Button) -> void:
	button.mouse_entered.connect(_set_hovered.bind(button, true))
	button.mouse_exited.connect(_set_hovered.bind(button, false))
	button.resized.connect(_recenter_pivot.bind(button))
	_recenter_pivot(button)


func _recenter_pivot(button: Button) -> void:
	button.pivot_offset = button.size * 0.5


func _set_hovered(button: Button, hovered: bool) -> void:
	var previous: Tween = _button_tweens.get(button)
	if previous != null and previous.is_valid():
		previous.kill()

	var target := Vector2.ONE * (HOVER_SCALE if hovered else 1.0)
	var tween := create_tween()
	tween.tween_property(button, "scale", target, HOVER_DURATION) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_button_tweens[button] = tween


func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_quit_pressed() -> void:
	get_tree().quit()
