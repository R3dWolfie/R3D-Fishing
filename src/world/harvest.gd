class_name Harvest
extends Node3D
## Trees, rocks, ore and everything else you gather. Places come from the baked
## map; the host decides what is still standing.

signal got(items: Dictionary)          # this player

## tool "" means picked up by hand. `again` is seconds until it grows back.
## One heap of sand and one copper rock are what a room under water takes.
const KINDS := {
	"palm": {"name": "Palm", "tool": "axe", "hp": 5, "gives": {"wood": 4, "coconut": 1, "sapling_palm": 1}, "again": 600.0, "reach": 3.5, "tall": 1.2, "range": 260.0},
	"pine": {"name": "Pine", "tool": "axe", "hp": 8, "gives": {"wood": 8, "sapling_pine": 1}, "again": 700.0, "reach": 3.5, "tall": 1.2, "range": 420.0},
	"boulder": {"name": "Boulder", "tool": "pick", "hp": 5, "gives": {"stone": 6}, "again": 600.0, "reach": 3.5, "tall": 0.5, "range": 130.0},
	"copper": {"name": "Copper", "tool": "pick", "hp": 4, "gives": {"copper_ore": 4}, "again": 600.0, "reach": 3.5, "tall": 0.4, "range": 75.0},
	"scrap": {"name": "Ship scrap", "tool": "pick", "hp": 4, "gives": {"scrap": 2}, "again": 900.0, "reach": 3.5, "tall": 0.3, "range": 75.0},
	"crystal": {"name": "Crystal", "tool": "pick", "hp": 5, "gives": {"crystal": 2}, "again": 900.0, "reach": 3.5, "tall": 0.5, "range": 90.0},
	"glowcap": {"name": "Glowcaps", "tool": "", "hp": 1, "gives": {"glowcap": 2}, "again": 300.0, "reach": 3.0, "tall": 0.2, "range": 80.0},
	"daisy": {"name": "Daisies", "tool": "", "hp": 1, "gives": {"daisy": 2}, "again": 300.0, "reach": 3.0, "tall": 0.25, "range": 90.0},
	"poppy": {"name": "Poppies", "tool": "", "hp": 1, "gives": {"poppy": 2}, "again": 300.0, "reach": 3.0, "tall": 0.25, "range": 90.0},
	"tulip": {"name": "Tulips", "tool": "", "hp": 1, "gives": {"tulip": 2}, "again": 300.0, "reach": 3.0, "tall": 0.25, "range": 90.0},
	"sunflower": {"name": "Sunflowers", "tool": "", "hp": 1, "gives": {"sunflower": 2}, "again": 300.0, "reach": 3.0, "tall": 0.5, "range": 110.0},
	"bluebell": {"name": "Bluebells", "tool": "", "hp": 1, "gives": {"bluebell": 2}, "again": 300.0, "reach": 3.0, "tall": 0.25, "range": 90.0},
	"lavender": {"name": "Lavender", "tool": "", "hp": 1, "gives": {"lavender": 2}, "again": 300.0, "reach": 3.0, "tall": 0.3, "range": 90.0},
	"driftwood": {"name": "Wood", "tool": "", "hp": 1, "gives": {"wood": 1}, "again": 260.0, "reach": 3.0, "tall": 0.1, "range": 80.0},
	"pebble": {"name": "Stones", "tool": "", "hp": 1, "gives": {"stone": 1}, "again": 260.0, "reach": 3.0, "tall": 0.1, "range": 60.0},
	"duck_reeds": AnimalHome.REEDS,
	"tuft": {"name": "Dry grass", "tool": "", "hp": 1, "gives": {"fibre": 2}, "again": 240.0, "reach": 3.0, "tall": 0.3, "range": 70.0},
	"kelp": {"name": "Kelp", "tool": "", "hp": 1, "gives": {"fibre": 3, "kelp": 1}, "again": 240.0, "reach": 3.4, "tall": 1.6, "range": 70.0},
	DeepData.STONE: DeepData.STONES,
	DeepData.PEARL_NODE: DeepData.SHELL,
	SeaCrops.WILD_BARLEY: SeaCrops.WILD,
	"sandpile": {"name": "Sand", "tool": "", "hp": 1, "gives": {"sand": 6}, "again": 240.0, "reach": 3.0, "tall": 0.2, "range": 60.0},
}

