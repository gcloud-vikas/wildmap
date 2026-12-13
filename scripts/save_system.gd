# Exactly two save files:
#   save_main.json   - overwritten on every save
#   save_backup.json - the previous main save
# Loading uses the main save, or the backup if the main one is damaged.
extends Node

const MAIN_PATH := "user://save_main.json"
const BACKUP_PATH := "user://save_backup.json"
const VERSION := 1


func save_game(data: Dictionary) -> bool:
	data["version"] = VERSION
	data["saved_at"] = Time.get_unix_time_from_system()
	var text := JSON.stringify(data)
	# Keep the current main save as the backup, but only if it is valid.
	var current = _read(MAIN_PATH)
	if current != null:
		if not _write(BACKUP_PATH, JSON.stringify(current)):
			push_warning("Backup save failed")
	return _write(MAIN_PATH, text)


func load_game():
	var d = _read(MAIN_PATH)
	if d == null:
		d = _read(BACKUP_PATH)
	return d


func read_slot(path: String):
	return _read(path)


func slot_info(path: String):
	return _read(path)


func has_save() -> bool:
	return load_game() != null


func _write(path: String, text: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	return true


func _read(path: String):
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	var d = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or not d.has("version"):
		return null
	return d
