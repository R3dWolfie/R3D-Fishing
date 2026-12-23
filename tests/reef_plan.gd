extends RefCounted
## One huge home on the sea floor with tops above the water, as rows for Base.load_state.
## `design()` makes it from pods alone, `design(true)` puts domes in the halls, ladders in the
## towers and doors in the sides.

const X0 := -88
const Z0 := 32
const LOW := -7
var rows: Array = []
var pods := {}
var taken := {}
var next := 100

func grid(kind: String, c: Vector3i, dir := 0, slot := "") -> void:
	var key := "%s%s%d" % [slot if slot else kind, c, dir if slot == "edge" else 0]
	if taken.has(key): return
	taken[key] = true
	rows.append([next, kind, c + Vector3i(X0, 0, Z0), dir, Vector3.ZERO, 0.0, {}]); next += 1

func pod(x: int, l: int, z: int) -> void:
	pods[Vector3i(x, l, z)] = true

func disc(cx: int, l: int, cz: int, r: int, cut := 0) -> void:
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			if absi(x) + absi(z) <= r * 2 - cut: pod(cx + x, l, cz + z)

func line(a: Vector3i, b: Vector3i) -> void:
	var c := a
	pod(c.x, c.y, c.z)
	while c != b:
		if c.x != b.x: c.x += signi(b.x - c.x)
		elif c.z != b.z: c.z += signi(b.z - c.z)
		else: c.y += signi(b.y - c.y)
		pod(c.x, c.y, c.z)

func tower(x: int, z: int, from: int, fat := false) -> void:
	for l in range(from, 0):
		pod(x, l, z)
		if fat:
			for d in Pieces.DIRS: pod(x + d.x, l, z + d.z)

func thing(kind: String, x: float, l: int, z: float, yaw := 0.0, lift := 0.0, data := {}) -> void:
	var pos := Vector3((X0 + x) * 3.0, Pieces.level_y(l) + lift, (Z0 + z) * 3.0)
	rows.append([next, kind, Pieces.cell_of(pos + Vector3.UP * 0.2), 0, pos, yaw, data]); next += 1

func deck(cx: int, l: int, cz: int, r: int, cut := 1, rails := true) -> void:
	var here := {}
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			if absi(x) + absi(z) <= r * 2 - cut:
				here[Vector2i(cx + x, cz + z)] = true
				grid("floor", Vector3i(cx + x, l, cz + z), 0, "plane")
	if rails:
		for c: Vector2i in here:
			for d in 4:
				var n := c + Vector2i(Pieces.DIRS[d].x, Pieces.DIRS[d].z)
				if not here.has(n): grid("rail", Vector3i(c.x, l, c.y), d, "edge")

func house(cx: int, l: int, cz: int, r: int, floors: int, glass := true) -> void:
	for f in floors:
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				var c := Vector3i(cx + x, l + f, cz + z)
				grid("floor", c, 0, "plane")
				for d in 4:
					var n := Vector2i(x + Pieces.DIRS[d].x, z + Pieces.DIRS[d].z)
					if absi(n.x) > r or absi(n.y) > r:
						var k := "glass_wall" if glass or (x + z) % 2 == 0 else "round_window"
						if f == 0 and d == 1 and x == 0: k = "door"
						grid(k, c, d, "edge")
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			grid("skylight" if (x + z) % 2 == 0 and glass else "roof", Vector3i(cx + x, l + floors, cz + z), 0, "volume")

var rooms := false
var special := {}

## Rooms of other kinds take the place of the pods they cover.
func swap() -> void:
	for spot: Vector3i in [Vector3i(12, LOW, 0), Vector3i(-11, LOW, 0), Vector3i(0, LOW, 10), Vector3i(0, LOW, -10)]:
		# A dome in the middle of each side hall: its storey above goes, the ring round it stays.
		for x in range(-3, 4):
			for z in range(-3, 4):
				for l in range(LOW + 1, LOW + 3):
					if absi(x) < 3 and absi(z) < 3: pods.erase(spot + Vector3i(x, l - LOW, z))
				if absi(x) < 2 and absi(z) < 2: pods.erase(spot + Vector3i(x, 0, z))
		for l in range(LOW + 2, 0): pods.erase(Vector3i(spot.x, l, spot.z))
		special[spot] = "big_dome"
	# Towers beside the domes, up to the decks.
	for spot: Vector3i in [Vector3i(12, LOW, 0), Vector3i(-11, LOW, 0), Vector3i(0, LOW, 10), Vector3i(0, LOW, -10)]:
		var side := spot + Vector3i(-2, 0, 0) if spot.z == 0 and spot.x > 0 else spot + Vector3i(2, 0, 0)
		for l in range(LOW, 0): pods[Vector3i(side.x, l, side.z)] = true

