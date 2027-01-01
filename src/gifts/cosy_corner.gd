class_name CosyCorner
extends RefCounted
## Eight things that make a room nicer to be in: a record player, a chair that hangs, a heap of
## cushions for two, a clock with a fish for a hand, a kettle that's always on, your ship in a
## bottle, a wreath that wears the season and lights on a string (FairyLights).

const RECORDS := "record_player"
const CHAIR := "hanging_chair"
const NEST := "cushion_nest"
const CLOCK := "fish_clock"
const TEA := "tea_corner"
const BOTTLE := "ship_bottle"
const WREATH := "season_wreath"
const LIGHTS := "fairy_lights"
const PIECES := {
	LIGHTS: {"name": "Fairy lights", "tab": "Home", "slot": "free", "cost": {"rope": 1, "glass": 1, "copper": 1}, "size": Vector3(1.5, 0.4, 0.1),
		"about": "Click one end, then the other: a wall, a post, a tree. They need no sparks"},
	RECORDS: {"name": "Record player", "tab": "Home", "slot": "free", "cost": {"plank": 4, "copper": 3, "gear": 1}, "size": Vector3(0.60, 0.98, 0.52), "small": true, "dry": true,
		"about": "Four quiet records, wound by hand. E for the next one"},
	CHAIR: {"name": "Hanging chair", "tab": "Home", "slot": "free", "cost": {"plank": 5, "rope": 2, "fibre": 6}, "size": Vector3(1.84, 2.27, 1.68), "seat": 0.60, "dry": true,
		"about": "Half a nutshell on a rope. E to sit and sway"},
	NEST: {"name": "Cushion nest", "tab": "Home", "slot": "free", "cost": {"fibre": 16}, "size": Vector3(2.36, 0.92, 1.70), "seat": 0.31, "dry": true,
		"about": "A soft heap with room for two. E to sit"},
	TEA: {"name": "Tea corner", "tab": "Home", "slot": "free", "cost": {"plank": 3, "copper": 2, "glass": 1}, "size": Vector3(0.88, 1.12, 0.88), "dry": true,
		"about": "Put mint, lavender, lemon or daisies in the kettle. A cup keeps you warm inside"},
	BOTTLE: {"name": "Ship in a bottle", "tab": "Home", "slot": "free", "cost": {"glass": 2, "plank": 1}, "size": Vector3(0.62, 0.31, 0.26), "small": true, "dry": true,
		"about": "Your own ship in small, painted as it is now"},
}
## On a wall: placed and carried by RoomFurniture.
const ON_WALLS := {
	CLOCK: {"name": "Fish clock", "tab": "Home", "slot": "free", "cost": {"plank": 2, "gear": 1, "glass": 1}, "size": Vector3(0.80, 0.80, 0.13), "wall_prop": true,
		"about": "The little fish points at the hour"},
	WREATH: {"name": "Season wreath", "tab": "Home", "slot": "free", "cost": {"fibre": 4, "wood": 1}, "size": Vector3(0.74, 0.76, 0.19), "wall_prop": true,
		"about": "Blossom, shells, red leaves, berries: it wears the season"},
}
const IDEAS := {
	"cosy_corners": {"name": "Cosy corners", "about": "Records, tea, lights on a string and soft places to sit", "price": 90, "branch": "Home", "card": Vector2i(2, 0),
		"pieces": [RECORDS, TEA, LIGHTS, CHAIR, NEST, CLOCK, BOTTLE, WREATH], "tip": "The record player goes on a table or the floor and needs no sparks. Four records come with it"},
}
const TUNES := [["Warm kettle", "record_kettle"], ["Little boat", "record_boat"], ["Rain on the glass", "record_rain"], ["Crabs on parade", "record_crabs"]]
const LEAVES := {"kettle_mint": ["Mint tea", 6], "lavender": ["Lavender tea", 4], "lemon": ["Lemon tea", 4], "daisy": ["Daisy tea", 3]}
const MOST_CUPS := 12
const WARM := 240.0                     # seconds a cup keeps you warm
const SIP := 24.0                       # and how much it helps against thirst
const HEARD := 20.0                     # metres a record carries
const HUSK := 3.0                       # and that many times less through the side of the Coconut

