class_name SeaAnimals
extends Node
## What lives on a sea farm: mussels on a rope, a round pen for fish you caught and a snail
## that keeps the glass clean. The host owns it all. What there is to take waits in
## data.out, like in a machine, so whatever fetches things from machines finds it too.
## Nobody goes away when you forget them: they just have nothing for you that day.

const ROPE := "mussel_rope"
const PEN := "fish_pen"
const SNAIL := "snail_house"
const CLAM := "clam_light"
const KINDS := [ROPE, PEN, SNAIL, CLAM]
const PIECES := {
	"mussel_rope": {"name": "Mussel rope", "tab": "Garden", "slot": "free", "cost": {"rope": 4, "stone": 3}, "size": Vector3(2.2, 2.05, 0.5), "wet": true,
		"about": "Mussels settle on it by themselves, and now and then one brings a pearl"},
	"fish_pen": {"name": "Round pen", "tab": "Garden", "slot": "free", "cost": {"rope": 7, "copper": 3, "stone": 6}, "size": Vector3(3.46, 1.5, 3.46), "wet": true,
		"about": "For six fish you caught. Feed them greens once a day and they leave roe by morning"},
	"snail_house": {"name": "Snail house", "tab": "Garden", "slot": "free", "cost": {"stone": 2, "sand": 2, "glass": 1}, "size": Vector3(0.54, 0.5, 0.54), "dry": true,
		"about": "A snail that keeps the glass of a room clean. Beds in there get more light"},
	"clam_light": {"name": "Pearl light", "tab": "Home", "slot": "free", "cost": {"sea_pearl": 1, "sand": 1, "stone": 1}, "size": Vector3(0.56, 0.52, 0.5),
		"about": "A pearl in an open clam. It glows in and out of the water and needs no sparks"},
}
const IDEAS := {
	"sea_beds": {"name": "Sea beds", "about": "Grow food on the sea floor", "price": 70, "branch": "Under water", "card": Vector2i(0, 2), "pieces": ["reef_planter"],
		"tip": "Put a reef planter on the sea floor. The shop has sea grapes and noodle kelp for it"},
	"sea_shells": {"name": "Mussel ropes", "about": "Mussels to cook, and now and then a pearl", "price": 80, "needs": "sea_beds", "branch": "Under water", "card": Vector2i(1, 2), "pieces": ["mussel_rope", "clam_light"],
		"tip": "Put a mussel rope on the sea floor and come back later"},
	"round_pen": {"name": "Round pen", "about": "Keep fish you caught. Fed fish leave roe", "price": 150, "needs": "sea_shells", "branch": "Under water", "card": Vector2i(2, 2), "pieces": ["fish_pen"],
		"tip": "Let a few fish into the pen and give them weeds or kelp. Look again in the morning"},
	"shelf_garden": {"name": "Shelf garden", "about": "Land crops in a small dry room, faster on sparks", "price": 130, "needs": "sea_beds", "branch": "Under water", "card": Vector2i(1, 3), "pieces": ["grow_shelf", "snail_house"],
		"tip": "A shelf garden fits in a room under water. Sparks light its lamps"},
}
const ITEMS := {
	"sea_pearl": {"name": "Pearl", "worth": 26, "about": "Makes a pearl light, or sells well at a farm stand"},
}

const MUSSELS := 6
const MUSSEL_DAYS := 0.13         # for one bunch
const PEARL_CHANCE := 0.06        # with each bunch
const FISH_ROOM := 6
const FISH_LONG := 1.75           # bigger fish want the open sea
const FEED := ["weed", "kelp", "noodle_kelp", "sea_grapes", "fibre", "pea", "kale", "spoiled_fish"]
const MOST_ROE := 12
const CLEAN_REACH := 6.0
const PAIR_REACH := 8.0
const REACH := Hands.ARM + 0.5
const PEN_REACH := 1.6             # the net keeps you this much further from its middle
const FISH_NAMES := ["Dumpling", "Miso", "Noodle", "Marble", "Sprinkle", "Olive", "Tofu", "Bubbles", "Pickle", "Peaches",
	"Dot", "Mochi", "Ginger", "Blueberry", "Custard", "Gravy"]

var base: Base
var _live := {}                   # id -> piece, only ours
var _beds := {}                   # and the beds, for who visits them
var _rate := {}
var ground := SeaGround.new()     # the room pieces take up on the sea floor
var _receipts := {}
var _look_left := 0.0