func _emit() -> void:
	if rooms: swap()
	for c: Vector3i in pods:
		if not special.has(c):
			grid("pod", c, 0, "volume")
			if rooms and pods.has(c + Vector3i.DOWN) and Pieces.DIRS.all(func(d: Vector3i) -> bool: return not pods.has(c + d)):
				rows[-1][6] = {"ladder": 1}
	for c: Vector3i in special: grid(special[c], c, 0, "volume")
	# Ways out through the side, all round.
	if rooms:
		for e: Array in [[Vector3i(0, LOW, 4), 1, "sea_door"], [Vector3i(0, LOW, -4), 3, ""], [Vector3i(4, LOW, 2), 0, "splash_chute"], [Vector3i(-4, LOW, 2), 2, "sea_door"], [Vector3i(4, LOW, -2), 0, "bubble_window"], [Vector3i(2, LOW, 4), 1, "bubble_window"], [Vector3i(15, LOW, 0), 0, "splash_chute"], [Vector3i(12, LOW, 3), 1, "sea_door"], [Vector3i(-14, LOW, 0), 2, "sea_door"], [Vector3i(-11, LOW, 3), 1, "bubble_window"], [Vector3i(0, LOW, 13), 1, "splash_chute"], [Vector3i(3, LOW, 10), 0, "bubble_window"], [Vector3i(0, LOW, -13), 3, "sea_door"]]:
			if e[2] and Pieces.LIST.has(e[2]): grid(e[2], e[0], e[1], "edge")

func design(new_rooms := false) -> Array:
	rooms = new_rooms
	seed(4)
	_design()
	if rooms:
		# Furniture whose storey made way for a dome goes with it.
		var dry := {}
		for row: Array in rows:
			if ReefHome.is_room(row[1]):
				for c in ReefRooms.cells(row[1], row[2]):
					if c.y == row[2].y: dry[c] = true
		rows = rows.filter(func(row: Array) -> bool:
			return Pieces.LIST[row[1]].slot != "free" or row[4].y > -1.0 or dry.has(Pieces.cell_of(row[4] + Vector3.UP * 0.2)))
	return rows

