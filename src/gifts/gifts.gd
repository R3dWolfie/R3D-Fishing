class_name Gifts
extends Node3D
## Presents: wrapped by hand, given from paw to paw, or set down with a tag that says who it's
## for. The host keeps what stands in the world. Whoever lets go of one writes that down until the
## host has it, and whoever gets one writes down that they've had it. So a present is there exactly
## once, however often a message comes and whoever leaves when.

const REACH := 3.6                     # from your eyes to a present, or to where it goes
const TAP := 0.28                      # shorter than this is a click
const OPEN_FOR := 1.05                 # seconds of holding until the paper is off
const MOST_PEOPLE := 60
const LISTED := 8                      # people who are away, in the choice of names
const KEPT := 600                      # how many settled tickets the host remembers
const ISLANDERS := "the islanders"

var together: Together
var people := {}                       # token -> [name, when they were last here]
var here := {}                         # peer -> token, the same for everyone
var settled: Array = []                # host: tickets that were answered with yes
var parcels := {}                      # host: ticket -> {to, present, open, from}
var mornings := {}                     # host: token -> day of their last present from the islanders
var tree := WinterTree.new()
var paper := 0                         # for the box in our paws
var pattern := 0
var _to := ""                          # who the next one is for, "" for anyone
var _picked := false                   # we chose that ourselves
var _looked := ""                      # the friend we looked at last
var _look_wait := 0.0
var _hold := 0.0
var _hold_on := ""
var _spent := false                    # this press has had its effect
var _ring := HoldRing.new()
var _ring_for := 0.0
var _site := {}
var _site_wait := 0.0
var _ghost := MeshInstance3D.new()
var _ghost_mat := ShaderMaterial.new()
var _ghost_for := ""
var _wait := 0.0
var _tick := 0.0
var _glow_wait := 0.0
var _clock := 0.0
var record_near := false               # a record is playing by us: the world's own music waits
var _music: AudioStreamPlayer3D
var _turning := {}                     # the record we hear, as _records() has it
var _notes: Array[MeshInstance3D] = []
var _string := MeshInstance3D.new()
var _string_mat := ShaderMaterial.new()
var _string_for := 0.0
var _slow := 0.0
var _sent := {}                        # requests on their way: what it is about -> until


func _ready() -> void:
	tree.gifts = self
	Net.ended.connect(func(_why: String) -> void:
		people = {} if not multiplayer.is_server() else people
		here = {}
		_sent.clear()
		_site = {}
		FairyLights.from = {}
		_turning = {}
		record_near = false
		if _music != null:
			_music.stop()
		_ghost.visible = false
		for node in get_children():
			if node is PresentPop:
				node.queue_free())
	Net.roster_changed.connect(_people_changed)
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_ring.hide()
	layer.add_child(_ring)
	var front := ShaderMaterial.new()
	front.shader = preload("res://shaders/ghost_depth.gdshader")
	_ghost_mat.shader = preload("res://shaders/ghost.gdshader")
	_ghost_mat.render_priority = 1
	front.next_pass = _ghost_mat
	_ghost.material_override = front
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.top_level = true
	_ghost.visible = false
	add_child(_ghost)
	_string_mat.shader = preload("res://shaders/ghost.gdshader")
	_string.material_override = _string_mat
	_string.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_string.top_level = true
	_string.visible = false
	add_child(_string)


func reset() -> void:
	people = {}
	settled = []
	parcels = {}
	mornings = {}


func save_state() -> Dictionary:
	return {"people": people.duplicate(true), "settled": settled.duplicate(), "parcels": parcels.duplicate(true), "mornings": mornings.duplicate()}


func load_state(data: Variant) -> void:
	reset()
	if data is not Dictionary:
		return
	var rows: Variant = data.get("people")
	if rows is Dictionary:
		for token: Variant in rows:
			var row: Variant = rows[token]
			if Pairs._is_token(token) and row is Array and row.size() == 2 and row[0] is String:
				people[token] = [Pairs._name(row[0]), int(row[1])]
	var done: Variant = data.get("settled")
	if done is Array:
		settled = done.filter(func(t: Variant) -> bool: return t is String and HandOver._is_ticket(t)).slice(-KEPT)
	var waiting: Variant = data.get("parcels")
	if waiting is Dictionary:
		for ticket: Variant in waiting:
			var row: Variant = waiting[ticket]
			if HandOver._is_ticket(str(ticket)) and row is Dictionary and row.has_all(["to", "present", "open"]) and Present.is_one(row.present):
				parcels[ticket] = row
	var had: Variant = data.get("mornings")
	if had is Dictionary:
		for token: Variant in had:
			if token is String and (had[token] is int or had[token] is float):
				mornings[token] = int(had[token])


# ------------------------------------------------------------------ who there is

func _people_changed() -> void:
	if not Net.active or not multiplayer.is_server():
		return
	here = {}
	for peer: int in Net.roster:
		var token := Pets.owner_token(peer)
		if not token.is_empty() and (peer != 1 or not Net.dedicated):
			here[peer] = token
			people[token] = [Pairs._name(Net.name_of(peer)), int(Time.get_unix_time_from_system())]
	while people.size() > MOST_PEOPLE:
		var oldest := ""
		for token: String in people:
			if token not in here.values() and (oldest.is_empty() or people[token][1] < people[oldest][1]):
				oldest = token
		if oldest.is_empty():
			break
		people.erase(oldest)
	_who_is_here.rpc(people, here)


@rpc("authority", "reliable", "call_local")
func _who_is_here(all: Dictionary, now: Dictionary) -> void:
	people = all
	here = now


## Everyone it could be for, the likeliest first: [token, name].
func choices() -> Array:
	var out: Array = []
	var me := Present.my_token()
	var add := func(token: String, name_: String) -> void:
		if token and token != me and not out.any(func(row: Array) -> bool: return row[0] == token):
			out.append([token, name_])
	var pair := Pairs.mine()
	if not pair.is_empty():
		var other := "b" if pair.a == me else "a"
		add.call(pair[other], people.get(pair[other], [pair[other + "n"]])[0])
	if people.has(_looked):
		add.call(_looked, people[_looked][0])
	for token: String in here.values():
		if people.has(token):
			add.call(token, people[token][0])
	var away := people.keys().filter(func(token: String) -> bool: return token not in here.values())
	away.sort_custom(func(a: String, b: String) -> bool: return people[a][1] > people[b][1])
	for token: String in away.slice(0, LISTED):
		add.call(token, people[token][0])
	out.append(["", "anyone"])
	return out