func _ready() -> void:
	ground.base = base
	Net.left.connect(func(peer: int, _who: String) -> void:
		_rate.erase(peer)
		_receipts.erase(peer))


static func fresh(kind: String) -> Dictionary:
	match kind:
		ROPE: return {"out": {}, "grow": 0.0}
		PEN: return {"fish": [], "fed": -5, "pair": false, "dawn": today(), "out": {}}
		CLAM: return {"on": true}
	return {}


static func today() -> int:
	return floori(Clock.now / Clock.DAY)


static func roll(id: int, day: int, n: int) -> float:
	return float(hash(Vector4i(id, day, n, 611)) % 10000) / 10000.0


## Everybody in a pen has a name, the same one for all of us.
static func fish_name(p: Base.Piece, fish: Dictionary) -> String:
	return FISH_NAMES[posmod(p.id * 3 + int(fish.id) * 5, FISH_NAMES.size())]


## Somebody else close enough to feed the fish together with `who`, or null.
func company(p: Base.Piece, who: Player) -> Player:
	for other: Player in base.world.players.values():
		if other != who and not other.asleep and Animals._eye(other).distance_squared_to(p.pos) < PAIR_REACH * PAIR_REACH:
			return other
	return null


func clear() -> void:
	_live.clear()
	_beds.clear()
	ground.clear()
	_receipts.clear()
	_rate.clear()


func added(p: Base.Piece) -> void:
	ground.added(p)
	if p.kind in KINDS:
		p.data.merge(fresh(p.kind))
		_live[p.id] = p
	elif Garden.bed(p.kind):
		_beds[p.id] = p


func removed(p: Base.Piece) -> void:
	_live.erase(p.id)
	_beds.erase(p.id)
	ground.removed(p)


## Our pieces of a kind within reach of a spot.
func near(at: Vector3, kind: String, reach: float) -> Array[Base.Piece]:
	var out: Array[Base.Piece] = []
	for p: Base.Piece in _live.values():
		if p.kind == kind and p.pos.distance_squared_to(at) <= reach * reach:
			out.append(p)
	return out


## Is there a snail looking after the glass round here?
static func clean_glass(at_base: Base, at: Vector3) -> bool:
	if at_base.farm._live.is_empty() or not at_base.is_room(Pieces.cell_of(at + Vector3.UP * 0.2)):
		return false
	return not at_base.farm.near(at, SNAIL, CLEAN_REACH).is_empty()


static func too_big(species: int, weight: float) -> bool:
	return float(FishDB.get_species(species).length) * FishDB.scale_of(species, weight) > FISH_LONG


# ------------------------------------------------------------------ time, on the host

## Every half second from Base._advance. True when the others need to hear about it.
func advance(p: Base.Piece, seconds: float) -> bool:
	match p.kind:
		ROPE: return _settle(p, seconds)
		PEN: return _morning(p)
	return false


static func mussels(p: Base.Piece) -> int:
	return int(p.data.get("out", {}).get("mussel", 0))


func _settle(p: Base.Piece, seconds: float) -> bool:
	var d := p.data
	var before := mussels(p)
	if before >= MUSSELS:
		return false
	d.grow = float(d.get("grow", 0.0)) + seconds / (MUSSEL_DAYS * Clock.DAY)
	while float(d.grow) >= 1.0 and mussels(p) < MUSSELS:
		d.grow = float(d.grow) - 1.0
		d.out["mussel"] = mussels(p) + 1
		if randf() < PEARL_CHANCE:
			d.out["sea_pearl"] = int(d.out.get("sea_pearl", 0)) + 1
	return mussels(p) != before


func _morning(p: Base.Piece) -> bool:
	var d := p.data
	var morning := today()
	if morning <= int(d.dawn):
		return false
	for day in range(maxi(int(d.dawn) + 1, morning - 1), morning + 1):
		if int(d.fed) == day - 1 and not d.fish.is_empty():
			# One from each of them, and one more when two people came to feed them.
			d.out["roe"] = mini(MOST_ROE, int(d.out.get("roe", 0)) + d.fish.size() + int(d.get("pair", false)))
	d.dawn = morning
	d.pair = false
	return true


# ------------------------------------------------------------------ asking the host

func order(id: int, action: String, pay := {}, data := {}) -> String:
	if not Net.active:
		return "There is no open world"
	var caught: Array = []
	if not pay.is_empty() and not Save.take(pay, caught):
		return "It is no longer in your pack"
	var ticket := base._hold_payment(pay, caught)
	data["paid"] = pay
	if not caught.is_empty():
		data["fish"] = [int(caught[0].species), float(caught[0].weight)]
	if rpc_id(1, &"_order", ticket, id, action, data) != OK:
		base._use_answer(ticket, "Could not reach the host")
	return ""


