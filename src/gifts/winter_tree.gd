class_name WinterTree
extends RefCounted
## A chubby little pine in a round pot. It starts bare: flowers, shells, biscuits and small finds
## hang on it as themselves in small, up to twelve, and come off again. Its lights wake up in the
## evening by themselves. On the morning of the winter festival everybody finds a present from the
## islanders under one.

const KIND := "winter_tree"
const PIECE := {"name": "Little winter tree", "tab": "Home", "slot": "free", "cost": {"wood": 3, "fibre": 6, "stone": 2}, "size": Vector3(0.90, 1.72, 0.90), "dry": true,
	"about": "Hang flowers, shells and biscuits on it. On Star fishing morning the islanders leave a present under it"}
const FIT := 0.17                       # how big a thing on it is
const GREEN := Color("4f9268")
const TIP := Color("8cc48a")
const DEEP := Color("2f6a52")
const POT := Color("cf7a58")
const RIM := Color("e39a72")
const GOLD := Color("f2c25c")
const WIRE := Color("3c6a4e")
const LIGHTS := 34
const STAR := Vector3(0, 1.60, 0)
## [foot of the skirt, top of it, how wide it is]
const SKIRTS := [[0.37, 0.90, 0.55], [0.64, 1.12, 0.465], [0.90, 1.34, 0.365], [1.14, 1.54, 0.255]]
const BULBS := [Color("ffd98a"), Color("ffb38a"), Color("fff0c4"), Color("ffc9b8")]
## What the islanders put in their presents.
const SURPRISES := [["honey_biscuit", 4], ["chocolate", 4], ["marshmallow", 5], ["charm_heart", 1], ["charm_star", 1], ["candle", 1], ["plush", 1], ["bouquet_poppy", 1], ["treat", 3]]

static var _spots: Array[Vector3] = []
static var _hull: ConvexPolygonShape3D

var gifts: Gifts


## Where things hang: on the three lower skirts, a little over the lip and right against the leaves.
static func spots() -> Array[Vector3]:
	if _spots.is_empty():
		for ring: Array in [[5, 0, 0.0], [4, 1, 0.5], [3, 2, 0.2]]:
			var skirt: Array = SKIRTS[ring[1]]
			for i in int(ring[0]):
				var a := TAU * (i + float(ring[2])) / int(ring[0])
				var wave := cos((a - int(ring[1]) * 0.37) * (11 - int(ring[1]) * 2))
				var out: float = skirt[2] * (1.0 + 0.075 * wave) + 0.022
				_spots.append(Vector3(sin(a) * out, lerpf(skirt[0], skirt[1], 0.30), cos(a) * out))
	return _spots


static func hung(data: Dictionary) -> Array:
	var list: Variant = data.get("hung", [])
	var out := []
	for i in spots().size():
		var item: Variant = list[i] if list is Array and i < list.size() else ""
		out.append(item if item is String else "")
	return out


static func count(data: Dictionary) -> int:
	return hung(data).filter(func(item: String) -> bool: return not item.is_empty()).size()


static func fits(item: String) -> bool:
	if Present.is_one(item) or item == Present.BOX or item.begins_with("seed_") or item in Keepsakes.PLAIN or not Keepsakes.can_keep(item):
		return false
	var info: Dictionary = Items.LIST[item]
	return not (info.has("dish") or info.has("pan_load") or info.has("tin") or info.has("ingredient") and not item.begins_with("honey_b"))


# ------------------------------------------------------------------ hands

static func use(h: Hands, p: Base.Piece, go: bool) -> bool:
	var point: Vector3 = h._piece_hit.get("position", p.node.to_global(Vector3(0, 0.8, 0.5)))
	var base := h.player.world.base
	words(h, p.data, p.node.to_local(point), go, func(what: String, spot: int, item: String) -> void:
		var why := base.room_requests.send(base, p.id, what, {"point": point, "side": spot, "item": item}, {item: 1} if what == "gift_hang" else {})
		if why:
			h._say(why))
	return not h.player.building() or go


