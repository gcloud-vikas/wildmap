# Exactly two save files:
#   save_main.json   - overwritten on every save
#   save_backup.json - the previous main save
# Loading uses the main save, or the backup if the main one is damaged.
extends Node

const MAIN_PATH := "user://save_main.json"
const BACKUP_PATH := "user://save_backup.json"
const VERSION := 1
const SLOTS := 3

# Players on this device: each has its own main + backup save.
# Player 1 uses the original file names, so old saves just work.
var slot := 1


func _ready() -> void:
	if FileAccess.file_exists("user://last_player.txt"):
		slot = clampi(int(FileAccess.get_file_as_string("user://last_player.txt")), 1, SLOTS)


func set_slot(n: int) -> void:
	slot = clampi(n, 1, SLOTS)
	var f := FileAccess.open("user://last_player.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(str(slot))


func main_path(n := -1) -> String:
	n = slot if n < 0 else n
	return MAIN_PATH if n == 1 else "user://save_p%d_main.json" % n


func backup_path(n := -1) -> String:
	n = slot if n < 0 else n
	return BACKUP_PATH if n == 1 else "user://save_p%d_backup.json" % n


func delete_slot(n: int) -> void:
	DirAccess.remove_absolute(main_path(n))
	DirAccess.remove_absolute(backup_path(n))


func save_game(data: Dictionary) -> bool:
	data["version"] = VERSION
	data["saved_at"] = Time.get_unix_time_from_system()
	var text := JSON.stringify(data)
	# Keep the current main save as the backup, but only if it is valid.
	var current = _read(main_path())
	if current != null:
		if not _write(backup_path(), JSON.stringify(current)):
			push_warning("Backup save failed")
	return _write(main_path(), text)


func load_game():
	var d = _read(main_path())
	if d == null:
		d = _read(backup_path())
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
