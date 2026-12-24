class_name Deeds
extends Node
## The little achievements of this world: looks now and then at what's been done, tells the
## screen about something new, and remembers who did it first. What counts is in DeedList.

signal came(id: String, who: String)          # something new, for the card

const EVERY := 0.7
const LATELY := 4000                          # ms: whoever asked the host for something this lately did it

var world: World
var first := {}                               # id -> [name, day], kept with the world
var _done := {}                               # id -> true, as far as this player sees it
var _kinds := {}                              # the kinds of piece that stand somewhere
var _kinds_for := -1
var _look := 0.0
var _begun := false                           # what was there when we came is no news
var _asked := [0, 0]                          # host: [who asked for something last, when]


func _init() -> void:
	name = "Deeds"


func reset() -> void:
	first = {}
	_done = {}
	_kinds = {}
	_kinds_for = -1
	_begun = false
	_look = 0.0


func save_state() -> Dictionary:
	return first.duplicate(true)


func load_state(data: Variant) -> void:
	first = {}
	if data is Dictionary:
		for id: Variant in data:
			if id is String and data[id] is Array and data[id].size() == 2 and data[id][0] is String:
				first[id] = [String(data[id][0]).left(16), int(data[id][1])]


func send_to(peer: int) -> void:
	_all.rpc_id(peer, first)


func is_done(id: String) -> bool:
	return _done.has(id)


## Done, or the next thing to do.
func in_sight(id: String) -> bool:
	return _done.has(id) or _done.has(DeedList.row(id).get("up", "")) or DeedList.row(id).get("up", "") == ""


## The ideas the next things need: their cards show even in a row nobody has opened.
func ideas() -> Array:
	return DeedList.LIST.filter(func(one: Dictionary) -> bool: return one.has("idea") and in_sight(one.id) and not is_done(one.id)).map(func(one: Dictionary) -> String: return one.idea)


## Whether one of these stands anywhere in this world.
func stands(kind: String) -> bool:
	return _kinds.has(kind)


## Host: this one just did something that may turn out to be a first.
func acted(peer: int) -> void:
	_asked = [peer, Time.get_ticks_msec()]


func _physics_process(delta: float) -> void:
	if not Net.active or world.me == null:
		return
	_look -= delta
	if _look > 0.0:
		return
	_look = EVERY
	look()


## Everything there is to see. The first look takes in quietly what was done before.
func look() -> void:
	if _kinds_for != world.base._next_id * 4096 + world.base.pieces.size():
		_kinds_for = world.base._next_id * 4096 + world.base.pieces.size()
		_kinds = {}
		for p: Base.Piece in world.base.pieces.values():
			_kinds[p.kind] = true
	for one: Dictionary in DeedList.LIST:
		var id: String = one.id
		if _done.has(id):
			continue
		var own := DeedList.is_own(one)
		if not (DeedList.done(world, id) or not own and first.has(id)):
			continue
		_done[id] = true
		if own:
			if _begun:
				came.emit(id, "")
				_mine.rpc_id(1, id)
		elif world.hosting and not first.has(id):
			_note(id, _who() if _begun else "", _begun)
		elif not world.hosting and _begun and not first.has(id):
			_done.erase(id)              # the host says who it was, in a moment
	_begun = true


func _who() -> String:
	if world.players.size() < 2:
		return Net.name_of(Net.my_id())
	return Net.name_of(_asked[0]) if Time.get_ticks_msec() - int(_asked[1]) < LATELY and world.players.has(_asked[0]) else ""


func _note(id: String, who: String, news: bool) -> void:
	first[id] = [who, Clock.day()]
	_tell.rpc(id, who, Clock.day(), news)


@rpc("authority", "reliable", "call_local")
func _tell(id: String, who: String, day: int, news: bool) -> void:
	first[id] = [who, day]
	if DeedList.row(id).is_empty() or DeedList.is_own(DeedList.row(id)):
		return
	_done[id] = true
	if news:
		came.emit(id, who if world.players.size() > 1 else "")


@rpc("authority", "reliable")
func _all(those: Dictionary) -> void:
	first = those


## Somebody's own first. The world remembers whoever was first of all.
@rpc("any_peer", "reliable", "call_local")
func _mine(id: String) -> void:
	if not multiplayer.is_server() or first.has(id):
		return
	var one := DeedList.row(id)
	if one.is_empty() or not DeedList.is_own(one):
		return
	first[id] = [Net.name_of(Net.sender()), Clock.day()]
	_told_first.rpc(id, first[id])


@rpc("authority", "reliable", "call_remote")
func _told_first(id: String, row: Array) -> void:
	first[id] = row


## Who did it first and when, for the page. "" when nobody wrote it down.
func by(id: String) -> String:
	var row: Array = first.get(id, [])
	if row.is_empty() or String(row[0]).is_empty():
		return ""
	return "%s, day %d" % row
