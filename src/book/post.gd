class_name Post
extends Node
## Letters between players of a world, with up to two drawings taped on. The host only carries
## them: a letter waits there until whoever it's for is here, then it's theirs, in files beside
## their own save, and the host forgets it.

signal arrived                    # one more in the book

const LONG := 300                 # letters in a letter
const LINES := 6
const PICTURES := 2
const PICTURE := 60000            # bytes one picture may have
const PICTURE_SIZE := Vector2i(480, 320)
const A_DAY := 6                  # letters one player may send in a day of the world
const WAITING := 24               # letters a world keeps for people who are away
const EACH := 8                   # and for one of them
const KEEP := 60                  # letters a player keeps

static var _mine: Array = []
static var _of := ""

var world: World
var bags: Array = []              # host: [{id, to, by, name, text, day, pics}]
var sent := {}                    # host: token -> [day, how many]
var _next := 1
var _ticket := 0
var _asked := {}                  # ticket -> what we sent, until the host has it


func _init() -> void:
	name = "Post"


func _ready() -> void:
	Net.roster_changed.connect(func() -> void: _hand_out.call_deferred())


func reset() -> void:
	bags = []
	sent = {}
	_asked = {}


func save_state() -> Dictionary:
	return {"bags": bags.duplicate(true), "sent": sent.duplicate(true), "next": _next}


func load_state(data: Variant) -> void:
	reset()
	if data is not Dictionary:
		return
	_next = maxi(1, int(data.get("next", 1)))
	for row: Variant in data.get("bags", []):
		if row is Dictionary and row.has_all(["id", "to", "by", "name", "text", "day", "pics", "words"]) and row.words is Array and row.pics is Array and row.pics.all(fits) and bags.size() < WAITING:
			row.text = clean(row.text)
			bags.append(row)
	if data.get("sent") is Dictionary:
		sent = data.sent


# ------------------------------------------------------------------ what may be in one

static func clean(text: Variant) -> String:
	if text is not String:
		return ""
	var out := PackedStringArray()
	for line: String in String(text).left(LONG).replace("\t", " ").split("\n").slice(0, LINES):
		var kept := ""
		for i in line.length():
			if line.unicode_at(i) >= 32 and line.unicode_at(i) != 127:
				kept += line[i]
		out.append(kept.strip_edges())
	return "\n".join(out).strip_edges()


## A jpg of a sensible size, told from its bytes alone. Nothing is unpacked before this says yes.
static func fits(bytes: Variant) -> bool:
	if bytes is not PackedByteArray or bytes.size() < 200 or bytes.size() > PICTURE or bytes[0] != 0xFF or bytes[1] != 0xD8 or bytes[2] != 0xFF:
		return false
	var i := 2
	while i + 9 < bytes.size():
		if bytes[i] != 0xFF:
			return false
		var mark: int = bytes[i + 1]
		if mark in [0xC0, 0xC1, 0xC2]:
			var tall: int = bytes[i + 5] << 8 | bytes[i + 6]
			var wide: int = bytes[i + 7] << 8 | bytes[i + 8]
			return wide >= 16 and tall >= 16 and wide <= 800 and tall <= 800
		if mark == 0xD8 or mark == 0xDA:
			return false
		i += 2 + (bytes[i + 2] << 8 | bytes[i + 3])
	return false


## A drawing from the book, small enough to travel.
static func pack(id: int) -> PackedByteArray:
	var picture := Album.image(id)
	if picture == null or picture.is_empty():
		return PackedByteArray()
	picture.resize(PICTURE_SIZE.x, PICTURE_SIZE.y, Image.INTERPOLATE_LANCZOS)
	picture.convert(Image.FORMAT_RGB8)
	for quality: float in [0.85, 0.72, 0.58, 0.42, 0.25]:
		var bytes := picture.save_jpg_to_buffer(quality)
		if fits(bytes):
			return bytes
	return PackedByteArray()


