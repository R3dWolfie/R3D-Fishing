class_name Washer
extends Node3D
## The dishwasher. With one that works, a table is cleared in one go, and the plates are in your paws
## until you put them in. Whoever clears tables does several on one round and has nothing to scrub.
## Each clean plate lets somebody with a tray take one more from the pass. Without a dishwasher
## nothing of this exists and clearing is what it always was.
##   data.dish   {dirty, inside, clean, t, at, on}

const ROOM := 16                    # dirty ones that wait
const LOAD := 8                     # washed at once
const CLEAN := 12
const SOON := 5.0                   # it waits this long for more, unless it's nearly full
const WASH := 13.0
const PAWS := 8
const PILE := 6                     # what somebody on the staff carries
const KEPT := 100.0                 # seconds until plates nobody brings are put away
const FAR := 30.0

var lively: Lively
var cafe: Cafe
var carried := {}                   # peer -> [how many, since when]
var _stacks := {}                   # peer -> node


func reset() -> void:
	carried.clear()
	for peer: int in _stacks:
		if is_instance_valid(_stacks[peer].node):
			_stacks[peer].node.queue_free()
	_stacks.clear()


func forget(peer: int) -> void:
	carried.erase(peer)


func send_to(peer: int) -> void:
	for other: int in carried:
		_carries.rpc_id(peer, other, carried[other][0])


static func state(p: Base.Piece) -> Dictionary:
	return p.data.get("dish", {})


static func has(p: Base.Piece, what: String) -> int:
	return int(state(p).get(what, 0))


static func age(p: Base.Piece) -> float:
	var row := state(p)
	return float(row.get("t", 0.0)) + (maxf(0.0, Clock.now - float(row.get("at", Clock.now))) if row.get("on", false) else 0.0)


## The one of this restaurant that takes plates right now, null for none.
func working(id: int) -> Base.Piece:
	if id <= 0:
		return null
	for p: Base.Piece in lively.of_place(LivelyData.WASHER, id):
		if has(p, "dirty") < ROOM and Lively.why(cafe.world.base.power, p).is_empty():
			return p
	return null


# ------------------------------------------------------------------ on the host

func advance(p: Base.Piece) -> bool:
	var row: Dictionary = p.data.get_or_add("dish", {})
	var changed := false
	if has(p, "inside") > 0 and age(p) >= WASH:
		row["clean"] = mini(CLEAN, has(p, "clean") + has(p, "inside"))
		row["inside"] = 0
		row["t"] = 0.0
		row["on"] = false
		p.data["done_at"] = Clock.now
		changed = true
	var put := Clock.now - float(p.data.get("put_at", 0.0))
	var starts := has(p, "inside") == 0 and has(p, "dirty") > 0 and (has(p, "dirty") >= LOAD - 2 or put > SOON or put < 0.0) and Clock.now - float(p.data.get("done_at", -9.0)) > 2.5
	var on := lively.sparks(p, has(p, "inside") > 0 or starts)
	if on and starts:
		row["inside"] = mini(LOAD, has(p, "dirty"))
		row["dirty"] = has(p, "dirty") - int(row.inside)
		row["t"] = 0.0
		row["at"] = Clock.now
		row["on"] = true
		changed = true
	elif on != bool(row.get("on", false)):
		row["t"] = age(p)
		row["at"] = Clock.now
		row["on"] = on
		changed = true
	return lively.changed(p) or changed


func tick(_delta: float) -> void:
	for peer: int in carried.keys():
		var who: Player = cafe.world.players.get(peer)
		if who == null or Clock.now > float(carried[peer][1]) + KEPT or Clock.now < float(carried[peer][1]):
			_paws(peer, 0)


func _paws(peer: int, n: int) -> void:
	_carries.rpc(peer, n)


@rpc("authority", "reliable", "call_local")
func _carries(peer: int, n: int) -> void:
	if n <= 0:
		carried.erase(peer)
	else:
		carried[peer] = [n, Clock.now]


## Somebody took plates off a table.
func cleared(peer: int, id: int, n: int) -> void:
	if n > 0 and working(id) != null:
		_paws(peer, mini(PAWS, int(carried.get(peer, [0])[0]) + n))


func put(peer: int, p: Base.Piece) -> String:
	var n := mini(int(carried.get(peer, [0])[0]), ROOM - has(p, "dirty"))
	if n <= 0:
		return "It's full. Wait for the steam" if carried.has(peer) else "-"
	load_in(p, n)
	_paws(peer, int(carried[peer][0]) - n)
	return ""


