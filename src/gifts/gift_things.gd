class_name GiftThings
## Everything of ours that stands in a room, in one list: a present that waits, the little winter
## tree and the cosy things. Base, Pieces and Hands ask here and know nothing else about them.

const ACTIONS := ["gift_hang", "gift_unhang"]      # paid for and pointed at, through RoomRequests

static var _parts := {}
static var _glow: ShaderMaterial
static var _leaves: ShaderMaterial
static var _lit := {}                  # piece id -> [piece, how bright]


static func pieces() -> Dictionary:
	var out := Present.PIECES.duplicate(true)
	out[WinterTree.KIND] = WinterTree.PIECE.duplicate(true)
	out.merge(CosyCorner.PIECES)
	return out


static func has(kind: String) -> bool:
	return kind == Present.KIND or kind == WinterTree.KIND or CosyCorner.has(kind)


## Its front looks at you when you set it down in the open.
static func fronts(kind: String) -> bool:
	return CosyCorner.PIECES.has(kind)


static func part(key: String, fill: Callable) -> ArrayMesh:
	if not _parts.has(key):
		_parts[key] = fill.call()
	return _parts[key]


## Bulbs of every string and tree share one material.
static func glow_skin() -> ShaderMaterial:
	if _glow == null:
		_glow = ShaderMaterial.new()
		_glow.shader = preload("res://shaders/gift_lights.gdshader")
	return _glow


## Leaves with a warm patch beside every bulb, once it's dark.
static func leaf_skin() -> ShaderMaterial:
	if _leaves == null:
		_leaves = Scenery.material()
		_leaves.set_shader_parameter("glow_strength", 0.0)
	return _leaves


# ------------------------------------------------------------------ the look

static func build(k: MeshKit, kind: String) -> bool:
	if not has(kind):
		return false
	var s := Soft.new()
	match kind:
		Present.KIND:
			_append(k, PresentLooks.whole(2, 0))
		WinterTree.KIND:
			WinterTree.build(s)
		_:
			CosyCorner.build(s, kind)
	k.verts.append_array(s.verts)
	k.norms.append_array(s.norms)
	k.cols.append_array(s.cols)
	return true


static func _append(k: MeshKit, mesh: ArrayMesh) -> void:
	var a := mesh.surface_get_arrays(0)
	k.verts.append_array(a[Mesh.ARRAY_VERTEX])
	k.norms.append_array(a[Mesh.ARRAY_NORMAL])
	k.cols.append_array(a[Mesh.ARRAY_COLOR])


## What's in the paws, in the pack and on a table.
static func item(id: String) -> ArrayMesh:
	if id == Present.BOX:
		return PresentLooks.empty(0, 0)
	if Present.is_one(id):
		var it := Present.read(id)
		return PresentLooks.whole(it.get("paper", 0), it.get("pattern", 0))
	return null


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	match p.kind:
		Present.KIND:
			_present(base, p, root, body)
		WinterTree.KIND:
			WinterTree.furnish(base, p, root, body)
		_:
			CosyCorner.furnish(base, p, root, body)


static func dress(base: Base, p: Base.Piece, was: Dictionary) -> void:
	match p.kind:
		Present.KIND:
			write_tag(p.parts.get("words"), p.data)
		WinterTree.KIND:
			WinterTree.dress(p)
		_:
			CosyCorner.dress(base, p, was)