## `at` is where you look, as the tree sees it. `ask` sends it to the host.
static func words(h: Hands, data: Dictionary, at: Vector3, go: bool, ask: Callable) -> void:
	var list := hung(data)
	var player := h.player
	var holding := player.held_item if player.held == "item" and fits(player.held_item) and Save.count(player.held_item) > 0 else ""
	var free := _near(at, list, true)
	var full := _near(at, list, false)
	var n := count(data)
	var off := false
	if holding and free >= 0:
		h.prompt = "E  Hang your %s on it" % Items.name_of(holding).to_lower()
		if go:
			ask.call("gift_hang", free, holding)
			player.swing()
		elif full >= 0:
			h.keys = "X  Take the %s off" % Items.name_of(list[full]).to_lower()
			off = Controls.tapped("take_down")
	elif full >= 0:
		h.prompt = "E  Take the %s off" % Items.name_of(list[full]).to_lower()
		off = go
	elif n == 0:
		h.prompt = "Bare as a twig. Hold a flower, a shell or a biscuit to hang it up"
	else:
		h.prompt = "%d of %d on it. Hold something small to hang it up" % [n, list.size()]
	if off and not Save.room_for({list[full]: 1}):
		h._say("Your pack is full")
	elif off:
		ask.call("gift_unhang", full, list[full])


## The nearest place that's free, or the nearest thing you're looking at.
static func _near(at: Vector3, list: Array, free: bool) -> int:
	var best := -1
	var gap := INF if free else 0.30
	for i in list.size():
		if list[i].is_empty() != free:
			continue
		var d := at.distance_to(spots()[i] - Vector3.UP * (0.0 if free else 0.08))
		if d < gap:
			gap = d
			best = i
	return best


# ------------------------------------------------------------------ the host

static func request(base: Base, p: Base.Piece, peer: int, action: String, data: Dictionary, paid: Dictionary) -> String:
	if p.kind != KIND:
		return "Choose a tree"
	var spot: Variant = data.get("side")
	var item: Variant = data.get("item")
	if spot is not int or spot < 0 or spot >= spots().size() or item is not String:
		return "Choose a branch"
	var list := hung(p.data)
	if action == "gift_hang":
		if not Items.LIST.has(item) or not fits(item) or not Power.paid_for({item: 1}, paid, {}):
			return "Check what you're holding"
		if not list[spot].is_empty():
			spot = list.find("")
			if spot < 0:
				return "There's no room left on it"
		list[spot] = item
	else:
		if not paid.is_empty():
			return "Check the materials"
		if list[spot] != item:
			return "Somebody already took it"
		list[spot] = ""
		base._give.rpc_id(peer, {item: 1})
	p.data["hung"] = list
	base._tell(p)
	return ""


## Every two seconds on the host, all through the festival: whoever is here and hasn't had one yet.
func morning() -> void:
	if Seasons.festival_now() != Seasons.WINTER:
		return
	var world := gifts.together.world
	var day := Clock.day()
	for peer: int in gifts.here:
		var token: String = gifts.here[peer]
		var p: Player = world.players.get(peer)
		if int(gifts.mornings.get(token, -1)) == day or p == null:
			continue
		var spot := _under(token, Together.where(p))
		if spot.is_empty():
			continue
		gifts.mornings[token] = day
		var pick: Array = SURPRISES[absi(("%s%d" % [token, day]).hash()) % SURPRISES.size()]
		if not Items.LIST.has(pick[0]):
			pick = SURPRISES[0]
		var paper := 1 + absi(("%d%s" % [day, token]).hash()) % Items.FLOWERS.size()
		var present := Present.pack(pick[0], pick[1], {}, paper, absi(token.hash() + day) % 4, Gifts.ISLANDERS, Gifts.ISLANDERS)
		Present.learn(present)
		gifts._stand({"present": present, "for": token, "for_name": gifts._name_of(token), "by": "", "by_name": Gifts.ISLANDERS}, spot.pos, spot.yaw, spot.get("ship"))
		var where: String = "the tree in %s" % spot.ship.title if spot.get("ship") != null else ("your tree" if spot.get("own", false) else "the winter tree")
		gifts._note.rpc_id(peer, "Something is under %s this morning" % where)
		world.save_world()