@rpc("any_peer", "call_local", "reliable")
func _order(ticket: int, id: int, action: String, data: Dictionary) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	var peer := Net.sender()
	if ticket <= int(_receipts.get(peer, 0)):
		return                              # already answered: never paid or given twice
	_receipts[peer] = ticket
	var who: Player = base.world.players.get(peer)
	var why := "Wait a moment"
	var now := Engine.get_physics_frames()
	if who == null:
		why = "Your player is still joining the world"
	elif now >= int(_rate.get(peer, 0)):
		_rate[peer] = now + ceili(0.2 * Engine.physics_ticks_per_second)
		why = _apply(who, base.pieces.get(id), action, data)
	base._use_answer.rpc_id(peer, ticket, why)


func _apply(who: Player, p: Base.Piece, action: String, data: Dictionary) -> String:
	if who.frozen or who.asleep or not who.eye().is_finite():
		return "Move closer"
	if p == null or p.kind not in KINDS:
		return "It's gone"
	var middle := p.pos + Vector3.UP * minf(1.0, Pieces.LIST[p.kind].size.y * 0.5)
	var reach := REACH + (PEN_REACH if p.kind == PEN else 0.0)
	if Animals._eye(who).distance_squared_to(middle) > reach * reach:
		return "Move closer"
	var paid: Variant = data.get("paid", {})
	if paid is not Dictionary or paid.size() > 1:
		return "Check what you are holding"
	if action == "feed":
		if p.kind != PEN or paid.is_empty() or paid.keys()[0] not in FEED or not Power.paid_for({paid.keys()[0]: 1}, paid, {}):
			return "They would rather have greens"
	elif action != "let_in" and not paid.is_empty():
		return "Check what you are holding"
	var d := p.data
	match action:
		"collect":
			var goods: Dictionary = d.get("out", {})
			if goods.is_empty():
				return "There is nothing to take yet"
			if who.local and not Save.room_for(goods):
				return "Your pack is full"
			d.out = {}
			base._give.rpc_id(who.id, goods)
		"feed":
			if d.fish.is_empty():
				return "There is nobody to feed yet"
			if int(d.fed) >= today():
				return "They have eaten today"
			d.fed = today()
			d["fed_at"] = Clock.now
			d.pair = company(p, who) != null
		"let_in":
			return _let_in(who, p, data)
		"let_out":
			return _let_out(who, p, data.get("fish_id"))
		"hello":
			if p.kind != SNAIL:
				return "It's gone"
			d["hello"] = Clock.now
		"light":
			if p.kind != CLAM:
				return "It's gone"
			d.on = not d.get("on", true)
		_:
			return "That won't work"
	base._tell(p)
	return ""


func _let_in(who: Player, p: Base.Piece, data: Dictionary) -> String:
	var fish: Variant = data.get("fish")
	var paid: Dictionary = data.paid
	if p.kind != PEN or fish is not Array or fish.size() != 2 or fish[0] is not int or fish[1] is not float:
		return "Choose a fish"
	var species: int = fish[0]
	var weight: float = fish[1]
	if species < 0 or species >= FishDB.LIST.size() or paid != {"fish:%d" % species: 1} or not is_finite(weight) or weight <= 0.0 or weight > FishDB.get_species(species).weight.y + 0.025:
		return "Choose a fish"
	if p.data.fish.size() >= FISH_ROOM:
		return "The pen is full"
	if too_big(species, weight):
		return "That one wants the open sea"
	var id := int(p.data.get("fish_ids", 0)) + 1
	p.data["fish_ids"] = id
	# A place of its own on the way round, so they never bump into each other.
	var place := 0
	while p.data.fish.any(func(other: Dictionary) -> bool: return int(other.get("place", -1)) == place):
		place += 1
	var record := {"id": id, "species": species, "weight": weight, "place": place}
	PetTarget.mark_home(record, who.id)
	p.data.fish.append(record)
	base._tell(p)
	return ""


