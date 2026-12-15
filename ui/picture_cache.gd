class_name PictureCache
extends RefCounted
## The content pictures the interface has shown lately.
##
## A picture is shrunk when it is loaded to what the largest screen can show, and
## only the most recently shown pictures are kept, up to `budget` bytes, so a long
## session does not gather every picture it ever showed at full size. A picture a
## view still shows stays alive there after the cache lets it go.
##
## A picture that has to be fetched first (a game in a browser, ContentFiles.waits())
## is given at once as an empty texture, which becomes the picture when it has
## arrived: a view that shows it need do nothing, and one that measures it
## listens to `arrived`.

## A fetched picture is in its texture now (`key` as texture() was asked).
signal arrived(key: String)

## How long a picture that could not be fetched is left alone before it is asked for again.
const RETRY_MSEC := 15000

## The pixels a picture may fill: the largest screen (set by the interface).
var box := Vector2i(1920, 1080)
## The most the kept pictures may take together, in bytes.
var budget: int = 256 * 1024 * 1024
## Fetches a picture that is not here: func(path: String, done: Callable), where
## done takes the Image, or null when it could not be fetched. Set by the
## interface of a game whose content comes in parts.
var fetch := Callable()

var _textures: Dictionary = {}  ## key -> Texture2D, the least recently shown first
var _bytes: Dictionary = {}  ## key -> the picture's size in bytes
var _total: int = 0
var _failed: Dictionary = {}  ## key -> when its fetch failed (msec)


## The picture in `path` as a texture (null if it cannot be read), kept under `key`.
## It is shrunk to fit inside the box, or with `cover` just enough to still cover it
## (a background that fills the window).
func texture(key: String, path: String, cover: bool = false) -> Texture2D:
	if cover:
		key += "|cover"
	if _textures.has(key):
		var known: Texture2D = _textures[key]
		_textures.erase(key)  # shown again: the last to go
		_textures[key] = known
		return known
	if path == "" or not ContentFiles.file_exists(path):
		return null
	if ContentFiles.waits(path):
		return _fetched(key, path, cover)
	var img := ContentFiles.image(path)
	if img == null or img.is_empty():
		return null
	shrink(img, box, cover)
	var made: Texture2D = ImageTexture.create_from_image(img)
	_textures[key] = made
	_bytes[key] = img.get_data_size()
	_total += img.get_data_size()
	_trim(key)
	return made


## An empty texture for a picture that is being fetched; it becomes the picture.
## Null when nothing can fetch it, or a fetch just failed.
func _fetched(key: String, path: String, cover: bool) -> Texture2D:
	if not fetch.is_valid() or (_failed.has(key) and Time.get_ticks_msec() - int(_failed[key]) < RETRY_MSEC):
		return null
	_failed.erase(key)
	var waiting := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	_textures[key] = waiting
	_bytes[key] = 0
	fetch.call(path, _arrived.bind(key, cover, waiting))
	return waiting


func _arrived(img: Image, key: String, cover: bool, waiting: ImageTexture) -> void:
	var kept: bool = _textures.get(key) == waiting  # not let go or cleared meanwhile
	if img == null or img.is_empty():
		if kept:
			_textures.erase(key)
			_bytes.erase(key)
			_failed[key] = Time.get_ticks_msec()
		return
	shrink(img, box, cover)
	waiting.set_image(img)  # the views that show it draw it now
	if kept:
		_bytes[key] = img.get_data_size()
		_total += img.get_data_size()
		_trim(key)
	arrived.emit(key)


## Forgets every picture (pictures were added, removed or switched).
func clear() -> void:
	_textures.clear()
	_bytes.clear()
	_failed.clear()
	_total = 0


## How many pictures are kept, and their size in bytes together.
func count() -> int:
	return _textures.size()


func bytes() -> int:
	return _total


func has(key: String, cover: bool = false) -> bool:
	return _textures.has(key + "|cover" if cover else key)


## Shrinks a picture that is larger than the box needs, keeping its shape: to fit
## inside the box, or with `cover` to the smallest size that covers it. Smaller
## pictures are left alone.
static func shrink(img: Image, within: Vector2i, cover: bool = false) -> void:
	var width := img.get_width()
	var height := img.get_height()
	if width <= 0 or height <= 0 or within.x <= 0 or within.y <= 0 or img.is_compressed():
		return
	var across := float(within.x) / float(width)
	var down := float(within.y) / float(height)
	var scale := maxf(across, down) if cover else minf(across, down)
	if scale >= 1.0:
		return
	var new_width := maxi(1, roundi(width * scale))
	var new_height := maxi(1, roundi(height * scale))
	# Halving averages the pixels, so a much larger picture stays smooth; the last
	# step is then less than a halving.
	while img.get_width() >= new_width * 2 and img.get_height() >= new_height * 2:
		img.shrink_x2()
	if img.get_width() != new_width or img.get_height() != new_height:
		img.resize(new_width, new_height, Image.INTERPOLATE_BILINEAR)


## Lets the least recently shown pictures go while the kept ones are over the
## budget; the one just loaded stays.
func _trim(keep: String) -> void:
	if _total <= budget:
		return
	for key: String in _textures.keys():
		if _total <= budget:
			break
		if key == keep:
			continue
		_total -= int(_bytes[key])
		_textures.erase(key)
		_bytes.erase(key)