static var _streams := {}
static var players := {}                # piece id -> piece: the record players there are


static func has(kind: String) -> bool:
	return PIECES.has(kind) or ON_WALLS.has(kind)


# ------------------------------------------------------------------ records, in step everywhere

static func playing(data: Dictionary) -> int:
	var n: Variant = data.get("tune", 0)
	return clampi(int(n), 0, TUNES.size()) if n is int or n is float else 0


static func stream(tune: int) -> AudioStreamWAV:
	if not _streams.has(tune):
		var wave: AudioStreamWAV = load("res://assets/sounds/%s.wav" % TUNES[tune - 1][1])
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_begin = 0
		wave.loop_end = int(wave.get_length() * wave.mix_rate)
		_streams[tune] = wave
	return _streams[tune]


## Where in the record the needle is, from the world's own time.
static func needle(data: Dictionary, now := Clock.now) -> float:
	var tune := playing(data)
	return fposmod(now - float(data.get("since", 0.0)), stream(tune).get_length()) if tune > 0 else 0.0


# ------------------------------------------------------------------ hands

## `ask` sends it to the host: on land and on a boat's deck the same words, another way there.
static func use(h: Hands, kind: String, d: Dictionary, go: bool, ask: Callable) -> bool:
	match kind:
		RECORDS:
			var tune := playing(d)
			var next := (tune + 1) % (TUNES.size() + 1)
			h.prompt = "E  Play “%s”" % TUNES[0][0] if tune == 0 else "“%s” is playing\nE  %s" % [TUNES[tune - 1][0], "Lift the needle" if next == 0 else "Next record"]
			if go:
				ask.call("gift_record", next, "")
		TEA:
			_tea(h, d, go, ask)
		BOTTLE:
			h.prompt = str(d.get("title", "")) if d.get("ship", "") else "A bottle with a sea in it. Build a ship and it sails in here"
			if h.player.world.shipyard.ships.size() > 1:
				h.prompt += "\nE  Another ship"
			if go and not h.player.world.shipyard.ships.is_empty():
				ask.call("gift_ship", 0, "")
		CLOCK:
			h.prompt = Cosy.clock_words(Clock.part())
		WREATH:
			h.prompt = ["Blossom for spring", "Shells for summer", "Red leaves for autumn", "Berries for winter"][Seasons.of(Clock.day())]
		_:
			return false
	return true


static func _tea(h: Hands, d: Dictionary, go: bool, ask: Callable) -> void:
	var cups := int(d.get("cups", 0))
	var p := h.player
	var held := p.held_item if p.held == "item" and LEAVES.has(p.held_item) and Save.count(p.held_item) > 0 else ""
	var tea: String = LEAVES.get(d.get("leaf", ""), ["Tea"])[0]
	if held and cups + int(LEAVES[held][1]) <= MOST_CUPS:
		h.prompt = h.put_line("Put your %s in the kettle" % Items.name_of(held).to_lower(), true)
		if cups:
			h.prompt += "\nE  Pour a cup. %s, %s" % [tea, cup_words(cups)]
		if h.puts_in(go and cups == 0):
			ask.call("gift_brew", 0, held)
		elif go:
			ask.call("gift_pour", 0, "")
	elif cups > 0:
		h.prompt = "E  Pour a warm cup\n%s, %s" % [tea, cup_words(cups)]
		if go:
			ask.call("gift_pour", 0, "")
	else:
		h.prompt = "The kettle is on. Bring mint, lavender, a lemon or daisies"


static func cup_words(n: int) -> String:
	return "one more cup" if n == 1 else "%d cups" % n


