class_name Keepsakes
extends RefCounted
## A round little shelf with six turning plates. Look at a plate and click to put something
## you found, grew or made on show (right click picks another), E takes it back. The host
## keeps what stands where, so everybody sees the same shelf.

const KIND := "keepsake_shelf"
const PIECE := {"name": "Keepsake shelf", "tab": "Home", "slot": "free", "cost": {"plank": 6, "copper": 1},
	"size": Vector3(1.32, 1.92, 0.52), "dry": true}
const SPOTS: Array[Vector3] = [
	Vector3(-0.27, 0.285, 0.03), Vector3(0.27, 0.285, 0.03),
	Vector3(-0.27, 0.725, 0.03), Vector3(0.27, 0.725, 0.03),
	Vector3(-0.27, 1.165, 0.03), Vector3(0.27, 1.165, 0.03),
]
const FIT := [0.30, 0.30, 0.30, 0.30, 0.26, 0.26]   # how big a keepsake may be on each row
const PICK := 0.42                                  # how close the look has to land to a plate
const OAK := Color("ae6950")
const HONEY := Color("d9a36d")
const BARK := Color("70443d")
const CREAM := Color("f8dfae")
const GOLD := Color("dca85d")

## Plain materials stay in the pack when the shelf offers something to show.
const PLAIN := ["wood", "plank", "stone", "fibre", "rope", "sand", "glass", "copper_ore", "copper", "scrap",
	"gear", "circuit", "filament", "charcoal", "sea_salt", "weed", "compost", "spoiled_fish", "paper_roll", "driftwood"]

static var _shown := {}            # item -> its little model, standing on the origin
static var _choice := 0            # which of your things the shelf offers, turned with right click


static func items(data: Dictionary) -> Array:
	var list: Array = data.get("keep", [])
	var out := []
	for i in SPOTS.size():
		var item: Variant = list[i] if i < list.size() else ""
		out.append(item if item is String else "")
	return out


static func count(data: Dictionary) -> int:
	return items(data).filter(func(item: String) -> bool: return not item.is_empty()).size()


## Anything from the pack with a shape: finds, crops, flowers, charms, honey, bakes. Not fish
## (they have the trophy board and tanks) and not tools.
static func can_keep(item: String) -> bool:
	return Items.LIST.has(item) and not Present.is_one(item) and not item.begins_with("catch:") and not item.begins_with("fish:") \
		and not Items.is_gear(item) and not Items.TOOLS.has(item) and item != AnimalHome.BASKET


## The plate nearest to where the look lands, or -1.
static func spot_at(p: Base.Piece, point: Vector3) -> int:
	var local := p.node.to_local(point)
	var best := -1
	var near := PICK
	for i in SPOTS.size():
		var gap := Vector2(local.x - SPOTS[i].x, local.y - SPOTS[i].y - 0.12).length()
		if gap < near:
			near = gap
			best = i
	return best


# ------------------------------------------------------------------ the model

static func build(k: MeshKit) -> void:
	for x: float in [-0.52, 0.52]:
		for z: float in [-0.15, 0.15]:
			k.blob(Vector3(x, 0.055, z), Vector3(0.085, 0.07, 0.085), BARK, 5, 10)
	Homely._soft(k, Vector3(0, 0.165, 0), Vector3(1.32, 0.18, 0.52), 0.085, OAK)
	for s: float in [-1.0, 1.0]:
		Homely._soft(k, Vector3(s * 0.585, 0.86, 0), Vector3(0.09, 1.22, 0.32), 0.035, OAK.lightened(0.08))
		for z: float in [-0.17, 0.17]:
			k.rod(Vector3(s * 0.585, 0.2, z), Vector3(s * 0.585, 1.47, z), 0.068, 0.068, 10, HONEY)
			k.blob(Vector3(s * 0.585, 1.5, z), Vector3.ONE * 0.085, HONEY.lightened(0.07), 5, 10)
	Homely._soft(k, Vector3(0, 0.88, -0.2), Vector3(1.06, 1.3, 0.06), 0.028, CREAM)
	for y: float in [0.255, 0.695, 1.135, 1.50]:
		Homely._soft(k, Vector3(0, y - 0.035, 0), Vector3(1.10, 0.07, 0.42), 0.03, HONEY)
		k.rod(Vector3(-0.52, y - 0.03, 0.205), Vector3(0.52, y - 0.03, 0.205), 0.034, 0.034, 9, OAK)
	_shell(k, Vector3(0, 1.52, -0.02))
	for spot: Vector3 in SPOTS:
		var at := spot - Vector3.UP * 0.03
		k.rod(at, at + Vector3.UP * 0.03, 0.15, 0.15, 16, CREAM.darkened(0.04))
		Homely._hoop(k, at + Vector3.UP * 0.03, 0.15, 0.014, GOLD, Basis.IDENTITY, 16)


