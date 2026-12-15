class_name ContentFiles
extends RefCounted
## Where pack files are read from: folders on the disk, or a built game's
## content file (MageFile). A path that starts with "mage://" is inside the
## content file in use; every other path is a file on the disk.
##
## The engine reads pack text and pictures only through here, so a pack plays
## the same from a folder and from a built game.

const ROOT := "mage://"

static var _built: MageFile = null


## Takes a content file into use: its packs are then found under "mage://".
## Returns why it could not be, or nothing.
static func use(file_path: String) -> String:
	var opened := MageFile.open(file_path)
	if opened.has("error"):
		return opened.error
	_built = opened.file
	return ""


## Takes an opened content file into use (one opened in parts, as a game in a
## browser has it).
static func use_file(file: MageFile) -> void:
	_built = file


## Stops using the content file.
static func close() -> void:
	_built = null


## The content file in use, or null.
static func built() -> MageFile:
	return _built


## When the content file in use was built ("2026-12-15 14:32 UTC"); nothing for
## a game played from folders, or a content file that does not say.
static func built_when() -> String:
	return str(_built.info.get("built", "")) if _built != null else ""


static func is_built(path: String) -> bool:
	return path.begins_with(ROOT)


static func _inside(path: String) -> String:
	return path.trim_prefix(ROOT).trim_suffix("/")


static func file_exists(path: String) -> bool:
	if is_built(path):
		return _built != null and _built.has(_inside(path))
	return FileAccess.file_exists(path)


## Whether a file is the game's and its bytes are not here yet: of a content
## file opened in parts, a picture is fetched when it is first shown.
static func waits(path: String) -> bool:
	return is_built(path) and _built != null and _built.has(_inside(path)) and not _built.here(_inside(path))


static func dir_exists(path: String) -> bool:
	if is_built(path):
		return _built != null and _built.has_dir(_inside(path))
	return DirAccess.open(path) != null


## The file names directly in a folder (sorted in a content file, as the disk gives them otherwise).
static func files_in(path: String) -> Array:
	if is_built(path):
		return _built.files_in(_inside(path)).duplicate() if _built != null else []
	var dir := DirAccess.open(path)
	return Array(dir.get_files()) if dir != null else []


static func dirs_in(path: String) -> Array:
	if is_built(path):
		return _built.dirs_in(_inside(path)).duplicate() if _built != null else []
	var dir := DirAccess.open(path)
	return Array(dir.get_directories()) if dir != null else []


static func bytes(path: String) -> PackedByteArray:
	if is_built(path):
		return _built.bytes(_inside(path)) if _built != null else PackedByteArray()
	return FileAccess.get_file_as_bytes(path)


## A file's size in bytes as the game reads it (0 when it is not there).
static func size(path: String) -> int:
	if is_built(path):
		return _built.size_of(_inside(path)) if _built != null else 0
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_length() if file != null else 0


static func text(path: String) -> String:
	if is_built(path):
		return bytes(path).get_string_from_utf8()
	return FileAccess.get_file_as_string(path)


## A picture file as an image; null when it is missing or cannot be read.
static func image(path: String) -> Image:
	if not is_built(path):
		return Image.load_from_file(path) if FileAccess.file_exists(path) else null
	return image_from(bytes(path), path)


## A picture file's bytes as an image, read as its name says (png, jpg, webp);
## null when they are no such picture.
static func image_from(data: PackedByteArray, name: String) -> Image:
	if data.is_empty():
		return null
	var img := Image.new()
	var result := ERR_FILE_UNRECOGNIZED
	match name.get_extension().to_lower():
		"png":
			result = img.load_png_from_buffer(data)
		"jpg", "jpeg":
			result = img.load_jpg_from_buffer(data)
		"webp":
			result = img.load_webp_from_buffer(data)
	return img if result == OK and not img.is_empty() else null