# ------------------------------------------------------------------ the host

## Changes `d` and says "" or why not. The same for a room and for a boat.
static func change(gifts: Gifts, peer: int, kind: String, d: Dictionary, action: String, n: int, item: String) -> String:
	match action:
		"gift_record":
			if kind != RECORDS or n < 0 or n > TUNES.size():
				return "Give it a moment"
			d["tune"] = n
			d["since"] = Clock.now
		"gift_brew":
			if kind != TEA or not LEAVES.has(item):
				return "That doesn't make tea"
			if int(d.get("cups", 0)) + int(LEAVES[item][1]) > MOST_CUPS:
				return "The kettle is full"
			d["cups"] = int(d.get("cups", 0)) + int(LEAVES[item][1])
			d["leaf"] = item
		"gift_pour":
			if kind != TEA or int(d.get("cups", 0)) < 1:
				return "The kettle is empty"
			d["cups"] = int(d.cups) - 1
			gifts._cup.rpc_id(peer, str(d.get("leaf", "")))
		"gift_ship":
			if kind != BOTTLE or not show_ship(gifts.together.world, d, true):
				return "Build a ship first"
		_:
			return "Give it a moment"
	return ""


## Puts the first ship in, or the next one, painted as it is today.
static func show_ship(world: World, d: Dictionary, next: bool) -> bool:
	var ids: Array = world.shipyard.ships.keys().filter(func(id: int) -> bool: return world.shipyard.ships[id] is not Tractor)
	if ids.is_empty():
		return false
	var at := ids.find(int(d.get("which", 0)))
	if next or at < 0:
		at = (at + 1) % ids.size()
	var ship: Ship = world.shipyard.ships[ids[at]]
	d["which"] = ids[at]
	d["ship"] = ship.kind
	d["title"] = ship.title
	d["looks"] = ship.looks.duplicate()
	d["coat"] = ship.paint
	return true


# ------------------------------------------------------------------ standing in a room

