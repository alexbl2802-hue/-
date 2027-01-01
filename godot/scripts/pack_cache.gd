extends RefCounted

# Имя содержит отпечаток исходников. Байты PCK могут меняться при экспорте
# тех же исходников из-за project.binary и автозагружаемых скриптов.
const INDEX := "user://verified_packs.cfg"
var _index := ConfigFile.new()
var _dirty := false

func _init() -> void:
	if FileAccess.file_exists(INDEX) and _index.load(INDEX) != OK:
		_index.clear()

func save() -> void:
	if _dirty and _index.save(INDEX) == OK:
		_dirty = false

func remember(path: String, checksum: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return
	_index.set_value("verified", path.get_file(), [f.get_length(), FileAccess.get_modified_time(path), checksum, path])
	_dirty = true

func matches(path: String, pack: Dictionary) -> bool:
	if not FileAccess.file_exists(path) or path.get_file() != pack.name:
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return false
	var size := f.get_length()
	var stamp := FileAccess.get_modified_time(path)
	var saved = _index.get_value("verified", pack.name, [])
	if saved is Array and saved.size() == 4 and saved[0] == size and saved[3] == path:
		if stamp > 0 and saved[1] == stamp:
			return true
		if FileAccess.get_sha256(path) == saved[2]:
			remember(path, saved[2])
			return true
	var checksum := FileAccess.get_sha256(path)
	if checksum.is_empty():
		return false
	if (size == int(pack.size) and checksum == pack.sha256) or checksum in pack.legacy:
		remember(path, checksum)
		return true
	return false

# Незавершённый файл принадлежит конкретной сборке PCK, не группе моделей.
static func partial(pack: Dictionary) -> String:
	return pack.name + "." + pack.sha256 + ".part"