func _design() -> void:
	# The heart: a wide hall, a second storey, a gallery.
	disc(0, LOW, 0, 4, 2); disc(0, LOW + 1, 0, 3, 1); disc(0, LOW + 2, 0, 2, 1)
	tower(0, 0, LOW + 3, true)
	# Four arms to four more halls.
	line(Vector3i(5, LOW, 0), Vector3i(9, LOW, 0)); disc(12, LOW, 0, 3, 2); disc(12, LOW + 1, 0, 2, 1); tower(12, 0, LOW + 2)
	line(Vector3i(-5, LOW, 0), Vector3i(-8, LOW, 0)); disc(-11, LOW, 0, 3, 2); disc(-11, LOW + 1, 0, 1, 0); tower(-11, 0, LOW + 2)
	line(Vector3i(0, LOW, 5), Vector3i(0, LOW, 7)); disc(0, LOW, 10, 3, 2); disc(0, LOW + 1, 10, 2, 1); tower(0, 10, LOW + 2)
	line(Vector3i(0, LOW, -5), Vector3i(0, LOW, -7)); disc(0, LOW, -10, 3, 2); disc(0, LOW + 1, -10, 2, 1); disc(0, LOW + 2, -10, 1, 0); tower(0, -10, LOW + 3)
	# Walks higher up, from tower to tower.
	line(Vector3i(0, -4, -10), Vector3i(12, -4, -10)); line(Vector3i(12, -4, -10), Vector3i(12, -4, 0))
	line(Vector3i(-11, -3, 0), Vector3i(-11, -3, 10)); line(Vector3i(-11, -3, 10), Vector3i(0, -3, 10))
	line(Vector3i(0, -2, 0), Vector3i(12, -2, 0))
	disc(12, -4, -10, 1, 0); tower(12, -10, -4); disc(-11, -3, 10, 1, 0); tower(-11, 10, -3)
	line(Vector3i(12, -4, -10), Vector3i(12, LOW, -10)); line(Vector3i(-11, -3, 10), Vector3i(-11, LOW, 10)); disc(-11, LOW, 10, 1, 1); disc(12, LOW, -10, 1, 1)
	_emit()
	# What stands out of the water.
	deck(0, 0, 0, 5, 3); house(0, 0, 0, 2, 2); house(0, 2, 0, 1, 1)
	deck(12, 0, 0, 3, 2); house(12, 0, 0, 1, 2)
	deck(-11, 0, 0, 3, 2); house(-11, 0, 0, 1, 1)
	deck(0, 0, 10, 3, 2); house(0, 0, 10, 1, 1, false)
	deck(0, 0, -10, 3, 2); house(0, 0, -10, 1, 3)
	deck(12, 0, -10, 2, 1); deck(-11, 0, 10, 2, 1)
	for i in range(6, 9): grid("floor", Vector3i(i, 0, 0), 0, "plane"); grid("floor", Vector3i(-i, 0, 0), 0, "plane"); grid("floor", Vector3i(0, 0, i), 0, "plane"); grid("floor", Vector3i(0, 0, -i), 0, "plane")
	# Lights and life. Under water first.
	for l: Array in [[-2.6, LOW, 2.6], [2.6, LOW, -2.6], [2.6, LOW, 2.6], [-2.6, LOW, -2.6], [0, LOW + 1, 2.4], [0, LOW + 1, -2.4], [1.2, LOW + 2, 1.2], [12, LOW, 2], [12, LOW, -2], [13.3, LOW + 1, 0], [-11, LOW, 2], [-11, LOW, -2], [-11, LOW + 1, 0.8], [0, LOW, 12], [0, LOW, 8.2], [0.8, LOW + 1, 11], [0, LOW, -12], [0, LOW, -8.2], [0.8, LOW + 1, -11], [12.6, -4, -10.6], [-11.6, -3, 10.6], [6.4, LOW, 0.2], [-6.4, LOW, 0.2], [6.0, -4, -10.2], [-5.0, -3, 10.2], [6.0, -2, 0.2], [0.3, -3, 0.9], [0.3, -1, -0.9], [12.3, -5, 0.3], [-10.7, -4, 0.3], [0.3, -4, 10.3], [0.3, -4, -9.7]]:
		thing("crystal_lamp", l[0], l[1], l[2], randf() * TAU)
	for a: Array in [[3.3, LOW, 0.9, PI / 2], [-3.3, LOW, -0.9, PI / 2], [0.9, LOW, 3.3, 0.0], [10.2, LOW, 1.0, PI / 2], [-12.8, LOW, -1.0, PI / 2], [1.6, LOW, 11.6, 0.0]]:
		thing("aquarium", a[0], a[1], a[2], a[3])
	for a: Array in [["sofa", 0.0, LOW, 1.4, 0.0], ["rug", 0.0, LOW, 0.6, 0.0], ["table", 0.0, LOW, 0.4, 0.0], ["bookshelf", -1.4, LOW, -3.2, 0.0], ["kitchen", 1.6, LOW, -3.1, 0.0], ["bed", 11.2, LOW + 1, 0.8, 0.0], ["bed", 12.8, LOW + 1, 0.8, 0.0], ["rug", 12.0, LOW + 1, -0.6, 0.0], ["sawbench", -11.0, LOW, 1.2, 0.0], ["workbench", -12.0, LOW, 1.8, 0.0], ["cnc", -10.0, LOW, -1.8, 0.0], ["sofa", 0.0, LOW + 1, 10.9, PI], ["tall_clock", -0.9, LOW, 9.0, 0.0], ["rocking_chair", 0.6, LOW + 2, 0.4, 0.6], ["planter", 0.0, LOW, -10.8, 0.0], ["planter", 0.9, LOW, -10.8, 0.0], ["planter", 0.0, LOW, -9.4, 0.0], ["planter", 0.9, LOW, -9.4, 0.0]]:
		if Pieces.LIST.has(a[0]): thing(a[0], a[1], a[2], a[3], a[4])
	_dress()
	# On top.
	for a: Array in [[4.2, 0, 2.2], [4.2, 0, -2.2], [-4.2, 0, 2.2], [-4.2, 0, -2.2], [13.8, 0, 1.6], [13.8, 0, -1.6], [-12.8, 0, 1.6]]:
		thing("sunflower_panel", a[0], a[1], a[2], 0.4)
	for a: Array in [["sail_wheel", -2.0, 0, 4.3, 0.0], ["sail_wheel", 12.0, 0, -9.0, 0.3], ["string_lights", 2.2, 0, 4.2, 0.0], ["string_lights", -10.0, 0, 2.3, 0.0], ["parasol", 1.6, 0, 11.7, 0.0], ["deck_chair", 1.1, 0, 12.2, PI], ["deck_chair", 2.0, 0, 12.2, PI], ["hot_tub", -11.6, 0, 9.0, 0.0], ["planter", -1.4, 0, -11.8, 0.0], ["planter", 1.4, 0, -11.8, 0.0], ["planter", 1.9, 0, 8.4, PI / 2], ["campfire", 3.2, 0, 3.4, 0.0], ["petal_lamp", 3.4, 0, -3.3, 0.0], ["petal_lamp", -3.4, 0, -3.3, 0.0], ["petal_lamp", -3.4, 0, 3.4, 0.0], ["garden_light", 10.0, 0, 1.8, 0.0], ["garden_light", -1.9, 0, 11.6, 0.0], ["spark_bank", 3.0, 0, 0.0, 0.0]]:
		thing(a[0], a[1], a[2], a[3], a[4])
	for a: Array in [[0.0, 0, 0.0], [0.0, 1, 0.0], [0.4, 2, 0.4], [12, 0, 0], [12, 1, 0], [-11, 0, 0], [0, 0, 10], [0, 0, -10], [0, 1, -10], [0, 2, -10]]:
		thing("crystal_lamp", a[0], a[1], a[2])

