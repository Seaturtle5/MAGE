class_name GameBuilder
extends RefCounted
## Builds a game's content file (`content.mage`, see MageFile) from pack
## folders: reads and checks the packs as the game does, and packs their text
## and pictures when nothing is wrong. A game with errors is not built.
##
## The result is what a tool shows its user:
##   {"ok", "out", "errors": [{"path", "line", "message"}], "warnings": how many,
##    "packs": how many, "files": how many, "bytes": the file's size,
##    "game": the game's name, "id": the game pack's ID, "version": its version}

const PICTURES := ["png", "jpg", "jpeg", "webp"]


## How far a build on another thread has come, for whoever waits for it:
## now() is {"step": what it does, "pack": which pack or part, "done", "total"}.
class Progress:
	extends RefCounted
	var _lock := Mutex.new()
	var _db: ContentDB = null
	var _packing: Dictionary = {}

	func now() -> Dictionary:
		_lock.lock()
		var out: Dictionary = _packing.duplicate() if not _packing.is_empty() else _db.progress() if _db != null else {}
		_lock.unlock()
		if out.is_empty():
			out = {"step": "Finding packs", "pack": "", "done": 0, "total": 0}
		return out

	func _loading(db: ContentDB) -> void:
		_lock.lock()
		_db = db
		_lock.unlock()

	func _pack(name: String, done: int, total: int) -> void:
		_lock.lock()
		_packing = {"step": "Packing the game", "pack": name, "done": done, "total": total}
		_lock.unlock()


static func build(folders: Array, out_path: String, progress: Progress = null) -> Dictionary:
	var result := {"ok": false, "out": out_path, "errors": [], "warnings": 0, "packs": 0, "files": 0, "bytes": 0, "game": "", "id": "", "version": "", "built": ""}
	if folders.is_empty():
		result.errors.append({"path": "", "line": 0, "message": "No packs were named to build from."})
		return result
	var db := ContentDB.new()
	if progress != null:
		progress._loading(db)
	db.load_folders(folders)
	for d: Dictionary in db.diagnostics:
		if d.severity == "error":
			result.errors.append({"path": d.path, "line": d.line, "message": d.message})
	result.warnings = db.diagnostics.size() - result.errors.size()
	result.packs = db.packs.size()
	if db.packs.is_empty():
		result.errors.append({"path": "", "line": 0, "message": "No pack was found in %s." % ", ".join(folders)})
	if not result.errors.is_empty():
		return result
	var brand := db.branding()
	result.game = str(brand.get("title", ""))
	result.version = str(brand.get("version", ""))
	var writer := MageFile.Writer.new()
	# Written beside its place and moved there when whole, so a build that stops halfway leaves no half file.
	var part := out_path + ".part"
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	if not writer.start(part):
		result.errors.append({"path": out_path, "line": 0, "message": writer.error})
		return result
	# The start's part first: all text, then the pictures shown before the game is
	# played. A game in a browser fetches that part, and each other picture when
	# it is first shown.
	var ids: Array = []
	var texts: Array = []  # [path inside, file]
	var pictures: Array = []
	for p: Dictionary in db.packs:
		ids.append(p.id)
		for file: String in pack_files(str(p.path)):
			var entry := [str(p.id).path_join(file.trim_prefix(str(p.path)).trim_prefix("/")), file, ids.size() - 1]
			if file.get_extension().to_lower() in PICTURES:
				pictures.append(entry)
			else:
				texts.append(entry)
	var first := start_pictures(db)
	var early: Array = pictures.filter(func(entry: Array) -> bool: return entry[1] in first)
	var late: Array = pictures.filter(func(entry: Array) -> bool: return entry[1] not in first)
	var start := 0
	var parts := [texts, early, late]
	for part_index in parts.size():
		for entry: Array in parts[part_index]:
			if progress != null:
				var pack: Dictionary = db.packs[int(entry[2])]
				progress._pack(str(pack.def.fields["name"].value) if pack.def.fields.has("name") else str(pack.id), result.files, texts.size() + pictures.size())
			# Text shrinks to a quarter; pictures are packed already.
			writer.add(str(entry[0]), ContentFiles.bytes(str(entry[1])), part_index == 0)
			result.files += 1
		if part_index == 1:
			start = writer.position()
	# The game pack is the one with a title; a game without one goes by its last pack.
	result.id = str(brand.get("pack", ids[-1]))
	var info := {"engine": MageFile.engine(), "checked": true, "asked": db.asked.keys(), "packs": ids,
		"game": {"id": result.id, "name": result.game, "version": result.version}, "start": start, "built": stamp()}
	result.built = str(info.built)
	if not writer.finish(info):
		DirAccess.remove_absolute(part)
		result.errors.append({"path": out_path, "line": 0, "message": writer.error})
		return result
	if FileAccess.file_exists(out_path):
		DirAccess.remove_absolute(out_path)
	if DirAccess.rename_absolute(part, out_path) != OK:
		result.errors.append({"path": out_path, "line": 0, "message": "The content file could not be put in its place: %s" % out_path})
		return result
	result.bytes = writer.size
	result.ok = true
	return result


## When a build is made, as the content file keeps it and the game shows it:
## "2026-12-15 14:32 UTC". It tells two builds of one version apart.
static func stamp() -> String:
	return Time.get_datetime_string_from_system(true, true).left(16) + " UTC"


## The picture files a game shows before it is played: the game pack's loading
## pictures, icon, background, logo and menu icons.
static func start_pictures(db: ContentDB) -> Array:
	var out: Array = []
	var brand := db.branding()
	var ids: Array = [brand.get("icon", ""), brand.get("background", ""), brand.get("logo", "")]
	ids.append_array(Array(brand.get("menu icons", [])))
	for id: Variant in ids:
		var file := db.image_file(str(id))
		if file != "" and file not in out:
			out.append(file)
	for p: Dictionary in db.packs:
		if not p.def.fields.has("loading"):
			continue
		for id: String in str(p.def.fields["loading"].value).split(",", false):
			for ext: String in PICTURES:
				var file := str(p.path).path_join("images/%s.%s" % [id.strip_edges(), ext])
				if ContentFiles.file_exists(file) and file not in out:
					out.append(file)
	return out


## The files of a pack the game reads: its .fsc files, and the pictures in `images`.
static func pack_files(pack_path: String) -> Array:
	var out: Array = []
	_fsc_files(pack_path, out)
	var images := pack_path.path_join("images")
	for f: String in ContentFiles.files_in(images):
		if f.get_extension().to_lower() in PICTURES:
			out.append(images.path_join(f))
	out.sort()
	return out


static func _fsc_files(path: String, out: Array) -> void:
	for f: String in ContentFiles.files_in(path):
		if f.ends_with(".fsc"):
			out.append(path.path_join(f))
	for sub: String in ContentFiles.dirs_in(path):
		if not sub.begins_with("."):
			_fsc_files(path.path_join(sub), out)


## The result as lines for a terminal.
static func summary(result: Dictionary) -> String:
	var lines: PackedStringArray = []
	for e: Dictionary in result.errors:
		lines.append("%s:%d  %s" % [e.path, e.line, e.message] if str(e.path) != "" else str(e.message))
	if result.ok:
		lines.append("Built %s: %d packs, %d files, %.1f MB." % [result.out, result.packs, result.files, result.bytes / 1048576.0])
		if str(result.get("built", "")) != "":
			lines.append("Build: %s." % result.built)
	else:
		lines.append("Not built: %d problem%s." % [result.errors.size(), "" if result.errors.size() == 1 else "s"])
	return "\n".join(lines)
