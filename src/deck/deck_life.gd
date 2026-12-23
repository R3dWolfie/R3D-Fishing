class_name DeckLife
extends Node3D
## The rules of decks and piers, kept by the host: building, folding, ringing, rods that wait in
## their holders, fish that dry, bait that draws fish. Also what a piece is made of on each
## computer: what you bump into, its lights, and the few parts that aren't drawn in batches.

const REACH := Builder.REACH + 0.6
const HAND := Hands.ARM + 1.2
const ACTS := ["deck_build", "deck_use", "deck_ring", "deck_hang", "deck_take", "deck_bait", "deck_park", "deck_unpark", "deck_bite", "deck_set"]
const FISH_TONE := Color("c98d4e")

var base: Base
var batches := DeckBatches.new()
var parked := {}                  # peer -> the holder their rod stands in
var rug := Vector2(2.0, 1.5)      # the size the hammer is dragging, before it's built
var way := randi() % DeckSets.WAYS # how the next set is arranged
var chosen := 0                   # which of its parts fit where the hammer points, a bit for each
var ladders := {}                 # id -> [spot, top, inward]
var _by_kind := {}                # kind -> {id: piece}
var _tick := 0.0


func _ready() -> void:
	batches.name = "DeckBatches"
	batches.base = base
	add_child(batches)
	Net.left.connect(func(peer: int, _who: String) -> void: _let_go_of(peer))


func clear() -> void:
	batches.clear()
	parked.clear()
	ladders.clear()
	_by_kind.clear()


func all_of(kind: String) -> Array:
	return _by_kind.get(kind, {}).values()


func forget(p: Base.Piece) -> void:
	if not DeckData.PIECES.has(p.kind):
		return
	batches.forget(p)
	ladders.erase(p.id)
	if _by_kind.has(p.kind):
		_by_kind[p.kind].erase(p.id)
	for peer: int in parked.keys():
		if parked[peer] == p.id:
			parked.erase(peer)


## Nobody's rod is still standing there when a world opens again.
func opened() -> void:
	for p: Base.Piece in all_of("rod_holder"):
		p.data.erase("who")
		p.data.erase("rod")
		_show_rod(p)
	parked.clear()


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or Net.dedicated:
		return
	_tick = 0.4
	DeckSkin.weather()
	DeckBatches.rug_material().set_shader_parameter("wet", DeckSkin._wet)
	var dusk := 1.0 - smoothstep(-0.08, 0.10, Clock.sun())
	for kind: String in DeckData.GLOWS:
		for p: Base.Piece in all_of(kind):
			var bulb: OmniLight3D = p.parts.get("light")
			if bulb != null:
				bulb.visible = dusk > 0.03 and lit(p)
				bulb.light_energy = dusk * (1.7 if kind == "pier_lamp" else 1.1)


static func lit(p: Base.Piece) -> bool:
	return p.data.get("on", true) and not p.data.get("neighbour_dark", false)


# ------------------------------------------------------------------ what it's made of