func _let_out(who: Player, p: Base.Piece, id: Variant) -> String:
	if p.kind != PEN or id is not int:
		return "That fish is gone"
	for i in p.data.fish.size():
		var fish: Dictionary = p.data.fish[i]
		if int(fish.id) != id:
			continue
		var why := PetFish.can_take(who.id, p, fish)
		if why:
			return why
		if who.local and Save.fish_room() <= 0:
			return "Your tackle box is full"
		p.data.fish.remove_at(i)
		base._tell(p)
		base._give_fish.rpc_id(who.id, fish.species, fish.weight)
		return ""
	return "That fish is gone"


# ------------------------------------------------------------------ what you see

func dress(p: Base.Piece, was: Dictionary) -> void:
	var d := p.data
	match p.kind:
		ROPE:
			p.parts.ropes.mesh = SeaFarmLooks.ropes(clampi(mussels(p), 0, MUSSELS), int(d.out.get("sea_pearl", 0)) > 0)
		PEN:
			_dress_pen(p)
		SNAIL:
			if d.get("hello", 0.0) != was.get("hello", 0.0) and Clock.now - float(d.get("hello", -9.0)) < 2.0:
				_heart(p)
		CLAM:
			p.parts.light.visible = d.get("on", true)
			p.parts.clam.visible = d.get("on", true)
			p.parts.shut.visible = not d.get("on", true)


func _dress_pen(p: Base.Piece) -> void:
	var d := p.data
	var ids: Array = d.fish.map(func(f: Dictionary) -> int: return f.id)
	var models: Dictionary = p.parts.models
	for id: int in models.keys():
		if id not in ids:
			models[id].queue_free()
			models.erase(id)
	for i in d.fish.size():
		var fish: Dictionary = d.fish[i]
		if not models.has(fish.id):
			var species := int(fish.species)
			var model := base._mesh(p.node, FishMesh.get_mesh(species), SeaFarmLooks.material(SeaFarmLooks.Mode.FISH))
			var long := clampf(float(FishDB.get_species(species).length) * FishDB.scale_of(species, fish.weight), 0.36, 0.74)
			model.scale = Vector3.ONE * long
			model.extra_cull_margin = 2.6
			Settings.draw_until(model, 60.0)
			var place := int(fish.get("place", i))
			model.set_instance_shader_parameter("sea", Vector4(place * TAU / FISH_ROOM, 1.2 - long * 0.1, 0.4, 0.64 + 0.17 * (place % 2)))
			models[fish.id] = model
		models[fish.id].set_instance_shader_parameter("marked", float(d.get("fed_at", -100.0)))
	var roe := int(d.get("out", {}).get("roe", 0))
	p.parts.gifts.visible = roe > 0
	if roe > 0:
		p.parts.gifts.mesh = SeaFarmLooks.roe_heap(roe)