## These lie on the ground, so they lean with it. Trees and flowers grow straight up.
const LYING := ["driftwood", "pebble", "scrap", "copper", "sandpile", "boulder", DeepData.STONE, DeepData.PEARL_NODE]

var world: World
var kinds := PackedStringArray()
var spots := PackedVector3Array()
var away := {}                         # host: index -> seconds until it's back
var felled := {}                       # palm index -> how often it was cut down: the next one has other nuts
var _nodes: Array[Node3D] = []
var _there := PackedByteArray()
var _under_isles := PackedByteArray()
var _under_pieces := {}                # the small ones something was built over, see GroundCover
var room_for := PackedFloat32Array()   # how much of each has space beside the rooms under water
var _hp := {}                          # host: index -> hits left
var _near := {}                        # Vector2i of 8 m squares -> indices
static var _tree_meshes := {}


func _ready() -> void:
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/map/places.json"))
	var meshes := {}
	var paint := Scenery.material()
	for n: Array in places.nodes + DeepData.nodes(world.terrain, world.scenery.chimneys, world.scenery.deep_rocks) \
			+ SeaCrops.wild(world.terrain, world.scenery.deep_rocks):
		var kind: String = n[0]
		# Things in caves come with their own height.
		var at := Vector3(n[1], n[5] if n.size() > 5 else world.terrain.height(n[1], n[2]), n[2])
		var i := spots.size()
		if n.size() <= 5:
			kind = AnimalFlowers.wild_reeds(i, at, kind)
		if not meshes.has(kind):
			meshes[kind] = tree_mesh(kind) if KINDS[kind].tool == "axe" else _mesh(kind)
		kinds.append(kind)
		spots.append(at)
		_there.append(1)
		_under_isles.append(0)
		room_for.append(1.0)
		var cell := Vector2i(floori(at.x / 8.0), floori(at.z / 8.0))
		_near.get_or_add(cell, []).append(i)
		var node := Node3D.new()
		var turn := Basis(Vector3.UP, n[3])
		if kind in LYING and n.size() <= 5:
			turn = world.terrain.lean(at.x, at.z, 0.5) * turn
		node.transform = Transform3D(turn.scaled(Vector3.ONE * float(n[4])), at)
		var mi := MeshInstance3D.new()
		mi.mesh = tree_mesh("palm", nuts_at(at)) if kind == "palm" else meshes[kind]
		if kind in ["palm", "pine"]:
			mi.material_override = Scenery.tree_material(kind)
			mi.extra_cull_margin = 2.5
		elif kind == "kelp":
			mi.material_override = KelpLooks.material()
			mi.extra_cull_margin = 0.65
		elif kind in Items.FLOWERS or kind in ["tuft", AnimalHome.REED]:
			mi.material_override = world.scenery.plants
			mi.extra_cull_margin = 0.85
		else:
			mi.material_override = SeaFarmLooks.node_material(kind, DeepLooks.node_material(kind, paint))
		if n.size() > 5 and world.caves.is_inside(at + Vector3.UP * 0.3):
			mi.set_instance_shader_parameter("wind_shelter", true)
		Settings.draw_until(mi, KINDS[kind].range)
		node.add_child(mi)
		if kind == "crystal":
			var light := OmniLight3D.new()
			light.light_color = Color("9fdcff")
			light.omni_range = 8.0
			light.light_energy = 1.3
			light.position.y = 0.9
			light.distance_fade_enabled = true
			light.distance_fade_begin = 34.0
			light.distance_fade_length = 10.0
			node.add_child(light)
		if kind in ["palm", "pine", "boulder"]:
			var body := StaticBody3D.new()
			if kind == "boulder":
				var col := CollisionShape3D.new()
				var ball := SphereShape3D.new()
				ball.radius = 0.95
				col.shape = ball
				body.add_child(col)
			else:
				body.set_meta("tree", true)
				body.add_child(tree_trunk())
			node.add_child(body)
		add_child(node)
		_nodes.append(node)