## A free place round the nearest tree of theirs, or round the nearest one there is, ashore or on a
## ship: {pos, yaw} and the ship it's on.
func _under(token: String, at: Vector3) -> Dictionary:
	var base := gifts.together.world.base
	var trees: Array = []                  # [theirs, how far, the tree, its ship]
	for p: Base.Piece in base.pieces.values():
		if p.kind == KIND:
			trees.append([p.data.get("owner", "") == token, p.pos.distance_squared_to(at), p, null])
	for ship: Ship in gifts.together.world.shipyard.ships.values():
		if ship.cabin == null or ship.berth == Ship.Berth.BUILDING:
			continue
		for room: Cabin.Room in ship.cabin.rooms.values():
			if room.kind == KIND:
				trees.append([room.data.get("owner", "") == token, ship.to_global(room.pos).distance_squared_to(at), room, ship])
	trees.sort_custom(func(a: Array, b: Array) -> bool: return a[0] if a[0] != b[0] else a[1] < b[1])
	for row: Array in trees:
		if row[3] != null:
			var aboard := GiftsAboard.round_tree(row[3], row[2])
			if not aboard.is_empty():
				return aboard
			continue
		var tree: Base.Piece = row[2]
		for r: float in [0.70, 0.95]:
			for i in 10:
				var a := tree.yaw + TAU * i / 10.0 + (0.3 if r > 0.8 else 0.0)
				var pos := tree.pos + Vector3(sin(a), 0, cos(a)) * r
				if base._why_not_free(Present.KIND, pos, a + PI).is_empty():
					return {"pos": pos, "yaw": a + PI, "own": row[0]}
	return {}


# ------------------------------------------------------------------ the look

static func build(s: Soft) -> void:
	_foot(s)
	_leaves(s)
	_starfish(s, STAR)
	wire(s)


static func _leaves(s: Soft) -> void:
	for i in SKIRTS.size():
		_skirt(s, SKIRTS[i], 11 - i * 2, i * 0.37)


## The same leaves, with how near each bit is to a bulb in the colour's alpha: that's where they
## glow at night. The star shines all over.
static func _night_leaves() -> ArrayMesh:
	var s := Soft.new()
	_leaves(s)
	_warm(s, 0, 0.85)
	var star := s.verts.size()
	_starfish(s, STAR)
	for i in range(star, s.verts.size()):
		s.cols[i].a = 0.35
	return s.commit()


## Everything built since `from`: the nearer to a bulb, the more it glows.
static func _warm(s: Soft, from: int, much: float) -> void:
	var bulbs: Array[Vector3] = []
	for i in LIGHTS:
		bulbs.append(_bulb_at(i))
	for i in range(from, s.verts.size()):
		var near := INF
		for at in bulbs:
			near = minf(near, at.distance_squared_to(s.verts[i]))
		s.cols[i].a = 1.0 - much * exp(-near / 0.0075)


static func _foot(s: Soft) -> void:
	# A round pot on three little feet, with a rim and a painted band.
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		s.ball(Vector3(cos(a) * 0.15, 0.03, sin(a) * 0.15), Vector3(0.055, 0.04, 0.055), POT.darkened(0.2), Basis.IDENTITY, 6)
	s.add(Soft._turned("winter_pot", PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.03, 0.13), Vector2(0.055, 0.185), Vector2(0.13, 0.235), Vector2(0.22, 0.252), Vector2(0.30, 0.240), Vector2(0.335, 0.225)]), 22), Transform3D.IDENTITY, POT)
	s.ring(Vector3(0, 0.205, 0), Vector2(0.250, 0.250), 0.014, Color("f7e3c0"), Basis.IDENTITY, 1.0)
	s.ring(Vector3(0, 0.335, 0), Vector2(0.236, 0.236), 0.034, RIM, Basis.IDENTITY, 1.0)
	s.ball(Vector3(0, 0.325, 0), Vector3(0.220, 0.030, 0.220), Color("5d4234"), Basis.IDENTITY, 6)
	s.limb(Vector3(0, 0.30, 0), Vector3(0, 0.62, 0), 0.062, 0.050, Color("8a5f43"), false, 10)


