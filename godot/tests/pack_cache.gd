# Run in a disposable user directory with godot --headless -s tests/pack_cache.gd
extends SceneTree

const Cache = preload("res://scripts/pack_cache.gd")

func _initialize() -> void:
	var folder := "user://cache-test/"
	DirAccess.make_dir_recursive_absolute(folder)
	var cache := Cache.new()
	var path := folder + "pack-test-0123456789ab.pck"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("old")
	file.close()
	var old := FileAccess.get_sha256(path)
	var pack := {"name": path.get_file(), "size": 10, "sha256": "new export".sha256_text(), "legacy": [old]}
	assert(cache.matches(path, pack))
	cache.save()
	var next := Cache.new()
	var changed := pack.duplicate()
	changed.legacy = []
	changed.sha256 = "another export".sha256_text()
	assert(next.matches(path, changed))
	assert(Cache.partial(pack) != Cache.partial(changed))
	changed.name = "pack-test-111111111111.pck"
	assert(not next.matches(path, changed))
	assert(not next.matches(folder + changed.name, changed))
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("bad export")
	file.close()
	assert(not next.matches(path, pack))
	DirAccess.remove_absolute(path)
	print("Pack cache OK")
	quit()