## A scallop shell for a crown: a fan of ribs in a round oak rim, with a pearl on top.
static func _shell(k: MeshKit, center: Vector3) -> void:
	var steps := 12
	var arc: Array[Vector3] = []
	for i in steps + 1:
		var a := PI * i / steps
		arc.append(center + Vector3(cos(a) * 0.56, sin(a) * 0.33, 0))
	var thick := Vector3(0, 0, 0.065)
	for i in steps:
		var col := CREAM if i % 2 == 0 else Color("f5c2a6")
		k.tri_out(center + thick, arc[i] + thick, arc[i + 1] + thick, col, center - Vector3.BACK)
		k.tri_out(center - thick, arc[i + 1] - thick, arc[i] - thick, col, center + Vector3.BACK)
		k.quad_out(arc[i] + thick, arc[i + 1] + thick, arc[i + 1] - thick, arc[i] - thick, col, center)
	for i in range(1, steps, 2):
		k.rod(center + thick * 1.1, arc[i].lerp(center, 0.08) + thick * 1.1, 0.016, 0.011, 6, Color("e59a86"))
	Homely._path(k, arc, 0.058, OAK)
	k.blob(center + Vector3(0, 0.01, 0.07), Vector3(0.11, 0.06, 0.05), OAK.lightened(0.05), 5, 10)
	k.blob(arc[steps / 2] + Vector3(0, 0.07, 0.0), Vector3.ONE * 0.058, RoomFurniture.MILK, 6, 10)


## Little round pennants across the front, under the shell, that sway on their string.
static func bunting(k: MeshKit) -> void:
	var colors := [RoomFurniture.CORAL, GOLD, RoomFurniture.TEAL, RoomFurniture.LILAC, RoomFurniture.LEAF]
	var points: Array[Vector3] = []
	for i in 9:
		var t := i / 8.0
		points.append(Vector3(lerpf(-0.53, 0.53, t), 1.565 - 0.05 * sin(t * PI), 0.25))
	Homely._path(k, points, 0.009, CREAM)
	for i in 5:
		var x := lerpf(-0.36, 0.36, i / 4.0)
		var y := 1.565 - 0.05 * sin((x + 0.53) / 1.06 * PI)
		var at := Vector3(x, y, 0.254)
		k.blob(at + Vector3(0, -0.038, 0), Vector3(0.042, 0.045, 0.014), colors[i], 5, 8)
		k.blob(at + Vector3(0, -0.082, 0), Vector3(0.022, 0.026, 0.011), colors[i].darkened(0.06), 4, 7)


static func sample(k: MeshKit) -> void:
	build(k)
	bunting(k)


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._block(body, Vector3(0, 0.95, -0.02), Vector3(1.28, 1.88, 0.46))
	RoomFurniture._moving(base, p, root, RoomFurniture._part("keepsake_bunting", bunting), 7)
	var shown: Array[MeshInstance3D] = []
	for i in SPOTS.size():
		var mesh := RoomFurniture._moving(base, p, root, null, 6)
		mesh.position = SPOTS[i]
		mesh.set_instance_shader_parameter("room_motion", Vector2(6, p.id % 97 + i * 13))
		shown.append(mesh)
	p.parts["keepsakes"] = shown


static func dress(p: Base.Piece) -> void:
	var shown: Array = p.parts.get("keepsakes", [])
	var list := items(p.data)
	for i in mini(shown.size(), list.size()):
		shown[i].mesh = model(list[i], FIT[i]) if not list[i].is_empty() else null


