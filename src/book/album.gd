class_name Album
extends RefCounted
## The drawings a player has: small files beside their own save, and a list of what's on each.
## They belong to the player and come along to every world. The oldest ones nobody gave a name go
## when there are too many.

const MOST := 200
const QUALITY := 0.82
const SIZE := Vector2i(750, 500)
const SAME_PLACE := 6.0          # metres
const WORDS := 32                # letters under a drawing

static var _rows: Array = []     # the newest last
static var _of := ""             # the save these belong to
static var _seen := {}           # id -> texture, the ones looked at lately


static func folder() -> String:
	return Save.path.get_basename() + "_book"


static func rows() -> Array:
	if _of == Save.path:
		return _rows
	_of = Save.path
	_rows = []
	_seen = {}
	var file := folder().path_join("book.json")
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	if data is Array:
		for row: Variant in data:
			if row is Dictionary and row.get("id") is float and row.get("words") is String:
				_rows.append({"id": int(row.id), "words": clean(row.words), "day": int(row.get("day", 0)), "deed": str(row.get("deed", "")), "named": bool(row.get("named", false)), "with": str(row.get("with", "")).left(60), "at": _place(row.get("at"))})
	_rows = _rows.filter(func(row: Dictionary) -> bool: return FileAccess.file_exists(file_of(row.id)))
	return _rows


static func _place(at: Variant) -> Array:
	return [float(at[0]), float(at[1])] if at is Array and at.size() == 2 and at.all(func(n: Variant) -> bool: return (n is float or n is int) and is_finite(n)) else []


## Whether today already has a drawing from about here with the same people on it. Two of the same
## moment make a dull page.
static func has_today(at: Vector3, with: String) -> bool:
	var who := Array(with.split(", "))
	who.sort()
	return rows().any(func(row: Dictionary) -> bool:
		if row.day != Clock.day() or row.get("at", []).is_empty() or Vector2(row.at[0], row.at[1]).distance_to(Vector2(at.x, at.z)) > SAME_PLACE:
			return false
		var there := Array(String(row.with).split(", "))
		there.sort()
		return there == who)


static func file_of(id: int) -> String:
	return folder().path_join("%d.jpg" % id)


## One line without anything odd in it.
static func clean(words: String) -> String:
	return CafeData.tidy_name(words, WORDS)


## The picture as it's kept, as the bytes of a jpg. Takes a while, so it's asked for on another thread.
static func press(picture: Image) -> PackedByteArray:
	var small := picture.duplicate() as Image
	small.convert(Image.FORMAT_RGB8)
	small.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	return small.save_jpg_to_buffer(QUALITY)


static func add(picture: Image, words: String, more := {}, bytes := PackedByteArray()) -> int:
	if picture == null or picture.is_empty():
		return 0
	rows()
	DirAccess.make_dir_recursive_absolute(folder())
	if bytes.is_empty():
		bytes = press(picture)
	var id := 1
	for row: Dictionary in _rows:
		id = maxi(id, int(row.id) + 1)
	var f := FileAccess.open(file_of(id), FileAccess.WRITE)
	if f == null:
		return 0
	f.store_buffer(bytes)
	f.close()
	var row := {"id": id, "words": clean(words), "day": Clock.day(), "deed": "", "named": false, "with": "", "at": []}
	row.merge(more, true)
	_rows.append(row)
	while _rows.size() > MOST:
		var old := 0
		while old < _rows.size() - 1 and _rows[old].named:
			old += 1
		remove(_rows[old].id)
	_store()
	return id


static func row_of(id: int) -> Dictionary:
	for row: Dictionary in rows():
		if row.id == id:
			return row
	return {}


static func rename(id: int, words: String) -> void:
	var row := row_of(id)
	if not row.is_empty():
		row.words = clean(words)
		row.named = true
		_store()


static func remove(id: int) -> void:
	_rows = rows().filter(func(row: Dictionary) -> bool: return row.id != id)
	_seen.erase(id)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file_of(id)))
	_store()


static func image(id: int) -> Image:
	return Image.load_from_file(file_of(id)) if FileAccess.file_exists(file_of(id)) else null


static func texture(id: int) -> Texture2D:
	if not _seen.has(id):
		var picture := image(id)
		if picture == null or picture.is_empty():
			return null
		picture.generate_mipmaps()
		if _seen.size() > 24:
			_seen.clear()
		_seen[id] = ImageTexture.create_from_image(picture)
	return _seen[id]


static func _store() -> void:
	var file := folder().path_join("book.json")
	var f := FileAccess.open(file + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_rows))
	f.close()
	DirAccess.rename_absolute(file + ".tmp", file)