func furnish(p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	if not _by_kind.has(p.kind):
		_by_kind[p.kind] = {}
	_by_kind[p.kind][p.id] = p
	p.parts["body"] = body
	var size := DeckData.size_of(p.kind, p.data)
	match p.kind:
		"walkway":
			DeckSkin.walkway_piece(base, p, root, body)
		"landing":
			DeckSkin.landing_piece(base, p, root, body)
			# Its ladder: the spot to climb at, its top, and the way in.
			var out := Pieces.dir_basis(p.dir) * Vector3.BACK
			var foot := Pieces.center(p.cell) + out * 1.8
			ladders[p.id] = [Vector2(foot.x, foot.z), Pieces.level_y(p.cell.y) + DeckSkin.LOW, -out]
		"rope_rail", "buoy_rail", "flower_rail":
			base._block(body, Vector3(0, 0.5, 0), Vector3(3, 1.0, 0.34 if p.kind == "flower_rail" else 0.14))
		"flag_post":
			base._block(body, Vector3(0, size.y * 0.5, 0), Vector3(0.16, size.y, 0.16))
			base._block(body, Vector3(0, 0.07, 0), Vector3(0.34, 0.14, 0.34))
		"rod_holder":
			base._block(body, Vector3(0, 0.44, 0.02), Vector3(0.26, 0.88, 0.3))
		"pier_lamp":
			base._block(body, Vector3(0, 1.1, -0.08), Vector3(0.24, 2.2, 0.24))
			p.parts["light"] = base._glow(root, Vector3(0, 1.72, 0.5), Color("ffd08a"), 12.0, 1.7)
			p.parts.light.visible = false
		"deck_lanterns":
			base._block(body, Vector3(0, 0.26, 0.02), Vector3(0.74, 0.52, 0.5))
			p.parts["light"] = base._glow(root, Vector3(0, 0.62, 0), Color("ffcb86"), 5.0, 1.1)
			p.parts.light.visible = false
		"bait_hut":
			base._block(body, Vector3(0, 0.46, 0.03), Vector3(1.4, 0.92, 1.22))
			base._block(body, Vector3(0, 0.89, -0.44), Vector3(1.44, 0.1, 0.44))
			base._block(body, Vector3(0, 1.75, 0), Vector3(1.5, 0.5, 1.4))
		"drying_rack":
			for x: float in [-0.92, 0.92]:
				base._block(body, Vector3(x, 0.84, 0), Vector3(0.16, 1.68, 0.5))
			base._block(body, Vector3(0, 1.35, 0), Vector3(1.8, 0.55, 0.16))
			p.parts["fish"] = Node3D.new()
			root.add_child(p.parts.fish)
		"pier_bell":
			base._block(body, Vector3(0.14, 0.86, 0), Vector3(0.24, 1.72, 0.24))
			base._block(body, Vector3(-0.17, 1.2, 0), Vector3(0.36, 0.84, 0.36))
		"cove_chair":
			base._block(body, Vector3(0, 0.23, 0), Vector3(0.78, 0.46, 0.68))
			base._block(body, Vector3(0, 0.72, 0.34), Vector3(0.7, 0.56, 0.12))
		"cove_stool":
			base._block(body, Vector3(0, 0.23, 0), Vector3(0.44, 0.46, 0.44))
		"cove_table":
			base._block(body, Vector3(0, 0.35, 0), Vector3(0.86, 0.7, 0.86))
		"cove_picnic":
			base._block(body, Vector3(0, 0.4, 0), Vector3(1.8, 0.8, 0.82))
			for z: float in [-0.68, 0.68]:
				base._block(body, Vector3(0, 0.23, z), Vector3(1.8, 0.46, 0.34))
		"deck_bed":
			base._block(body, Vector3(0, 0.2, 0), Vector3(1.64, 0.4, 2.04))
			base._block(body, Vector3(0, 0.5, 1.0), Vector3(1.6, 0.4, 0.12))
		"floor_cushions":
			base._block(body, Vector3(0, 0.1, 0), Vector3(1.0, 0.2, 0.9))
		"umbrella_shell", "umbrella_straw", "umbrella_petal":
			base._block(body, Vector3(0, 0.08, 0), Vector3(0.5, 0.16, 0.5))
			base._block(body, Vector3(0, 1.15, 0), Vector3(0.16, 2.3, 0.16))
			Homely._round_solid(body, Vector3.UP * 2.08, 1.15, 0.2)
			p.parts["canopy"] = body.get_child(body.get_child_count() - 1)
		"sun_sail":
			for at: Vector3 in DeckModels.SAIL:
				base._block(body, Vector3(at.x, at.y * 0.5, at.z), Vector3(0.18, at.y, 0.18))
		"deck_rug":
			base._block(body, Vector3(0, 0.012, 0), Vector3(size.x, 0.024, size.z))
		"net_rack":
			base._block(body, Vector3(0, 0.75, 0.06), Vector3(1.8, 1.5, 0.26))
		"hanging_pot":
			base._block(body, Vector3(-0.2, 0.9, 0), Vector3(0.16, 1.8, 0.16))
			base._block(body, Vector3(0.12, 1.4, 0), Vector3(0.44, 0.5, 0.44))
		_:
			base._block(body, Vector3(0, size.y * 0.5, 0), size * Vector3(0.9, 1.0, 0.86))
	if p.kind == "rod_holder" and p.data.has("who"):
		parked[int(p.data.who)] = p.id


func dress(p: Base.Piece, was: Dictionary) -> void:
	if p.kind in ["walkway", "landing"]:
		return
	if p.parts.has("canopy"):
		p.parts.canopy.disabled = p.data.get("shut", false)
	if p.kind == "deck_rug" and was.has("w") and (was.w != p.data.get("w") or was.d != p.data.get("d")):
		base._model.call_deferred(p)
		return
	batches.dress(p)
	match p.kind:
		"rod_holder": _show_rod(p)
		"drying_rack": _show_fish(p)
	if Net.dedicated or was.is_empty():
		return
	var at := p.node.global_position + Vector3.UP
	if was.get("rung") != p.data.get("rung"):
		if p.kind == "rod_holder":
			Sfx.play_at("rod_bell", at, 2.0, 1.0, 45.0)
		else:
			Sfx.play_at("pier_bell", at, 4.0, 0.97 + 0.02 * (p.id % 4), DeckData.BELL_HEARD)
	if was.get("shut", false) != p.data.get("shut", false):
		Sfx.play_at("umbrella", at, -2.0, 0.92 if p.data.get("shut", false) else 1.06, 26.0)


## The parasol from before decks had a tab of their own folds up too.
static func fold_parasol(p: Base.Piece) -> void:
	var shut: bool = p.data.get("shut", false)
	if p.parts.get("folded", false) == shut:
		return
	p.parts["folded"] = shut
	p.parts.canopy.disabled = shut
	var cloth: MeshInstance3D = p.parts.cloth
	var size := Vector3(0.15, 2.5, 0.15) if shut else Vector3.ONE
	var top: float = cloth.mesh.get_aabb().end.y
	if Clock.now - float(p.data.get("at", 0.0)) > 2.0:
		cloth.scale = size
		cloth.position.y = top * (1.0 - size.y)
		return
	Sfx.play_at("umbrella", p.pos + Vector3.UP * 2.0, -2.0, 0.92 if shut else 1.06, 26.0)
	var tween := cloth.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(cloth, "scale", size, 0.5)
	tween.tween_property(cloth, "position:y", top * (1.0 - size.y), 0.5)


func _planks(cell: Vector3i) -> bool:
	return Pieces.role(base.kind_in(Base.key(cell, 0))) in ["floor", "hatch"]


func ladders_near(at: Vector3, out: Array) -> void:
	for one: Array in ladders.values():
		if absf(one[0].x - at.x) < 3.0 and absf(one[0].y - at.z) < 3.0:
			out.append(one)


func _show_rod(p: Base.Piece) -> void:
	var peer := int(p.data.get("who", 0))
	for other: int in parked.keys():
		if parked[other] == p.id and other != peer:
			parked.erase(other)
	if peer > 0:
		parked[peer] = p.id
	if Net.dedicated or p.node == null:
		return
	var id := str(p.data.get("rod", ""))
	if p.parts.has("rod") and (peer == 0 or p.parts.rod.rod_id != id):
		p.parts.rod.queue_free()
		p.parts.erase("rod")
	if peer > 0 and not p.parts.has("rod") and Rods.LIST.has(id):
		var rod := RodModel.new()
		p.node.add_child(rod)
		var look := {"rod": id}
		var theirs: Dictionary = Save.look() if peer == Net.my_id() else Net.roster.get(peer, {}).get("look", {})
		look["charms"] = theirs.get("charms", [])
		look["paint"] = theirs.get("paint", [])
		rod.dress(look)
		rod.position = Vector3(0, 0.72, 0.16)
		rod.basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.86)
		p.parts["rod"] = rod


