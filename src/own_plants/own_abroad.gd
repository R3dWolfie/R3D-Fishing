class_name OwnAbroad
extends Node
## Seeds that were sold come up in the islanders' own beds: a little round patch by each house
## with the last three kinds they bought. Whoever grew the plant can see it there, and hear what
## the islander thinks it is.

const MOST := 3
const GROWS := 1.4                   # days until it's ripe there
const SPOTS := [Vector3(-0.36, 0, 0.14), Vector3(0.36, 0, 0.18), Vector3(0.0, 0, -0.34)]
## What they say about it. They're always wrong, and each in their own way.
const LINES := [
	["That %s is a turnip. I know a turnip when I see one.", "I put the %s in upside down, so it grows into the cellar. I haven't got a cellar.", "I'll sell you my %s. It's the same as yours, only dearer."],
	["I boiled the %s for two days. It's still hard. Is it a stone?", "My %s is up. I gave it soup. It ate the soup.", "The %s goes in the pie. The pie's for you. Don't ask what's in the pie."],
	["Somebody's put a %s in my bed. Was that me?", "I water the %s every morning. That's the %s, there. No, that's my hat.", "I had a name for the %s. It's gone again."],
	["I watched the %s all night. It didn't go anywhere.", "The %s looks in at my window. I've drawn the curtain.", "Two people walked past the %s today. One of them was me."],
	["The %s is eleven long and nine across. Or that was the spade.", "I measured the %s. It's taller lying down.", "I made a lid for the %s. It doesn't fit. I'll make another lid."],
]

var garden: OwnGarden
var rows := {}                       # isle -> [[id, planted at], ...], the oldest first
var _views := {}                     # isle -> Node3D
var _tick := 0.0


func reset() -> void:
	rows.clear()
	for node: Variant in _views.values():
		if is_instance_valid(node):
			node.queue_free()
	_views.clear()


func save_state() -> Dictionary:
	return rows.duplicate(true)


func load_state(data: Variant) -> void:
	reset()
	if data is not Dictionary:
		return
	for isle: Variant in data:
		if isle is not int or isle < 0 or isle >= LINES.size() or data[isle] is not Array:
			continue
		var list: Array = []
		for one: Variant in data[isle]:
			if list.size() < MOST and one is Array and one.size() == 2 and OwnPlants.is_own(one[0]) and (one[1] is float or one[1] is int):
				OwnPlants.learn(one[0])
				list.append([one[0], float(one[1])])
		rows[isle] = list
	_tick = 0.0


func send_to(peer: int) -> void:
	_all.rpc_id(peer, rows)


@rpc("authority", "reliable", "call_local")
func _all(data: Dictionary) -> void:
	if not multiplayer.is_server():
		load_state(data)
	_tick = 0.0


## Host: a bag of these went to somebody out there. Whoever has the fewest, and not this one yet.
func planted(id: String) -> void:
	if not OwnPlants.is_own(id):
		return
	var best := -1
	var least := INF
	for isle in LINES.size():
		var mine: Array = rows.get(isle, [])
		if mine.any(func(one: Array) -> bool: return one[0] == id):
			continue
		var much: float = mine.size() + Garden.roll(id.hash() & 0xffff, isle, Clock.day(), 5) * 0.9
		if much < least:
			least = much
			best = isle
	if best < 0:
		return
	var list: Array = rows.get_or_add(best, [])
	list.append([id, Clock.now])
	while list.size() > MOST:
		list.pop_front()
	_all.rpc(rows)


static func step_of(at: float) -> int:
	return Garden.stage(clampf((Clock.now - at) / Clock.DAY / GROWS, 0.0, 1.0))


## What an islander has to say about one of yours, "" when there's nothing new since last time.
func line(isle: int, seen: Dictionary) -> String:
	for one: Array in rows.get(isle, []):
		var key := "own_%d_%s" % [isle, one[0]]
		if step_of(one[1]) >= 3 and not seen.has(key):
			seen[key] = true
			var words: String = LINES[isle][posmod(hash(one[0]), LINES[isle].size())]
			return words.replace("%s", said(one[0]))
	return ""


static func said(id: String) -> String:
	var given: String = OwnPlants.known.get(id, {}).get("name", "")
	return given if not given.is_empty() else OwnPlants.auto_name(id).to_lower()


# ------------------------------------------------------------------ seeing it

func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or Net.dedicated or garden.base.world == null or garden.base.world.me == null:
		return
	_tick = 2.0
	var sites: Dictionary = garden.base.world.isles.sites
	for isle: int in rows:
		if is_instance_valid(sites.get(isle)) and not rows[isle].is_empty():
			_show(isle, sites[isle])


func _show(isle: int, site: IsleSite) -> void:
	var patch: Node3D = _views[isle] if _views.has(isle) and is_instance_valid(_views[isle]) else null
	if patch == null:
		var at := spot(site)
		if not at.is_finite():
			return
		patch = Node3D.new()
		add_child(patch)
		patch.global_position = at
		var ground := MeshInstance3D.new()
		ground.mesh = _patch_mesh()
		ground.material_override = Scenery.material()
		patch.add_child(ground)
		for i in MOST:
			var plant := MeshInstance3D.new()
			plant.position = SPOTS[i] + Vector3.UP * 0.10
			plant.rotation.y = i * 1.1 - 0.6
			plant.scale = Vector3.ONE * 1.2
			plant.material_override = OwnPlantLooks.material()
			plant.extra_cull_margin = 1.0
			patch.add_child(plant)
		Settings.draw_until(ground, 110.0)
		_views[isle] = patch
	for i in MOST:
		var plant: MeshInstance3D = patch.get_child(1 + i)
		var list: Array = rows[isle]
		plant.visible = i < list.size()
		if plant.visible:
			var key := [list[i][0], step_of(list[i][1])]
			if plant.get_meta("own", []) != key:
				plant.set_meta("own", key)
				plant.mesh = OwnPlantLooks.plant(key[0], key[1])


## Near their plot, level, dry, and in nobody's way.
static func spot(site: IsleSite) -> Vector3:
	var world := site.world
	for far: float in [3.5, 4.3, 5.2, 6.2]:
		for i in 14:
			var a := i * 2.4 + site.index
			var at := site.plot + Vector3(cos(a), 0, sin(a)) * far
			at.y = world.terrain.height(at.x, at.z)
			if at.y < 0.75 or site.blocks(at, 1.2):
				continue
			var level := true
			for j in 6:
				var b := j * TAU / 6.0
				level = level and absf(world.terrain.height(at.x + cos(b) * 0.95, at.z + sin(b) * 0.95) - at.y) < 0.20
			for other: Vector3 in [site.home, site.cover, site.work, site.fire, site.bed, site.seat, site.fish] + site.resources + site.marks.values():
				level = level and Vector2(other.x - at.x, other.z - at.z).length() > 2.3
			if level:
				return at
	return Vector3.INF


static var _patch: ArrayMesh


static func _patch_mesh() -> ArrayMesh:
	if _patch == null:
		var s := Soft.new()
		s.ball(Vector3(0, -0.02, 0), Vector3(0.78, 0.15, 0.73), Color("6e4d3a"), Basis.IDENTITY, 12)
		for i in 15:
			var a := i * TAU / 15.0
			var r := 0.105 + 0.022 * (i * 7 % 3)
			s.ball(Vector3(cos(a) * 0.79, 0.025, sin(a) * 0.74), Vector3(r, r * 0.72, r * 0.9), Color("b9b0a2").darkened(0.08 * (i * 5 % 3)), Basis(Vector3.UP, a), 6)
		_patch = s.commit()
	return _patch