## Who the one in our paws is for.
func addressee() -> Array:
	var list := choices()
	if _picked:
		for row: Array in list:
			if row[0] == _to:
				return row
	return list[0]


static func _next(list: Array, token: String) -> Array:
	var at := list.find_custom(func(row: Array) -> bool: return row[0] == token)
	return list[(at + 1) % list.size()]


# ------------------------------------------------------------------ the box in our paws

## Papers we could use: plain, and one for each flower in the pack.
func papers() -> Array:
	var out := [Present.PLAIN]
	for i in Items.FLOWERS.size():
		if Save.count(Items.FLOWERS[i]) > 0:
			out.append(i + 1)
	return out


## Puts it in, closes the lid and ties the bow. All of it happens in our own pack.
func wrap(item: String, n: int) -> void:
	var p := together.world.me
	n = mini(n, HandOver.most(item))
	if p == null or n < 1 or not Present.fits(item) or Save.count(Present.BOX) < 1:
		return
	var used := paper if paper in papers() else Present.PLAIN
	var id := Cookbook.pack_id(item)
	var cost := {Present.BOX: 1, id: n}
	if used != Present.PLAIN:
		var flower: String = Items.FLOWERS[used - 1]
		if flower == id and n >= Save.count(id):
			if n > 1:
				cost[id] = n                 # the last one goes on the paper
				n -= 1
			else:
				used = Present.PLAIN
		else:
			cost[flower] = int(cost.get(flower, 0)) + 1
	var caught: Array = []
	if not Save.has_all(cost):
		return
	var after: Dictionary = Save.pack.duplicate()
	for part: String in cost:
		if after.has(part):
			after[part] = int(after[part]) - int(cost[part])
			if after[part] <= 0:
				after.erase(part)
	after["present"] = 1
	if Save.slots_used(after) > Save.slots():
		together.noted.emit("Your pack is full")
		return
	if not Save.take(cost, caught):
		return
	var fish: Dictionary = caught[0] if not caught.is_empty() else {}
	var made := Present.pack(item, n, fish, used, pattern, Present.my_token(), Net.name_of(Net.my_id()) if Net.active else Save.player_name)
	Save.give({made: 1})
	PetPayments._save_pack()
	p.hold_item(made)
	Sfx.play("wrap", -5.0, randf_range(0.96, 1.06))
	together.noted.emit("Wrapped: %s" % HandOver.words(item, n))
	Save.tally_up("wrapped")


## The line above the hotbar.
func keys(p: Player) -> String:
	if p.held != "item" or p.swimming or p.sitting:
		return ""
	if p.held_item == Present.BOX:
		var many := papers().size() > 1
		return "LMB  Put something in    R  Other pattern%s" % ("    RMB  Other paper" if many else "")
	if Present.is_one(p.held_item):
		var out := "Hold LMB  Open it"
		if Present.mine(p.held_item):
			return "LMB  Set it down    %s%s" % [out, "    R  Somebody else" if choices().size() > 1 else ""]
		return "LMB  Set it down    %s    R  Shake it" % out
	return ""


## Our keys for a box or a present in the paws. What you look at keeps its own E.
func held(h: Hands, delta: float) -> bool:
	var p := h.player
	if p.held != "item" or p.swimming or p.sitting:
		_hold = 0.0
		return false
	if p.held_item == Present.BOX:
		if Controls.tapped("turn"):
			pattern = (pattern + 1) % Present.PATTERNS.size()
			Sfx.play("click", -12.0, 1.2)
		elif Controls.tapped("pick_piece") and papers().size() > 1:
			var list := papers()
			paper = list[(list.find(paper) + 1) % list.size()]
			Sfx.play("click", -12.0, 1.3)
		elif Controls.tapped("reel"):
			h.wants_panel.emit("wrap", 0)
		return false
	if not Present.is_one(p.held_item):
		_hold = 0.0
		return false
	var present := p.held_item
	_look_for_place(p, delta)
	if not _site.is_empty() and h.prompt.is_empty():
		var row := _tag_for(present)
		h.prompt = "For %s" % row[1] if _site.why.is_empty() else str(_site.why)
	if Controls.tapped("turn"):
		if Present.mine(present):
			_to = _next(choices(), addressee()[0])[0]
			_picked = true
			Sfx.play("click", -12.0, 1.15)
		else:
			shake(present)
	if Controls.tapped("reel"):
		_hold = 0.0
		_hold_on = present
		_spent = false
	if _hold_on != present:
		return false
	if Controls.held("reel"):
		_hold += delta
		if _hold > TAP and not _spent:
			_show_ring((_hold - TAP) / OPEN_FOR)
			if _hold >= TAP + OPEN_FOR:
				_spent = true
				open_mine(present)
		return _hold > TAP
	_hold_on = ""
	if not _spent and _hold <= TAP:
		set_down(p, present)
	return false


## The same on a ship we stand on. E stays the ship's and so does RMB, but for the colour of the paper.
func aboard(h: Hands, delta: float) -> bool:
	var p := h.player
	var ours := keys(p) if p.deck.up else ""
	if ours.is_empty():
		return false
	if p.held_item == Present.BOX and papers().size() > 1 and Controls.tapped("pick_piece"):
		return not held(h, delta)
	h._ship()
	var theirs := h.prompt
	h.prompt = ""
	held(h, delta)
	h.prompt = "\n".join([h.prompt, theirs].filter(func(line: String) -> bool: return not line.is_empty()))
	h.keys = ours
	return true


func _tag_for(present: String) -> Array:
	return addressee() if Present.mine(present) else [Present.my_token(), "you"]


