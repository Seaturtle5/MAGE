class_name WebContent
extends Node
## A game in a browser has no file beside it: it fetches its `content.mage`
## from where its page is. It asks the host for parts of the file: first where
## the list is, the list, and the start's part (all text and the pictures shown
## before the game is played); then each other picture by itself when it is
## first shown (picture(), which PictureCache.fetch is set to).
##
## A host that cannot give parts of a file sends the whole of it, and so does a
## content file built before it had a start's part: the game then plays from
## the whole file, as it always did.
##
## A browser keeps what it fetched, and a game is built anew now and then: so
## that parts of two builds are never put together, the first request is one
## the browser has not kept (a new mark after the address each visit), and the
## others carry the build's own mark. A host that refuses a mark after an
## address is asked without them.

const AT_ONCE := 4  ## pictures fetched at the same time
const PICTURE_SECONDS := 40.0  ## after this a picture's fetch has failed
## Bytes taken from an answer each frame. Godot's own 64 KB holds a download to
## a few MB a second however fast the line is.
const CHUNK := 4 * 1024 * 1024

var address := ""  ## the content file's address
var file: MageFile = null  ## the content file, when it was opened in parts
var received := 0  ## bytes fetched for the start so far

var _mark := ""  ## what follows the address in a request ("?v=…"), the build's own
var _size := 0  ## the content file's size as its header says, 0 while unknown
var _queue: Array = []  ## the pictures waiting their turn (paths)
var _asked: Dictionary = {}  ## path -> the calls that want its picture
var _busy := 0


## Fetches the start of the content file at `url`. Returns {"file": MageFile}
## when it was opened in parts, {"whole": bytes} when the whole file had to be
## fetched, and nothing when there is no content file there.
func start(url: String) -> Dictionary:
	address = url
	_mark = "?t=%d%d" % [int(Time.get_unix_time_from_system()), randi() % 100000]
	var first := await _part(0, MageFile.HEADER - 1, true)
	if first.is_empty():
		_mark = ""  # a host that takes no mark after an address
		first = await _part(0, MageFile.HEADER - 1, true)
	var head := MageFile.read_head(first) if not first.is_empty() else {"error": ""}
	if head.has("error"):
		# No part was given, or not a content file's, or one this engine cannot read:
		# the whole of it says which.
		return await _whole()
	if _mark != "":
		_mark = "?v=" + (head.salt as PackedByteArray).hex_encode().left(16)
	_size = int(head.list_at) + int(head.list_size)
	var list := await _part(int(head.list_at), _size - 1, true)
	var opened := MageFile.open_parts(head, list) if not list.is_empty() else {"error": ""}
	if opened.has("error"):
		return await _whole()
	var content: MageFile = opened.file
	var end := content.start_end()
	if end < MageFile.HEADER or end > int(head.list_at):
		return await _whole()  # built before a content file had a start's part
	if end > MageFile.HEADER:
		var part := await _part(MageFile.HEADER, end - 1, true)
		if part.is_empty():
			return await _whole()
		content.take_start(part)
	file = content
	return {"file": content}


## Fetches a picture of the content file and gives it to `done` as an Image,
## or null when it could not be fetched. As PictureCache.fetch asks.
func picture(path: String, done: Callable) -> void:
	if _asked.has(path):
		_asked[path].append(done)  # asked for already: one fetch answers both
		return
	_asked[path] = [done]
	_queue.append(path)
	_next()


func _next() -> void:
	while _busy < AT_ONCE and not _queue.is_empty():
		_busy += 1
		_picture(str(_queue.pop_front()))


func _picture(path: String) -> void:
	var img: Image = null
	var inside := path.trim_prefix(ContentFiles.ROOT)
	if file != null and file.has(inside):
		var place := file.place(inside)
		var part := await _part(int(place[0]), int(place[0]) + int(place[1]) - 1, false)
		if not part.is_empty():
			img = ContentFiles.image_from(file.opened(inside, part), path)
	_busy -= 1
	var calls: Array = _asked.get(path, [])
	_asked.erase(path)
	for done: Callable in calls:
		if done.is_valid():
			done.call(img)
	_next()


## Asks the host for the bytes `from`..`to` of the content file; empty when
## it did not give them. An answer that is longer is not taken: a host that
## cannot give parts starts sending the whole file, which is then fetched by
## its plain address (_whole()).
func _part(from: int, to: int, counted: bool) -> PackedByteArray:
	var answer := await _ask(["Range: bytes=%d-%d" % [from, to]], counted, 0.0 if counted else PICTURE_SECONDS, to - from + 1)
	var body: PackedByteArray = answer.body
	if answer.code != 206 or body.size() != to - from + 1 or not _covers(answer.headers, from, to, _size):
		return PackedByteArray()
	if counted:
		received += body.size()
	return body


func _whole() -> Dictionary:
	received = 0
	_mark = ""  # the whole file by its plain address, which the browser may keep
	var answer := await _ask([], true, 0.0, -1)
	return {"whole": answer.body} if answer.code == 200 and _is_content(answer.body) else {}


func _ask(headers: Array, counted: bool, seconds: float, largest: int) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = seconds
	request.body_size_limit = largest
	request.download_chunk_size = CHUNK
	add_child(request)
	var done: Array = []
	request.request_completed.connect(func(result: int, code: int, got: PackedStringArray, body: PackedByteArray) -> void:
		done.append({"code": code if result == HTTPRequest.RESULT_SUCCESS else 0, "headers": got, "body": body}))
	var before := received
	if request.request(address + _mark, PackedStringArray(headers)) != OK:
		done.append({"code": 0, "headers": PackedStringArray(), "body": PackedByteArray()})
	while done.is_empty():
		if counted:
			received = before + maxi(0, request.get_downloaded_bytes())
		await get_tree().process_frame
	received = before
	request.queue_free()
	return done[0]


## Whether the host says these are the bytes that were asked for, of a file of
## the size the game knows (`size`, 0 for any): another size is another build,
## put there since the game started. A host that says nothing is taken at its
## word: the bytes are checked when they are opened.
static func _covers(headers: PackedStringArray, from: int, to: int, size: int = 0) -> bool:
	for line: String in headers:
		if line.to_lower().begins_with("content-range:"):
			var said := line.substr(14).strip_edges().to_lower()
			if not said.begins_with("bytes %d-%d/" % [from, to]):
				return false
			var total := said.get_slice("/", 1)
			return size <= 0 or not total.is_valid_int() or int(total) == size
	return true


static func _is_content(bytes: PackedByteArray) -> bool:
	return bytes.size() >= MageFile.HEADER and bytes.slice(0, 4).get_string_from_ascii() == MageFile.MAGIC