## The tip of a rod that stands in a holder, for its line.
func rod_tip(peer: int) -> Variant:
	var p: Base.Piece = base.pieces.get(parked.get(peer, 0))
	if p == null or not p.parts.has("rod") or not is_instance_valid(p.parts.rod):
		return null
	var rod: RodModel = p.parts.rod
	var who: Player = base.world.players.get(peer)
	var biting := who != null and who.line == Player.Line.BITE
	rod.bend = lerpf(rod.bend, 0.55 + 0.3 * sin(Clock.now * 11.0) if biting else 0.1 + 0.03 * sin(Clock.now * 1.3), 0.2)
	rod.flex(get_process_delta_time())
	return rod.tip.global_position


func _show_fish(p: Base.Piece) -> void:
	if Net.dedicated or not p.parts.has("fish"):
		return
	var line: Node3D = p.parts.fish
	for old in line.get_children():
		old.queue_free()
	var fish: Array = p.data.get("fish", [])
	for i in fish.size():
		var species := clampi(int(fish[i][0]), 0, FishDB.LIST.size() - 1)
		var mesh := FishMesh.get_mesh(species)
		var box := mesh.get_aabb()
		var mi := base._mesh(line, mesh, Scenery.moving(Scenery.Motion.HANG, 0.0))
		var small := 0.52 / maxf(box.size.z, 0.1)
		# Hung by the tail: nose down, each turned a little its own way.
		mi.basis = (Basis(Vector3.UP, 0.4 * sin(i * 2.4 + p.id)) * Basis(Vector3.RIGHT, -PI * 0.5)).scaled(Vector3.ONE * small)
		mi.position = DeckModels.rack_spot(i) - mi.basis * Vector3(0, box.get_center().y, box.end.z)
		mi.position.y -= 0.03
		var dry := clampf(float(fish[i][2]), 0.0, 1.0)
		mi.set_instance_shader_parameter("paint", Color(FISH_TONE, dry * 0.82))
		mi.set_instance_shader_parameter("tended", true)


# ------------------------------------------------------------------ where things may go

## Extra rules for these pieces and for what is built beside them. "" when there are none.
func why_site(kind: String, c: Vector3i, dir: int) -> String:
	var role := Pieces.role(kind)
	if kind == "landing":
		if c.y != 0:
			return "A landing goes at the water, level with the pier"
		if _planks(c):
			return "It needs open water beside a floor"
		if not _planks(c + Pieces.DIRS[dir]):
			return "Put it beside a floor or a walkway"
		var at := Pieces.center(c)
		if base.world.terrain.height(at.x, at.z) > -0.7:
			return "Needs deeper water"
	elif role in ["floor", "hatch"]:
		if base.kind_in(Base.key(c, 1)) == "landing":
			return "Leave the steps to the water open"
	if Pieces.LIST[kind].slot == "edge":
		var k := Base.slot_key(kind, c, dir)
		var a := Vector3i(k.x, k.y, k.z)
		var b := a + (Vector3i(1, 0, 0) if k.w == 2 else Vector3i(0, 0, 1))
		var one := base.piece_in(Base.key(a, 0))
		var two := base.piece_in(Base.key(b, 0))
		for pair: Array in [[one, two, 0 if k.w == 2 else 1], [two, one, 2 if k.w == 2 else 3]]:
			var walk: Base.Piece = pair[0]
			if walk != null and walk.kind == "walkway" and pair[1] == null and not int(walk.parts.get("walk", 0)) >> int(pair[2]) & 1:
				return "A walkway has its own rope there"
	return ""