func shake(present: String) -> void:
	Sfx.play("rattle", -6.0, randf_range(0.92, 1.08))
	if together.world.me != null:
		together.world.me.swing()
	together.noted.emit(Present.rattle(Present.read(present)))


func _show_ring(part: float) -> void:
	_ring.show_value(part)
	_ring_for = 0.1


# ------------------------------------------------------------------ setting it down

func _look_for_place(p: Player, delta: float) -> void:
	_site_wait -= delta
	if _site_wait > 0.0:
		return
	_site_wait = 0.06
	_site = {}
	if p.boat() != null:
		_site = GiftsAboard.site(p, p.boat())
		return
	var eye := p.eye()
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + p.look_basis() * Vector3.FORWARD * REACH, p.collision_mask)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.6:
		return
	var base := together.world.base
	var pos := Vector3(snappedf(hit.position.x, 0.05), hit.position.y, snappedf(hit.position.z, 0.05))
	var table := base.table_at(pos)
	pos.y = Base.top_of(table) if table != null else base._surface_under(pos)
	if absf(pos.y - hit.position.y) > 0.4:
		return
	var yaw := atan2(pos.x - eye.x, pos.z - eye.z)
	_site = {"pos": pos, "yaw": yaw, "why": base.why_not(Present.KIND, Vector3i.ZERO, 0, pos, yaw)}


func set_down(p: Player, present: String) -> void:
	_site_wait = 0.0
	_look_for_place(p, 0.0)
	if _site.is_empty() or _wait > 0.0:
		return
	if not str(_site.why).is_empty():
		together.noted.emit(_site.why)
		return
	var ticket := _let_go(present)
	if ticket.is_empty():
		return
	_wait = 0.25
	p.swing()
	_ask_down.rpc_id(1, ticket, present, _site.ship.id if _site.has("ship") else 0, _site.pos, _site.yaw, _tag_for(present)[0])


## Out of the pack and into the book, in one go. The ticket, or "" when we don't have it.
func _let_go(present: String) -> String:
	if not Save.take({present: 1}):
		return ""
	var ticket := Crypto.new().generate_random_bytes(12).hex_encode()
	_book(together.world.isles.world_id).out[ticket] = present
	PetPayments._save_pack()
	return ticket


static func _book(key: String) -> Dictionary:
	return Save.gift_book.get_or_add(key, {"out": {}, "had": []})


## `on` is the ship it goes on, 0 for ashore. Then `pos` and `yaw` are in that ship's space.
@rpc("any_peer", "reliable", "call_local")
func _ask_down(ticket: String, present: String, on: int, pos: Vector3, yaw: float, for_who: String) -> void:
	if not multiplayer.is_server() or not Net.active or not HandOver._is_ticket(ticket):
		return
	var peer := Net.sender()
	if ticket in settled:
		_answer.rpc_id(peer, ticket, true, "")
		return
	var why := _why_not_down(peer, present, on, pos, yaw)
	if why.is_empty() and for_who and not people.has(for_who) and not _their_other_half(peer, for_who):
		why = "Nobody here knows that name. R picks another"        # never quietly for anyone
	if why:
		_answer.rpc_id(peer, ticket, false, why)
		return
	var token := Pets.owner_token(peer)
	var data := {"present": present, "for": for_who, "for_name": _name_of(for_who, peer), "by": token, "by_name": Pairs._name(Net.name_of(peer))}
	_stand(data, pos, fposmod(yaw, TAU), world_ship(on))
	_settle(ticket)
	together.world.save_world()
	_answer.rpc_id(peer, ticket, true, "")


func world_ship(on: int) -> Ship:
	return together.world.shipyard.ships.get(on)


func _why_not_down(peer: int, present: String, on: int, pos: Vector3, yaw: float) -> String:
	var world := together.world
	var p: Player = world.players.get(peer)
	if p == null or not pos.is_finite() or not is_finite(yaw) or p.frozen or p.asleep or Pets.owner_token(peer).is_empty():
		return "Give it a moment"
	if not Present.learn(present) or not _fair(present):
		return "That isn't a present"
	if world.base.power.limited(peer, "present", 0.18):
		return "Give it a moment"
	if on != 0:
		return GiftsAboard.why_not_down(world, p, on, pos, yaw)
	if p.eye().distance_to(pos) > REACH + 0.9:
		return "Come a little closer"
	return world.base.why_not(Present.KIND, Vector3i.ZERO, 0, pos, yaw)


## A fish inside has to be one that could have been caught.
func _fair(present: String) -> bool:
	var it := Present.read(present)
	if it.is_empty():
		return false
	if it.weight > 0.0 or str(it.item).begins_with("catch:"):
		return not together.world.base.kitchen._checked_fish(it.item, _record(it)).is_empty()
	return true


static func _record(it: Dictionary) -> Dictionary:
	return {"fish_id": str(it.item).trim_prefix("catch:"), "weight": it.weight, "value": it.value}


func _their_other_half(peer: int, token: String) -> bool:
	var me := Pets.owner_token(peer)
	for row: Dictionary in together.pairs.book.values():
		if row.a == me and row.b == token or row.b == me and row.a == token:
			return true
	return false


func _name_of(token: String, by_peer := 0) -> String:
	if token.is_empty():
		return ""
	if people.has(token):
		return people[token][0]
	var me := Pets.owner_token(by_peer)
	for row: Dictionary in together.pairs.book.values():
		if row.a == me and row.b == token:
			return row.bn
		if row.b == me and row.a == token:
			return row.an
	return "Someone"


func _stand(data: Dictionary, pos: Vector3, yaw: float, ship: Ship = null) -> void:
	if ship != null:
		GiftsAboard.stand(ship, data, pos, yaw)
		return
	var base := together.world.base
	base._add.rpc(base._next_id, Present.KIND, Vector3i.ZERO, 0, pos, yaw, data, true)


func _settle(ticket: String) -> void:
	settled.append(ticket)
	while settled.size() > KEPT:
		settled.pop_front()


