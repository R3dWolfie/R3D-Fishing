class_name DeckSets
extends RefCounted
## A whole corner in one go. A set is put down like one piece, but it is four to six ordinary ones,
## arranged a little differently every time. What has no room is left out and not paid for. After
## that each is its own piece.

const WAYS := 6                    # arrangements of each set
const LIST := {
	"set_fishing": {"name": "A fishing spot", "tab": DeckData.TAB, "slot": "free", "cost": {"wood": 3, "plank": 5, "fibre": 6, "rope": 1}, "size": Vector3(2.4, 2.4, 1.8), "about": "Rod holder, chair, lamp and clutter in one go. Aim at the edge of a deck"},
	"set_shade": {"name": "A shady corner", "tab": DeckData.TAB, "slot": "free", "cost": {"plank": 8, "fibre": 16, "wood": 1}, "size": Vector3(3.2, 2.4, 3.0), "about": "Umbrella, rug, two chairs, a table and lanterns in one go"},
	"set_lazy": {"name": "A lazy corner", "tab": DeckData.TAB, "slot": "free", "cost": {"plank": 8, "fibre": 30, "wood": 4, "rope": 2}, "size": Vector3(3.3, 2.6, 3.3), "about": "Deck bed under a sun sail, rug, cushions, lanterns and a surfboard in one go"},
	"set_harbour": {"name": "A harbour corner", "tab": DeckData.TAB, "slot": "free", "cost": {"wood": 3, "plank": 6, "rope": 5, "fibre": 2}, "size": Vector3(2.9, 1.7, 2.2), "about": "Crates, barrels, floats, a net and lanterns in one go"},
	"set_green": {"name": "A green corner", "tab": DeckData.TAB, "slot": "free", "cost": {"stone": 6, "fibre": 12, "wood": 2, "rope": 1, "plank": 1}, "size": Vector3(2.7, 2.0, 1.9), "about": "Pots, a hanging basket, a stool and lanterns in one go"},
}


## Every part as [kind, spot, turn, what it starts with]. The first one has to fit, the others may
## be left out.
static func parts(kind: String, way: int) -> Array:
	way = posmod(way, WAYS)
	var side := -1.0 if way % 2 else 1.0
	var bend := 0.12 * (way % 3 - 1)
	match kind:
		"set_fishing":
			# The water is at +Z.
			return [
				["rod_holder", Vector3.ZERO, 0.0, {}],
				["cove_chair", Vector3(side * 0.12, 0, -0.95), PI + side * 0.2 + bend, {}],
				["pier_lamp", Vector3(side * 0.95, 0, 0.0), 0.0, {}],
				["crate_stack", Vector3(-side * 1.15, 0, -0.5), PI + bend * 3.0, {"look": way + 1}],
			]
		"set_harbour":
			return [
				["crate_stack", Vector3(side * 0.84, 0, 0.5), PI + bend, {"look": way}],
				["crate_stack", Vector3(-side * 0.92, 0, 0.4), PI - 0.3 * side, {"look": way + 3}],
				["net_rack", Vector3(side * 0.1, 0, -0.62), PI + bend, {"look": way % 2}],
				["deck_lanterns", Vector3(-side * 1.5, 0, -0.62), side * 0.3, {}],
			]
		"set_shade":
			return [
				[DeckData.FAMILIES.umbrella_shell[way % 3], Vector3(0, 0, 0.42), 0.0, {}],
				["deck_rug", Vector3.ZERO, 0.0, {"w": 2.5, "d": 2.0, "look": [0, 1, 4, 2, 5, 0][way]}],
				["cove_chair", Vector3(-1.08, 0, -0.12), -PI * 0.5 - 0.35 + bend, {}],
				["cove_chair", Vector3(1.08, 0, -0.12), PI * 0.5 + 0.35 + bend, {}],
				["cove_table", Vector3(0.0, 0, -0.42), bend, {}],
				["deck_lanterns", Vector3(side * 1.22, 0, 1.05), 0.4 * side, {}],
			]
		"set_lazy":
			return [
				["deck_bed", Vector3(side * 0.45, 0, -0.1), bend * 0.4, {}],
				["deck_rug", Vector3(0.0, 0, -0.1), 0.0, {"w": 2.5, "d": 2.5, "look": [3, 0, 2, 3, 4, 1][way]}],
				["sun_sail", Vector3.ZERO, 0.0, {}],
				["floor_cushions", Vector3(-side * 1.2, 0, 0.62), side * 1.3, {}],
				["deck_lanterns", Vector3(-side * 1.12, 0, -0.62), side * 0.3, {}],
				["surfboard", Vector3(-side * 1.1, 0, 1.75), PI, {"look": way}],
			]
		"set_green":
			return [
				["pot_group", Vector3(-side * 0.74, 0, 0.46), PI + bend, {"look": way}],
				["pot_group", Vector3(side * 0.62, 0, 0.5), PI - bend, {"look": way + 2}],
				["hanging_pot", Vector3(side * 0.06, 0, -0.45), PI * 0.5 * side, {"look": way}],
				["cove_stool", Vector3(side * 0.9, 0, -0.45), 0.0, {}],
				["deck_lanterns", Vector3(-side * 0.9, 0, -0.52), side * 0.25, {}],
			]
	return []


