class_name Popcorn
extends Node3D
## The popcorn cart. Sweetcorn goes in at the top and pops on sparks, or as somebody turns the crank.
## Guests who wait near it take a bag by themselves, pay for it, and are patient longer.
##   data.pop   {corn, bags, t, at, on, by}: cobs that wait, bags in the glass, and how far this cob is

const CORN := "sweetcorn"
const COBS := 3
const EACH := 3                     # bags out of one cob
const FULL := 12
const POPS := 8.0                   # seconds for a cob
const TURN := 1.0                   # what one turn of the crank is worth
const NEAR := 7.0                   # guests this close smell it
const HUNGRY := 9.0                 # seconds of waiting before somebody gets one
const CHANCE := 0.16                # a second, for each who waits
const PAYS := Vector2i(3, 5)
const PATIENT := 1.6
const FLY := 0.7
const JUMPS := 30
const FLIGHT := 0.95                # of one piece thrown in the air
const CATCH := Vector2(0.66, 1.02)  # a second click in here catches it

var lively: Lively
var cafe: Cafe
var _wait := 1.0
var _bags := {}                     # "v12" for a guest, "s3" for a swimmer -> the bag they hold
var _pieces := {}                   # peer -> {node, at}: a piece of theirs in the air
var _thrown := -9.0
var _row := 0                       # caught one after the other
var _was_down := false


## A basket line may bring sweetcorn.
class Face extends Works.Face:
	func accepts(p: Base.Piece, item: String) -> int:
		return COBS - Popcorn.cobs(p) if item == CORN else 0

	func put(p: Base.Piece, _item: String, n: int) -> int:
		var row: Dictionary = p.data.get_or_add("pop", {})
		row["corn"] = Popcorn.cobs(p) + n
		p.data["put_at"] = Clock.now
		return n


func reset() -> void:
	for list: Dictionary in [_bags, _pieces]:
		for key: Variant in list:
			var node: Node = list[key] if list == _bags else list[key].node
			if is_instance_valid(node):
				node.queue_free()
		list.clear()
	_row = 0


static func state(p: Base.Piece) -> Dictionary:
	return p.data.get("pop", {})


static func bags(p: Base.Piece) -> int:
	return int(state(p).get("bags", 0))


static func cobs(p: Base.Piece) -> int:
	return int(state(p).get("corn", 0))


## Something in it that could pop?
static func ready(p: Base.Piece) -> bool:
	return cobs(p) > 0 and bags(p) + EACH <= FULL


static func age(p: Base.Piece) -> float:
	var row := state(p)
	return clampf(float(row.get("t", 0.0)) + (maxf(0.0, Clock.now - float(row.get("at", Clock.now))) if row.get("on", false) else 0.0), 0.0, POPS)


## How full the glass is for the eye, 0 to 1.
static func level(p: Base.Piece) -> float:
	return (bags(p) + (EACH * age(p) / POPS if ready(p) else 0.0)) / FULL


# ------------------------------------------------------------------ on the host

func advance(p: Base.Piece) -> bool:
	var row: Dictionary = p.data.get_or_add("pop", {})
	var done := _pop(p)
	var on := lively.sparks(p, ready(p))
	if on != bool(row.get("on", false)):
		row["t"] = age(p)
		row["at"] = Clock.now
		row["on"] = on
		done = true
	return lively.changed(p) or done


## A whole cob has popped.
func _pop(p: Base.Piece) -> bool:
	if not ready(p) or age(p) < POPS:
		return false
	var row := state(p)
	row.corn = cobs(p) - 1
	row.bags = bags(p) + EACH
	row.t = 0.0
	row.at = Clock.now
	return true


func crank(p: Base.Piece) -> String:
	if not ready(p) or state(p).get("on", false):
		return "-"
	var row := state(p)
	row["t"] = age(p) + TURN
	row["at"] = Clock.now
	p.data["turned"] = Clock.now
	_pop(p)
	return ""


func apply(peer: int, p: Base.Piece, action: String, item: String, reply: Dictionary) -> String:
	if p.kind != LivelyData.POPCORN:
		return "Try the popcorn cart"
	var row: Dictionary = p.data.get_or_add("pop", {})
	if action == "serve":
		if item != CORN:
			return "Sweetcorn goes in here"
		if cobs(p) >= COBS:
			return "It's full of corn"
		row["corn"] = cobs(p) + 1
		row["by"] = Cafe.key_of(peer)
		p.data["put_at"] = Clock.now
		advance(p)
		return ""
	if action != "take" or item != LivelyData.BAG:
		return "Try the popcorn cart"
	if bags(p) <= 0:
		return "It's empty. Put in sweetcorn"
	row.bags = bags(p) - 1
	reply.give = item
	reply.hold = true
	return ""