func load_in(p: Base.Piece, n: int) -> void:
	var row: Dictionary = p.data.get_or_add("dish", {})
	row["dirty"] = mini(ROOM, has(p, "dirty") + n)
	p.data["put_at"] = Clock.now


## Is there a clean plate for one more on a tray?
func spare(id: int) -> int:
	var n := 0
	for p: Base.Piece in lively.of_place(LivelyData.WASHER, id) if id > 0 else []:
		n += has(p, "clean")
	return n


func spend(id: int) -> bool:
	for p: Base.Piece in lively.of_place(LivelyData.WASHER, id) if id > 0 else []:
		if has(p, "clean") > 0:
			state(p).clean = has(p, "clean") - 1
			cafe.world.base._tell(p)
			return true
	return false


# ------------------------------------------------------------------ people who work here

const STEPS := ["to_table", "wipe", "to_washer"]


## Whoever serves and has nothing to bring, in a place where nobody is there to clear.
func helps(c: Dictionary) -> bool:
	return working(c.place) != null and cafe.staff._duty(c.place, "clear").is_empty() and cafe.left.values().any(func(row: Dictionary) -> bool: return row.place == c.place and float(row.t) > 2.5 and String(row.gift).is_empty())


## A table is wiped, with `n` plates of it in their paws. True when this knows what's next: another
## table, or the dishwasher.
func after_table(c: Dictionary, s: CafeSite, n: int) -> bool:
	var p := working(c.place)
	if p == null:
		return false
	c["pile"] = int(c.get("pile", 0)) + n
	if c.pile < PILE and c.pile > 0:
		var best := {}
		for row: Dictionary in cafe.left.values():
			if row.place == c.place and float(row.t) > 1.0 and (best.is_empty() or row.t > best.t) and not cafe.staff._spoken_table(c, row.table):
				best = row
		if not best.is_empty() and cafe.staff._go_beside(c, s, s.place(best.key)):
			c.task = {"table": best.table, "at": best.at}
			cafe.staff._set_act(c, "carry", pile(c))
			cafe.staff._next(c, "to_table")
			return true
	if c.pile <= 0 or not cafe.staff._go_to(c, s, p, p.pos):
		c.erase("pile")
		return false
	c.task = {"washer": p.id}
	cafe.staff._set_act(c, "carry", pile(c))
	cafe.staff._next(c, "to_washer")
	return true


static func pile(c: Dictionary) -> Array:
	var out: Array = []
	for i in mini(int(c.get("pile", 0)), PILE):
		out.append("empty")
	return out


## They stand before it.
func arrives(c: Dictionary) -> void:
	if not cafe.staff._there(c) or c.t < 0.4:
		return
	var p: Base.Piece = cafe.world.base.pieces.get(c.task.get("washer", 0))
	if p != null and p.kind == LivelyData.WASHER:
		load_in(p, int(c.get("pile", 0)))
		cafe.world.base._tell(p)
	c.erase("pile")
	c.task = {}
	cafe.staff._set_act(c, "", [])
	cafe.staff._next(c, "")


# ------------------------------------------------------------------ paws

func mine() -> int:
	return int(carried.get(Net.my_id(), [0])[0])


func hands(h: Hands, p: Base.Piece) -> void:
	var n := mine()
	var no := Lively.why(cafe.world.base.power, p)
	var on: bool = state(p).get("on", false)
	var clean := has(p, "clean")
	if on:
		h.prompt = "It washes"
	elif not no.is_empty():
		h.prompt = "The dishwasher stands still. " + no
	else:
		h.prompt = "Dishwasher, " + ("empty" if clean == 0 and has(p, "dirty") == 0 else ("plates in it" if clean == 0 else "%d clean plate%s" % [clean, "" if clean == 1 else "s"]))
	if n > 0:
		h.keys = "LMB  Put in %s" % ("the plate" if n == 1 else "%d plates" % n)
		if Controls.tapped("reel"):
			lively.ask(p.id, "wash")
			h.player.swing()
	elif clean > 0:
		h.keys = "One more fits on a tray for each"
	elif not on and no.is_empty():
		h.keys = "Clear a table and bring the plates"


# ------------------------------------------------------------------ how it looks