func set_(list: Array, dx := 0.0, l := 0, dz := 0.0, turn := 0.0) -> void:
	for t: Array in list:
		var v := Vector2(t[1], t[2]).rotated(-turn)
		if Pieces.LIST.has(t[0]): thing(t[0], dx + v.x, l, dz + v.y, float(t[3]) + turn if t.size() > 3 else turn)
		else: print("MISSING ", t[0])

func pier(from: Vector2i, way: Vector2i, n: int) -> void:
	var side := Vector2i(way.y, way.x)
	for i in n:
		var c := from + way * i
		grid("floor", Vector3i(c.x, 0, c.y), 0, "plane")
		if i % 2 == 1:
			for d in 4:
				if Vector2i(Pieces.DIRS[d].x, Pieces.DIRS[d].z).abs() == side.abs(): grid("rail", Vector3i(c.x, 0, c.y), d, "edge")
	var e := from + way * n
	for k in range(-1, 2):
		grid("floor", Vector3i(e.x + side.x * k, 0, e.y + side.y * k), 0, "plane")
	var turn := atan2(-float(way.x), -float(way.y))
	set_([["bench", 0.0, 0.0, 0.0], ["barrel", -1.25, 0.25], ["barrel", -0.95, 0.3], ["stool", 0.55, -0.3], ["stool", 0.95, -0.3], ["parasol", 1.2, 0.05], ["garden_light", -1.3, -0.35], ["chest", -0.8, 0.0, 0.3], ["pot", 1.35, 0.35], ["petal_lamp", 0.4, 0.38]], e.x, 0, e.y, turn)
	for i in range(1, n, 2): set_([["garden_light", 0.36, 0.0], ["pot", -0.36, 0.3]], from.x + way.x * i, 0, from.y + way.y * i, turn)

