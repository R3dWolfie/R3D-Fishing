class_name SeaBed
## What waves need to know about the ground: a coarse map of how deep the water is, and from that
## how fast a long wave runs there. Slow where it's shallow, not at all where there's land.
## And how much of the open sea's rolling gets to a spot: nothing round home, at beaches, and
## where somebody has built just above the water. There it stays as it always was.

const SIDE := 128
const CELL := 8.0
const HALF := SIDE * CELL * 0.5
const FAST := 34.0                   # metres a second over the deep
const SLOWEST := 0.24                # and this share of it where one can stand

static var deep := PackedFloat32Array()            # metres of water, less than 0 on land
static var speed := PackedFloat32Array()           # 0 on land
static var pace_map: ImageTexture                  # speed as a share of FAST, for the shader
static var quiet := PackedFloat32Array()           # 0 to 1: how much of the rolling sea there is
static var quiet_map: ImageTexture
static var ground: WeakRef           # the Terrain
const HOME := Vector2(0, -5)
const STILL := 96.0                  # metres from the middle of home, that's 60 from its beach: no rolling at all
const OPEN := 210.0                  # and from here on all of it
const BUILT := 26.0                  # and so far round something that was built at the water
static var _open := PackedFloat32Array()           # the same without what was built
static var _target := PackedFloat32Array()
static var _built := {}
static var _pieces := -1
static var _look := 0.0
static var _moving := false
static var _checked := 0.0
static var _stamp := 0


## Reads the ground again if it's another one than last time.
static func read() -> void:
	var terrain: Terrain = ground.get_ref() if ground != null else null
	if terrain == null:
		return
	var stamp := hash(terrain._grid)
	if _stamp == stamp and not deep.is_empty():
		return
	_stamp = stamp
	_open.clear()
	deep.resize(SIDE * SIDE)
	speed.resize(SIDE * SIDE)
	for j in SIDE:
		for i in SIDE:
			var x := (i + 0.5) * CELL - HALF
			var z := (j + 0.5) * CELL - HALF
			var sum := 0.0
			for q in 4:
				sum -= terrain.height(x + (q % 2 * 2 - 1) * 2.0, z + (q / 2 * 2 - 1) * 2.0)
			var d := sum * 0.25
			deep[j * SIDE + i] = d
			speed[j * SIDE + i] = FAST * clampf(sqrt(maxf(d, 0.0) / 34.0), SLOWEST, 1.0) if d > 0.15 else 0.0


	if DisplayServer.get_name() != "headless":
		var shares := PackedByteArray()
		for v in speed:
			shares.append(roundi(maxf(v / FAST, SLOWEST) * 255.0))
		pace_map = ImageTexture.create_from_image(Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_R8, shares))


## How fast a long wave runs there, the same as the shader reads it from the map.
static func pace(x: float, z: float) -> float:
	var u := clampf((x + HALF) / CELL - 0.5, 0.0, SIDE - 1.001)
	var v := clampf((z + HALF) / CELL - 0.5, 0.0, SIDE - 1.001)
	var k := int(v) * SIDE + int(u)
	u -= int(u)
	v -= int(v)
	return maxf(lerpf(lerpf(maxf(speed[k], FAST * SLOWEST), maxf(speed[k + 1], FAST * SLOWEST), u), lerpf(maxf(speed[k + SIDE], FAST * SLOWEST), maxf(speed[k + SIDE + 1], FAST * SLOWEST), u), v), FAST * SLOWEST)


static func at(x: float, z: float) -> int:
	return clampi(int((z + HALF) / CELL), 0, SIDE - 1) * SIDE + clampi(int((x + HALF) / CELL), 0, SIDE - 1)


static func quiet_at(x: float, z: float) -> float:
	if quiet.is_empty():
		return 0.0
	var u := clampf((x + HALF) / CELL - 0.5, 0.0, SIDE - 1.001)
	var v := clampf((z + HALF) / CELL - 0.5, 0.0, SIDE - 1.001)
	var a := int(u)
	var k := int(v) * SIDE + a
	u -= a
	v -= int(v)
	return (quiet[k] * (1.0 - u) + quiet[k + 1] * u) * (1.0 - v) + (quiet[k + SIDE] * (1.0 - u) + quiet[k + SIDE + 1] * u) * v