## One round skirt of the tree: wavy at the lip, thick, and curled in underneath.
static func _skirt(s: Soft, skirt: Array, waves: int, turn: float) -> void:
	var foot: float = skirt[0]
	var top: float = skirt[1]
	var wide: float = skirt[2]
	var rows: Array = []
	var shape := [[1.0, 0.05], [0.90, 0.34], [0.73, 0.60], [0.52, 0.81], [0.32, 0.95], [0.155, 1.0], [0.045, 0.985], [-0.015, 0.90], [0.02, 0.74], [0.10, 0.45], [0.16, 0.08]]
	var around := waves * 4
	for row: Array in shape:
		var line: Array[Vector3] = []
		for j in around:
			var a := TAU * j / around + turn
			var wave := cos(a * waves - turn * waves)
			var lip := smoothstep(0.35, 1.0, row[1])
			var r: float = wide * row[1] * (1.0 + 0.075 * wave * lip)
			line.append(Vector3(sin(a) * r, lerpf(foot, top, row[0]) - 0.040 * maxf(0.0, wave) * lip, cos(a) * r))
		rows.append(line)
	s.sheet(rows, func(i: int, j: int) -> Color:
		if i >= 7:
			return DEEP
		var c := GREEN.lerp(TIP, [0.0, 0.05, 0.12, 0.24, 0.45, 0.85, 0.7][i])
		return c.lightened(0.03) if (j / 2) % 2 else c, Vector3(0, lerpf(foot, top, 0.30), 0), true, false)


## The star on top grew in the sea.
static func _starfish(s: Soft, at: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		s.star(at + Vector3(0, 0, side * 0.006), 0.112, GOLD if side > 0.0 else GOLD.darkened(0.04), Basis(Vector3.UP, PI if side > 0.0 else 0.0))
	s.ball(at, Vector3(0.048, 0.048, 0.034), GOLD.lightened(0.14), Basis.IDENTITY, 6)
	for i in 5:
		var a := TAU * i / 5.0
		for side: float in [-1.0, 1.0]:
			s.ball(at + Vector3(sin(a) * 0.058, cos(a) * 0.058, side * 0.026), Vector3.ONE * 0.0085, Color("fff3cf"), Basis.IDENTITY, 4)


## Little lights along a wire that winds down the tree. The colour's alpha says when each twinkles.
static func lights() -> ArrayMesh:
	var s := Soft.new()
	for i in LIGHTS:
		var at := _bulb_at(i)
		var c: Color = BULBS[i % BULBS.size()]
		c.a = fposmod(i * 0.618, 1.0)
		s.ball(at, Vector3(0.018, 0.022, 0.018), c, Basis.IDENTITY, 5)
	return s.commit()


static func _bulb_at(i: int) -> Vector3:
	var at := _wire_at(i / float(LIGHTS - 1))
	return at + Vector3(at.x, 0, at.z).normalized() * 0.010


static func wire(s: Soft) -> void:
	var last := _wire_at(0.0)
	for i in range(1, 97):
		var at := _wire_at(i / 96.0)
		s.limb(last, at, 0.0045, 0.0045, WIRE, false, 5)
		last = at


## Down in a spiral, always just outside the skirt it passes.
static func _wire_at(t: float) -> Vector3:
	var y := lerpf(1.40, 0.46, t)
	var a := t * TAU * 4.3
	var r := 0.0
	for skirt: Array in SKIRTS:
		if y < skirt[0] or y > skirt[1]:
			continue
		var up: float = inverse_lerp(skirt[0], skirt[1], y)
		var shape := [[1.0, 0.05], [0.90, 0.34], [0.73, 0.60], [0.52, 0.81], [0.32, 0.95], [0.155, 1.0], [0.0, 1.0]]
		for i in shape.size() - 1:
			if up <= shape[i][0] and up >= shape[i + 1][0]:
				r = maxf(r, float(skirt[2]) * lerpf(shape[i + 1][1], shape[i][1], inverse_lerp(shape[i + 1][0], shape[i][0], up)))
	return Vector3(sin(a) * (r + 0.022), y, cos(a) * (r + 0.022))


static func hull() -> ConvexPolygonShape3D:
	if _hull == null:
		var points := PackedVector3Array()
		for ring: Array in [[0.38, 0.54], [0.56, 0.54], [1.18, 0.30], [1.66, 0.08]]:
			for i in 10:
				points.append(Vector3(sin(TAU * i / 10.0) * ring[1], ring[0], cos(TAU * i / 10.0) * ring[1]))
		_hull = ConvexPolygonShape3D.new()
		_hull.points = points
	return _hull


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, GiftThings.part("tree_foot", func() -> ArrayMesh:
		var s := Soft.new()
		_foot(s)
		wire(s)
		return s.commit()))
	base._mesh(root, GiftThings.part("tree_leaves", _night_leaves), GiftThings.leaf_skin()).set_meta("keep_color", true)
	base._block(body, Vector3(0, 0.19, 0), Vector3(0.44, 0.38, 0.44))
	var cone := CollisionShape3D.new()
	cone.shape = hull()
	body.add_child(cone)
	var bulbs := base._mesh(root, GiftThings.part("tree_lights", lights), GiftThings.glow_skin())
	bulbs.set_instance_shader_parameter("lamp", Vector4(1.0, p.id % 89, 0, 0))
	bulbs.set_meta("keep_color", true)
	bulbs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.parts["lamp"] = base._glow(root, Vector3(0, 1.05, 0), Color("ffd49a"), 3.6, 0.0)
	GiftThings.lit(p, 1.05)
	var shown: Array[MeshInstance3D] = []
	for at in spots():
		var mesh := base._mesh(root, null)
		mesh.position = at
		mesh.set_meta("keep_color", true)
		shown.append(mesh)
	p.parts["hung"] = shown