func furnish(p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var base := cafe.world.base
	base._mesh(root, LivelyLooks.cached("washer_body", WasherLooks.body))
	var drum := base._mesh(root, LivelyLooks.cached("washer_drum", WasherLooks.drum))
	drum.position = WasherLooks.WINDOW + Vector3(0, 0, 0.030)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = LivelyLooks.cached("washer_foam", func(k: MeshKit) -> void: k.blob(Vector3.ZERO, Vector3.ONE * 0.034, Color("f6fdff"), 6, 10))
	many.instance_count = 26
	var foam := MultiMeshInstance3D.new()
	foam.multimesh = many
	foam.material_override = Scenery.material()
	foam.custom_aabb = AABB(Vector3(-0.4, 0.1, 0.2), Vector3(0.8, 0.8, 0.4))
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(foam, 20.0)
	root.add_child(foam)
	var door := Node3D.new()
	door.position = WasherLooks.HINGE
	root.add_child(door)
	for row: Array in [["washer_door", WasherLooks.door, null], ["washer_glass", WasherLooks.glass, LivelyLooks.glass()]]:
		var part := base._mesh(door, LivelyLooks.cached(row[0], row[1]), row[2])
		part.position = -WasherLooks.HINGE
	var lamp := base._mesh(root, LivelyLooks.cached("washer_lamp", WasherLooks.lamp), LivelyLooks.lamps())
	var puff := MultiMesh.new()
	puff.transform_format = MultiMesh.TRANSFORM_3D
	puff.mesh = LivelyLooks.cached("washer_puff", func(k: MeshKit) -> void: k.blob(Vector3.ZERO, Vector3.ONE * 0.085, Color("fbfeff"), 8, 13))
	puff.instance_count = 9
	var steam := MultiMeshInstance3D.new()
	steam.multimesh = puff
	steam.material_override = Scenery.material()
	steam.custom_aabb = AABB(Vector3(-0.8, 0, 0), Vector3(1.6, 1.9, 1.2))
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steam.visible = false
	root.add_child(steam)
	var pile_ := Node3D.new()
	pile_.position = Vector3(-0.17, WasherLooks.TOP, 0)
	root.add_child(pile_)
	var wait := Node3D.new()
	wait.position = Vector3(0.21, WasherLooks.TOP, 0)
	root.add_child(wait)
	p.parts.merge({"drum": drum, "foam": foam, "door": door, "lamp": lamp, "steam": steam, "clean": pile_, "dirty": wait, "open": 0.0}, true)
	base._block(body, Vector3(0, 0.50, 0), Vector3(0.90, 1.0, 0.76))
	base._block(body, WasherLooks.WINDOW + Vector3(0, 0, 0.05), Vector3(0.56, 0.56, 0.12))


func dress(p: Base.Piece, was: Dictionary) -> void:
	if not p.parts.has("drum") or Net.dedicated:
		return
	for what: String in ["clean", "dirty"]:
		var root: Node3D = p.parts[what]
		var n := mini(has(p, what), CLEAN)
		if root.get_child_count() != n:
			for old: Node in root.get_children():
				root.remove_child(old)
				old.queue_free()
			for i in n:
				var m := cafe.view._drawn(root, CafeLooks.plate(false) if what == "clean" or i < n - 1 else CafeLooks.crumbs())
				m.scale = Vector3.ONE * 0.30
				m.position = Vector3(0.004 * sin(i * 2.3), i * 0.022, 0.004 * cos(i * 1.7))
				m.rotation.y = i * 0.7
	if was.is_empty():
		return
	if float(p.data.get("put_at", 0.0)) != float(was.get("put_at", 0.0)):
		Sfx.play_at("clink", p.pos + Vector3.UP, -10.0, 1.1, 14.0)
	if float(p.data.get("done_at", 0.0)) != float(was.get("done_at", 0.0)):
		Sfx.play_at("sauna_hiss", p.pos + Vector3.UP * 0.6, -17.0, 1.5, 14.0)
		Sfx.play_at("cafe_bell", p.pos + Vector3.UP * 0.6, -17.0, 1.7, 14.0)


func view(eye: Vector3, delta: float) -> void:
	for p: Base.Piece in lively.pieces(LivelyData.WASHER):
		if p.node == null or not p.parts.has("drum") or p.pos.distance_squared_to(eye) > 26.0 ** 2:
			continue
		var on: bool = state(p).get("on", false)
		var full := has(p, "inside") > 0
		var since := Clock.now - float(p.data.get("done_at", -99.0))
		var put := Clock.now - float(p.data.get("put_at", -99.0))
		var opens := not full and (since >= 0.0 and since < 14.0 or put >= 0.0 and put < 3.0 or carried.values().any(func(row: Array) -> bool: return true) and p.pos.distance_squared_to(eye) < 9.0)
		var open: float = p.parts.open
		var speed: float = p.parts.get("speed", 0.0)
		speed += ((1.0 if opens else 0.0) - open) * 60.0 * delta - speed * minf(1.0, 9.0 * delta)
		open = clampf(open + speed * delta, 0.0, 1.12)
		p.parts["open"] = open
		p.parts["speed"] = speed
		(p.parts.door as Node3D).rotation.y = -open * 1.75
		var drum: MeshInstance3D = p.parts.drum
		drum.visible = full
		if on:
			drum.rotation.z = -age(p) * 2.7
		var foam: MultiMeshInstance3D = p.parts.foam
		foam.visible = full
		if full:
			var much := smoothstep(0.3, 2.5, age(p)) * (1.0 - 0.75 * smoothstep(WASH - 3.0, WASH, age(p)))
			for i in 26:
				var a := i * 2.399 + age(p) * (0.8 + 0.2 * (i % 3))
				var r := 0.031 * sqrt(i + 0.4)
				var low := -0.05 - 0.10 * (1.0 - much)
				var at := Vector3(cos(a) * r, minf(sin(a) * r * 0.75 + low, 0.12), 0.055 + 0.018 * (i % 3))
				foam.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(0.001, much * (0.7 + 0.5 * absf(sin(age(p) * 1.7 + i))))), WasherLooks.WINDOW + at))
			if on and Clock.now >= float(p.parts.get("splash", 0.0)) or float(p.parts.get("splash", 0.0)) > Clock.now + 3.0:
				p.parts["splash"] = Clock.now + 1.35
				Sfx.play_at("kitchen_bubble", p.pos + Vector3.UP * 0.5, -23.0, 0.75, 9.0)
		var lamp: MeshInstance3D = p.parts.lamp
		lamp.set_instance_shader_parameter("lit", (0.75 + 0.25 * sin(Clock.now * 3.0)) if on else (0.35 if has(p, "clean") > 0 else 0.0))
		var steam: MultiMeshInstance3D = p.parts.steam
		steam.visible = since >= 0.0 and since < 2.6
		for i in 9 if steam.visible else 0:
			# A few round clouds roll out one after the other and get smaller as they rise.
			var u := clampf((since - 0.06 * i) / (1.5 + 0.12 * (i % 4)), 0.0, 1.0)
			var big := (0.55 + 0.75 * sin(PI * pow(u, 0.6))) * (1.0 - smoothstep(0.55, 1.0, u)) * smoothstep(0.0, 0.08, u) * (0.8 + 0.1 * (i % 4))
			var off := Vector3(0.24 * sin(i * 2.4) * (0.4 + u), 0.10 + 0.62 * u * u + 0.05 * cos(i * 1.7), 0.10 + 0.34 * sqrt(u) + 0.03 * (i % 3))
			steam.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(big, 0.001)), WasherLooks.WINDOW + off))
	_in_paws()


