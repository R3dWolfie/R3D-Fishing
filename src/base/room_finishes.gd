class_name RoomFinishes
## Saved finish numbers are stable. Zero leaves a surface bare.

const FIELDS := ["room_finishes"]
const ROLL := {"paper_roll": 1}
const ITEMS := {"paper_roll": {"name": "Paper roll", "about": "Covers one face with a paper roller"}}
const TOOLS := {"paper_roller": {"name": "Paper roller"}}
const RECIPES := [
	{"at": "workbench", "gives": "paper_roller", "cost": {"plank": 1, "fibre": 2}},
	{"at": "workbench", "gives": "paper_roll", "count": 6, "cost": {"fibre": 2, "daisy": 1}},
	{"at": "sewing", "gives": "paper_roll", "count": 9, "cost": {"fibre": 2, "daisy": 1}, "seconds": 5.0},
]
const WALLS := ["wall", "window", "round_window", "door", "glass_wall", "half_wall"]
const DECKS := ["floor", "glass_floor", "hatch", "ramp", "stairs", "pod", "dug", "big_dome"]
const ROOFS := ["roof", "skylight"]
const WALL_NAMES := ["Ticking", "Daisy sprigs", "Little waves", "Polka dots", "Kelp", "Scallop shells",
	"Night stars", "Clouds", "Gingham", "Wood panels", "Soft bricks", "Swimming fish", "Toadstools",
	"Honeycomb", "Glazed tiles", "Island mural"]
const FLOOR_NAMES := ["Checker", "Herringbone", "Hex tiles", "Planks", "Pebbles", "Tatami",
	"Compass mosaic", "Bordered carpet", "Moss", "Terrazzo", "Daisy rug", "Scallop tiles",
	"Ship deck", "Basket weave", "Sea stones"]           # the last three are for outdoors
const COLORS := [
	Color("f6e2b4"), Color("bc734d"), Color("a6444f"), Color("eea28c"),
	Color("e8b957"), Color("8fa768"), Color("427868"), Color("79b7ac"),
	Color("b3d1db"), Color("4e789d"), Color("624f80"), Color("b59bb9"),
	Color("fff1de"), Color("6b4640"), Color("557076"), Color("ca9472"),
]
const COLOR_NAMES := ["Oat", "Clay", "Berry", "Peach", "Honey", "Fern", "Pine", "Sea glass",
	"Mist", "Blue", "Plum", "Lilac", "Cream", "Bark", "Slate", "Sand"]
const PALETTES := [
	Vector3i(0, 6, 5), Vector3i(0, 2, 5), Vector3i(9, 8, 7), Vector3i(3, 12, 2),
	Vector3i(6, 5, 7), Vector3i(3, 0, 15), Vector3i(10, 4, 11), Vector3i(8, 12, 9),
	Vector3i(12, 3, 2), Vector3i(15, 1, 13), Vector3i(3, 1, 0), Vector3i(9, 4, 8),
	Vector3i(5, 2, 12), Vector3i(4, 0, 1), Vector3i(8, 7, 12), Vector3i(8, 6, 3),
	Vector3i(0, 6, 7), Vector3i(15, 1, 13), Vector3i(12, 7, 6), Vector3i(15, 1, 13),
	Vector3i(13, 15, 0), Vector3i(5, 0, 6), Vector3i(9, 8, 4), Vector3i(10, 11, 4),
	Vector3i(6, 5, 4), Vector3i(12, 3, 7), Vector3i(2, 0, 4), Vector3i(9, 7, 8),
	Vector3i(0, 15, 13), Vector3i(0, 4, 15), Vector3i(8, 14, 5),
]
const CARPET := 23
const FREE := ["bed", "chair", "bench", "rocking_chair", "table", "stool", "rug", "bookshelf",
	"chest", "parts_shelf", "lamp", "pot", "vase", "moon_lamp", "candle", "tugboat"]
const UNROLL := 0.38


static func pack(pattern: int, colors: Vector3i) -> int:
	return 1 + pattern + 32 * (colors.x + 16 * colors.y + 256 * colors.z)


static func pattern(finish: int) -> int:
	return (finish - 1) & 31


static func colors(finish: int) -> Vector3i:
	var packed := (finish - 1) >> 5
	return Vector3i(packed & 15, (packed >> 4) & 15, (packed >> 8) & 15)


static func valid(finish: int, floor_pattern: bool) -> bool:
	if finish < 1 or finish > 32 * 4096:
		return false
	var index := pattern(finish)
	return index >= 16 and index < 31 if floor_pattern else index < 16


static func key(side: int) -> String:
	return "paper%d" % side


static func on_face(p: Base.Piece, side: int) -> Vector2i:
	var value: Variant = p.data.get(key(side))
	return value if value is Vector2i and value.x > 0 else Vector2i.ZERO


static func supported(p: Base.Piece, side: int) -> bool:
	if side not in [0, 1]:
		return false
	if p.kind == "big_dome":
		return side == 0
	if p.kind == "pod" or p.kind == "dug":
		var mask: int = p.parts.get("room_shell", 0)
		return not (mask & (32 if side == 0 else 16))
	return p.kind in WALLS and not p.parts.has("round") or p.kind in DECKS or (p.kind in ROOFS and side == 1)


static func floor_face(p: Base.Piece, side: int) -> bool:
	return p.kind in DECKS and side == 0


static func face(p: Base.Piece, hit: Dictionary, eye: Vector3) -> int:
	var local := p.node.to_local(eye)
	if p.kind in WALLS:
		return int(local.z > 0.0)
	if p.kind in ROOFS:
		return 1 if hit.normal.y < -0.15 else -1
	if p.kind == "big_dome":
		return 0 if hit.normal.y > 0.6 and p.node.to_local(hit.position).y < 0.16 else -1
	if p.kind in ["pod", "dug"]:
		var y: float = p.node.to_local(hit.position).y
		if hit.normal.y > 0.6 and y < 0.16:
			return 0
		return 1 if hit.normal.y < -0.6 and y > 2.29 else -1
	if p.kind in DECKS:
		if p.kind in ["ramp", "stairs"]:
			var r := Pieces.dir_basis(p.dir).inverse() * p.node.to_local(eye)
			var height := (Pieces.STAIR_RUN - 1.5 - r.z) / Pieces.STAIR_RUN * Pieces.LEVEL
			return int(r.y < height - 0.075)
		if absf(hit.normal.y) > 0.45:
			return int(hit.normal.y < 0.0)
	return -1


static func has_trim(kind: String) -> bool:
	return kind in ["door", "gate"] or kind in DeckData.CLOTH or ReefHome.is_room(kind) or kind in FREE or kind in RoomFurniture.PIECES 		or (kind in Homely.NEW and Pieces.LIST[kind].slot == "free")


static func stamp() -> int:
	return roundi(Clock.now * 1000.0)


static func shader_data(finish: int, started: int, edges: int) -> Vector4:
	var palette := (finish - 1) >> 5
	var age := Clock.now - started * 0.001
	var time := started * 0.001 if started >= 0 and age < UNROLL else -1.0
	return Vector4(pattern(finish) + 1 + (edges & 31) * 32, (palette & 63) + (edges >> 5) * 64, palette >> 6, time)