## The host has it, or it's ours again.
@rpc("authority", "reliable", "call_local")
func _answer(ticket: String, taken: bool, why: String) -> void:
	var out: Dictionary = _book(together.world.isles.world_id).out
	if not out.has(ticket):
		return
	var present: String = out[ticket]
	out.erase(ticket)
	if not taken:
		_back(present)
	PetPayments._save_pack()
	if why:
		together.noted.emit(why)


func _back(present: String) -> void:
	Present.learn(present)
	Save.give({present: 1})
	if together.world.me != null and together.world.me.held == "hand":
		together.world.me.hold_item(present)


# ------------------------------------------------------------------ one that stands there

## What you may do with it: "open", "back" for the giver, or "".
static func may(data: Dictionary, token: String) -> String:
	if data.get("by", "") == token and token:
		return "back" if data.get("for", "") != token else "open"
	return "open" if data.get("for", "") in ["", token] else ""


static func tag_words(data: Dictionary, token := "") -> PackedStringArray:
	var to: String = data.get("for", "")
	var for_ := "For anyone" if to.is_empty() else ("For you" if to == token else "For %s" % data.get("for_name", "Someone"))
	var giver: String = Present.read(data.get("present", "")).get("name", "")
	var from := "from you" if data.get("by", "") == token and token and to != token else "from %s" % (giver if giver else data.get("by_name", "Someone"))
	return PackedStringArray([for_, from])


## Hands: looking at a present.
func use(h: Hands, p: Base.Piece, _go: bool) -> bool:
	return _at_one(h, p.data, 0, p.id, p.parts.get("box"))


func use_aboard(h: Hands, ship: Ship, room: Cabin.Room) -> bool:
	return _at_one(h, room.data, ship.id, room.id, GiftsAboard.box_of(ship.cabin, room.id))


func _at_one(h: Hands, data: Dictionary, ship: int, id: int, box: Node3D) -> bool:
	if h.player.building():
		return false                       # the hammer has its own R and X
	var token := Present.my_token()
	var can := may(data, token)
	h.prompt = ", ".join(tag_words(data, token))
	var delta := get_physics_process_delta_time()
	var on := "%d:%d" % [ship, id]
	if float(_sent.get(on, 0.0)) > _clock:
		return true
	match can:
		"back":
			h.prompt += "\nE  Take it back" + ("    R  For somebody else" if choices().size() > 1 else "")
			h.keys = ""
			if Controls.tapped("interact"):
				if Save.room_for({"present": 1}):
					_sent[on] = _clock + 1.5
					_ask_take.rpc_id(1, ship, id, false)
				else:
					together.noted.emit("Your pack is full")
			elif Controls.tapped("turn"):
				_ask_name.rpc_id(1, ship, id, _next(choices(), data.get("for", ""))[0])
				Sfx.play("click", -12.0, 1.15)
			return true
		"open":
			h.prompt += "\nHold E  Open it"
	h.prompt += ("    " if h.prompt.contains("\n") else "\n") + "R  Shake it"
	h.keys = ""
	if Controls.tapped("turn"):
		shake(data.present)
		_wiggle(box, 0.35)
	if can.is_empty():
		return true
	if Controls.tapped("interact"):
		_hold = 0.0
		_hold_on = on
		_spent = false
	if _hold_on == on and Controls.held("interact") and not _spent:
		_hold += delta
		_show_ring(_hold / OPEN_FOR)
		_wiggle(box, 0.12)
		if _hold >= OPEN_FOR:
			_spent = true
			var why := Present.why_not_open(Present.read(data.present))
			if why:
				together.noted.emit(why)
			else:
				_sent[on] = _clock + 1.5
				_ask_take.rpc_id(1, ship, id, true)
	return true


func _wiggle(box: Node3D, seconds: float) -> void:
	if box == null or box.has_meta("wiggles"):
		return
	box.set_meta("wiggles", true)
	var tween := box.create_tween()
	for i in maxi(2, roundi(seconds / 0.06)):
		tween.tween_property(box, "rotation:z", 0.07 if i % 2 else -0.07, 0.05)
	tween.tween_property(box, "rotation:z", 0.0, 0.05)
	tween.tween_callback(box.remove_meta.bind("wiggles"))


## The host: what stands there under that number, ashore (`on` 0) or on a ship: {data, pos, yaw, far}.
func _find(who: Player, on: int, id: int) -> Dictionary:
	if who == null:
		return {}
	if on != 0:
		return GiftsAboard.find(together.world, who, on, id)
	var p: Base.Piece = together.world.base.pieces.get(id)
	return {} if p == null or p.kind != Present.KIND else {"data": p.data, "pos": p.pos, "yaw": p.yaw, "far": who.eye().distance_to(p.pos + Vector3.UP * 0.2)}


## Opened by whoever it's for, or taken back by whoever gave it. From here it's on its way to them.
@rpc("any_peer", "reliable", "call_local")
func _ask_take(on: int, id: int, open: bool) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var world := together.world
	var token := Pets.owner_token(peer)
	var who: Player = world.players.get(peer)
	var it := _find(who, on, id)
	if it.is_empty() or token.is_empty() or who.frozen or who.asleep:
		return
	if world.base.power.limited(peer, "present", 0.18) or it.far > REACH + 0.9:
		_note.rpc_id(peer, "Come a little closer")
		return
	var data: Dictionary = it.data
	if may(data, token) != ("open" if open else "back"):
		_note.rpc_id(peer, "That one is for %s" % data.get("for_name", "somebody else") if data.get("for", "") else "That one isn't yours")
		return
	var ticket := Crypto.new().generate_random_bytes(12).hex_encode()
	var present: String = data.present
	parcels[ticket] = {"to": token, "present": present, "open": open, "from": data.get("by_name", "")}
	if on != 0:
		GiftsAboard.changed(world, on, id, true)
	else:
		world.base._remove.rpc(id)
	world.save_world()
	if open:
		_popped.rpc(peer, present, on, it.pos, it.yaw)
	_parcel.rpc_id(peer, world.isles.world_id, ticket, present, open)
	if open and data.get("by", "") and data.by != token:
		for other: int in here:
			if here[other] == data.by:
				_note.rpc_id(other, "%s opened your present" % Net.name_of(peer))