## A rug lies flat, all of it, on one floor and inside one room.
func why_rug(at: Vector3, size: Vector2, me := 0) -> String:
	if size.x < DeckData.RUG_LEAST.x or size.y < DeckData.RUG_LEAST.y or size.x > DeckData.RUG_MOST.x or size.y > DeckData.RUG_MOST.y or size.x * size.y > DeckData.RUG_AREA + 0.01:
		return "That's more rug than fits on the loom"
	var y := at.y
	var steps := Vector2i(ceili(size.x / 0.75), ceili(size.y / 0.75))
	var last := Vector3i(0, 999, 0)
	for i in steps.x + 1:
		for j in steps.y + 1:
			var p := Vector3(at.x + (float(i) / steps.x - 0.5) * size.x * 0.97, y, at.z + (float(j) / steps.y - 0.5) * size.y * 0.97)
			if not base._floor_here(p, y) or absf(base._surface_under(p) - y) > 0.12:
				return "Hangs over the edge"
			if base.is_wet(p + Vector3.UP * 0.5):
				return "Has to stay dry"
			var c := Pieces.cell_of(p + Vector3.UP * 0.2)
			if c == last:
				continue
			last = c
			for d in 4:
				if not base.slots.has(Base.edge_key(c, d)):
					continue
				var line := Pieces.center(c) + Vector3(Pieces.DIRS[d]) * 1.5
				var off := absf(line.x - at.x) - size.x * 0.5 if Pieces.DIRS[d].x != 0 else absf(line.z - at.z) - size.y * 0.5
				if off < -0.12:
					return "A wall is in the way"
	for p: Base.Piece in base.pieces.values():
		if p.id != me and Pieces.LIST[p.kind].get("flat", false) and absf(p.pos.y - y) < 1.0 \
				and Base._overlap(at, 0.0, Vector3(size.x, 0, size.y) * 0.5, p.pos, p.yaw, Base.size_of(p.kind, p.data) * 0.5):
			return "The %s is in the way" % Pieces.LIST[p.kind].name.to_lower()
	return ""


## Only the three posts of a sun sail stand in the way. Everything lower than its cloth goes under.
static func under_sail(kind: String, pos: Vector3, yaw: float, half: Vector3, p: Base.Piece) -> bool:
	var mine := kind == "sun_sail"
	if mine == (p.kind == "sun_sail"):
		return false
	var size := half * 2.0 if not mine else Base.size_of(p.kind, p.data)
	if size.y > 2.0:
		return false
	var at := pos if mine else p.pos
	var turn := yaw if mine else p.yaw
	for post: Vector3 in DeckModels.SAIL:
		var foot := at + Vector3(post.x, 0, post.z).rotated(Vector3.UP, turn)
		if Base._overlap(foot, turn, Vector3(0.17, 0, 0.17), p.pos if mine else pos, p.yaw if mine else yaw, Vector3(size.x, 0, size.z) * 0.5):
			return false
	return true


func _why_part(part: Array, at: Vector3, yaw: float) -> String:
	var one := DeckSets.placed(part, at, yaw)
	return why_rug(one[1], Vector2(one[3].w, one[3].d)) if one[0] == "deck_rug" else base._why_not_free(one[0], one[1], one[2])


## The first part of a set has to fit. `chosen` says which of the others do.
func why_set(kind: String, at: Vector3, yaw: float, arranged: int) -> String:
	chosen = 0
	if base.pieces.size() + 7 > Base.MAX_PIECES:
		return "This base is as big as it gets"
	var list := DeckSets.parts(kind, arranged)
	for i in list.size():
		var why := _why_part(list[i], at, yaw)
		if why.is_empty():
			chosen |= 1 << i
		elif i == 0:
			return why
	return ""


func why_not(kind: String, c: Vector3i, dir: int, pos: Vector3, yaw: float, size: Vector2) -> String:
	if kind != "deck_rug":
		return base.why_not(kind, c, dir, pos, yaw)
	if base.pieces.size() >= Base.MAX_PIECES:
		return "This base is as big as it gets"
	var idea := Ideas.for_piece(kind)
	return why_rug(pos, size) if Ideas.has(idea) else Ideas.price_text(idea)


## A big rug keeps every floor it lies on.
static func lies_on(p: Base.Piece, cell: Vector3i) -> bool:
	if p.kind != "deck_rug" or absf(p.pos.y - Pieces.level_y(cell.y)) > 0.2:
		return false
	var size := DeckData.size_of(p.kind, p.data)
	var mid := Pieces.center(cell)
	return absf(p.pos.x - mid.x) < size.x * 0.5 + 1.45 and absf(p.pos.z - mid.z) < size.z * 0.5 + 1.45