static func add_refund(p: Base.Piece, cost: Dictionary) -> void:
	for row: Array in [[CORN, cobs(p)], [LivelyData.BAG, bags(p)]]:
		if row[1] > 0:
			cost[row[0]] = int(cost.get(row[0], 0)) + int(row[1])


## Whoever waits near a cart gets a bag now and then: at a table, and in the queue for ice cream.
func tick(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0
	for p: Base.Piece in lively.pieces(LivelyData.POPCORN):
		if bags(p) <= 0:
			continue
		var id := cafe.place_of(p)
		var got := false
		for v: Dictionary in cafe.of_place(id) if id > 0 else []:
			if v.phase != "waiting" or v.has("corn") or v.has("party") or v.has("on") or float(v.wait) < HUNGRY or cafe.guests.head_of(v).distance_to(p.pos) > NEAR or randf() > CHANCE:
				continue
			_sell(p, id)
			v["corn"] = Clock.now
			cafe.guests.publish(v)
			_flew.rpc(p.id, "v%d" % v.id)
			got = true
			break
		for v: Dictionary in cafe.world.scoop.swimmers.values() if not got else []:
			if v.phase != "queue" or v.has("corn") or float(v.wait) < HUNGRY * 0.6 or cafe.world.scoop.head_of(v).distance_to(p.pos) > NEAR or randf() > CHANCE:
				continue
			_sell(p, id)
			v["corn"] = Clock.now
			cafe.world.scoop._publish(v)
			_flew.rpc(p.id, "s%d" % v.id)
			got = true
			break
		if got:
			state(p).bags = bags(p) - 1
			cafe.world.base._tell(p)


## The coins are for whoever put the corn in. In a restaurant they go in the till.
func _sell(p: Base.Piece, id: int) -> void:
	_earn(id, str(state(p).get("by", "")), randi_range(PAYS.x, PAYS.y))


func _earn(id: int, key: String, pay: int) -> void:
	if cafe.places.has(id):
		cafe._settle_into(cafe.places[id], {"pay": pay, "tip": 0, "by": key, "server": "", "gift": ""})
		cafe.tell(id)
		return
	if key.is_empty():
		return
	cafe.earned[key] = int(cafe.earned.get(key, 0)) + pay
	for peer: int in cafe.world.players:
		if Cafe.key_of(peer) == key:
			cafe.pay_out(peer, "for popcorn")


## A bag from somebody's own paws.
func by_hand(peer: int, v: Dictionary) -> String:
	if v.is_empty() or not wants(v):
		return "They don't want any"
	v["corn"] = Clock.now
	_earn(int(v.place), Cafe.key_of(peer), PAYS.y)
	cafe.guests.publish(v)
	return ""


static func wants(v: Dictionary) -> bool:
	return v.phase == "waiting" and not v.has("corn") and not v.has("party")


static func patience(v: Dictionary) -> float:
	return PATIENT if v.has("corn") else 1.0


# ------------------------------------------------------------------ paws

func hands(h: Hands, p: Base.Piece) -> void:
	var item := h.player.held_item
	var n := bags(p)
	var left := Controls.tapped("reel")
	var take := Controls.tapped("interact")
	var kitchen := cafe.world.base.kitchen
	var popping := ready(p)
	var on: bool = state(p).get("on", false)
	h.prompt = "Popcorn cart, " + ("empty" if n == 0 else ("one bag" if n == 1 else "%d bags" % n))
	if popping:
		h.prompt = "It pops" if on else "One turn after the other and it pops"
	var by_paw := popping and not on
	var corn := item == CORN and cobs(p) < COBS
	var keys := PackedStringArray()
	if corn:
		keys.append("LMB  Put in sweetcorn")
	elif by_paw:
		keys.append("LMB  Turn the crank")
	if n > 0:
		keys.append("%s  Take a bag" % ("E" if corn or by_paw else "LMB"))
	h.keys = "    ".join(keys)
	if corn and left:
		kitchen.exchange(p, "serve", LivelyData.CORN, CORN, 0)
		h.player.swing()
	elif by_paw and left:
		lively.ask(p.id, "crank")
		h.player.swing()
	elif n > 0 and (take or left and not corn and not by_paw):
		kitchen.exchange(p, "take", LivelyData.CORN, LivelyData.BAG, 0)
		h.player.swing()
	elif keys.is_empty():
		if not popping:
			h.keys = "Hold sweetcorn"
		TidyHands.fetch(h, [CORN], take, COBS)


## A bag in the paws, and somebody who waits.
func guest_hands(h: Hands, v: Dictionary) -> bool:
	if h.player.held_item != LivelyData.BAG or not wants(v):
		return false
	h.prompt = "LMB  Give %s the popcorn" % CafePeople.name_of(v.who)
	h.keys = ""
	if Controls.tapped("reel"):
		cafe.hands._exchange(v.place, "serve", "guest", LivelyData.BAG, v.id)
		h.player.swing()
	return true


## With a bag in the paws: throw a piece up, and click again as it comes down.
func held(h: Hands) -> bool:
	if h.player.held_item != LivelyData.BAG or h.player.held != "item":
		return false
	var t := Clock.now - _thrown
	if not Controls.tapped("pick_piece"):
		return false
	if t < FLIGHT + 0.1 and t >= 0.0:
		if t > CATCH.x:
			_row += 1
			_thrown = -9.0
			Sfx.play("eat", -14.0, 1.5)
			h._say("Caught" if _row == 1 else "%d in a row" % _row)
			_drop(h.player.id)
		return true
	if t < 6.0 and _thrown > 0.0:
		_row = 0
	_thrown = Clock.now
	lively.ask(0, "toss")
	return true


func toss(peer: int, who: Player) -> void:
	if who.held_item == LivelyData.BAG:
		_tossed.rpc(peer)


@rpc("authority", "unreliable", "call_local")
func _tossed(peer: int) -> void:
	if Net.dedicated or not cafe.world.players.has(peer):
		return
	_drop(peer)
	var m := MeshInstance3D.new()
	m.mesh = PopcornLooks.kernel()
	m.material_override = Scenery.material()
	add_child(m)
	_pieces[peer] = {"node": m, "at": Clock.now}
	Sfx.play_at("goods_plop", Together.where(cafe.world.players[peer]) + Vector3.UP, -20.0, 2.0, 8.0)


func _drop(peer: int) -> void:
	if _pieces.has(peer):
		if is_instance_valid(_pieces[peer].node):
			_pieces[peer].node.queue_free()
		_pieces.erase(peer)


# ------------------------------------------------------------------ how it looks

func furnish(p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var base := cafe.world.base
	base._mesh(root, LivelyLooks.cached("popcorn_cart", PopcornLooks.cart))
	var wheel := base._mesh(root, LivelyLooks.cached("popcorn_crank", PopcornLooks.crank))
	wheel.position = PopcornLooks.CRANK
	var heap := base._mesh(root, null)
	var glow := base._mesh(root, LivelyLooks.cached("popcorn_bulbs", PopcornLooks.bulbs), LivelyLooks.lamps())
	var glass := base._mesh(root, LivelyLooks.cached("popcorn_glass", PopcornLooks.glass), LivelyLooks.glass())
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = PopcornLooks.kernel()
	many.instance_count = JUMPS
	many.visible_instance_count = 0
	var jumps := MultiMeshInstance3D.new()
	jumps.multimesh = many
	jumps.material_override = Scenery.material()
	jumps.custom_aabb = AABB(Vector3(-0.4, 0.8, -0.4), Vector3(0.8, 0.8, 0.8))
	Settings.draw_until(jumps, 24.0)
	root.add_child(jumps)
	var light := base._glow(root, Vector3(0, 1.38, 0), Color("ffd890"), 3.4, 0.0)
	p.parts.merge({"crank": wheel, "heap": heap, "bulbs": glow, "jumps": jumps, "light": light, "level": level(p)}, true)
	base._block(body, Vector3(0, 0.44, 0), Vector3(0.98, 0.88, 0.70))
	KitchenLooks._round_shape(body, Vector3(0, 1.36, 0), 0.42, 1.0)


func dress(p: Base.Piece, was: Dictionary) -> void:
	if was.is_empty() or Net.dedicated:
		return
	if float(p.data.get("put_at", 0.0)) != float(was.get("put_at", 0.0)):
		Sfx.play_at("goods_in", p.pos + Vector3.UP * 1.3, -10.0, 1.5, 12.0)
	if float(p.data.get("turned", 0.0)) != float(was.get("turned", 0.0)):
		Sfx.play_at("wind_key", p.pos + Vector3.UP, -16.0, 1.5, 10.0)


func view(eye: Vector3, delta: float) -> void:
	for p: Base.Piece in lively.pieces(LivelyData.POPCORN):
		if p.node == null or not p.parts.has("heap") or p.pos.distance_squared_to(eye) > 30.0 ** 2:
			continue
		_move(p, eye, delta)
	_hold(delta)
	_throw()


func _move(p: Base.Piece, eye: Vector3, delta: float) -> void:
	var on: bool = state(p).get("on", false) and ready(p)
	var since := Clock.now - float(p.data.get("turned", -9.0))
	var by_paw := ready(p) and not on and since >= 0.0 and since < 1.1
	p.parts.level = move_toward(float(p.parts.level), level(p), delta * 0.6)
	var high: float = p.parts.level
	var heap: MeshInstance3D = p.parts.heap
	var n := clampi(ceili(high * PopcornLooks.LEVELS - 0.001), 0, PopcornLooks.LEVELS)
	if int(p.parts.get("heaped", -1)) != n:
		p.parts["heaped"] = n
		heap.mesh = LivelyLooks.cached("popcorn_heap%d" % n, func(k: MeshKit) -> void: PopcornLooks.heap(k, n)) if n > 0 else null
	heap.position.y = PopcornLooks.FLOOR - PopcornLooks.HEAP * (float(n) / PopcornLooks.LEVELS - high)
	var spin: float = p.parts.get("spin", 0.0)
	if on:
		spin += delta * 2.4
	elif by_paw and since < 0.5:
		spin += delta * TAU * 2.0 * (1.0 - since * 2.0)
	p.parts["spin"] = fmod(spin, TAU)
	(p.parts.crank as Node3D).rotation.x = p.parts.spin
	var lit: float = move_toward(float(p.parts.get("lit", 0.0)), 1.0 if on or bags(p) > 0 and Lively.why(cafe.world.base.power, p).is_empty() else 0.0, delta * 2.0)
	p.parts["lit"] = lit
	(p.parts.bulbs as MeshInstance3D).set_instance_shader_parameter("lit", lit)
	(p.parts.light as OmniLight3D).light_energy = 0.75 * lit
	(p.parts.light as OmniLight3D).visible = lit > 0.01
	# Pieces leap out of the kettle and fall on the heap.
	var many: MultiMesh = p.parts.jumps.multimesh
	many.visible_instance_count = JUMPS if on else (JUMPS / 2 if by_paw else 0)
	var top := PopcornLooks.FLOOR + PopcornLooks.HEAP * high * 0.9
	for i in many.visible_instance_count:
		var t := fposmod(Clock.now * (1.05 + 0.13 * (i % 5)) + i * 0.618, 1.0)
		var turn := floorf(Clock.now * (1.05 + 0.13 * (i % 5)) + i * 0.618)
		var a := i * 2.399 + turn * 1.7
		var far := (0.12 + 0.17 * fposmod(i * 0.37 + turn * 0.21, 1.0)) * t
		var y := PopcornLooks.KETTLE.y + 0.05 + 0.42 * t - (0.42 + PopcornLooks.KETTLE.y + 0.05 - top) * t * t
		var big := smoothstep(0.0, 0.12, t) * (0.8 + 0.25 * (i % 3))
		many.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(t * 7.0 + i, i * 1.3, t * 5.0)).scaled(Vector3.ONE * maxf(big, 0.01)), Vector3(cos(a) * far, minf(y, 1.60), sin(a) * far)))
	if (on or by_paw) and p.pos.distance_squared_to(eye) < 144.0:
		var next: float = p.parts.get("pop_at", 0.0)
		if Clock.now >= next or next > Clock.now + 2.0:
			p.parts["pop_at"] = Clock.now + randf_range(0.06, 0.34)
			Sfx.play_at("nut_knock", p.pos + Vector3.UP * 1.3, randf_range(-26.0, -19.0), randf_range(1.7, 2.6), 11.0)