static func dress(p: Base.Piece) -> void:
	var list := hung(p.data)
	var shown: Array = p.parts.get("hung", [])
	for i in mini(list.size(), shown.size()):
		var item: String = list[i]
		shown[i].mesh = _dangling(item) if item and Items.LIST.has(item) else null
		# Turned to face out from the tree, each a little differently.
		shown[i].rotation = Vector3(0, facing(i), 0)


static func facing(i: int) -> float:
	return atan2(spots()[i].x, spots()[i].z) + PI + 0.25 * sin(i * 2.1)


## The tree for a ship, where everything is one mesh: bulbs, star and the leaves beside each bulb glow
## a little all the time. By day nobody sees that.
static func whole_aboard() -> ArrayMesh:
	var s := Soft.new()
	_foot(s)
	wire(s)
	var from := s.verts.size()
	_leaves(s)
	_warm(s, from, 0.38)
	for i in LIGHTS:
		s.ball(_bulb_at(i), Vector3(0.018, 0.022, 0.018), MeshKit.glow(BULBS[i % BULBS.size()], 0.55), Basis.IDENTITY, 5)
	var star := s.verts.size()
	_starfish(s, STAR + Vector3(0, 0.001, 0))
	for i in range(star, s.verts.size()):
		s.cols[i].a = 0.78
	return s.commit()


## The thing itself in small, under a loop of golden thread.
static func _dangling(item: String) -> ArrayMesh:
	return GiftThings.part("hung_" + item, func() -> ArrayMesh:
		var small := Keepsakes.model(item, FIT)
		if small == null:
			return null
		var tall := small.get_aabb().size.y
		var merge := Cabin.Merge.new()
		merge.add(small, Transform3D(Basis.IDENTITY, Vector3(0, -tall - 0.028, 0)))
		var s := Soft.new()
		s.limb(Vector3(0, 0.020, 0.012), Vector3(0, -0.034, 0), 0.004, 0.004, GOLD, true, 5)
		s.ball(Vector3(0, -0.028, 0), Vector3(0.013, 0.010, 0.013), GOLD.lightened(0.1), Basis.IDENTITY, 5)
		merge.add(s.commit(), Transform3D.IDENTITY)
		return merge.commit())
