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
##
## The start's part comes first: all text, then the pictures a game shows
## before it is played (the build names them); `info.start` is where that part
## ends. A game in a browser fetches the header, the list and that part, and
## each later picture by itself when it is first shown (open_parts(),
## take_start(), here(), place(), opened()).

const MAGIC := "MAGE"
const FORMAT := 1
const HEADER := 40  ## bytes before the first file
const _WORDS := "MAGE content, built to be played and not to be read"
const _COMPRESSED := 1
const _LARGEST := 1 << 31  ## no packed file is larger than this

var path := ""
## What the build wrote about the game: {"engine", "checked", "asked", "game", "packs",
## "start" (where the start's part ends), "built" (when it was built)}.
var info: Dictionary = {}
var _files: Dictionary = {}  ## path inside -> [offset, stored bytes, real bytes, flags]
var _dirs: Dictionary = {}  ## folder inside ("" is the top) -> {"files": [names], "dirs": [names]}
var _key := PackedByteArray()
var _salt := PackedByteArray()
var _lock := Mutex.new()
var _file: FileAccess = null
var _start := PackedByteArray()  ## of a file opened in parts: its bytes from HEADER on


## The engine's version, which a content file is built and checked for.
static func engine() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


# --- Reading -----------------------------------------------------------------

## Opens a content file. Returns {"file": MageFile} or {"error": why not}.
static func open(file_path: String) -> Dictionary:
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return {"error": "The content file could not be opened: %s" % file_path}
	var head := read_head(f.get_buffer(HEADER) if f.get_length() >= HEADER else PackedByteArray(), file_path)
	if head.has("error"):
		return head
	if head.list_at + head.list_size > f.get_length():
		return {"error": "The content file is damaged or was not finished: %s" % file_path}
	f.seek(head.list_at)
	var out := _with_list(head, f.get_buffer(head.list_size), file_path)
	if out.has("file"):
		(out.file as MageFile)._file = f
	return out


## What a content file's first HEADER bytes say: {"salt", "list_at", "list_size"},
## where its list lies, or {"error": why they are not a content file's}.
static func read_head(head: PackedByteArray, name: String = "content.mage") -> Dictionary:
	if head.size() < HEADER or head.slice(0, 4).get_string_from_ascii() != MAGIC:
		return {"error": "This is not a MAGE content file: %s" % name}
	var format := head.decode_u32(4)
	if format != FORMAT:
		return {"error": "The content file %s was built in format %d; this engine reads format %d. Build the game again with this engine, or use the engine it was built with." % [name.get_file(), format, FORMAT]}
	var at := head.decode_s64(24)
	var length := head.decode_s64(32)
	if at < HEADER or length <= 0:
		return {"error": "The content file is damaged or was not finished: %s" % name}
	return {"salt": head.slice(8, 24), "list_at": at, "list_size": length}


## A content file of which only parts are here, as a game in a browser has it:
## what read_head() said and the list's bytes. Its files are known (has()) and
## none can be read (here()) until the start's part is given with take_start().
static func open_parts(head: Dictionary, list: PackedByteArray, name: String = "content.mage") -> Dictionary:
	return _with_list(head, list, name)


## Where the start's part ends: the game reads no further before it is played.
## 0 when the file does not say (it was built before parts were).
func start_end() -> int:
	return int(info.get("start", 0))


## Gives a content file opened in parts its bytes from HEADER on, as far as they
## were fetched (to start_end(), or the whole rest).
func take_start(fetched: PackedByteArray) -> void:
	_start = fetched


static func _with_list(head: Dictionary, list: PackedByteArray, name: String) -> Dictionary:
	var out := MageFile.new()
	out.path = name
	out._salt = head.salt
	out._key = _key_for(out._salt)
	var raw := _open_bytes(list, out._key, out._salt, int(head.list_at), true)
	var read: Variant = bytes_to_var(raw) if not raw.is_empty() else null
	if not read is Dictionary or not (read as Dictionary).get("files") is Dictionary:
		return {"error": "The content file is damaged: %s" % name}
	out.info = read.get("info", {})
	out._files = read.files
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


## A file's bytes as they were packed; empty when it is not there, or not here yet.
func bytes(inside: String) -> PackedByteArray:
	if not here(inside):
		return PackedByteArray()
	var entry: Array = _files[inside]
	var stored: PackedByteArray
	if _file == null:
		stored = _start.slice(int(entry[0]) - HEADER, int(entry[0]) - HEADER + int(entry[1]))
	else:
		# One reader at a time: the game loads on a thread while it shows a picture.
		_lock.lock()
		_file.seek(int(entry[0]))
		stored = _file.get_buffer(int(entry[1]))
		_lock.unlock()
	return _open_bytes(stored, _key, _salt, int(entry[0]), int(entry[3]) & _COMPRESSED != 0)


## Whether a file's bytes can be read now. Of a content file opened in parts
## only the fetched part is here; the rest is fetched file by file (place(), opened()).
func here(inside: String) -> bool:
	if not _files.has(inside):
		return false
	var entry: Array = _files[inside]
	return _file != null or int(entry[0]) - HEADER + int(entry[1]) <= _start.size()


## Where a file lies in the content file: [its first byte, how many bytes].
func place(inside: String) -> Array:
	return [int(_files[inside][0]), int(_files[inside][1])] if _files.has(inside) else [0, 0]


## A file's bytes as they were packed, from its bytes as they lie in the content
## file (fetched from place()); empty when those are not the file's.
func opened(inside: String, stored: PackedByteArray) -> PackedByteArray:
	if not _files.has(inside) or stored.size() != int(_files[inside][1]):
		return PackedByteArray()
	var entry: Array = _files[inside]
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

	## Where the next file will lie.
	func position() -> int:
		return _f.get_position()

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