## A bag flies over to whoever takes one.
@rpc("authority", "reliable", "call_local")
func _flew(id: int, key: String) -> void:
	var p: Base.Piece = cafe.world.base.pieces.get(id)
	if Net.dedicated or p == null or p.node == null or key.length() > 12:
		return
	var from: Vector3 = p.node.to_global(PopcornLooks.SHELF)
	var bag := _bag(key)
	bag.set_meta("from", from)
	bag.set_meta("at", Clock.now)
	Sfx.play_at("wrap", from, -16.0, 1.6, 12.0)


func _bag(key: String) -> MeshInstance3D:
	if is_instance_valid(_bags.get(key)):
		return _bags[key]
	var m := MeshInstance3D.new()
	m.mesh = Items.mesh_of(LivelyData.BAG)
	m.material_override = Scenery.material()
	m.scale = Vector3.ONE * 0.34
	Settings.draw_until(m, 40.0)
	add_child(m)
	_bags[key] = m
	return m


## The bags stand beside the plate, and now and then go up to a mouth. A swimmer's lies on the ring.
func _hold(_delta: float) -> void:
	var seen := {}
	for v: Dictionary in cafe.visits.values():
		if not v.has("corn") or v.phase in ["going", "out", "homeward"]:
			continue
		var s := cafe.site(v.place)
		var spot := s.place(v.key) if s != null else {}
		var actor := cafe.view._body(v)
		if spot.is_empty() or actor == null or actor.critter == null:
			continue
		var key := "v%d" % v.id
		seen[key] = true
		var bag := _bag(key)
		var face: Vector3 = spot.face
		var side := face.cross(Vector3.UP).normalized()
		var stands: Vector3 = cafe.out(v.place, spot.plate - side * 0.24 + face * 0.05) + Vector3.UP * 0.085
		var t := fposmod(Clock.now + float(int(v.id) % 5), 4.4)
		var up := smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(1.3, 1.8, t)) if v.phase == "waiting" and actor.visible and actor.critter.sitting else 0.0
		var mouth := actor.critter.head.global_position + face * 0.50 + Vector3.UP * 0.02
		_put(bag, stands.lerp(mouth, up) + Vector3.UP * 0.06 * sin(up * PI), atan2(face.x, face.z))
	for v: Dictionary in cafe.world.scoop.swimmers.values():
		if not v.has("corn") or v.phase != "queue":
			continue
		var key := "s%d" % v.id
		seen[key] = true
		var pose := NeighbourPose.read(v.plan)
		var face: Vector3 = (pose.face as Vector3).slide(Vector3.UP).normalized()
		_put(_bag(key), (pose.at as Vector3) + face * 0.44 + Vector3.UP * (0.62 + 0.02 * sin(Clock.now * 2.0)), atan2(face.x, face.z))
	for key: String in _bags.keys():
		if not seen.has(key):
			if is_instance_valid(_bags[key]):
				if Clock.now - float(_bags[key].get_meta("at", -9.0)) < 1.0:
					continue                    # their news is still on its way
				_bags[key].queue_free()
			_bags.erase(key)