static func build(s: Soft, kind: String) -> bool:
	match kind:
		RECORDS:
			CosyLooks.record_player(s)
			CosyLooks.horn(s)
		CHAIR:
			CosyLooks.chair_stand(s)
			CosyLooks.chair_basket(s)
		NEST: CosyLooks.nest(s)
		CLOCK:
			CosyLooks.clock(s)
			for hand: Callable in [CosyLooks.clock_fish, CosyLooks.clock_bubble]:
				var part := Soft.new()
				hand.call(part)
				for i in part.verts.size():
					s.verts.append(part.verts[i].rotated(Vector3.BACK, 0.6 if hand == CosyLooks.clock_fish else -0.9) + Vector3(0, 0.40, 0.045))
					s.norms.append(part.norms[i].rotated(Vector3.BACK, 0.6 if hand == CosyLooks.clock_fish else -0.9))
				s.cols.append_array(part.cols)
		TEA: CosyLooks.tea_corner(s)
		BOTTLE:
			CosyLooks.bottle_stand(s)
			CosyLooks.little_boat(s)               # only for the picture: the real one comes from your dock
		WREATH: CosyLooks._wreath(s, 3)
		LIGHTS: FairyLights.sample(s)
		_: return false
	return true


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var size: Vector3 = Pieces.LIST[p.kind].size
	match p.kind:
		LIGHTS:
			FairyLights.furnish(base, p, root)
			return
		RECORDS:
			base._mesh(root, _soft("record_base", CosyLooks.record_player))
			base._mesh(root, _soft("record_horn", CosyLooks.horn))
			var disc := base._mesh(root, null)
			disc.position = Vector3(0.035, 0.231, 0.03)
			disc.set_meta("keep_color", true)
			p.parts["disc"] = disc
			players[p.id] = p
			base._block(body, Vector3(0, 0.115, 0), Vector3(0.54, 0.23, 0.46))
			base._block(body, Vector3(0, 0.62, -0.03), Vector3(0.44, 0.60, 0.26))
		CHAIR:
			base._mesh(root, _soft("chair_stand", CosyLooks.chair_stand))
			Homely._move(base, p, root, _soft("chair_basket", CosyLooks.chair_basket), Homely.Move.HAMMOCK, CosyLooks.SWING)
			base._block(body, Vector3(0, 0.05, -0.10), Vector3(0.94, 0.09, 0.94))
			base._block(body, Vector3(0, 0.44, 0.0), Vector3(1.02, 0.30, 0.94))
			base._block(body, Vector3(0, 1.17, -0.62), Vector3(1.30, 1.40, 0.22))
			base._block(body, Vector3(0, 2.10, -0.34), Vector3(0.16, 0.22, 0.80))
		NEST:
			base._mesh(root, Pieces.plain(NEST))
			base._block(body, Vector3(0, 0.14, 0.05), Vector3(2.20, 0.28, 1.40))
			base._block(body, Vector3(0, 0.48, -0.58), Vector3(1.90, 0.56, 0.26))
		CLOCK:
			base._mesh(root, _soft("fish_clock_case", CosyLooks.clock))
			base._block(body, Vector3(0, size.y * 0.5, 0), size)
			var hour := Homely._move(base, p, root, _soft("fish_clock_hour", CosyLooks.clock_fish), Homely.Move.HOUR, 0.0, 1.0)
			hour.position = Vector3(0, 0.40, 0.045)
			var minute := Homely._move(base, p, root, _soft("fish_clock_minute", CosyLooks.clock_bubble), Homely.Move.MINUTE)
			minute.position = Vector3(0, 0.40, 0.052)
		TEA:
			base._mesh(root, Pieces.plain(TEA))
			base._block(body, Vector3(0, 0.32, 0), Vector3(0.66, 0.64, 0.66))
			base._block(body, Vector3(-0.05, 0.86, -0.05), Vector3(0.36, 0.44, 0.34))
			var steam := base._mesh(root, KitchenLooks._cached("steam", KitchenLooks._vapour.bind(false)), KitchenLooks.steam_mat())
			steam.position = Vector3(0.15, 0.93, 0.03)
			steam.scale = Vector3.ONE * 0.42
			steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Settings.draw_until(steam, 24.0)
			p.parts["steam"] = steam
			var flame := Homely._move(base, p, root, Homely._cached("flame", func(k: MeshKit) -> void: Homely._flames(k, Vector3.ZERO)), Homely.Move.FIRE)
			flame.position = Vector3(-0.07, 0.655, -0.06)
			flame.scale = Vector3.ONE * 0.11
			p.parts["flame"] = flame
		BOTTLE:
			base._mesh(root, _soft("bottle_stand", CosyLooks.bottle_stand))
			Homely._pane(base, root, _soft("bottle_glass", CosyLooks.bottle))
			base._block(body, Vector3(0.02, 0.15, 0), Vector3(0.60, 0.30, 0.25))
		WREATH:
			p.parts["wreath"] = base._mesh(root, null)
			base._block(body, Vector3(0, size.y * 0.5, 0), size)


static func _soft(key: String, fill: Callable) -> ArrayMesh:
	return GiftThings.part(key, func() -> ArrayMesh:
		var s := Soft.new()
		fill.call(s)
		return s.commit())


static func dress(base: Base, p: Base.Piece, was: Dictionary) -> void:
	match p.kind:
		LIGHTS:
			FairyLights.dress(p)
		RECORDS:
			var tune := playing(p.data)
			p.parts.disc.mesh = CosyLooks.record(maxi(0, tune - 1))
			if not was.is_empty() and playing(was) != tune and not Net.dedicated:
				Sfx.play_at("needle", p.pos + Vector3.UP * 0.3, -6.0, 1.0, 12.0)
		TEA:
			p.parts.steam.visible = int(p.data.get("cups", 0)) > 0
			if int(p.data.get("cups", 0)) < int(was.get("cups", 0)) and not Net.dedicated:
				Sfx.play_at("pour", p.pos + Vector3.UP * 0.7, -10.0, 1.35, 12.0)
		BOTTLE:
			_bottled(base, p, was)
		WREATH:
			p.parts.wreath.mesh = CosyLooks.wreath(Seasons.of(Clock.day()))
			p.parts["season"] = Seasons.of(Clock.day())