func cost_of(kind: String, size: Vector2, arranged := 0, some := 0) -> Dictionary:
	if Rules.on("free_building"):
		return {}
	if DeckSets.LIST.has(kind):
		return DeckSets.cost(kind, arranged, some)
	return DeckData.rug_cost(size) if kind == "deck_rug" else Pieces.cost_of(kind, 0)


# ------------------------------------------------------------------ asking the host

func build(kind: String, c: Vector3i, dir: int, pos: Vector3, yaw: float) -> String:
	var size := rug
	var why := why_not(kind, c, dir, pos, yaw, size)
	if not why.is_empty():
		return why
	var pay := base.split_cost(cost_of(kind, size, way, chosen), base.world.me.global_position)
	if pay.is_empty():
		return "Not enough materials"
	why = _paid("deck_build", 0, {"kind": kind, "cell": c, "dir": dir, "pos": pos, "yaw": yaw, "size": size, "way": way, "chosen": chosen, "from": pay[1]}, pay[0])
	if DeckSets.LIST.has(kind):
		way = (way + 1 + randi() % (DeckSets.WAYS - 1)) % DeckSets.WAYS       # the next one looks different
	return why


## Sends something that costs something. It comes back whole if the host says no.
func _paid(what: String, id: int, data: Dictionary, cost: Dictionary, fish: Array = []) -> String:
	if not Save.take(cost):
		return "Not enough materials"
	var receipt := base._hold_payment(cost, fish)
	data["paid"] = cost
	base._send_paid_use(id, what, data, receipt)
	return ""


## Gives the smallest fish from the tackle box to a rack or a hut.
func give_fish(p: Base.Piece, what: String) -> String:
	var n := smallest(what == "deck_bait")
	if n < 0:
		return "Your tackle box has no fish for it"
	var fish: Dictionary = Save.bag[n]
	Save.bag.remove_at(n)
	Save.touch()
	return _paid(what, p.id, {"species": int(fish.species), "weight": float(fish.weight)}, {}, [fish])


static func smallest(for_bait := false) -> int:
	var best := -1
	for i in Save.bag.size():
		if for_bait and float(Save.bag[i].weight) > DeckData.BAIT_KILOS:
			continue
		if best < 0 or Save.bag[i].value < Save.bag[best].value:
			best = i
	return best


# ------------------------------------------------------------------ requests, on the host

func request(peer: int, p: Base.Piece, who: Player, what: String, data: Dictionary) -> void:
	if what not in ACTS or who == null:
		return
	var receipt: Variant = data.get("receipt", 0)
	if receipt is not int or receipt < 0 or receipt > 0 and not base.room_requests.claim(peer, receipt):
		return
	var why := _answer(peer, p, who, what, data, receipt)
	if receipt > 0:
		base._use_answer.rpc_id(peer, receipt, why)
	elif not why.is_empty():
		base._refund.rpc_id(peer, {}, why)


func _answer(peer: int, p: Base.Piece, who: Player, what: String, data: Dictionary, receipt: int) -> String:
	if what == "deck_unpark":
		_let_go_of(peer)
		return ""
	if who.asleep or who.frozen:
		return "Wake up first"
	if what == "deck_build":
		return _build(peer, who, data) if receipt > 0 else "Choose a piece"
	if what == "deck_bite":
		return _ring_bite(peer, p)
	if p == null or not DeckData.PIECES.has(p.kind) and p.kind != "parasol":
		return "It's gone"
	if who.eye().distance_to(p.at() + Vector3.UP * 0.6) > (REACH if what == "deck_set" or p.kind in ["deck_rug", "sun_sail"] else HAND) + 0.4:
		return "Come closer"
	if peer != 1 and base.power.limited(peer, what, 0.14):
		return "Give it a moment"
	match what:
		"deck_use": return _use(p, who)
		"deck_ring":
			if p.kind != "pier_bell":
				return "That isn't a bell"
			if Clock.now - float(p.data.get("rung", -100.0)) < 0.7:
				return ""
			p.data["rung"] = Clock.now
			base._tell(p)
			return ""
		"deck_hang", "deck_bait": return _give(p, what, data, receipt)
		"deck_take": return _take(peer, p, data)
		"deck_park": return _park(peer, p, who, data)
		"deck_set": return _paint_set(p, data, receipt)
	return ""