func _dress() -> void:
	# Fishing piers, out into open water.
	pier(Vector2i(4, 5), Vector2i(0, 1), 5); pier(Vector2i(-4, -5), Vector2i(0, -1), 5); pier(Vector2i(15, 1), Vector2i(1, 0), 5); pier(Vector2i(2, 13), Vector2i(0, 1), 4); pier(Vector2i(-14, -1), Vector2i(-1, 0), 4)
	var tea := [["rug", 0.0, 0.0], ["table", 0.0, 0.0], ["chair", 0.0, -0.36, PI], ["chair", 0.0, 0.36, 0.0], ["stool", 0.42, 0.0], ["stool", -0.42, 0.0], ["parasol", 0.36, 0.36], ["vase", -0.42, 0.42]]
	var sun := [["deck_chair", -0.25, 0.0, 0.2], ["deck_chair", 0.25, 0.0, -0.2], ["parasol", 0.0, -0.25], ["rug", 0.0, 0.1], ["pot", 0.55, -0.3], ["tide_stool", 0.0, 0.3]]
	var fire := [["campfire", 0.0, 0.0], ["bench", 0.0, 0.62, 0.0], ["bench", -0.62, 0.0, PI / 2], ["stool", 0.5, 0.3], ["stool", 0.52, -0.1], ["tree_palm", 0.7, 0.75], ["rug", 0.0, 0.38]]
	var lazy := [["hammock", 0.0, 0.0], ["pot", 0.6, 0.2], ["bird_house", -0.55, 0.35], ["garden_light", 0.5, -0.3]]
	var swing := [["porch_swing", 0.0, 0.0], ["pot", 0.58, 0.2], ["pot", -0.58, 0.2], ["rug", 0.0, 0.35]]
	# The great deck, corner by corner.
	set_(tea, 3.5, 0, 1.0); set_(tea, -3.4, 0, -1.1, 0.5); set_(sun, 1.2, 0, 3.6, PI); set_(sun, -1.3, 0, -3.6); set_(fire, 3.3, 0, 3.3); set_(lazy, -3.4, 0, 1.3, PI / 2); set_(swing, 0.4, 0, -4.4, PI); set_(swing, -0.6, 0, 4.5)
	set_([["bunting", -1.0, 2.8], ["bunting", 0.0, 2.8], ["bunting", 1.0, 2.8], ["bunting", 2.8, 0.6, PI / 2], ["bunting", 2.8, -0.6, PI / 2], ["flower_bed", -2.9, -2.4, 0.8], ["flower_bed", 2.9, -2.4, -0.8], ["rose_trellis", -2.75, 0.4, PI / 2], ["frog_pond", -2.9, 3.2], ["bee_hive", -4.5, -1.6], ["wind_chime", 0.9, 2.72], ["sign", 0.0, 5.0, PI], ["farm_stand", 4.6, -0.6, -PI / 2], ["barrel", 2.6, 1.7], ["barrel", 2.7, 2.0], ["start_bell", -4.6, 0.2, PI / 2], ["tree_palm", 4.7, 1.9], ["tree_palm", -4.7, 1.9], ["tree_lemon", 2.0, -4.6], ["tree_cherry", -2.2, -4.6]])
	# The smaller ones.
	set_(tea, 14.0, 0, 0.0); set_(sun, 12.0, 0, 2.2, PI); set_(swing, 12.0, 0, -2.3, PI); set_(tea, -13.0, 0, 0.0, 0.3); set_(lazy, -11.0, 0, -2.1); set_(sun, -9.6, 0, -1.9); set_(tea, 0.0, 0, 12.2, 0.2); set_(lazy, -2.0, 0, 10.0, PI / 2); set_(fire, 1.9, 0, 11.0); set_(sun, 2.0, 0, -10.0, PI / 2); set_(tea, -2.0, 0, -10.0); set_(swing, 0.0, 0, -12.1, PI)
	set_([["bunting", 11.4, 1.65], ["bunting", 12.5, 1.65], ["bunting", -0.5, 8.4], ["bunting", 0.6, 8.4], ["bunting", -11.0, 1.6], ["bunting", 0.0, -8.4], ["wind_chime", 13.0, 1.8], ["bird_house", 10.2, -1.2], ["flower_bed", -11.6, 2.3], ["flower_bed", 0.0, 13.0]])
	set_([["hot_tub", 0.0, 0.0], ["deck_chair", 0.9, 0.3, 0.4], ["parasol", 0.95, -0.4], ["rug", 0.0, 0.75], ["pot", -0.8, 0.6], ["pot", -0.8, -0.5], ["petal_lamp", 0.5, -0.8], ["bunting", 0.0, -1.2]], 12.0, 0, -10.0)
	set_([["duck_house", -0.6, -0.5, 0.4], ["planter", 0.7, 0.8], ["planter", -0.4, 0.9], ["barrel", 1.2, 0.0], ["compost_bin", 1.2, -0.5], ["scarecrow", 0.3, 0.4], ["bee_hive", 1.0, -1.1], ["stool", 0.0, -0.1]], -11.0, 0, 10.0)
	# Inside the glass houses.
	set_([["dinner_table", 0.0, 0.6], ["chair", 0.0, 0.1, PI], ["chair", 0.0, 1.1, 0.0], ["chair", 0.5, 0.6, PI / 2], ["chair", -0.5, 0.6, -PI / 2], ["rug", 0.0, 0.6], ["kitchen", -1.6, -1.9], ["stove", -0.8, -1.9], ["oven", 0.1, -1.9], ["sofa", 1.6, -0.6, PI / 2], ["cushion_table", 1.6, 1.3], ["rug", 1.5, -0.6, PI / 2], ["bookshelf", 1.0, -2.2], ["fireplace", 1.9, -1.8, -0.7], ["wall_plant", -2.3, 0.0, PI / 2], ["pot", -2.1, 2.1], ["pot", 2.1, 2.1], ["tall_clock", -2.2, -0.8, PI / 2], ["aquarium", -1.7, 1.2, PI / 2], ["paper_lamp", 0.0, -0.8]])
	set_([["bed", -1.5, -1.6], ["bed", -0.9, -1.6], ["rug", -1.2, -0.7], ["window_seat", 1.5, 2.1], ["book_ledge", 0.4, -2.2], ["rocking_chair", 1.6, -1.2, 0.7], ["room_screen", 0.2, -1.0, PI / 2], ["sofa", 0.0, 1.6], ["cushion_table", 0.0, 0.8], ["rug", 0.0, 1.1], ["keepsake_shelf", -2.1, 0.8, PI / 2], ["pot", 2.0, 0.0], ["music_box", -2.0, 1.9]], 0.0, 1)
	for h: Array in [[12, 0], [-11, 0], [0, 10], [0, -10]]:
		set_([["sofa", 0.0, -1.0], ["rug", 0.0, -0.45], ["cushion_table", 0.0, -0.35], ["bookshelf", -1.1, -1.15], ["pot", 1.15, -1.1], ["bed", 1.0, 0.5], ["aquarium", -1.05, 0.5, PI / 2], ["paper_lamp", 0.3, 0.6]], h[0], 0, h[1])
	# And down in the halls: carpets, corners to sit in, green things.
	var nook := [["rug", 0.0, 0.0], ["sofa", 0.0, -0.4], ["cushion_table", 0.0, 0.18], ["pot", 0.55, -0.4], ["paper_lamp", -0.5, -0.4], ["stool", 0.5, 0.3], ["bookshelf", -0.55, 0.1, PI / 2]]
	for n: Array in [[2.0, LOW, 1.2, 0.4], [-2.0, LOW, 1.2, -0.6], [-2.2, LOW, -1.6, 2.4], [2.2, LOW + 1, 0.4, -PI / 2], [-2.2, LOW + 1, 0.2, PI / 2], [0.2, LOW + 2, -1.1, PI], [12.0, LOW, 0.6, 0.0], [13.4, LOW, -0.8, -1.2], [0.0, LOW, 10.4, 0.0], [-1.6, LOW, 9.4, 1.0], [0.4, LOW + 1, 9.4, PI], [-10.2, LOW, 0.8, 0.3], [12.2, -4, -9.6, 0.0], [-10.8, -3, 10.4, 0.0]]:
		set_(nook, n[0], n[1], n[2], n[3])
	for i in range(5, 9): set_([["rug", i, 0.0, 0.0], ["rug", -i, 0.0, 0.0], ["rug", 0.0, i, PI / 2], ["rug", 0.0, -i, PI / 2]], 0.0, LOW)
	for t: Array in [[-0.9, LOW, 0.0], [0.9, LOW, 0.0], [1.2, LOW, 2.8], [-1.2, LOW, 2.8], [3.6, LOW, -0.6], [-3.6, LOW, 0.7], [10.4, LOW, -1.0], [-9.6, LOW, -0.7], [1.0, LOW, 11.9], [-1.3, LOW, 11.6], [1.3, LOW, -11.4], [-1.3, LOW, -11.4], [1.4, LOW + 1, -1.4], [-1.4, LOW + 1, 1.6]]:
		thing("pot", t[0], t[1], t[2])