## The ship itself, a few centimetres long.
static func _bottled(_base: Base, p: Base.Piece, was: Dictionary) -> void:
	var key := [p.data.get("ship", ""), p.data.get("looks", {}), p.data.get("coat", -1)]
	if p.parts.get("shown") == key:
		return
	p.parts["shown"] = key
	if p.parts.has("ship"):
		p.parts.ship.queue_free()
		p.parts.erase("ship")
	var kind: String = key[0]
	if kind.is_empty() or Net.dedicated or not (was is Dictionary):
		return
	var small := mini_ship(kind, key[1], key[2])
	if small != null:
		p.node.add_child(small)
		p.parts["ship"] = small


static func mini_ship(kind: String, looks: Dictionary, paint: int) -> Node3D:
	var root := Node3D.new()
	var model := {}
	match kind:
		Ship.ACORN: model = AcornModel.dress(root)
		Ship.WALNUT: model = WalnutModel.dress(root)
		Ship.HAZELNUT: model = HazelnutModel.dress(root)
		Ship.WILLOW: model = WillowModel.dress(root)
		Ship.COCONUT:
			model = CocoModel.dress(root)
			CocoLooks.still(model)
			for inside: String in ["flesh", "boards", "inner", "cushions", "pool"]:
				(model[inside] as MeshInstance3D).visible = false      # nobody sees that far in
			for foot: MeshInstance3D in model.feet:
				foot.visible = false               # they'd stick out through the glass
		_:
			root.free()
			return null
	var tint := Color(1, 1, 1, 0)
	if paint >= 0 and paint < Items.FLOWERS.size():
		tint = Items.LIST[Items.FLOWERS[paint]].flower
		tint.a = 0.88
	ShipLooks.wear(model, kind, ShipLooks.tidy(kind, looks), tint)
	var box := AABB()
	var first := true
	for node: Node in root.find_children("*", "", true, false):
		if node is Light3D or node is GPUParticles3D or node is CPUParticles3D or node is CollisionObject3D or node is Label3D:
			node.queue_free()
		elif node is MeshInstance3D and node.mesh != null:
			if not node.visible or node.material_override is ShaderMaterial and node.material_override.shader.resource_path.ends_with("dry_lid.gdshader"):
				node.queue_free()
				continue
			var to := Transform3D.IDENTITY
			var up: Node = node
			while up != root and up is Node3D:
				to = (up as Node3D).transform * to
				up = up.get_parent()
			var part: AABB = to * node.mesh.get_aabb()
			box = part if first else box.merge(part)
			first = false
			node.visibility_range_end = 16.0
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ships are built with the water at y 0, so that's where the sea in the bottle comes.
	var fit := minf(0.172 / maxf(0.1, box.end.y), minf(0.30 / maxf(0.1, box.size.z), 0.19 / maxf(0.1, box.size.x)))
	if kind == Ship.COCONUT:
		fit *= 0.88                          # it lies deeper than the others
	root.basis = Basis(Vector3.UP, -PI * 0.5).scaled(Vector3.ONE * fit)
	root.position = Vector3(-0.03, CosyLooks.SEA, 0) - root.basis * Vector3(box.get_center().x, 0, box.get_center().z)
	return root


## Every few seconds: the wreaths look at the calendar.
static func seasons(base: Base) -> void:
	var now := Seasons.of(Clock.day())
	for p: Base.Piece in base.pieces.values():
		if p.kind == WREATH and p.parts.get("season", now) != now:
			dress(base, p, {})