static func _present(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var it := box(p.data.get("present", ""), func(at: Node3D, mesh: Mesh) -> void: base._mesh(at, mesh).set_meta("keep_color", true))
	root.add_child(it)
	p.parts["box"] = it
	base._block(body, Vector3(0, 0.16, 0), Vector3(PresentLooks.LID, 0.38, PresentLooks.LID) * PresentLooks.S)
	if it.has_meta("words"):
		p.parts["words"] = it.get_meta("words")


## One with its tag, for a floor ashore or on a ship. `add` puts a mesh under a node.
static func box(present: String, add: Callable) -> Node3D:
	Present.learn(present)
	var it := Present.read(present)
	var paper: int = it.get("paper", 0)
	var out := Node3D.new()
	add.call(out, PresentLooks.whole(paper, it.get("pattern", 0)))
	var tag := Node3D.new()
	# On its string over the lid's edge, leaning a little.
	tag.position = Vector3(0.036, 0.250, -PresentLooks.LID * 0.5 - 0.018) * PresentLooks.S
	tag.rotation = Vector3(0.06, PI, 0.04)
	out.add_child(tag)
	add.call(tag, PresentLooks.tag(paper))
	if not Net.dedicated:
		var words := _written(tag, Vector3(0, 0.014, 0.0065))
		_written(words, Vector3(0, -0.058, 0))
		out.set_meta("words", words)
	return out


static func _written(on: Node3D, at: Vector3) -> Label3D:
	var line := Label3D.new()
	line.position = at
	line.pixel_size = 0.00100
	line.outline_size = 0
	line.modulate = PresentLooks.INK
	line.shaded = true                       # it's ink, it doesn't shine at night
	line.double_sided = false
	line.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	line.visibility_range_end = 14.0
	on.add_child(line)
	return line


## The name as big as it goes, so it can be read standing up, and small below who it's from.
static func write_tag(words: Label3D, data: Dictionary) -> void:
	if words == null:
		return
	words.text = str(data.get("for_name", "")) if data.get("for", "") else "For anyone"
	RaceLooks.fit_lines(words, 0.262, 98)
	var from: Label3D = words.get_child(0)
	from.text = Gifts.tag_words(data)[1]
	RaceLooks.fit_lines(from, 0.250, 44)


# ------------------------------------------------------------------ hands and the host

static func use(h: Hands, p: Base.Piece, go: bool) -> bool:
	match p.kind:
		Present.KIND:
			return h.player.world.together.gifts.use(h, p, go)
		WinterTree.KIND:
			return WinterTree.use(h, p, go)
		CosyCorner.LIGHTS:
			return FairyLights.use(h, p, go)
		CosyCorner.CHAIR, CosyCorner.NEST:
			h.prompt = "E  Sit"
			if go:
				h.player.sit(p)
			return not h.player.building() or go
	var known := CosyCorner.use(h, p.kind, p.data, go, func(what: String, n: int, item: String) -> void: h.player.world.together.gifts.ask(p, what, n, item))
	return known and (not h.player.building() or go)


static func request(base: Base, p: Base.Piece, peer: int, action: String, data: Dictionary, paid: Dictionary) -> String:
	match action:
		"gift_hang", "gift_unhang":
			return WinterTree.request(base, p, peer, action, data, paid)
	return "Give it a moment"


## Why it can't be taken down with the hammer, or "".
static func why_keep(kind: String, data: Dictionary) -> String:
	if kind == Present.KIND:
		return "That's a present. It waits for %s" % data.for_name if data.get("for", "") else "That's a present. Open it, or leave it for somebody"
	if kind == WinterTree.KIND and WinterTree.count(data) > 0:
		return "Take the things off the tree first"
	return ""


## What the host writes down with a new one.
static func fresh(world: World, kind: String, token: String) -> Dictionary:
	if kind == CosyCorner.BOTTLE:
		var ship := {}
		CosyCorner.show_ship(world, ship, false)
		return ship
	return {"owner": token} if kind == WinterTree.KIND else {}


# ------------------------------------------------------------------ lamps that wake up at dusk

static func lit(p: Base.Piece, energy: float) -> void:
	_lit[p.id] = [p, energy]


## A few times a second, on every screen: real light only near somebody and only when it's dark.
static func glow(at: Vector3) -> void:
	var dusk := 1.0 - smoothstep(-0.10, 0.12, Clock.sun())
	if _leaves != null:
		_leaves.set_shader_parameter("glow_strength", 1.1 * maxf(dusk, 0.5 if at.y < -2.5 else 0.0))
	for id: int in _lit.keys():
		var p: Base.Piece = _lit[id][0]
		var lamp: OmniLight3D = p.parts.get("lamp") if is_instance_valid(p.node) and not p.node.is_queued_for_deletion() else null
		if lamp == null:
			_lit.erase(id)
			continue
		var dark := maxf(dusk, 0.65 if p.pos.y < -2.5 else 0.0)
		var on: bool = p.data.get("on", true) and not p.data.get("neighbour_dark", false)
		lamp.visible = on and dark > 0.03 and p.pos.distance_squared_to(at) < 900.0
		lamp.light_energy = float(_lit[id][1]) * dark


# ------------------------------------------------------------------ on a boat's deck

## A present stands there by itself, and the tree has leaves of its own for a ship.
static func own_look(kind: String) -> bool:
	return kind in [Present.KIND, WinterTree.KIND, CosyCorner.BOTTLE]


## What Pieces.sample leaves out: things on the tree, bulbs that glow, the record and the glass of a
## bottle. Presents and the ship in that bottle are nodes of their own: GiftsAboard.
static func aboard(room: Cabin.Room, solid: Cabin.Merge, glass: Cabin.Merge, turn: Transform3D) -> void:
	match room.kind:
		CosyCorner.BOTTLE:
			solid.add(CosyCorner._soft("bottle_stand", CosyLooks.bottle_stand), turn)
			glass.add(CosyCorner._soft("bottle_glass", CosyLooks.bottle), turn)
		WinterTree.KIND:
			var list := WinterTree.hung(room.data)
			for i in list.size():
				if list[i] and Items.LIST.has(list[i]):
					solid.add(WinterTree._dangling(list[i]), turn * Transform3D(Basis(Vector3.UP, WinterTree.facing(i)), WinterTree.spots()[i]))
			solid.add(part("tree_aboard", WinterTree.whole_aboard), turn)
		CosyCorner.RECORDS:
			solid.add(CosyLooks.record(maxi(0, CosyCorner.playing(room.data) - 1)), turn * Transform3D(Basis.IDENTITY, Vector3(0.035, 0.231, 0.03)))


static func use_aboard(h: Hands, ship: Ship, room: Cabin.Room, go: bool) -> bool:
	if room.kind == Present.KIND:
		return h.player.world.together.gifts.use_aboard(h, ship, room)
	var yard := h.player.world.shipyard
	var order := func(what: String, n: int, item: String) -> void:
		var data := {"piece": room.id, "what": "gift", "do": what, "n": n, "item": item}
		if item and what != "gift_unhang":
			if not Save.take({item: 1}):
				return
			yard._pay_request(ship.id, "cabin", data, {item: 1})
		else:
			yard.order(ship.id, "cabin", data)
		Sfx.play("click", -9.0, 1.1)
	if room.kind == WinterTree.KIND:
		var space := ship._body.global_transform.affine_inverse()
		var from := space * h.player.eye()
		var look := (space.basis * (h.player.look_basis() * Vector3.FORWARD)).normalized()
		var at := Transform3D(Basis(Vector3.UP, room.yaw), room.pos).affine_inverse() * (from + look * float(ship.cabin.aimed(from, look, 3.8)[1]))
		WinterTree.words(h, room.data, at, go, order)
		return true
	return CosyCorner.use(h, room.kind, room.data, go, order)


static func request_aboard(yard: Shipyard, ship: Ship, room: Cabin.Room, peer: int, receipt: int, data: Dictionary) -> String:
	var what: Variant = data.get("do")
	var n: Variant = data.get("n")
	var item: Variant = data.get("item")
	if what is not String or n is not int or item is not String or not has(room.kind):
		return "Give it a moment"
	if (what in ["gift_hang", "gift_brew"]) and receipt <= 0:
		return "Check what you're holding"
	var gifts := yard.world.together.gifts
	if room.kind != WinterTree.KIND:
		var why := CosyCorner.change(gifts, peer, room.kind, room.data, what, n, item)
		ship.cabin.refresh()
		return why
	var list := WinterTree.hung(room.data)
	if n < 0 or n >= list.size():
		return "Choose a branch"
	if what == "gift_hang":
		if not Items.LIST.has(item) or not WinterTree.fits(item) or not list[n].is_empty():
			return "There's no room for that"
		list[n] = item
	elif what == "gift_unhang" and list[n] == item and item:
		list[n] = ""
		yard.world.base._give.rpc_id(peer, {item: 1})
	else:
		return "Somebody already took it"
	room.data["hung"] = list
	ship.cabin.refresh()
	return ""