func _put(bag: MeshInstance3D, to: Vector3, yaw: float) -> void:
	var u := clampf((Clock.now - float(bag.get_meta("at", -9.0))) / FLY, 0.0, 1.0)
	var from: Vector3 = bag.get_meta("from", to)
	bag.position = from.lerp(to, smoothstep(0.0, 1.0, u)) + Vector3.UP * 1.0 * u * (1.0 - u) * 4.0 * 0.45
	bag.rotation = Vector3(0, yaw + (1.0 - u) * 5.0, 0)


## Up over the head and down into the mouth. Our own we see from below.
func _throw() -> void:
	for peer: int in _pieces.keys():
		var t := (Clock.now - float(_pieces[peer].at)) / FLIGHT
		var who: Player = cafe.world.players.get(peer)
		if t > 1.12 or t < 0.0 or who == null:
			_drop(peer)
			continue
		var node: Node3D = _pieces[peer].node
		var high := 4.0 * t * (1.0 - t)
		if who.local:
			var look := who.camera.global_basis
			node.global_position = who.camera.global_position - look.z * lerpf(0.62, 0.42, t) + look.x * lerpf(0.16, 0.0, t) + Vector3.UP * (lerpf(-0.20, -0.16, t) + 0.52 * high)
			node.scale = Vector3.ONE * 0.8
		else:
			var head: Vector3 = who._critter.head.global_position
			node.global_position = head - who.global_basis.z * lerpf(0.55, 0.40, t) + Vector3.UP * (0.02 + 0.75 * high)
		node.rotation = Vector3(t * 9.0, t * 6.0, 0)