func _build(peer: int, who: Player, data: Dictionary) -> String:
	var kind: Variant = data.get("kind")
	var c: Variant = data.get("cell")
	var dir: Variant = data.get("dir")
	var pos: Variant = data.get("pos")
	var yaw: Variant = data.get("yaw")
	var size: Variant = data.get("size")
	var paid: Variant = data.get("paid")
	var from: Variant = data.get("from")
	if kind is not String or not (DeckData.PIECES.has(kind) or DeckSets.LIST.has(kind)) or c is not Vector3i or dir is not int or pos is not Vector3 or not pos.is_finite() \
			or yaw is not float or not is_finite(yaw) or size is not Vector2 or not size.is_finite() or paid is not Dictionary or from is not Dictionary:
		return "Choose a piece"
	var slot: String = Pieces.LIST[kind].slot
	dir = posmod(dir, 4)
	yaw = fposmod(yaw, TAU)
	var at: Vector3 = pos if slot == "free" else (Base._edge_mid(Base.edge_key(c, dir)) if slot == "edge" else Pieces.center(c))
	if slot != "free":
		pos = Vector3.ZERO
		yaw = 0.0
	if kind == "deck_rug":
		size = DeckData.rug_size(size)
		yaw = 0.0
		var eye := who.eye()
		at = Vector3(clampf(eye.x, pos.x - size.x * 0.5, pos.x + size.x * 0.5), pos.y, clampf(eye.z, pos.z - size.y * 0.5, pos.z + size.y * 0.5))
	if who.eye().distance_to(at) > REACH:
		return "Stand close to where you want to build"
	if peer != 1 and base.power.limited(peer, "deck build", 0.08):
		return "Give it a moment"
	var arranged: Variant = data.get("way", 0)
	var some: Variant = data.get("chosen", 0)
	var set_of_things := DeckSets.LIST.has(kind)
	if arranged is not int or arranged < 0 or arranged >= DeckSets.WAYS or some is not int or set_of_things and (some & 1 == 0 or some > DeckSets.all_of(kind)):
		return "Choose a piece"
	var cost := cost_of(kind, size, arranged, some)
	if not Power.paid_for(cost, paid, from):
		return "Check the materials"
	if not base.world.isles.island_build(peer, kind, c, at, paid, from):
		return "Stand close to where you want to build"
	var why := _why_these(kind, pos, yaw, arranged, some) if set_of_things else why_not(kind, c, dir, pos, yaw, size)
	if not why.is_empty():
		return why
	var word: Variant = Net.ask_mods("on_build", [peer, kind, at])
	if word is String and not word.is_empty():
		return word
	if not base._pull(from, who.global_position):
		return "Someone else just used those materials"
	if set_of_things:
		var dye := colour_beside(at)
		var first := true
		var list := DeckSets.parts(kind, arranged)
		for i in list.size():
			if not some >> i & 1:
				continue
			var one := DeckSets.placed(list[i], pos, yaw)
			var its: Dictionary = one[3].duplicate()
			its["build_cost"] = {} if cost.is_empty() else DeckSets.cost_of_part(list[i])
			if dye >= 0 and one[0] in DeckData.CLOTH:
				its["paint_trim"] = dye
			base._add.rpc(base._next_id, one[0], Vector3i.ZERO, 0, one[1], one[2], its, first)
			first = false
		return ""
	var saved := {"build_cost": cost.duplicate()}
	if kind == "deck_rug":
		saved["w"] = size.x
		saved["d"] = size.y
	elif kind == "drying_rack":
		saved["fish"] = []
	elif kind == "flag_post":
		saved["line"] = _line_beside(pos)
	if kind in DeckData.CLOTH:
		var dye := colour_beside(at)
		if dye >= 0:
			saved["paint_trim"] = dye
	base._add.rpc(base._next_id, kind, c, dir, pos, yaw, saved, true)
	return ""


## The host looks again at every part that was asked for. What was left out stays out.
func _why_these(kind: String, at: Vector3, yaw: float, arranged: int, some: int) -> String:
	if base.pieces.size() + 7 > Base.MAX_PIECES:
		return "This base is as big as it gets"
	var idea := Ideas.for_piece(kind)
	if not Ideas.has(idea):
		return Ideas.price_text(idea)
	var list := DeckSets.parts(kind, arranged)
	for i in list.size():
		if some >> i & 1:
			var why := _why_part(list[i], at, yaw)
			if not why.is_empty():
				return why
	return ""


## New cloth takes the colour of the painted cloth it stands beside, so a set stays a set.
func colour_beside(at: Vector3) -> int:
	var near := DeckData.JOIN
	var dye := -1
	for kind: String in DeckData.CLOTH:
		for p: Base.Piece in all_of(kind):
			var far := p.at().distance_to(at)
			if far < near:
				near = far
				dye = int(p.data.get("paint_trim", p.data.get("paint", -1)))
	return dye


## A new tall post carries on whatever the nearest one carries.
func _line_beside(at: Vector3) -> String:
	var near := DeckData.POST_REACH
	var what := "flags"
	for p: Base.Piece in all_of("flag_post"):
		if p.pos.distance_to(at) < near:
			near = p.pos.distance_to(at)
			what = str(p.data.get("line", "flags"))
	return what if what in DeckData.LINES else "flags"