func is_there(i: int) -> bool:
	return _there[i] == 1 and _under_isles[i] == 0 and room_for[i] > 0.0 and not _under_pieces.has(i)


## As many coconuts as hang there are what you get. From the place alone, so everybody sees the same.
static func nuts_at(at: Vector3, before := 0) -> int:
	return NUTS[posmod(hash("%d %d %d" % [roundi(at.x * 10.0), roundi(at.z * 10.0), before]), NUTS.size())]


func nuts(i: int) -> int:
	return nuts_at(spots[i], felled.get(i, 0)) if kinds[i] == "palm" else 0


func middle(i: int) -> Vector3:
	return spots[i] + Vector3(0, KINDS[kinds[i]].tall, 0)


const NUTS := [0, 1, 1, 2, 2, 3, 3, 4]     # how many coconuts a palm can have
const NUT := 0.21
const CROWN := Vector3(1.89, 5.1, 0)
const TALL := {"kelp": 5.0, "palm": 2.6, "pine": 2.6}


## What the player is looking at and can reach, or -1.
func aimed(eye: Vector3, look: Vector3) -> int:
	var best := -1
	var best_score := INF
	var c := Vector2i(floori(eye.x / 8.0), floori(eye.z / 8.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for i: int in _near.get(c + Vector2i(dx, dz), []):
				if not is_there(i):
					continue
				var to := middle(i) - eye
				var d := to.length()
				if kinds[i] in TALL:             # any height along it counts, uphill and downhill
					to.y = clampf(eye.y, spots[i].y, spots[i].y + float(TALL[kinds[i]])) - eye.y
					d = to.length()
				if d > KINDS[kinds[i]].reach:
					continue
				var angle := look.angle_to(to) if d > 0.3 else 0.0
				var score := angle + d * 0.12
				if angle < 0.75 and score < best_score:
					best = i
					best_score = score
	return best


## A small local search for the lens shimmer, using the same cells as pickup.
func diving_glints(at: Vector3, reach: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	var cell := Vector2i(floori(at.x / 8.0), floori(at.z / 8.0))
	var radius := ceili(reach / 8.0)
	for x in range(-radius, radius + 1):
		for z in range(-radius, radius + 1):
			for i: int in _near.get(cell + Vector2i(x, z), []):
				if not is_there(i) or not kinds[i] in ["scrap", "copper", "kelp", "crystal", "glowcap", "pebble", DeepData.STONE, DeepData.PEARL_NODE, SeaCrops.WILD_BARLEY]:
					continue
				var spot := middle(i) + Vector3.UP * 0.17
				if at.distance_squared_to(spot) < reach * reach and world.base.is_wet(spot):
					points.append(spot)
	return points


func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	skip(delta)


## Host: let time pass for everything that is growing back.
func skip(seconds: float) -> void:
	for i: int in away.keys():
		away[i] -= seconds * Rules.much("growth")
		if away[i] <= 0.0:
			if world.base.covers(spots[i], 1.6):
				away[i] = 60.0              # someone built here
				continue
			away.erase(i)
			_hp.erase(i)
			_set_there.rpc(i, true)


func reset() -> void:
	away.clear()
	_hp.clear()
	felled.clear()
	for i in _nodes.size():
		_show(i, true)


func load_state(state: Dictionary) -> void:
	var cut: Variant = state.get("felled")
	if cut is Dictionary:
		for key: Variant in cut:
			_dress_palm(int(str(key)), int(cut[key]))
	for key: String in state:
		if key == "felled":
			continue
		var i := key.to_int()
		if i < _nodes.size():
			away[i] = float(state[key])
			_show(i, false)


func save_state() -> Dictionary:
	var out := {}
	for i: int in away:
		out[str(i)] = snappedf(away[i], 0.1)
	if not felled.is_empty():
		out["felled"] = felled.duplicate()
	return out


func send_to(peer: int) -> void:
	_set_gone.rpc_id(peer, PackedInt32Array(away.keys()), felled)


## The palm that grows back has a number of its own.
func _dress_palm(i: int, times: int) -> void:
	if i < 0 or i >= kinds.size() or kinds[i] != "palm":
		return
	felled[i] = times
	(_nodes[i].get_child(0) as MeshInstance3D).mesh = tree_mesh("palm", nuts(i))


func _show(i: int, on: bool) -> void:
	_there[i] = 1 if on else 0
	_visible_node(i, is_there(i))


## A room under water stands here, or over it: 0 hides it, less than 1 cuts it to fit.
func make_room(i: int, share: float) -> void:
	if room_for[i] == share:
		return
	room_for[i] = share
	(_nodes[i].get_child(0) as Node3D).scale.y = maxf(share, 0.05)
	_visible_node(i, is_there(i))


func cover_by_isles(land: IsleLand) -> void:
	for i in spots.size():
		if _under_isles[i] == 2:
			continue
		var at := spots[i]
		var island := land.which(Vector2(at.x, at.z), true)
		var cover := island >= 0 and (at.y > -3.0 or world.terrain.height(at.x, at.z) > at.y + 0.4)
		# Past the beach the island still reshapes the ground; nothing may hang over the new slope.
		if not cover and at.y > -3.0 and land.which(Vector2(at.x, at.z)) >= 0:
			cover = absf(world.terrain.height(at.x, at.z) - at.y) > 0.2
		if int(cover) != _under_isles[i]:
			_under_isles[i] = int(cover)
			_visible_node(i, is_there(i))


## Nothing grows where a neighbour has built a house.
func cover_by_houses(places: Array, r: float) -> void:
	for i in spots.size():
		var covered := places.any(func(at: Vector3) -> bool: return Vector2(at.x - spots[i].x, at.z - spots[i].z).length() < r)
		if covered and _under_isles[i] == 0 or not covered and _under_isles[i] == 2:
			_under_isles[i] = 2 if covered else 0
			_visible_node(i, is_there(i))


func cover_by_pieces(now: Dictionary) -> void:
	var before := _under_pieces
	_under_pieces = now
	for i: int in before.keys() + now.keys():
		if before.has(i) != now.has(i):
			_visible_node(i, is_there(i))


func _visible_node(i: int, on: bool) -> void:
	var node := _nodes[i]
	node.visible = on
	node.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for c in node.get_children():
		if c is StaticBody3D:
			c.collision_layer = 1 if on else 0


# Players to host

@rpc("any_peer", "reliable", "call_local")
func request_hit(i: int, strength: int) -> void:
	if not multiplayer.is_server() or i < 0 or i >= spots.size() or not is_there(i):
		return
	var p: Player = world.players.get(Net.sender())
	if p == null or p.global_position.distance_to(spots[i]) > 9.0:
		return
	if kinds[i] == AnimalHome.REED:
		if p.frozen or p.asleep or Animals._eye(p).distance_squared_to(middle(i)) > (Hands.ARM + 0.65) ** 2:
			return
		if world.base.power.limited(p.id, "reed egg", 0.27):
			return
	if kinds[i] == DeepData.PEARL_NODE and DeepData.shell_open(spots[i]) < 0.35:
		return
	var kind: Dictionary = KINDS[kinds[i]]
	_hp[i] = _hp.get(i, kind.hp) - clampi(strength, 1, 3)
	if _hp[i] > 0:
		_struck.rpc(i)
		return
	_hp.erase(i)
	away[i] = kind.again * randf_range(0.85, 1.15)
	var got := loot(kinds[i], nuts(i))
	_set_there.rpc(i, false)
	if kinds[i] in Items.FLOWERS:
		world.base.animals.improve(spots[i], got)
	_give.rpc_id(p.id, got)
	Net.ask_mods("on_harvest", [p.id, kinds[i]])


## Host: one swing by somebody who gathers for a chest. True when it came loose.
func work_on(i: int) -> bool:
	var kind: Dictionary = KINDS[kinds[i]]
	_hp[i] = _hp.get(i, kind.hp) - 1
	if _hp[i] > 0:
		_struck.rpc(i)
		return false
	_hp.erase(i)
	away[i] = kind.again * randf_range(0.85, 1.15)
	_set_there.rpc(i, false)
	return true


static func loot(kind: String, coconuts := 1) -> Dictionary:
	var items: Dictionary = KINDS[kind].gives.duplicate()
	if kind == "palm":
		items.coconut = coconuts
		if coconuts <= 0:
			items.erase("coconut")
	if KINDS[kind].tool == "axe" and randf() < 0.3:
		items["sapling_" + kind] = 2
	if kind == "tuft" and randf() < 0.3:
		items[["seed_potato", "seed_flax"].pick_random()] = 1
	return items


# Host to everyone

@rpc("authority", "reliable", "call_local")
func _struck(i: int) -> void:
	var wood: bool = KINDS[kinds[i]].tool == "axe"
	strike(_nodes[i].get_child(0) if wood else _nodes[i], middle(i), wood)


func strike(node: Node3D, at: Vector3, wood: bool) -> void:
	Sfx.play_at("chop" if wood else "clink", at, 2.0, randf_range(0.9, 1.1), 50.0)
	chips(at, Color("c4986a") if wood else Color("a9a3b0"))
	var rest := Vector3(0, node.rotation.y, 0)
	var before: Tween = node.get_meta("strike", null) if node.has_meta("strike") else null
	if before != null and before.is_valid():
		before.kill()
	var t := node.create_tween()
	node.set_meta("strike", t)
	t.tween_property(node, "rotation", rest + Vector3(0.03, 0, 0.03), 0.05)
	t.tween_property(node, "rotation", rest, 0.15)


@rpc("authority", "reliable", "call_local")
func _set_there(i: int, on: bool) -> void:
	if on:
		_show(i, true)
		return
	if kinds[i] in ["palm", "pine"] and _there[i] == 1:
		topple(_nodes[i].get_child(0), middle(i), nuts(i))
	elif KINDS[kinds[i]].tool == "pick":
		chips(middle(i), Color("a9a3b0"), 14)
		Sfx.play_at("crumble", middle(i), 2.0, 1.0, 50.0)
	_show(i, false)
	if kinds[i] == "palm":
		_dress_palm(i, (int(felled.get(i, 0)) + 1) % 1000)


@rpc("authority", "reliable")
func _set_gone(list: PackedInt32Array, cut: Dictionary) -> void:
	for i: int in cut:
		_dress_palm(i, int(cut[i]))
	for i in list:
		_show(i, false)


@rpc("authority", "reliable", "call_local")
func _give(items: Dictionary) -> void:
	got.emit(items)


## A copy falls over while the real one is already gone.
func topple(tree: MeshInstance3D, at: Vector3, coconuts := 0) -> void:
	drop_nuts(tree, coconuts)
	var copy := MeshInstance3D.new()
	copy.mesh = tree_mesh("palm", 0) if coconuts > 0 else tree.mesh       # they fall by themselves
	copy.material_override = tree.material_override
	add_child(copy)
	copy.global_transform = tree.global_transform
	Sfx.play_at("treefall", at, 4.0, 1.0, 70.0)
	var t := copy.create_tween()
	t.tween_property(copy, "rotation:x", copy.rotation.x + 1.5, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(copy, "scale", Vector3.ONE * 0.01, 0.4).set_delay(0.4)
	t.tween_callback(copy.queue_free)


## They come down one after the other, bounce once and roll a little.
func drop_nuts(tree: Node3D, coconuts: int) -> void:
	for n in coconuts:
		var nut := MeshInstance3D.new()
		nut.mesh = nut_mesh()
		nut.material_override = Scenery.material()
		add_child(nut)
		var from := tree.global_transform * (CROWN + _nut(n, coconuts))
		var away_ := Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0)) * 0.9
		var down := from + away_
		down.y = world.ground_at(down) + NUT
		var on := down + away_ * 0.6
		on.y = world.ground_at(on) + NUT
		nut.global_position = from
		var t := nut.create_tween()
		t.tween_interval(0.12 * n)
		t.tween_property(nut, "global_position", down, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(func() -> void: Sfx.play_at("nut_knock", down, -4.0, randf_range(0.8, 1.0), 30.0))
		t.tween_property(nut, "global_position", (down + on) * 0.5 + Vector3.UP * 0.35, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(nut, "global_position", on, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(nut, "rotation", Vector3(randf_range(2.0, 4.0), 0, randf_range(-3.0, 3.0)), 0.3)
		t.tween_interval(0.7)
		t.tween_property(nut, "scale", Vector3.ONE * 0.01, 0.2)
		t.tween_callback(nut.queue_free)


## Where each of them hangs, from the crown.
static func _nut(n: int, of: int) -> Vector3:
	var a := TAU * n / maxi(of, 1) + 0.6
	return Vector3(cos(a) * 0.30, -0.24, sin(a) * 0.30)


static func nut_mesh() -> ArrayMesh:
	if not _tree_meshes.has("nut"):
		var k := MeshKit.new()
		k.blob(Vector3.ZERO, Vector3.ONE * NUT, Color("6e4a30"), 5, 7)
		_tree_meshes["nut"] = k.commit()
	return _tree_meshes["nut"]


func chips(at: Vector3, color: Color, n := 6) -> void:
	for c in n:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * randf_range(0.05, 0.12)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color.darkened(randf() * 0.25)
		box.material = mat
		mi.mesh = box
		mi.position = at
		add_child(mi)
		var out := Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * 0.9
		var t := mi.create_tween()
		t.tween_property(mi, "position", at + out, 0.25).set_ease(Tween.EASE_OUT)
		t.tween_property(mi, "position", at + out * 1.5 - Vector3(0, 1.6, 0), 0.35)
		t.tween_callback(mi.queue_free)


static func tree_mesh(kind: String, coconuts := 3) -> ArrayMesh:
	var key := "palm%d" % coconuts if kind == "palm" else kind
	if not _tree_meshes.has(key):
		_tree_meshes[key] = _mesh(kind, coconuts)
	return _tree_meshes[key]


static func tree_trunk(size := 1.0) -> CollisionShape3D:
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.3 * size
	trunk.height = 4.0 * size
	var col := CollisionShape3D.new()
	col.shape = trunk
	col.position.y = 1.8 * size
	return col


static func _mesh(kind: String, coconuts := 3) -> ArrayMesh:
	if kind == AnimalHome.REED:
		return AnimalModels.mesh(kind, AnimalModels.reed)
	if kind in Items.FLOWERS:
		return Plants.clump(kind)
	var k := MeshKit.new()
	if DeepLooks.node(k, kind) or SeaFarmLooks.node(k, kind):
		return k.commit()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	match kind:
		"palm":
			k.parts = true
			var p := Vector3.ZERO
			for i in 6:
				var q := p + Vector3(0.45 * (0.3 + i * 0.16), 0.85, 0)
				k.rod(p, q, 0.24 - i * 0.02, 0.22 - i * 0.02, 6, Color("9a7350").lightened(0.06 * (i % 2)))
				p = q
			k.away = p
			for i in 8:
				k.part = i + 1.0
				var a := TAU * i / 8.0
				var out := Vector3(cos(a), 0, sin(a))
				var side := out.cross(Vector3.UP) * 0.42
				var mid := p + out * 1.2 + Vector3(0, 0.45, 0)
				var tip := p + out * 2.5 - Vector3(0, 0.55, 0)
				var green := Color("5c9e48").lerp(Color("7bbd55"), rng.randf())
				k.fin(p, mid + side, mid - side, green)
				k.fin(mid + side, tip, mid - side, green.darkened(0.08))
			k.part = 9.0
			for i in coconuts:
				k.blob(p + _nut(i, coconuts), Vector3.ONE * NUT, Color("6e4a30"), 5, 7)
		"pine":
			k.parts = true
			k.rod(Vector3.ZERO, Vector3(0, 2.2, 0), 0.32, 0.22, 7, Color("6f4f3a"))
			for i in 4:
				var y := 1.5 + i * 1.35
				k.part = i + 1.0
				k.rod(Vector3(0, y, 0), Vector3(0, y + 2.1, 0), 1.75 - i * 0.36, 0.04, 8, Color("3f7a52").lerp(Color("5c9c63"), i / 4.0))
		"boulder":
			k.blob(Vector3(0, 0.45, 0), Vector3(1.15, 0.95, 1.0), Color("8b8990"), 6, 10, 0.08, rng)
			k.blob(Vector3(0.8, 0.15, 0.5), Vector3(0.5, 0.45, 0.45), Color("7d7a80"), 5, 8, 0.07, rng)
		"copper":
			k.blob(Vector3(0, 0.3, 0), Vector3(0.85, 0.65, 0.75), Color("5d6876"), 6, 10, 0.07, rng)
			for i in 7:
				var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1), rng.randf_range(-1, 1)).normalized()
				k.box(Vector3(0, 0.3, 0) + d * Vector3(0.87, 0.67, 0.78), Vector3.ONE * rng.randf_range(0.18, 0.3), MeshKit.glow(Color("f09a58"), 0.18), Basis(d.cross(Vector3.UP).normalized(), 0.8))
		"crystal":
			k.blob(Vector3(0, 0.0, 0), Vector3(0.6, 0.25, 0.55), Color("5d6876"), 5, 9, 0.07, rng)
			for i in 7:
				var a := i * 0.95
				var lean := Vector3(cos(a), 0, sin(a)) * (0.14 + 0.05 * (i % 3)) * minf(i, 1.0)
				var tall := 1.0 - 0.1 * i + 0.15 * (i % 2)
				k.rod(lean * 0.6, lean * 2.0 + Vector3(0, tall * 0.7, 0), 0.13, 0.12, 5, MeshKit.glow(Color("6fb6e8"), 0.16))
				k.rod(lean * 2.0 + Vector3(0, tall * 0.7, 0), lean * 2.4 + Vector3(0, tall, 0), 0.12, 0.0, 5, MeshKit.glow(Color("9fd8f5"), 0.28))
		"glowcap":
			for i in 5:
				var a := i * 1.4
				var p := Vector3(cos(a), 0, sin(a)) * (0.08 + 0.07 * i)
				var tall := 0.2 + 0.12 * (i % 3)
				k.rod(p, p + Vector3(0, tall, 0), 0.045, 0.035, 5, Color("cfe0d8"))
				k.rod(p + Vector3(0, tall - 0.02, 0), p + Vector3(0, tall + 0.14, 0), 0.2, 0.04, 8, MeshKit.glow(Color("62f0bc"), 0.7))
		"scrap":
			k.box(Vector3(0, 0.2, 0), Vector3(1.3, 0.1, 0.9), Color("7c6f74"), Basis(Vector3.BACK, 0.35))
			k.box(Vector3(0.4, 0.25, 0.3), Vector3(0.9, 0.08, 0.7), Color("a5624a"), Basis(Vector3(1, 0, 1).normalized(), -0.7))
			k.rod(Vector3(-0.5, -0.1, 0.2), Vector3(0.1, 1.0, -0.1), 0.08, 0.08, 6, Color("8d98a8"))
		"driftwood":
			k.rod(Vector3(-0.6, 0.08, 0), Vector3(0.55, 0.12, 0.1), 0.12, 0.08, 6, Color("b7a68c"))
			k.rod(Vector3(0.0, 0.12, 0.05), Vector3(0.3, 0.38, -0.2), 0.05, 0.02, 5, Color("a6957b"))
		"pebble":
			for p: Vector3 in [Vector3(0, 0.08, 0), Vector3(0.28, 0.06, 0.12), Vector3(-0.1, 0.05, 0.26)]:
				k.blob(p, Vector3(0.2, 0.14, 0.17) * (1.2 - p.x), Color("93949c").darkened(absf(p.x) * 0.4), 4, 6)
		"tuft":
			for i in 11:
				var a := i * 2.4
				var b := Vector3(cos(a), 0, sin(a)) * 0.05 * sqrt(i)
				# Dry and golden, with a heavy ear on every other blade: it has to stand out in a green meadow.
				var tip := b * 3.4 + Vector3(0, 0.58 + 0.2 * (i % 3), 0)
				var straw := Color("cf9c3a").lerp(Color("efcb63"), rng.randf())
				k.fin(b + Vector3(0.05, 0, 0), tip, b - Vector3(0.05, 0, 0), straw)
				if i % 2 == 0:
					k.blob(tip - Vector3(0, 0.05, 0), Vector3(0.042, 0.10, 0.042), straw.lightened(0.14), 4, 6)
		"kelp":
			# Fuller and brighter than the wild kelp round it, with golden floats: worth a cut.
			for i in 4:
				KelpLooks.strand(k, Vector3(cos(i * 1.7), 0, sin(i * 1.7)) * 0.4, 3.0 + i * 1.2, i * 1.7, true)
		"sandpile":
			k.rod(Vector3(0, -0.1, 0), Vector3(0, 0.3, 0), 0.85, 0.12, 8, Color("fbeec4"))
			k.rod(Vector3(0.6, -0.1, 0.3), Vector3(0.6, 0.15, 0.3), 0.45, 0.08, 7, Color("f3dfa8"))
	if kind in ["boulder", "copper", "crystal"]:
		k.soften(0.9)                    # stone is round here, what sticks in it keeps its edges
	return k.commit()


## Is a standing tree or rock within `r` of this spot?
func covers(at: Vector3, r: float, trees_only := false) -> bool:
	var c := Vector2i(floori(at.x / 8.0), floori(at.z / 8.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for i: int in _near.get(c + Vector2i(dx, dz), []):
				if not is_there(i) or (KINDS[kinds[i]].tool != "axe" if trees_only else KINDS[kinds[i]].tool.is_empty()):
					continue
				if Vector2(spots[i].x - at.x, spots[i].z - at.z).length() < r and absf(spots[i].y - at.y) < 6.0:
					return true
	return false


## Where the trees stand that are closer than `r`, also over our heads.
func trees_near(at: Vector3, r: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var c := Vector2i(floori(at.x / 8.0), floori(at.z / 8.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for i: int in _near.get(c + Vector2i(dx, dz), []):
				if is_there(i) and KINDS[kinds[i]].tool == "axe" and Vector2(spots[i].x - at.x, spots[i].z - at.z).length() < r and at.y < spots[i].y + 8.0:
					out.append(spots[i])
	return out
