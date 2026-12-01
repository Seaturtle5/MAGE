class_name MageFile
extends RefCounted
## A built game's content in one file, `content.mage`: every pack's text and
## pictures, compressed and encrypted, with a list of what is where.
##
## Layout: "MAGE", the format number, 16 random bytes, where the list starts
## and how long it is; then the files one after another; the list last. Each
## file is encrypted on its own (AES-256), text compressed first (Zstandard),
## so the game reads one file at a time and never unpacks the whole.
##
## The file keeps content from being opened, read or changed with ordinary
## tools. It is not a vault: the game must read it, so what it needs is here.

const MAGIC := "MAGE"
const FORMAT := 1
const HEADER := 40  ## bytes before the first file
const _WORDS := "MAGE content, built to be played and not to be read"
const _COMPRESSED := 1
const _LARGEST := 1 << 31  ## no packed file is larger than this

var path := ""
## What the build wrote about the game: {"engine", "checked", "asked", "game", "packs"}.
var info: Dictionary = {}
var _files: Dictionary = {}  ## path inside -> [offset, stored bytes, real bytes, flags]
var _dirs: Dictionary = {}  ## folder inside ("" is the top) -> {"files": [names], "dirs": [names]}
var _key := PackedByteArray()
var _salt := PackedByteArray()
var _lock := Mutex.new()
var _file: FileAccess = null


## The engine's version, which a content file is built and checked for.
static func engine() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


# --- Reading -----------------------------------------------------------------

## Opens a content file. Returns {"file": MageFile} or {"error": why not}.
static func open(file_path: String) -> Dictionary:
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return {"error": "The content file could not be opened: %s" % file_path}
	if f.get_length() < HEADER or f.get_buffer(4).get_string_from_ascii() != MAGIC:
		return {"error": "This is not a MAGE content file: %s" % file_path}
	var format := f.get_32()
	if format != FORMAT:
		return {"error": "The content file %s was built in format %d; this engine reads format %d. Build the game again with this engine, or use the engine it was built with." % [file_path.get_file(), format, FORMAT]}
	var out := MageFile.new()
	out.path = file_path
	out._salt = f.get_buffer(16)
	out._key = _key_for(out._salt)
	var at := f.get_64()
	var length := f.get_64()
	if at < HEADER or length <= 0 or at + length > f.get_length():
		return {"error": "The content file is damaged or was not finished: %s" % file_path}
	f.seek(at)
	var raw := _open_bytes(f.get_buffer(length), out._key, out._salt, at, true)
	var list: Variant = bytes_to_var(raw) if not raw.is_empty() else null
	if not list is Dictionary or not (list as Dictionary).get("files") is Dictionary:
		return {"error": "The content file is damaged: %s" % file_path}
	out.info = list.get("info", {})
	out._files = list.files
	out._file = f
	for inside: String in out._files:
		out._note(inside)
	for folder: String in out._dirs:
		out._dirs[folder].files.sort()
		out._dirs[folder].dirs.sort()
	return {"file": out}


func has(inside: String) -> bool:
	return _files.has(inside)


func has_dir(inside: String) -> bool:
	return _dirs.has(inside.trim_suffix("/"))


## The file names directly in a folder inside (sorted).
func files_in(inside: String) -> Array:
	return _dirs.get(inside.trim_suffix("/"), {}).get("files", [])


## The folder names directly in a folder inside (sorted).
func dirs_in(inside: String) -> Array:
	return _dirs.get(inside.trim_suffix("/"), {}).get("dirs", [])


## How many files it holds.
func count() -> int:
	return _files.size()


## A file's size as it was packed, in bytes (0 when it is not there).
func size_of(inside: String) -> int:
	return int(_files[inside][2]) if _files.has(inside) else 0


## A file's bytes as they were packed; empty when it is not there.
func bytes(inside: String) -> PackedByteArray:
	if not _files.has(inside):
		return PackedByteArray()
	var entry: Array = _files[inside]
	# One reader at a time: the game loads on a thread while it shows a picture.
	_lock.lock()
	_file.seek(int(entry[0]))
	var stored := _file.get_buffer(int(entry[1]))
	_lock.unlock()
	return _open_bytes(stored, _key, _salt, int(entry[0]), int(entry[3]) & _COMPRESSED != 0)


