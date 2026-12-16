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


var diag = null


func save_game(data: Dictionary) -> bool:
	if diag != null:
		diag.log_event("save")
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


# Write to a temporary file first, check it, then swap it in: if the phone
# dies half-way through a save, the old file is still whole.
func _write(path: String, text: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(tmp).length() != text.length():
		DirAccess.remove_absolute(tmp)
		return false
	DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path) == OK


# ---------------------------------------------------------------- moving a game to another phone
# A backup code: the main save, compressed and written as text. Copy it (it
# goes to the clipboard), send it to yourself, paste it on the other phone.
const CODE_HEAD := "WILDMAP1:"


func backup_code() -> String:
	var d = load_game()
	if d == null:
		return ""
	var raw := JSON.stringify(d).to_utf8_buffer()
	var comp := raw.compress(FileAccess.COMPRESSION_ZSTD)
	return CODE_HEAD + str(raw.size()) + ":" + Marshalls.raw_to_base64(comp)


# Returns "" on success, or what went wrong.
func restore_code(code: String) -> String:
	code = code.strip_edges().replace("\n", "").replace(" ", "")
	if not code.begins_with(CODE_HEAD):
		return "That isn't a Wildmap backup code."
	var rest := code.substr(CODE_HEAD.length())
	var colon := rest.find(":")
	if colon < 1:
		return "The code is cut short. Copy all of it."
	var size := int(rest.substr(0, colon))
	var comp := Marshalls.base64_to_raw(rest.substr(colon + 1))
	if comp.is_empty() or size <= 0 or size > 20000000:
		return "The code is cut short. Copy all of it."
	var raw := comp.decompress(size, FileAccess.COMPRESSION_ZSTD)
	var d = JSON.parse_string(raw.get_string_from_utf8())
	if typeof(d) != TYPE_DICTIONARY or not d.has("version"):
		return "The code is damaged. Copy it again."
	# The game you have now becomes the backup save, so nothing is lost.
	var current = _read(main_path())
	if current != null:
		_write(backup_path(), JSON.stringify(current))
	return "" if _write(main_path(), JSON.stringify(d)) else "Couldn't write the save."


func _read(path: String):
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	var d = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or not d.has("version"):
		return null
	return d