static func unpack(bytes: PackedByteArray) -> Texture2D:
	if not fits(bytes):
		return null
	var picture := Image.new()
	if picture.load_jpg_from_buffer(bytes) != OK or picture.is_empty():
		return null
	picture.resize(PICTURE_SIZE.x, PICTURE_SIZE.y, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(picture)


# ------------------------------------------------------------------ sending

## Everybody it could go to: [token, name].
func people() -> Array:
	return world.together.gifts.choices().filter(func(row: Array) -> bool: return not String(row[0]).is_empty())


## "" when it's on its way.
func send(to: String, text: String, drawings: Array) -> String:
	text = clean(text)
	if text.is_empty() and drawings.is_empty():
		return "Write something first"
	var pics: Array = []
	var words: Array = []
	for id: int in drawings.slice(0, PICTURES):
		var bytes := pack(id)
		if not bytes.is_empty():
			pics.append(bytes)
			words.append(Album.row_of(id).get("words", ""))
	_ticket += 1
	_asked[_ticket] = true
	_post.rpc_id(1, _ticket, to, text, pics, words)
	return ""


@rpc("any_peer", "reliable", "call_local")
func _post(ticket: int, to: String, text: String, pics: Array, words: Array) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var by := Pets.owner_token(peer)
	var why := ""
	text = clean(text)
	if by.is_empty() or not world.together.gifts.people.has(to) or to == by:
		why = "Nobody by that name lives here"
	elif pics.size() > PICTURES or words.size() > PICTURES or not pics.all(fits) or text.is_empty() and pics.is_empty():
		why = "That letter didn't fit in the box"
	elif world.base.power.limited(peer, "letter", 1.0):
		why = "Give it a moment"
	else:
		var row: Array = sent.get(by, [0, 0])
		if int(row[0]) != Clock.day():
			row = [Clock.day(), 0]
		if int(row[1]) >= A_DAY:
			why = "That's enough letters for today"
		elif bags.size() >= WAITING or bags.filter(func(b: Dictionary) -> bool: return b.to == to).size() >= EACH:
			why = "The mailbag is full"
		else:
			sent[by] = [Clock.day(), int(row[1]) + 1]
	if why.is_empty():
		bags.append({"id": _next, "to": to, "by": by, "name": Net.name_of(peer), "text": text, "day": Clock.day(), "pics": pics, "words": words.map(func(w: Variant) -> String: return Album.clean(str(w)))})
		_next += 1
		_hand_out()
	_posted.rpc_id(peer, ticket, why)


@rpc("authority", "reliable", "call_local")
func _posted(ticket: int, why: String) -> void:
	if _asked.erase(ticket):
		world.base.said.emit(why if why else "Your letter is on its way")


## Host: whoever is here gets what's waiting for them.
func _hand_out() -> void:
	if not Net.active or not multiplayer.is_server() or bags.is_empty():
		return
	var here: Dictionary = world.together.gifts.here
	for peer: int in here:
		for bag: Dictionary in bags:
			if bag.to == here[peer]:
				_letter.rpc_id(peer, bag)


@rpc("authority", "reliable", "call_local")
func _letter(bag: Dictionary) -> void:
	if not bag.has_all(["id", "by", "name", "text", "day", "pics", "words"]) or bag.pics is not Array or bag.pics.size() > PICTURES or not bag.pics.all(fits):
		return
	_taken.rpc_id(1, int(bag.id))
	if not welcome(str(bag.by)) or mine().any(func(row: Dictionary) -> bool: return row.key == "%s:%d" % [str(bag.by).left(12), int(bag.id)]):
		return
	keep({"key": "%s:%d" % [str(bag.by).left(12), int(bag.id)], "from": CafeData.tidy_name(bag.name, 16), "text": clean(bag.text), "day": int(bag.day), "words": Array(bag.words).map(func(w: Variant) -> String: return Album.clean(str(w))), "read": false}, bag.pics)
	arrived.emit()
	world.together.told.emit("A letter from %s" % CafeData.tidy_name(bag.name, 16))
	Sfx.play("needle", -14.0, 1.3)


@rpc("any_peer", "reliable", "call_local")
func _taken(id: int) -> void:
	if not multiplayer.is_server():
		return
	var token := Pets.owner_token(Net.sender())
	bags = bags.filter(func(bag: Dictionary) -> bool: return int(bag.id) != id or bag.to != token)


## Who may write to us: nobody, the one we belong with, or everybody. The rest never arrives.
static func welcome(by: String) -> bool:
	match int(Settings.now.letters):
		0: return false
		1:
			var pair := Pairs.mine()
			return not pair.is_empty() and by in [pair.a, pair.b]
	return true


# ------------------------------------------------------------------ what we've been sent

static func file() -> String:
	return Album.folder().path_join("letters.json")


static func mine() -> Array:
	if _of == Save.path:
		return _mine
	_of = Save.path
	_mine = []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file())) if FileAccess.file_exists(file()) else null
	if data is Array:
		for row: Variant in data:
			if row is Dictionary and row.get("key") is String and row.get("text") is String:
				_mine.append({"key": row.key, "from": CafeData.tidy_name(row.get("from"), 16), "text": clean(row.text), "day": int(row.get("day", 0)), "read": bool(row.get("read", false)), "words": row.get("words", []) if row.get("words") is Array else [], "pics": int(row.get("pics", 0))})
	return _mine


static func _picture_file(key: String, i: int) -> String:
	return Album.folder().path_join("letter_%s_%d.jpg" % [key.md5_text().left(12), i])


static func keep(row: Dictionary, pics: Array) -> void:
	mine()
	DirAccess.make_dir_recursive_absolute(Album.folder())
	row["pics"] = pics.size()
	for i in pics.size():
		var f := FileAccess.open(_picture_file(row.key, i), FileAccess.WRITE)
		if f != null:
			f.store_buffer(pics[i])
			f.close()
	_mine.append(row)
	while _mine.size() > KEEP:
		drop(_mine[0].key)
	store()


static func drop(key: String) -> void:
	for row: Dictionary in mine():
		if row.key == key:
			for i in int(row.pics):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(_picture_file(key, i)))
	_mine = _mine.filter(func(row: Dictionary) -> bool: return row.key != key)
	store()


static func pictures(row: Dictionary) -> Array:
	var out: Array = []
	for i in int(row.pics):
		var name_ := _picture_file(row.key, i)
		var t := unpack(FileAccess.get_file_as_bytes(name_)) if FileAccess.file_exists(name_) else null
		if t != null:
			out.append(t)
	return out


static func unread() -> int:
	return mine().filter(func(row: Dictionary) -> bool: return not row.read).size()


static func store() -> void:
	var f := FileAccess.open(file() + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_mine))
	f.close()
	DirAccess.rename_absolute(file() + ".tmp", file())