## Looks now and then whether the ground or a building at the water has changed, and lets the sea
## get calm or lively there slowly.
static func settle(world: World, delta: float, at_once := false) -> void:
	_look -= delta
	if _look <= 0.0 or at_once:
		_look = 2.0
		_checked -= 2.0
		if _checked <= 0.0 or _open.is_empty() or at_once:
			_checked = 20.0
			read()
		if deep.is_empty():
			return
		var fresh := _open.is_empty()
		if fresh:
			_open_sea()
		var pieces: int = world.base.pieces.size() if world != null else 0
		if fresh or pieces != _pieces:
			_pieces = pieces
			_round_houses(world)
			_moving = true
			if quiet.is_empty() or at_once:
				quiet = _target.duplicate()
				_moving = false
				_paint()
	if _moving:
		_ease += delta
		if _ease < 0.25:
			return
		var by := _ease * 0.12
		_ease = 0.0
		_moving = false
		for k in SIDE * SIDE:
			if quiet[k] != _target[k]:
				quiet[k] = move_toward(quiet[k], _target[k], by)
				_moving = true
		_paint()


static var _ease := 0.0


static func _open_sea() -> void:
	_open.resize(SIDE * SIDE)
	for k in SIDE * SIDE:
		var at := Vector2((k % SIDE + 0.5) * CELL - HALF, (k / SIDE + 0.5) * CELL - HALF)
		var d := deep[k]
		# The neighbours count too: waves are gone before the beach begins.
		for n: int in [-1, 1, -SIDE, SIDE]:
			if k + n >= 0 and k + n < SIDE * SIDE:
				d = minf(d, deep[k + n] + 3.0)
		_open[k] = smoothstep(3.0, 26.0, d) * smoothstep(STILL, OPEN, at.distance_to(HOME))


## Floors, docks and rooms at the waterline: what stood dry stays dry.
static func _round_houses(world: World) -> void:
	_target = _open.duplicate()
	_built.clear()
	if world == null:
		return
	for p: Base.Piece in world.base.pieces.values():
		if p.pos.y > -4.0 and p.pos.y < 4.5:
			var cell := Vector2i(floori((p.pos.x + HALF) / CELL), floori((p.pos.z + HALF) / CELL))
			if not _built.has(cell):
				_built[cell] = true
	var far := ceili((BUILT + 34.0) / CELL)
	for cell: Vector2i in _built:
		if cell.x < 0 or cell.y < 0 or cell.x >= SIDE or cell.y >= SIDE:
			continue
		if _open[cell.y * SIDE + cell.x] <= 0.0 and Vector2((cell.x + 0.5) * CELL - HALF, (cell.y + 0.5) * CELL - HALF).distance_to(HOME) < STILL - 40.0:
			continue                     # it's quiet there anyway
		for j in range(maxi(cell.y - far, 0), mini(cell.y + far, SIDE - 1) + 1):
			for i in range(maxi(cell.x - far, 0), mini(cell.x + far, SIDE - 1) + 1):
				var k := j * SIDE + i
				var off := maxf(Vector2(i - cell.x, j - cell.y).length() - 0.75, 0.0) * CELL
				_target[k] = minf(_target[k], _open[k] * smoothstep(BUILT, BUILT + 32.0, off))


static func _paint() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var bytes := PackedByteArray()
	bytes.resize(SIDE * SIDE)
	for k in SIDE * SIDE:
		bytes[k] = roundi(quiet[k] * 255.0)
	var img := Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_R8, bytes)
	if quiet_map == null:
		quiet_map = ImageTexture.create_from_image(img)
	else:
		quiet_map.update(img)
	RenderingServer.global_shader_parameter_set("sea_quiet", quiet_map)
