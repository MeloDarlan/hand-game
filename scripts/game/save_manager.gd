class_name SaveManagerService
extends Node

## Autoload de persistência. JSON, um slot e checkpoint no início da onda.

const SAVE_PATH := "user://run_save.json"
const BACKUP_PATH := "user://run_save.bak"
const CURRENT_VERSION := 2


func has_run() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_run(run_data: Dictionary) -> bool:
	var payload := {
		"version": CURRENT_VERSION,
		"run": run_data,
	}
	var text := JSON.stringify(payload, "\t")
	if FileAccess.file_exists(SAVE_PATH):
		_copy_file(SAVE_PATH, BACKUP_PATH)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: não foi possível abrir %s." % SAVE_PATH)
		return false
	file.store_string(text)
	file.close()
	return true


func load_run() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("SaveManager: não foi possível ler %s." % SAVE_PATH)
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("SaveManager: save inválido; tentando backup.")
		return _load_backup()
	var payload: Dictionary = parsed
	payload = _migrate(payload)
	var run = payload.get("run", {})
	if not (run is Dictionary):
		return {}
	return run


func delete_run() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	if FileAccess.file_exists(BACKUP_PATH):
		DirAccess.remove_absolute(BACKUP_PATH)


func _load_backup() -> Dictionary:
	if not FileAccess.file_exists(BACKUP_PATH):
		return {}
	var file := FileAccess.open(BACKUP_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return {}
	var payload := _migrate(parsed)
	var run = payload.get("run", {})
	return run if run is Dictionary else {}


func _migrate(payload: Dictionary) -> Dictionary:
	var version := int(payload.get("version", 0))
	if version < 2:
		var run_value = payload.get("run", {})
		if run_value is Dictionary:
			var run: Dictionary = run_value
			if not run.has("towers"):
				var cell = run.get("tower_cell")
				if cell is Array and cell.size() >= 2:
					run["towers"] = [{"id": "core", "cell": cell}]
				else:
					run["towers"] = []
			run.erase("tower_cell")
			payload["run"] = run
		payload["version"] = 2
	# Versões futuras entram aqui, uma etapa por vez.
	return payload


func _copy_file(from: String, to: String) -> void:
	var source := FileAccess.open(from, FileAccess.READ)
	if source == null:
		return
	var data := source.get_buffer(source.get_length())
	source.close()
	var target := FileAccess.open(to, FileAccess.WRITE)
	if target == null:
		return
	target.store_buffer(data)
	target.close()