@rpc("any_peer", "reliable", "call_local")
func _ask_name(on: int, id: int, token: String) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var world := together.world
	var it := _find(world.players.get(peer), on, id)
	if it.is_empty() or it.data.get("by", "") != Pets.owner_token(peer) or world.base.power.limited(peer, "present name", 0.12):
		return
	if it.far > REACH + 1.2 or token and not people.has(token) and not _their_other_half(peer, token):
		return
	it.data["for"] = token
	it.data["for_name"] = _name_of(token, peer)
	if on != 0:
		GiftsAboard.changed(world, on, id, false)
	else:
		world.base._tell(world.base.pieces[id])


## It's ours. Written down first, so hearing it twice changes nothing.
@rpc("authority", "reliable", "call_local")
func _parcel(key: String, ticket: String, present: String, open: bool) -> void:
	var book := _book(key)
	if not book.had.has(ticket):
		book.had.append(ticket)
		while book.had.size() > 80:
			book.had.pop_front()
		var it := Present.read(present)
		if open and not it.is_empty() and it.item:
			_unpack(it, not together.world.players.has(Net.my_id()))
		else:
			_back(present)
			PetPayments._save_pack()
	_got.rpc_id(1, ticket)


@rpc("any_peer", "reliable", "call_local")
func _got(ticket: String) -> void:
	if multiplayer.is_server() and parcels.has(ticket) and parcels[ticket].to == Pets.owner_token(Net.sender()):
		parcels.erase(ticket)


# ------------------------------------------------------------------ opening

## One in our own paws: it's all in our own pack, the others only see it.
func open_mine(present: String) -> void:
	var it := Present.read(present)
	if it.is_empty() or Save.count(present) < 1:
		return
	var why := Present.why_not_open(it, present)
	if why:
		together.noted.emit(why)
		return
	if not Save.take({present: 1}):
		return
	_unpack(it, false)
	if Net.active:
		_show_open.rpc_id(1, present)


## What was in it, and some of the paper, into the pack. The words come when it lands in the paws.
func _unpack(it: Dictionary, quiet: bool) -> void:
	if it.item.begins_with("catch:"):
		together.world.base.kitchen._return_fish(_record(it))
	else:
		Save.give({it.item: int(it.n)})
	Save.give(Present.PAPER)
	PetPayments._save_pack()
	Save.tally_up("unwrapped")
	var said := Present.words(it)
	if it.name and it.by != Present.mark(Present.my_token()):
		said += " from %s" % it.name
	if quiet or Net.dedicated or DisplayServer.get_name() == "headless":
		together.noted.emit(said)
		_take_up(it.item)
	else:
		_landing = [said, it.item]


var _landing: Array = []               # said when the pop has brought it to our paws


func _land() -> void:
	if _landing.is_empty():
		return
	together.noted.emit(_landing[0])
	_take_up(_landing[1])
	Sfx.play("pickup", -6.0, 1.15)
	_landing = []


func _take_up(item: String) -> void:
	var me := together.world.me
	if me != null and Hotbar.fits(item) and not me.asleep and (me.boat() == null or me.deck.up) and (me.held == "hand" or me.held == "item"):
		me.hold_item(item)


@rpc("any_peer", "reliable", "call_local")
func _show_open(present: String) -> void:
	if multiplayer.is_server() and Net.active and Present.learn(present) and together.world.players.has(Net.sender()) and not together.world.base.power.limited(Net.sender(), "present show", 0.4):
		_popped.rpc(Net.sender(), present, 0, Vector3.INF, 0.0)


@rpc("authority", "reliable", "call_local")
func _popped(peer: int, present: String, on: int, pos: Vector3, yaw: float) -> void:
	if Net.dedicated or DisplayServer.get_name() == "headless":
		return
	var who: Player = together.world.players.get(peer)
	var ship := world_ship(on)
	var there := who.global_position if who != null and not pos.is_finite() else (ship.to_global(pos) if ship != null else pos)
	if who == null or together.world.me == null or on != 0 and ship == null or together.world.me.global_position.distance_to(there) > 60.0:
		if peer == Net.my_id():
			_land()
		return
	var pop := _pop(present)
	if pop == null:
		return
	pop.who = who
	pop.in_paws = not pos.is_finite()
	if who.local:
		pop.after = _land
	pop.ship = ship
	pop.spot = Transform3D(Basis(Vector3.UP, yaw), pos)
	add_child(pop)
	if pos.is_finite() and ship == null:
		pop.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)


func _pop(present: String) -> PresentPop:
	Present.learn(present)
	var it := Present.read(present)
	if it.is_empty():
		return null
	var pop := PresentPop.new()
	pop.it = it
	return pop


# ------------------------------------------------------------------ for neighbours and islanders

## [what, which, name] of whoever we look at who would take one, or [].
func _friend_ashore(p: Player) -> Array:
	var world := together.world
	for id: int in world.neighbours.homes:
		var actor: NeighbourActor = world.neighbours.actors.get(id)
		if (actor == null or actor.position.distance_squared_to(p.global_position) < 40.0) and world.neighbours.talk._at_actor(p.id, id, true):
			return ["home", id, NeighbourPeople.PEOPLE[world.neighbours.homes[id].who].name]
	for site: IsleSite in world.isles.sites.values():
		if site.actor != null and site.actor.global_position.distance_squared_to(p.global_position) < 40.0 and world.isles.quests._at_resident(p.id, site.index, true):
			return ["isle", site.index, IsleStories.PEOPLE[site.index].name]
	return []


## Hands: a present in the paws and somebody who lives here in front of us.
func to_them(h: Hands) -> bool:
	var p := h.player
	if p.held != "item" or not Present.is_one(p.held_item) or p.swimming or p.sitting:
		return false
	var them := _friend_ashore(p)
	if them.is_empty():
		return false
	h.prompt = "E  Give %s your present" % them[2]
	if Controls.tapped("interact") and _wait <= 0.0:
		_wait = 0.4
		var present := p.held_item
		var ticket := _let_go(present)
		if ticket:
			_ask_gift.rpc_id(1, ticket, present, them[0], them[1])
	return true