func _use(p: Base.Piece, _who: Player) -> String:
	if p.kind in DeckData.FOLDS or p.kind == "parasol":
		p.data["shut"] = not p.data.get("shut", false)
		p.data["at"] = Clock.now
	elif p.kind in DeckData.GLOWS:
		p.data["on"] = not p.data.get("on", true)
	elif p.kind == "flag_post":
		var string := batches.string_of(p)
		if string.size() == 1:
			p.data["look"] = (DeckData.look_of(p.kind, p.id, p.data) + 1) % int(DeckData.LOOKS.flag_post)
			base._tell(p)
			return ""
		var next := (DeckData.LINES.find(str(p.data.get("line", "flags"))) + 1) % DeckData.LINES.size()
		for one: Base.Piece in string:
			one.data["line"] = DeckData.LINES[next]
			if one != p:
				base._tell(one)
	elif DeckData.LOOK_WORDS.has(p.kind):
		p.data["look"] = (DeckData.look_of(p.kind, p.id, p.data) + 1) % int(DeckData.LOOKS[p.kind])
	else:
		return ""
	base._tell(p)
	return ""


func _give(p: Base.Piece, what: String, data: Dictionary, receipt: int) -> String:
	var species: Variant = data.get("species")
	var weight: Variant = data.get("weight")
	if receipt <= 0 or species is not int or species < 0 or species >= FishDB.LIST.size() or weight is not float or not is_finite(weight) or weight < 0.0 or weight > 5001.0:
		return "Choose a fish"
	if what == "deck_hang":
		if p.kind != "drying_rack":
			return "Choose a drying rack"
		var fish: Array = p.data.get("fish", [])
		if fish.size() >= DeckData.RACK_ROOM:
			return "The rack is full"
		fish.append([species, weight, 0.0])
		p.data["fish"] = fish
	else:
		if p.kind != "bait_hut":
			return "Choose a bait hut"
		if weight > DeckData.BAIT_KILOS:
			return "Too big for bait. The shop pays well for that one"
		var now := float(p.data.get("bait", 0.0))
		if now > DeckData.BAIT_MOST - 20.0:
			return "The bait tub is full"
		p.data["bait"] = minf(DeckData.BAIT_MOST, now + DeckData.BAIT_FISH)
	base._tell(p)
	return ""


## How many pieces of dried fish one makes.
static func pieces_of(weight: float) -> int:
	return clampi(1 + floori(weight / 3.0), 1, 4)


static func ready_fish(p: Base.Piece) -> int:
	var n := 0
	for one: Array in p.data.get("fish", []):
		if float(one[2]) >= 1.0:
			n += pieces_of(float(one[1]))
	return n


func _take(peer: int, p: Base.Piece, data: Dictionary) -> String:
	var room: Variant = data.get("n", 0)
	if p.kind != "drying_rack" or room is not int or room <= 0:
		return ""
	var fish: Array = p.data.get("fish", [])
	var got := 0
	for one: Array in fish.duplicate():
		var n := pieces_of(float(one[1]))
		if float(one[2]) >= 1.0 and got + n <= room:
			got += n
			fish.erase(one)
	if got > 0:
		base._give.rpc_id(peer, {DeckData.DRIED: got})
		base._tell(p)
	return ""


## Host, now and then: fish on the line dry in sun and wind, and wait while it rains on them.
func dry(p: Base.Piece, seconds: float) -> bool:
	var fish: Array = p.data.get("fish", [])
	if fish.is_empty():
		return false
	var step := seconds * drying(p) / (Clock.DAY * DeckData.DRY_DAYS)
	var tell := false
	for one: Array in fish:
		var before := float(one[2])
		if before >= 1.0:
			continue
		one[2] = minf(1.0, before + step)
		tell = tell or floori(before * 8.0) != floori(float(one[2]) * 8.0)
	return tell


## 1 on a bright, breezy day. 0 in the rain.
func drying(p: Base.Piece) -> float:
	var world := base.world
	var at := p.pos + Vector3.UP * 1.4
	if Weather.rain_at(at, world) > 0.1:
		return 0.0
	var air := Wind.sample(p.pos, Wind.weather(Clock.now, Clock.DAY), world.wind_sheltered(at)).length()
	return clampf(0.3 + 0.55 * maxf(0.0, Clock.sun()) + 0.35 * minf(air, 1.0), 0.0, 1.2)


# ------------------------------------------------------------------ rods that wait by themselves

func _park(peer: int, p: Base.Piece, who: Player, data: Dictionary) -> String:
	var rod: Variant = data.get("rod")
	if p.kind != "rod_holder" or rod is not String or not Rods.LIST.has(rod):
		return "Choose a rod holder"
	var there := int(p.data.get("who", 0))
	if there != 0 and there != peer and base.world.players.has(there):
		return "Somebody's rod is in it"
	if who.line == Player.Line.FIGHT:
		return "Land that one first"
	_let_go_of(peer)
	p.data["who"] = peer
	p.data["name"] = Net.name_of(peer)
	p.data["rod"] = rod
	base._tell(p)
	return ""


func _let_go_of(peer: int) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	var p: Base.Piece = base.pieces.get(parked.get(peer, 0))
	parked.erase(peer)
	if p != null and int(p.data.get("who", 0)) == peer:
		for key: String in ["who", "rod", "name"]:
			p.data.erase(key)
		base._tell(p)


func holder_of(peer: int) -> Base.Piece:
	return base.pieces.get(parked.get(peer, 0))


