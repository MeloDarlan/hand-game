class_name RunState
extends Node

## Fonte única de verdade da run. Não conhece HUD, ondas ou árvore.

signal credits_changed(value: int)
signal lives_changed(value: int, max_value: int)
signal state_changed(state: State)
signal wave_changed(wave_number: int)

enum State { BUILD, WAVE, GAME_OVER }

const STARTING_CREDITS := 0
const STARTING_LIVES := 10

var credits := STARTING_CREDITS
var lives := STARTING_LIVES
var max_lives := STARTING_LIVES
var wave_index := 0
var highest_wave := 0
var total_kills := 0
var total_credits_earned := 0
var state: State = State.BUILD


func reset_new_run() -> void:
	credits = STARTING_CREDITS
	max_lives = STARTING_LIVES
	lives = STARTING_LIVES
	wave_index = 0
	highest_wave = 0
	total_kills = 0
	total_credits_earned = 0
	state = State.BUILD
	_emit_all()


func add_credits(amount: int) -> void:
	if amount <= 0:
		return
	credits += amount
	total_credits_earned += amount
	credits_changed.emit(credits)


func set_credits(value: int) -> void:
	credits = maxi(value, 0)
	credits_changed.emit(credits)


func spend(cost: int) -> bool:
	if cost < 0 or credits < cost:
		return false
	credits -= cost
	credits_changed.emit(credits)
	return true


func set_lives(value: int) -> void:
	lives = clampi(value, 0, max_lives)
	lives_changed.emit(lives, max_lives)


func set_max_lives(value: int, heal_delta := true) -> void:
	var previous := max_lives
	max_lives = maxi(value, 1)
	if heal_delta and max_lives > previous:
		lives = mini(lives + (max_lives - previous), max_lives)
	lives = clampi(lives, 0, max_lives)
	lives_changed.emit(lives, max_lives)


func set_wave_index(value: int, record_highest := true) -> void:
	wave_index = maxi(value, 0)
	if record_highest:
		highest_wave = maxi(highest_wave, wave_index + 1)
	wave_changed.emit(wave_index + 1)


func set_state(value: State) -> void:
	if state == value:
		return
	state = value
	state_changed.emit(state)


func _emit_all() -> void:
	credits_changed.emit(credits)
	lives_changed.emit(lives, max_lives)
	wave_changed.emit(wave_index + 1)
	state_changed.emit(state)


func to_save() -> Dictionary:
	return {
		"credits": credits,
		"lives": lives,
		"max_lives": max_lives,
		"wave_index": wave_index,
		"highest_wave": highest_wave,
		"total_kills": total_kills,
		"total_credits_earned": total_credits_earned,
		"state": int(state),
	}


func from_save(data: Dictionary) -> void:
	credits = int(data.get("credits", STARTING_CREDITS))
	max_lives = maxi(int(data.get("max_lives", STARTING_LIVES)), 1)
	lives = clampi(int(data.get("lives", max_lives)), 0, max_lives)
	if lives <= 0:
		lives = max_lives
	wave_index = maxi(int(data.get("wave_index", 0)), 0)
	highest_wave = maxi(int(data.get("highest_wave", wave_index + 1)), wave_index + 1)
	total_kills = maxi(int(data.get("total_kills", 0)), 0)
	total_credits_earned = maxi(int(data.get("total_credits_earned", 0)), 0)
	# Uma run carregada sempre retoma em BUILD; WAVE nunca é salva no meio.
	state = State.BUILD
	_emit_all()