static func all_of(kind: String) -> int:
	return (1 << parts(kind, 0).size()) - 1


## Where a part stands when the set stands here. Rugs stay square to the boards.
static func placed(part: Array, at: Vector3, yaw: float) -> Array:
	var pos: Vector3 = at + part[1].rotated(Vector3.UP, yaw)
	if part[0] == "deck_rug":
		var data: Dictionary = part[3].duplicate()
		if absf(sin(yaw)) > 0.7:
			data["w"] = part[3].d
			data["d"] = part[3].w
		return [part[0], pos, 0.0, data]
	return [part[0], pos, fposmod(part[2] + yaw, TAU), part[3]]


static func cost_of_part(part: Array) -> Dictionary:
	return DeckData.rug_cost(Vector2(part[3].w, part[3].d)) if part[0] == "deck_rug" else DeckData.PIECES[part[0]].cost.duplicate()


## `chosen` has a bit for each part that goes down.
static func cost(kind: String, way: int, chosen: int) -> Dictionary:
	var sum := {}
	var list := parts(kind, way)
	for i in list.size():
		if chosen >> i & 1:
			var one := cost_of_part(list[i])
			for item: String in one:
				sum[item] = sum.get(item, 0) + one[item]
	return sum


## Those parts in one shape, for the ghost and the picture in the menu.
static func shape(k: MeshKit, kind: String, way: int, chosen: int) -> void:
	var list := parts(kind, way)
	for i in list.size():
		var part: Array = list[i]
		if not chosen >> i & 1:
			continue
		var look: int = DeckData.look_of(part[0], 0, part[3])
		var from := DeckModels.mesh(part[0], look).surface_get_arrays(0)
		var pose := Transform3D(Basis(Vector3.UP, part[2]), part[1])
		if part[0] == "deck_rug":
			pose = Transform3D(Basis.from_scale(Vector3(part[3].w / 2.0, 1, part[3].d / 1.4)), part[1])
		k.verts.append_array(pose * (from[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		k.norms.append_array(Transform3D(Basis(Vector3.UP, part[2]), Vector3.ZERO) * (from[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		k.cols.append_array(from[Mesh.ARRAY_COLOR])
	k._moves.resize(k.verts.size() * 4)


static var _ghost: ArrayMesh
static var _ghost_of := []


static func ghost(kind: String, way: int, chosen: int) -> ArrayMesh:
	if _ghost_of != [kind, way, chosen]:
		_ghost_of = [kind, way, chosen]
		var k := MeshKit.new()
		k.parts = true
		shape(k, kind, way, chosen)
		_ghost = k.commit()
	return _ghost