## Is this hook on a line that belongs to a rod in a holder? Then it's the holder that has to be
## near, and its owner can sit, cook or swim.
func holds_line(p: Player) -> bool:
	var holder := holder_of(p.id)
	return holder != null and p.hook.is_finite() and p.bobber.is_finite() and p.line in [Player.Line.OUT, Player.Line.BITE] \
		and Vector2(p.bobber.x - holder.pos.x, p.bobber.z - holder.pos.z).length() < 48.0 \
		and Vector2(p.bobber.x - p.hook.x, p.bobber.z - p.hook.z).length() < 2.0


## You get longer to reach a rod that isn't in your paws.
func patience(peer: int) -> float:
	return DeckData.HOLDER_BITE + 1.5 if parked.has(peer) else 0.0


func _ring_bite(peer: int, p: Base.Piece) -> String:
	if p == null or p.kind != "rod_holder" or int(p.data.get("who", 0)) != peer or base.power.limited(peer, "deck bite", 1.0):
		return ""
	p.data["rung"] = Clock.now
	base._tell(p)
	for bell: Base.Piece in all_of("pier_bell"):
		if bell.pos.distance_to(p.pos) < DeckData.BELL_REACH:
			bell.data["rung"] = Clock.now
			base._tell(bell)
	return ""


# ------------------------------------------------------------------ what brings the fish

## How much sooner fish bite at this spot. Asked twice a second for each line that's out, and a
## hut's bait is used up only while somebody fishes near it.
func bite_rate(at: Vector3, seconds := 0.5) -> float:
	var rate := 1.0
	for p: Base.Piece in all_of("bait_hut"):
		var left := float(p.data.get("bait", 0.0))
		if left > 0.0 and Vector2(p.pos.x - at.x, p.pos.z - at.z).length() < DeckData.HUT_REACH:
			rate *= DeckData.HUT_BITE
			p.data["bait"] = maxf(0.0, left - seconds)
			if ceili(left / 60.0) != ceili(float(p.data.bait) / 60.0):
				base._tell(p)
			break
	if Clock.sun() < 0.02:
		for p: Base.Piece in all_of("pier_lamp"):
			if lit(p) and Vector2(p.pos.x - at.x, p.pos.z - at.z).length() < DeckData.LAMP_REACH:
				rate *= DeckData.LAMP_BITE
				break
	return rate


# ------------------------------------------------------------------ paint for a whole set

## Everything with cloth on it that stands together round this piece, nearest first.
func set_of(p: Base.Piece) -> Array:
	var out: Array = [p]
	var all: Array = []
	for kind: String in DeckData.CLOTH:
		all.append_array(all_of(kind))
	all = all.filter(func(o: Base.Piece) -> bool: return o != p and o.at().distance_to(p.at()) < DeckData.SET_REACH)
	all.sort_custom(func(a: Base.Piece, b: Base.Piece) -> bool: return a.at().distance_squared_to(p.at()) < b.at().distance_squared_to(p.at()))
	return out + all.slice(0, DeckData.SET_MOST - 1)


func _paint_set(p: Base.Piece, data: Dictionary, receipt: int) -> String:
	var ids: Variant = data.get("ids")
	var dye: Variant = data.get("color")
	var side: Variant = data.get("side")
	var paid: Variant = data.get("paid")
	if receipt <= 0 or ids is not Array or ids.is_empty() or ids.size() > DeckData.SET_MOST or dye is not int or dye < 0 or dye >= Items.FLOWERS.size() \
			or side is not int or side not in [0, 1] or paid is not Dictionary:
		return "Choose a flower colour"
	var key := "paint_trim" if side == 1 else "paint"
	var chosen := {}
	for id: Variant in ids:
		var one: Base.Piece = base.pieces.get(id) if id is int else null
		if one == null or one.kind not in DeckData.CLOTH or one.at().distance_to(p.at()) > DeckData.SET_REACH + 0.1 or int(one.data.get(key, -1)) == dye:
			return "Something in the set changed. Try again"
		chosen[one.id] = one
	if not Power.paid_for({Items.FLOWERS[dye]: chosen.size()}, paid, {}):
		return "Check the flowers"
	for one: Base.Piece in chosen.values():
		if not one.data.has("paint_trim"):
			one.data["paint_trim"] = -1
		one.data[key] = dye
		base._tell(one)
	return ""


# ------------------------------------------------------------------ for bees and neighbours

static func flower_spots(p: Base.Piece) -> Array[Vector3]:
	var out: Array[Vector3] = []
	match p.kind:
		"flower_rail":
			out = [Vector3(-1.05, 1.25, 0), Vector3(-0.45, 1.25, 0), Vector3(0.45, 1.25, 0), Vector3(1.05, 1.25, 0)]
		"hanging_pot":
			out = [Vector3(0.3, 1.62, 0), Vector3(-0.06, 1.62, 0.1)]
		"pot_group":
			out = [Vector3(0.3, 0.7, 0.12), Vector3(0.02, 0.5, -0.24)]
	return out