func _note(inside: String) -> void:
	var folder := inside.get_base_dir()
	_dir(folder).files.append(inside.get_file())
	while folder != "":
		var above := folder.get_base_dir()
		var name := folder.get_file()
		if name in _dir(above).dirs:
			break
		_dir(above).dirs.append(name)
		folder = above


func _dir(folder: String) -> Dictionary:
	if not _dirs.has(folder):
		_dirs[folder] = {"files": [], "dirs": []}
	return _dirs[folder]


# --- Writing -----------------------------------------------------------------

## Writes a content file, one file after another:
##   var w := MageFile.Writer.new()
##   w.start(path); w.add("pack/world.fsc", bytes); ...; w.finish({"engine": ...})
class Writer:
	extends RefCounted
	var error := ""
	var size := 0
	var _f: FileAccess = null
	var _files: Dictionary = {}
	var _key := PackedByteArray()
	var _salt := PackedByteArray()

	func start(file_path: String) -> bool:
		_f = FileAccess.open(file_path, FileAccess.WRITE)
		if _f == null:
			error = "The content file could not be written: %s" % file_path
			return false
		_salt = Crypto.new().generate_random_bytes(16)
		_key = MageFile._key_for(_salt)
		_f.store_buffer(MageFile.MAGIC.to_ascii_buffer())
		_f.store_32(MageFile.FORMAT)
		_f.store_buffer(_salt)
		_f.store_64(0)  # where the list starts, filled in by finish()
		_f.store_64(0)
		return true

	## Adds a file under its path inside. Text is compressed; pictures are packed as they are.
	func add(inside: String, data: PackedByteArray, compress := true) -> void:
		var at := _f.get_position()
		var stored := MageFile._close_bytes(data, _key, _salt, at, compress)
		_f.store_buffer(stored)
		_files[inside] = [at, stored.size(), data.size(), MageFile._COMPRESSED if compress else 0]

	func finish(info: Dictionary) -> bool:
		var at := _f.get_position()
		var stored := MageFile._close_bytes(var_to_bytes({"info": info, "files": _files}), _key, _salt, at, true)
		_f.store_buffer(stored)
		size = _f.get_position()
		_f.seek(24)
		_f.store_64(at)
		_f.store_64(stored.size())
		var failed := _f.get_error() != OK
		_f.close()
		_f = null
		if failed:
			error = "The content file could not be written to the end (is the disk full?)."
		return not failed


# --- Bytes -------------------------------------------------------------------

static func _key_for(salt: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(_WORDS.to_utf8_buffer())
	hash.update(salt)
	return hash.finish()


## Each file starts its own chain, from where it lies in the content file.
static func _start_for(salt: PackedByteArray, at: int) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(salt)
	hash.update(str(at).to_utf8_buffer())
	return hash.finish().slice(0, 16)


static func _close_bytes(data: PackedByteArray, key: PackedByteArray, salt: PackedByteArray, at: int, compress: bool) -> PackedByteArray:
	var body := data.compress(FileAccess.COMPRESSION_ZSTD) if compress and not data.is_empty() else data.duplicate()
	if compress:
		# The real length goes first: the list of files has none of its own.
		var length := PackedByteArray()
		length.resize(8)
		length.encode_s64(0, data.size())
		body = length + body
	var pad := 16 - body.size() % 16
	var filled := body.size()
	body.resize(filled + pad)
	for i in pad:
		body[filled + i] = pad
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, key, _start_for(salt, at))
	var out := aes.update(body)
	aes.finish()
	return out


static func _open_bytes(stored: PackedByteArray, key: PackedByteArray, salt: PackedByteArray, at: int, compressed: bool) -> PackedByteArray:
	if stored.is_empty() or stored.size() % 16 != 0:
		return PackedByteArray()
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, key, _start_for(salt, at))
	var body := aes.update(stored)
	aes.finish()
	var pad := int(body[body.size() - 1])
	if pad < 1 or pad > 16 or pad > body.size():
		return PackedByteArray()
	body.resize(body.size() - pad)
	if not compressed:
		return body
	if body.size() < 8:
		return PackedByteArray()
	var length := body.decode_s64(0)
	if length <= 0 or length > _LARGEST:
		return PackedByteArray()  # an empty file, or a length no real file has (damage)
	return body.slice(8).decompress(length, FileAccess.COMPRESSION_ZSTD)