## The item's own model, shrunk to stand on a plate and turn about its middle.
static func model(item: String, fit: float) -> ArrayMesh:
	var key := "%s/%.2f" % [item, fit]
	if _shown.has(key):
		return _shown[key]
	var mesh := Items.mesh_of(item)
	var out: ArrayMesh = null
	if mesh != null and mesh.get_surface_count() > 0:
		var box := mesh.get_aabb()
		var s := fit / maxf(0.05, maxf(box.size.x, maxf(box.size.y, box.size.z)))
		var middle := box.get_center()
		var merge := Cabin.Merge.new()
		merge.add(mesh, Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(-middle.x * s, -box.position.y * s + 0.004, -middle.z * s)))
		out = merge.commit()
	_shown[key] = out
	return out


# ------------------------------------------------------------------ hands, on each computer

## What you could put on show: what's in your paw first, then the nicer things in your pack.
static func offers(player: Player) -> Array:
	var out := []
	for item: String in Save.pack:
		if int(Save.pack[item]) > 0 and can_keep(item) and item not in PLAIN and not item.begins_with("seed_"):
			out.append(item)
	out.sort_custom(func(a: String, b: String) -> bool: return Items.name_of(a) < Items.name_of(b))
	var held := player.held_item if player.held == "item" else ""
	if held in out:
		out.erase(held)
		out.push_front(held)
	return out


static func use(hands: Hands, p: Base.Piece, go: bool) -> void:
	var hit: Dictionary = hands._piece_hit
	var spot := spot_at(p, hit.position) if hit.has("position") else -1
	var list := items(p.data)
	var player := hands.player
	var choices := offers(player)
	var held := player.held_item if player.held == "item" else ""
	if not choices.is_empty() and choices[0] == held and held != hands.get_meta("keepsake_held", ""):
		_choice = 0              # a new thing in your paw is what you mean to show
	hands.set_meta("keepsake_held", held)
	if Controls.tapped("pick_piece") and not player.building() and choices.size() > 1:
		_choice += 1
	var holding: String = choices[_choice % choices.size()] if not choices.is_empty() else ""
	if spot < 0:
		hands.prompt = "Keepsake shelf, %d of %d" % [count(p.data), SPOTS.size()]
		return
	var base := player.world.base
	if not list[spot].is_empty():
		hands.prompt = "E  Take the %s" % Items.name_of(list[spot]).to_lower()
		if go:
			if not Save.room_for({list[spot]: 1}):
				hands._say("Your pack is full")
				return
			var why := base.room_requests.send(base, p.id, "room_unkeep", {"point": hit.position, "side": spot, "item": list[spot]}, {})
			if not why.is_empty():
				hands._say(why)
		return
	if holding.is_empty():
		hands.prompt = "Bring a find, a crop or a charm to put here"
		return
	hands.prompt = hands.put_line("Show your %s" % Items.name_of(holding).to_lower(), holding == held)
	if choices.size() > 1:
		hands.prompt += "    RMB  Something else"
	if hands.puts_in(go):
		var why := base.room_requests.send(base, p.id, "room_keep", {"point": hit.position, "side": spot, "item": holding}, {holding: 1})
		if not why.is_empty():
			hands._say(why)
		else:
			Sfx.play("click", -8.0, 1.25)


# ------------------------------------------------------------------ the host

static func request(base: Base, p: Base.Piece, peer: int, action: String, data: Dictionary, hit: Dictionary, paid: Dictionary) -> String:
	if p.kind != KIND:
		return "Choose a keepsake shelf"
	var spot: Variant = data.get("side")
	var item: Variant = data.get("item")
	if spot is not int or spot < 0 or spot >= SPOTS.size() or item is not String:
		return "Choose a plate"
	if spot_at(p, hit.position) != spot:
		return "Look at the plate"
	var list := items(p.data)
	if action == "room_keep":
		if not can_keep(item) or not Power.paid_for({item: 1}, paid, {}):
			return "Check what you're holding"
		if not list[spot].is_empty():
			return "Something is already there"
		list[spot] = item
	else:
		if not paid.is_empty():
			return "Check the materials"
		if list[spot] != item:
			return "Someone already took it"
		list[spot] = ""
		base._give.rpc_id(peer, {item: 1})
	p.data["keep"] = list
	base._tell(p)
	return ""