@rpc("any_peer", "reliable", "call_local")
func _ask_gift(ticket: String, present: String, what: String, which: int) -> void:
	if not multiplayer.is_server() or not Net.active or not HandOver._is_ticket(ticket):
		return
	var peer := Net.sender()
	if ticket in settled:
		_answer.rpc_id(peer, ticket, true, "")
		return
	if not Present.learn(present) or not _fair(present) or Present.read(present).item.is_empty():
		_answer.rpc_id(peer, ticket, false, "That isn't a present")
		return
	var item: String = Present.read(present).item
	var why := ""
	var line := ""
	if what == "home":
		var talk := together.world.neighbours.talk
		if not talk._can(peer) or not together.world.neighbours.homes.has(which) or not talk._at_actor(peer, which, false):
			why = "Move a little closer"
		else:
			var said := talk.unwrap(peer, which, item)
			why = said[0]
			line = said[1]
	elif what == "isle":
		var quests := together.world.isles.quests
		if which < 0 or which >= IsleStories.PEOPLE.size() or not quests._books.has(peer) or not quests._at_resident(peer, which, false):
			why = "Move a little closer"
		else:
			var said := quests.unwrap(peer, which, item)
			why = said[0]
			line = said[1]
	else:
		why = "Move a little closer"
	if why:
		_answer.rpc_id(peer, ticket, false, why)
		return
	_settle(ticket)
	together.world.save_world()
	_answer.rpc_id(peer, ticket, true, "")
	_unwrapped.rpc(what, which, present, line)


## They can't wait either: it's opened right there.
@rpc("authority", "reliable", "call_local")
func _unwrapped(what: String, which: int, present: String, line: String) -> void:
	if Net.dedicated:
		return
	var body: Critter = null
	var say := Callable()
	if what == "home":
		var actor: NeighbourActor = together.world.neighbours.actors.get(which)
		if actor != null:
			body = actor.critter
			say = actor.speak.bind(line)
	else:
		var site: IsleSite = together.world.isles.sites.get(which)
		if site != null and site.actor != null:
			body = site.actor.critter
			say = site.actor.say.bind(line)
	if body == null:
		return
	if DisplayServer.get_name() == "headless":
		say.call()
		return
	var pop := _pop(present)
	if pop == null:
		return
	pop.other = body
	pop.in_paws = true
	pop.after = say
	add_child(pop)


# ------------------------------------------------------------------ the cosy things

## E on a record player, a kettle, a bottle or a string of lights.
func ask(p: Base.Piece, what: String, n: int, item: String) -> void:
	if _wait > 0.0:
		return
	_wait = 0.2
	if item:
		if not Save.take({item: 1}):
			return
		var receipt := together.world.base._hold_payment({item: 1}, [])
		_ask_use.rpc_id(1, p.id, what, n, item, receipt)
	else:
		_ask_use.rpc_id(1, p.id, what, n, item, 0)


@rpc("any_peer", "reliable", "call_local")
func _ask_use(id: int, what: String, n: int, item: String, receipt: int) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var base := together.world.base
	var who: Player = together.world.players.get(peer)
	var p: Base.Piece = base.pieces.get(id)
	var why := ""
	if p == null or who == null or not CosyCorner.has(p.kind):
		why = "It's gone"
	elif not _near_enough(who, p):
		why = "Come a little closer"
	elif base.power.limited(peer, "cosy use", 0.15):
		why = "Give it a moment"
	elif (what == "gift_brew") != (receipt > 0) or (item.is_empty()) != (receipt == 0):
		why = "Check what you're holding"
	elif what == "gift_lights":
		if p.kind == CosyCorner.LIGHTS:
			p.data["on"] = not p.data.get("on", true)
	else:
		why = CosyCorner.change(self, peer, p.kind, p.data, what, n, item)
	if why.is_empty():
		base._tell(p)
	if receipt > 0:
		base._use_answer.rpc_id(peer, receipt, why)
	elif why:
		_note.rpc_id(peer, why)


func _near_enough(who: Player, p: Base.Piece) -> bool:
	if who.frozen or who.asleep:
		return false
	var at := p.pos + Vector3.UP * 0.5
	if p.kind == CosyCorner.LIGHTS:
		at = Geometry3D.get_closest_point_to_segment(who.eye(), p.pos, p.pos + FairyLights.reach(p.data))
		return who.eye().distance_to(at) < 8.5
	return who.eye().distance_to(at) < Hands.ARM + 1.2


## A warm cup, drunk where you stand.
@rpc("authority", "reliable", "call_local")
func _cup(leaf: String) -> void:
	if not CosyCorner.LEAVES.has(leaf):
		return
	Save.drink = minf(100.0, Save.drink + CosyCorner.SIP)
	var warm := Cosy.meal_seconds(CosyCorner.WARM)
	Save.buffs["warm"] = maxf(float(Save.buffs.get("warm", 0.0)), warm)
	Save.touch()
	Sfx.play("sip", -6.0)
	together.noted.emit("%s. Warm inside for %d min" % [CosyCorner.LEAVES[leaf][0], roundi(warm / 60.0)])


# Lights on a string

func hang(a: Vector3, b: Vector3, shape: int) -> String:
	var idea := Ideas.for_piece(FairyLights.KIND)
	if not Ideas.has(idea):
		return Ideas.price_text(idea)
	var base := together.world.base
	var pay := base.split_cost(Base.price(FairyLights.KIND, 0), together.world.me.global_position)
	if pay.is_empty():
		return "Not enough materials"
	Save.take(pay[0])
	if rpc_id(1, &"_ask_string", a, b, shape, pay[0], pay[1]) != OK:
		Save.give(pay[0])
		return "Could not reach the host"
	return ""