## The plates people carry: against the belly, or at the edge of our own view.
func _in_paws() -> void:
	for peer: int in _stacks.keys():
		if not carried.has(peer) or not cafe.world.players.has(peer) or not is_instance_valid(_stacks[peer].node):
			if is_instance_valid(_stacks[peer].node):
				_stacks[peer].node.queue_free()
			_stacks.erase(peer)
	for peer: int in carried:
		var who: Player = cafe.world.players.get(peer)
		if who == null:
			continue
		var n: int = carried[peer][0]
		if not _stacks.has(peer):
			var root := Node3D.new()
			(who._grip if who.local else who._critter).add_child(root)
			root.position = Vector3(-0.36, -0.36, -0.72) if who.local else Vector3(-0.16, 0.44, -0.40)
			_stacks[peer] = {"node": root, "n": 0}
		var row: Dictionary = _stacks[peer]
		if row.n == n:
			continue
		row.n = n
		for old: Node in row.node.get_children():
			row.node.remove_child(old)
			old.queue_free()
		for i in n:
			var m := cafe.view._drawn(row.node, CafeLooks.crumbs() if i == n - 1 else CafeLooks.plate(false))
			m.scale = Vector3.ONE * 0.27
			m.position = Vector3(0.004 * sin(i * 2.1), i * 0.020, 0)
			if who.local:
				m.layers = RodModel.HELD_LAYER
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