func furnish(p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var moving := func(mesh: Mesh, mode: SeaFarmLooks.Mode, reach: float) -> MeshInstance3D:
		var mi := base._mesh(root, mesh, SeaFarmLooks.material(mode))
		mi.extra_cull_margin = 0.3
		Settings.draw_until(mi, reach)
		return mi
	match p.kind:
		ROPE:
			base._mesh(root, Pieces.plain(p.kind))
			p.parts["ropes"] = moving.call(SeaFarmLooks.ropes(0, false), SeaFarmLooks.Mode.ROPE, 110.0)
			base._block(body, Vector3(0, 1.0, 0), Vector3(1.5, 1.7, 0.22))
			for x: float in [-0.92, 0.92]:
				base._block(body, Vector3(x, 1.0, 0), Vector3(0.18, 2.0, 0.18))
		PEN:
			base._mesh(root, Pieces.plain(p.kind))
			p.parts["net"] = moving.call(SeaFarmLooks.net(), SeaFarmLooks.Mode.NET, 80.0)
			p.parts["gifts"] = moving.call(null, SeaFarmLooks.Mode.STILL, 60.0)
			p.parts["models"] = {}
			for i in 8:
				var a := TAU * (i + 0.5) / 8.0
				base._block(body, Vector3(cos(a) * 1.52, 0.66, sin(a) * 1.52), Vector3(0.12, 1.3, 1.24), Basis(Vector3.UP, -a))
			base._block(body, Vector3(0, 0.12, 0), Vector3(0.55, 0.3, 0.5))
		SNAIL:
			base._mesh(root, Pieces.plain(p.kind))
			p.parts["trail"] = base._mesh(root, null, trail_material())
			p.parts["snail"] = moving.call(SeaFarmLooks.snail(), SeaFarmLooks.Mode.SNAIL, 45.0)
			p.parts.trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.parts.snail.extra_cull_margin = 1.6
			base._block(body, Vector3(0, 0.2, 0), Vector3(0.44, 0.4, 0.44))
		CLAM:
			p.parts["clam"] = moving.call(Pieces.plain(p.kind), SeaFarmLooks.Mode.CLAM, 90.0)
			p.parts["shut"] = base._mesh(root, SeaFarmLooks.shut_clam())
			p.parts["light"] = base._glow(root, Vector3(0, 0.85, 0.35), Color("ffe2b8"), 6.0, 0.5)
			base._block(body, Vector3(0, 0.2, 0), Vector3(0.48, 0.4, 0.42))


static var _trail: ShaderMaterial


static func trail_material() -> ShaderMaterial:
	if _trail == null:
		_trail = ShaderMaterial.new()
		_trail.shader = preload("res://shaders/sea_trail.gdshader")
	return _trail


func _heart(p: Base.Piece) -> void:
	var snail: MeshInstance3D = p.parts.snail
	if DisplayServer.get_name() == "headless":
		return
	base.world.harvest.chips(snail.global_transform * Vector3(0, 0, 0.15), Color("f6a0b4"), 5)


## Now and then: snails look for a pane, seahorses for a tidy bed, and plants whose water
## changed perk up or droop. Only what is close enough to see.
func _process(delta: float) -> void:
	_look_left -= delta
	if _look_left > 0.0 or Net.dedicated or _live.is_empty() and _beds.is_empty():
		return
	_look_left = 1.5
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	for bed: Base.Piece in _beds.values():
		if bed.node != null and bed.pos.distance_squared_to(eye) < 60.0 * 60.0 and SeaCrops.in_bed(bed.data):
			var sun := int(SeaPlaces.sunny(base, bed))
			if bed.parts.get("sunny", sun) != sun:
				GardenLooks.dress(base, bed)
			bed.parts["sunny"] = sun
			SeaGuests.dress(base, bed)
	for p: Base.Piece in _live.values():
		if p.kind == SNAIL and p.node != null and p.pos.distance_squared_to(eye) < 60.0 * 60.0:
			_place_snail(p)


## Up the nearest free pane of its pod, or round its own house where there's none. Each
## wall has two, with a post between them, and no furniture may stand in front.
func _place_snail(p: Base.Piece) -> void:
	var cell := Pieces.cell_of(p.pos + Vector3.UP * 0.2)
	var side := -1
	var nearest := INF
	if base.is_pod(cell):
		for d in 4:
			if base.side_open(cell, d):
				continue
			for half in 2:
				var middle := _pane(cell, d * 2 + half).origin
				var far := Vector2(middle.x - p.pos.x, middle.z - p.pos.z).length()
				if far < nearest and _pane_free(middle, p):
					nearest = far
					side = d * 2 + half
	if p.parts.get("side", -9) == side:
		return
	p.parts["side"] = side
	var xf := _pane(cell, side) if side >= 0 else Transform3D(Basis(Vector3.RIGHT, -PI / 2), p.pos + Vector3.UP * 0.012)
	var wide := Vector2(0.37, 0.68) if side >= 0 else Vector2(0.42, 0.42)
	for part: String in ["snail", "trail"]:
		p.parts[part].global_transform = xf
		p.parts[part].set_instance_shader_parameter("sea", Vector4(wide.x, wide.y, p.id * 1.7, float(side < 0)))
	p.parts.trail.mesh = SeaFarmLooks.trail(wide.x, wide.y)


## The middle of one of a pod's eight panes, looking into the room.
static func _pane(cell: Vector3i, n: int) -> Transform3D:
	var turn := Pieces.dir_basis(n / 2)
	return Transform3D(turn, Pieces.center(cell) + turn * Vector3(-0.71 if n % 2 == 0 else 0.71, 1.25, -1.405))


func _pane_free(middle: Vector3, house: Base.Piece) -> bool:
	for other: Base.Piece in base.pieces.values():
		if other == house or Pieces.LIST[other.kind].slot != "free" or other.pos.distance_squared_to(middle) > 9.0 or Pieces.LIST[other.kind].get("flat", false):
			continue
		var size := Base.size_of(other.kind, other.data)
		var off := (middle - other.pos).rotated(Vector3.UP, -other.yaw)
		if size.y > 0.5 and absf(off.x) < size.x * 0.5 + 0.5 and absf(off.z) < size.z * 0.5 + 0.5 and off.y > -0.5 and off.y < size.y + 1.0:
			return false
	return true