@rpc("any_peer", "reliable", "call_local")
func _ask_string(a: Vector3, b: Vector3, shape: int, paid: Dictionary, stock: Dictionary) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var world := together.world
	var base := world.base
	var who: Player = world.players.get(peer)
	var cost := Base.price(FairyLights.KIND, 0)
	if who == null or not Power.paid_for(cost, paid, stock):
		return
	var why := ""
	var from := -1
	var to := -1
	if not a.is_finite() or not b.is_finite() or who.frozen or who.asleep or who.eye().distance_to(b) > 7.5 or who.eye().distance_to(a) > FairyLights.LONGEST + 7.5:
		why = "Stand close to where you want to build"
	elif a.distance_to(b) > FairyLights.LONGEST + 0.05 or a.distance_to(b) < FairyLights.SHORTEST - 0.05:
		why = "The string doesn't reach"
	elif base.power.limited(peer, "string", 0.2):
		why = "Give it a moment"
	elif not Ideas.has(Ideas.for_piece(FairyLights.KIND)):
		why = Ideas.price_text(Ideas.for_piece(FairyLights.KIND))
	elif base.pieces.size() >= Base.MAX_PIECES:
		why = "This base is as big as it gets"
	else:
		from = FairyLights.anchor(world, a)
		to = FairyLights.anchor(world, b)
		if from < 0 or to < 0:
			why = "Nothing holds it there"
	if why.is_empty():
		var word: Variant = Net.ask_mods("on_build", [peer, FairyLights.KIND, a])
		why = word if word is String else ""
	if why.is_empty() and not base._pull(stock, who.global_position):
		why = "Someone else just used those materials"
	if why:
		base._refund.rpc_id(peer, paid, why)
		return
	base._add.rpc(base._next_id, FairyLights.KIND, Vector3i.ZERO, 0, a, 0.0, {"to": b - a, "a": from, "b": to, "shape": clampi(shape, 0, 2), "on": true, "build_cost": cost}, true)


## What hung from a piece that was just taken down goes along, into the same pack.
func came_loose(id: int, cost: Dictionary) -> void:
	var base := together.world.base
	for p: Base.Piece in base.pieces.values():
		if p.kind == FairyLights.KIND and id in FairyLights.ends(p.data):
			var back := base._refund_cost(p)
			for item: String in back:
				cost[item] = int(cost.get(item, 0)) + int(back[item])
			base._remove.rpc(p.id)


## A string whose wall went some other way comes down by itself.
func _loose_ends() -> void:
	var base := together.world.base
	for p: Base.Piece in base.pieces.values():
		if p.kind != FairyLights.KIND:
			continue
		for end: int in FairyLights.ends(p.data):
			if end > 0 and not base.pieces.has(end):
				var back := base._refund_cost(p)
				base._remove.rpc(p.id)
				var peer := _nearest(p.pos)
				if peer > 0:
					base._give.rpc_id(peer, back)
				break


func _nearest(at: Vector3) -> int:
	var best := 0
	var near := INF
	for p: Player in together.world.players.values():
		var d := Together.where(p).distance_squared_to(at)
		if d < near:
			near = d
			best = p.id
	return best


## The string as it would hang, while you look for the other end.
func string_ghost(a: Vector3, b: Vector3, shape: int, ok := true) -> void:
	if not a.is_finite() or not b.is_finite() or a.distance_to(b) < 0.1:
		_string.visible = false
		return
	var s := Soft.new()
	FairyLights.wire(s, b - a)
	FairyLights.lights(s, b - a, shape)
	string_shape(s.commit(), Transform3D(Basis.IDENTITY, a), ok)


## Also for one on a ship, which moves while we look.
func string_shape(mesh: Mesh, at: Transform3D, ok: bool) -> void:
	_string_for = 0.12
	_string.visible = true
	_string.mesh = mesh
	_string.global_transform = at
	_string_mat.set_shader_parameter("tone", Color(1.0, 0.93, 0.62) if ok else Color(1.0, 0.4, 0.35))


# Records

## Everything that plays, ashore and on a ship: {data, at, piece, ship, room}.
func _records() -> Array:
	var out: Array = []
	var pieces := together.world.base.pieces
	for id: int in CosyCorner.players.keys():
		var p: Base.Piece = CosyCorner.players[id]
		if not is_same(pieces.get(id), p):
			CosyCorner.players.erase(id)
		elif CosyCorner.playing(p.data) > 0:
			out.append({"data": p.data, "at": p.pos + Vector3.UP * 0.6, "piece": p, "ship": null})
	for ship: Ship in together.world.shipyard.ships.values():
		if ship.cabin == null:
			continue
		for room: Cabin.Room in ship.cabin.rooms.values():
			if room.kind == CosyCorner.RECORDS and CosyCorner.playing(room.data) > 0:
				out.append({"data": room.data, "at": ship.to_global(room.pos + Vector3.UP * 0.6), "piece": null, "ship": ship, "room": room})
	return out


func record_at(at: Vector3, reach: float) -> bool:
	return _records().any(func(row: Dictionary) -> bool: return row.at.distance_to(at) < reach)


## The nearest one plays for us, at the place in the record where everyone else is too.
func _listen(ear: Vector3) -> void:
	var best := {}
	var near := CosyCorner.HEARD
	var hull := CocoHull.ship_of(ear)
	for row: Dictionary in (_records() if not together.world.play.band.near else []):      # live music comes first
		# From the other side of a husk it's faint, and only right beside it.
		var room: Ship = row.ship if row.ship != null and row.ship.has_room() else null
		row["through"] = room != hull
		var d: float = row.at.distance_to(ear) * (CosyCorner.HUSK if row.through else 1.0)
		if d < near:
			near = d
			best = row
	record_near = not best.is_empty() and near < CosyCorner.HEARD * 0.75 and not best.through
	_turning = best
	if best.is_empty():
		if _music != null and _music.playing:
			_music.stop()
		return
	if _music == null:
		_music = AudioStreamPlayer3D.new()
		_music.bus = "Music"
		add_child(_music)
	_music.max_distance = CosyCorner.HEARD / (CosyCorner.HUSK if best.through else 1.0)
	_music.unit_size = 1.6 if best.through else (8.0 if hull != null else 4.0)      # even all through a round room
	_music.volume_db = -16.0 if best.through else (-9.0 if hull != null else -7.0)
	_music.attenuation_filter_cutoff_hz = 900.0 if best.through else 20500.0
	var tune := CosyCorner.playing(best.data)
	var stream := CosyCorner.stream(tune)
	var at := CosyCorner.needle(best.data)
	_music.global_position = best.at
	var off := absf(_music.get_playback_position() - at)
	if _music.stream != stream or not _music.playing or minf(off, stream.get_length() - off) > 0.40:
		_music.stream = stream
		_music.play(at)


## The record turns and notes float up, only for the one we hear.
func _turn(delta: float) -> void:
	var p: Base.Piece = _turning.get("piece")
	var ship: Ship = _turning.ship if is_instance_valid(_turning.get("ship")) else null
	var on := ship != null or p != null and is_instance_valid(p.node)
	for i in _notes.size():
		_notes[i].visible = on
	if not on:
		return
	var foot := p.node.global_transform if ship == null else ship.drawn() * Transform3D(Basis(Vector3.UP, _turning.room.yaw), _turning.room.pos)
	if ship != null:
		_music.global_position = foot * Vector3(0, 0.6, 0)      # it doesn't fall behind a ship that goes
	elif p.parts.has("disc"):
		p.parts.disc.rotation.y = fposmod(-Clock.now * 3.5, TAU)
	while _notes.size() < 3:
		var one := MeshInstance3D.new()
		one.mesh = CosyLooks.note(_notes.size())
		one.material_override = Scenery.material()
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(one)
		_notes.append(one)
	for i in _notes.size():
		var t := fposmod(Clock.now * 0.27 + i / 3.0, 1.0)
		var big := smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.70, 1.0, t))
		var out := Vector3(0.10 * sin(t * 6.0 + i * 2.0) + (i - 1) * 0.10, 0.80 + 0.62 * t, 0.16 + 0.26 * t)
		_notes[i].global_transform = Transform3D(foot.basis * Basis(Vector3.BACK, 0.35 * sin(t * 5.0 + i)).scaled(Vector3.ONE * maxf(0.001, big)), foot * out)


# ------------------------------------------------------------------ people who come and go

func send_to(peer: int) -> void:
	_who_is_here.rpc_id(peer, people, here)
	var token := Pets.owner_token(peer)
	for ticket: String in parcels:
		if parcels[ticket].to == token and token:
			_parcel.rpc_id(peer, together.world.isles.world_id, ticket, parcels[ticket].present, parcels[ticket].open)
	_open_book.rpc_id(peer, together.world.isles.world_id)


## What we let go of and never heard about: did the host get it?
@rpc("authority", "reliable", "call_local")
func _open_book(key: String) -> void:
	var out: Dictionary = _book(key).out
	if not out.is_empty():
		_did_you_get.rpc_id(1, out.keys().slice(0, 40))


@rpc("any_peer", "reliable", "call_local")
func _did_you_get(tickets: Array) -> void:
	if not multiplayer.is_server() or not Net.active or tickets.size() > 40:
		return
	for ticket: Variant in tickets:
		if ticket is String and HandOver._is_ticket(ticket):
			_answer.rpc_id(Net.sender(), ticket, ticket in settled, "")


@rpc("authority", "reliable", "call_local")
func _note(line: String) -> void:
	together.noted.emit(line)


## A present is as wide as it is long, so in our own paws it's held a bit further off than other things.
func pose(p: Player) -> void:
	if not p.local or p.held != "item" or not (p.held_item == Present.BOX or Present.is_one(p.held_item)) or p._view_tool.mesh == null:
		return
	var it := p._view_tool
	var middle := it.position + it.basis * it.mesh.get_aabb().get_center()
	it.scale *= 0.70
	it.position = middle + Vector3(-0.045, -0.005, -0.06) - it.basis * it.mesh.get_aabb().get_center()


func _process(delta: float) -> void:
	_clock += delta
	_wait -= delta
	_ring_for -= delta
	if _ring_for <= 0.0:
		_ring.show_value(-1.0)
	var me := together.world.me
	if _site.has("ship") and not is_instance_valid(_site.ship) or not _site.is_empty() and _site.get("ship") != (me.boat() if me != null else null):
		_site = {}                         # we got on or off
	var show: bool = me != null and not _site.is_empty() and _site.pos.is_finite() and me.held == "item" and Present.is_one(me.held_item) and not me.frozen and not me.asleep and not Controls.menu_open and not Controls.clean
	_ghost.visible = show
	if show:
		if _ghost_for != me.held_item:
			_ghost_for = me.held_item
			_ghost.mesh = Items.mesh_of(me.held_item)
		var place := Transform3D(Basis(Vector3.UP, _site.yaw), _site.pos)
		_ghost.global_transform = _site.ship.drawn() * place if _site.has("ship") else place
		_ghost_mat.set_shader_parameter("tone", Color(0.45, 1.0, 0.85) if str(_site.why).is_empty() else Color(1.0, 0.4, 0.35))
	elif me == null or me.held != "item" or not Present.is_one(me.held_item):
		_site = {}
	if not FairyLights.from.is_empty() and (me == null or not me.building() or me.hands.builder.kind != FairyLights.KIND):
		FairyLights.from = {}
	if me != null and me.held == "item" and me.held_item == Present.BOX and not Net.dedicated:
		me._view_tool.mesh = PresentLooks.empty(paper if paper in papers() else 0, pattern)
	_look_wait -= delta
	if me != null and _look_wait <= 0.0 and together.world.players.size() > 1:
		_look_wait = 0.5
		var friend := together.friend_at(me, 9.0)
		if friend != null and here.has(friend.id):
			_looked = here[friend.id]
	_string_for -= delta
	if _string_for <= 0.0:
		_string.visible = false
	if not Net.dedicated:
		_turn(delta)
		_slow -= delta
		if _slow <= 0.0:
			_slow = 5.0
			CosyCorner.seasons(together.world.base)
	_glow_wait -= delta
	if _glow_wait <= 0.0 and not Net.dedicated:
		_glow_wait = 0.3
		var eye := get_viewport().get_camera_3d()
		if eye != null:
			GiftThings.glow(eye.global_position)
			_listen(eye.global_position)
	if not Net.active or not multiplayer.is_server():
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 2.0
		tree.morning()
		_loose_ends()
