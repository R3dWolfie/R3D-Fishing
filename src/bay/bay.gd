class_name Bay
extends Node3D
## The bay fills up. One number from 0 to 6 for the world, worked out on the host from what is
## already there (BayDeeds), that never goes down. It moves on while somebody is at the pier to see
## it: a boat rows in and stays, lanterns are hung, people come to sit. What it looks like is in
## BayView, who's there in BayFolk. Nothing here is solid, and what somebody has built goes first.

signal told(line: String)          # one short line at the side of the screen
signal changed

const PIER := Vector3(0, Scenery.DECK, -45)
const AREA := Rect2(-30, -80, 60, 75)
const NEAR := 75.0                 # metres from the pier: somebody is there to see it
const GAP := 40.0                  # seconds between two things that happen
const LOOK := 2.0
const HOURS := Vector2(0.03, 0.88) # nobody starts anything in the middle of the night
const ROWS := [-29.5, -35.5, -41.5, -47.5, -53.5, -59.5]      # the posts, from the shore out
## Lamp posts in the order they go up: step, row, side. The first one goes where the notice board
## isn't (side 0), and the old lamp already stands by the last post on the right.
const LAMPS := [[2, 0, 0], [2, 1, 1], [2, 1, -1], [3, 2, -1], [3, 2, 1], [4, 3, 1], [4, 3, -1], [4, 4, -1], [4, 4, 1], [4, 5, -1]]
const POST := Scenery.PIER_HALF - 0.1
const TOP := Scenery.DECK + 0.45
## The market boat's own place: on the right, near the shore. The boat is 4.4 m long.
const MARKET := {"land": Vector3(1.0, Scenery.DECK, -38.6), "dock": Vector3(2.36, Scenery.DECK - 1.02, -38.6)}
const GULLS := [1, 3, 4, 5, 6, 7, 8]
const NIGHT_BOATS := [0, 0, 0, 0, 3, 4, 5]
const LAMP_BOATS := 2              # more of them while the lighthouse burns
const TEA := {"meal_lemon_tea_2": 1}
## Places for the boat at the pier (where, which way it points, what it's tied to), for the boat on the sand (x, z, turn) and for the tea stall, best first. What somebody has
## built is never in them: then it's the next one.
const MOORINGS := [
	[Scenery.BOAT_AT, Scenery.BOAT_TURN, Scenery.MOORING],
	[Vector3(-4.0, -0.49, -46.2), Scenery.BOAT_TURN, Vector3(-1.4, 1.62, -47.5)],
	[Vector3(4.0, -0.49, -52.2), -Scenery.BOAT_TURN, Vector3(1.4, 1.62, -53.5)],
	[Vector3(4.0, -0.49, -46.2), -Scenery.BOAT_TURN, Vector3(1.4, 1.62, -47.5)],
]
const BEACH := [Vector3(-7.0, -30.5, PI + 0.42), Vector3(-13.0, -29.4, PI + 0.3), Vector3(8.6, -30.4, PI - 0.4)]
const STALLS := [Vector2(6.4, -22.6), Vector2(-6.4, -26.3), Vector2(9.8, -22.2), Vector2(-13.6, -24.4)]
const NOWHERE := -1
const DOCK_ROOM := 9.5             # a dock, the ship in it and its way out

var world: World
var step := 0
var earned := 0                    # host: further than `step` until somebody comes to see it
var fish := 0                      # host: landed here so far, by anybody with a rod
var hung := 0                      # lanterns that are up, out of those this step has
var boats := 0                     # boats that have come to stay
var strung := 0                    # the last step: how far down the pier the lights are up, in posts
var stall_up := false              # and whether the tea stall stands
var moor := 0                      # which of MOORINGS, of BEACH and of STALLS
var beach := 0
var stall := 0
var folk := BayFolk.new()
var view: BayView
var _left := 0.0
var _wait := 0.0                   # until the next thing may happen
var _cups := {}                    # host: who has had their tea, and on which day
var _rates := {}
var _built := -1                   # host: how things stood when we last looked for places
var _around := []                  # what is built near the pier, looked up once for every change
var _around_at := -1


func _ready() -> void:
	folk.bay = self
	folk.name = "Folk"
	add_child(folk)
	if not Net.dedicated:
		view = BayView.new()
		view.bay = self
		view.name = "View"
		add_child(view)


func reset() -> void:
	step = 0
	earned = 0
	fish = 0
	hung = 0
	boats = 0
	strung = 0
	stall_up = false
	moor = 0
	beach = 0
	stall = 0
	_built = -1
	_around_at = -1
	_left = 0.0
	_wait = 12.0
	_cups.clear()
	_rates.clear()
	folk.reset()
	changed.emit()


func save_state() -> Dictionary:
	return {"step": step, "earned": earned, "fish": fish, "cups": _cups}


## A world from before starts where it has got to, all at once and without a word.
func load_state(data: Variant) -> void:
	if data is Dictionary and data.has("step"):
		step = clampi(int(data.step), 0, BayDeeds.LAST)
		earned = clampi(int(data.get("earned", step)), step, BayDeeds.LAST)
		fish = maxi(0, int(data.get("fish", 0)))
		var cups: Variant = data.get("cups", {})
		_cups = cups if cups is Dictionary else {}
	else:
		_old_world.call_deferred()
	_settle()


func _old_world() -> void:
	if world.hosting and step == 0:
		earned = BayDeeds.step_for(BayDeeds.points(world))
		step = earned
		_places()
		_settle()
		publish()


## Everything this step has is there.
func _settle() -> void:
	hung = lamps_at(step)
	boats = boats_at(step)
	stall_up = step >= 5
	strung = ROWS.size() if step >= BayDeeds.LAST else 0
	changed.emit()


func send_to(peer: int) -> void:
	_state.rpc_id(peer, step, [hung, boats, strung, int(stall_up)], [moor, beach, stall])
	folk.send_to(peer)


@rpc("authority", "reliable", "call_local")
func _state(now: int, there: Array, spots: Array) -> void:
	step = now
	hung = there[0]
	boats = there[1]
	strung = there[2]
	stall_up = there[3] > 0
	moor = spots[0]
	beach = spots[1]
	stall = spots[2]
	changed.emit()


func publish() -> void:
	_state.rpc(step, [hung, boats, strung, int(stall_up)], [moor, beach, stall])


# ------------------------------------------------------------------ what a step has

static func lamps_at(n: int) -> int:
	return LAMPS.filter(func(row: Array) -> bool: return n >= int(row[0])).size()


static func boats_at(n: int) -> int:
	return int(n >= 1) + int(n >= 3)


## Lights out on the water after dark. While the lighthouse burns there are always some.
func night_boats() -> int:
	return int(NIGHT_BOATS[step]) + (LAMP_BOATS if ShopDay.burning(world) else 0)


func gulls() -> int:
	return GULLS[step]


## How long people stay up: until the last guests go home.
func evening_ends() -> float:
	return CafeData.lights_out(world) - 0.01


static func dark() -> bool:
	return Clock.sun() < 0.10


## The top of the post for the nth lantern, and which side it hangs out to.
func lamp_side(n: int) -> float:
	var side := int(LAMPS[n][2])
	if side != 0:
		return side
	var board := world.contest.board
	return -signf(board.position.x) if board != null and absf(board.position.z - ROWS[0]) < 2.0 else 1.0


func lamp_top(n: int) -> Vector3:
	return Vector3(lamp_side(n) * POST, TOP, ROWS[LAMPS[n][1]])


## Has somebody built where the lamp post would stand? Then it doesn't.
func lamp_fits(n: int) -> bool:
	var top := lamp_top(n)
	var c := NeighbourRoom.cell_at(Vector3(0, Scenery.DECK + 0.2, top.z))
	var side := Vector3i(int(signf(top.x)), 0, 0)
	for up: Vector3i in [c + Vector3i.UP, c + side + Vector3i.UP]:
		if world.base.slots.has(Base.key(up, 0)) or world.base.slots.has(Base.key(up, 1)):
			return false
	world.neighbours.rooms.index()
	var wall := world.neighbours.rooms.edge(c, Pieces.DIRS.find(side))
	if wall != null and Pieces.role(wall.kind) != "rail":
		return false
	return free_spot(top + Vector3(top.x * 0.1, 0.6, 0), 0.45, 2.0)


## Everything that's built on or near the pier. A big base elsewhere costs nothing.
func _near_pier() -> Array:
	if _around_at != world.neighbours._layout:
		_around_at = world.neighbours._layout
		_around = world.base.pieces.values().filter(func(p: Base.Piece) -> bool: return AREA.has_point(Vector2(p.at().x, p.at().z)))
	return _around


## Nothing anybody built within this much of a place. Flat things like rugs don't matter.
func free_spot(at: Vector3, reach: float, high := 2.2) -> bool:
	for p: Base.Piece in _near_pier():
		var info: Dictionary = Pieces.LIST.get(p.kind, {})
		var to := p.at() - at
		if absf(to.x) > reach + 3.0 or absf(to.z) > reach + 3.0 or to.y > high or to.y < -high or info.get("flat", false):
			continue
		var half := Vector2(1.5, 1.5)
		if info.get("slot", "") == "free":
			var size := Base.size_of(p.kind, p.data) * 0.5
			half = Vector2(maxf(size.x, size.z), maxf(size.x, size.z))
		elif info.get("slot", "") == "edge" or at.y > Scenery.DECK and to.y < -0.2:
			continue                       # walls are asked for by themselves, and a floor is only something to stand on
		if absf(to.x) < half.x + reach and absf(to.z) < half.y + reach:
			return false
	return true


## The market boat's own berth, from the third step on, or {} while something is in the way.
func market_berth() -> Dictionary:
	if step < 3:
		return {}
	for shift: float in [-1.0, 0.0, 1.0]:
		var c := NeighbourRoom.cell_at(Vector3(3.0, 0.8, MARKET.dock.z + shift * 2.0))
		if world.base.slots.has(Base.key(c, 0)) or world.base.slots.has(Base.key(c, 1)):
			return {}
	return {"kind": "pier", "dock": MARKET.dock, "land": MARKET.land, "out": Vector3.RIGHT}


## Guests leave that place alone in the morning, until the market boat has been.
func keeps_berth(dock: Vector3) -> bool:
	return step >= 3 and Clock.part() < StockData.NOON - 0.10 and world.cafe.stock.market.day != Clock.day() \
		and Vector2(dock.x - MARKET.dock.x, dock.z - MARKET.dock.z).length() < 3.6 and not market_berth().is_empty()


## Where the second boat lies on the sand: its bow is dry and its back end isn't.
func beach_at() -> Transform3D:
	if beach < 0:
		return Transform3D(Basis.IDENTITY, Vector3.INF)
	var row: Vector3 = BEACH[beach]
	var ahead := Vector3(-sin(row.z), 0, -cos(row.z))
	var bow := world.terrain.height(row.x + ahead.x * 1.9, row.y + ahead.z * 1.9)
	var middle := world.terrain.height(row.x, row.y)
	var stern := maxf(world.terrain.height(row.x - ahead.x * 1.9, row.y - ahead.z * 1.9), -0.30)
	var tilt := atan2(bow - stern, 3.8)
	return Transform3D(Basis(Vector3.UP, row.z) * Basis(Vector3.RIGHT, tilt) * Basis(Vector3.BACK, 0.10), Vector3(row.x, maxf(middle, (bow + stern) * 0.5) + 0.03, row.y))


func stall_spot() -> Transform3D:
	if stall < 0 or step < 5:
		return Transform3D(Basis.IDENTITY, Vector3.INF)
	var at: Vector2 = STALLS[stall]
	var face := Vector2(0, -26.5) - at
	return Transform3D(Basis(Vector3.UP, atan2(face.x, face.y)), Vector3(at.x, world.terrain.height(at.x, at.y) - 0.04, at.y))


## Host: places nobody has built on. True when something has moved.
func _places() -> bool:
	if _built == world.neighbours._layout:
		return false
	_built = world.neighbours._layout
	var was := [moor, beach, stall]
	moor = NOWHERE
	for i in MOORINGS.size():
		if moor < 0 and _open_water(MOORINGS[i][0]):
			moor = i
	beach = NOWHERE
	for i in BEACH.size():
		if beach < 0 and free_spot(Vector3(BEACH[i].x, 0.6, BEACH[i].y), 1.6):
			beach = i
	stall = NOWHERE
	for i in STALLS.size():
		var at := Vector3(STALLS[i].x, world.terrain.height(STALLS[i].x, STALLS[i].y) + 1.0, STALLS[i].y)
		if stall < 0 and free_spot(at, 1.3, 2.6):
			stall = i
	if was != [moor, beach, stall]:
		world.cafe.ways.forget()               # guests row round the boat that lies there
		return true
	return false


## No deck, room or dock where the boat would lie, and no ship that has its berth there.
func _open_water(at: Vector3) -> bool:
	for side: Vector3 in [Vector3.ZERO, Vector3(1.4, 0, 1.4), Vector3(-1.4, 0, 1.4), Vector3(1.4, 0, -1.4), Vector3(-1.4, 0, -1.4)]:
		var c := NeighbourRoom.cell_at(Vector3(at.x, 0.8, at.z) + side)
		if absi(c.x) > 0 and (world.base.slots.has(Base.key(c, 0)) or world.base.slots.has(Base.key(c, 1)) or world.base.is_room(c - Vector3i.UP)):
			return false
	for p: Base.Piece in _near_pier():
		if ShipDock.is_dock(p.kind) and StockSpots._flat(p.at(), at) < DOCK_ROOM:
			return false
	return true


## Where the first boat lies, for whoever rows past it. INF while there's none.
func moored_at() -> Vector3:
	return MOORINGS[moor][0] if boats > 0 and moor >= 0 else Vector3.INF


## What stands or lies here now that nobody built, in one word: whoever plans a way looks again when it changes.
func looks() -> String:
	return "%d %d %d %d %d %s" % [boats, moor, beach, stall, step, stall_up]


## Is one of the bay's own things here: a boat, the market boat's berth, the tea stall?
func lies_at(at: Vector3, room: float) -> bool:
	var moored := moored_at()
	if moored.is_finite() and StockSpots._flat(at, moored) < 2.5 + room:
		return true
	if boats > 1 and beach >= 0 and StockSpots._flat(at, Vector3(BEACH[beach].x, 0, BEACH[beach].y)) < 1.7 + room:
		return true
	if step >= 3 and at.y < 0.7 and absf(at.x - MARKET.dock.x) < 1.0 + room and absf(at.z - MARKET.dock.z) < 2.4 + room and not market_berth().is_empty():
		return true
	return stall_up and stall_spot().origin.is_finite() and StockSpots._flat(at, stall_spot().origin) < 1.2 + room


# ------------------------------------------------------------------ the host's slow look

func somebody_near(reach := NEAR) -> bool:
	return world.cafe.rider_near(PIER, reach)


func _physics_process(delta: float) -> void:
	if not Net.active or not world.hosting:
		return
	folk.tick(delta)
	_wait -= delta
	_left -= delta
	if _left > 0.0:
		return
	_left = LOOK
	if _places():
		publish()
	if earned < BayDeeds.LAST:
		earned = maxi(earned, BayDeeds.step_for(BayDeeds.points(world)))
	if step >= earned or _wait > 0.0 or folk.at_work() or not somebody_near() or Clock.part() < HOURS.x or Clock.part() > HOURS.y:
		return
	if step < earned - 1:
		# Nobody has been here for long: only the last of it is still going on.
		step = earned - 1
		_settle()
	_move_on()


## One step further, with somebody there to see it.
func _move_on() -> void:
	step += 1
	_wait = GAP
	publish()
	if boats < boats_at(step):
		folk.row_in(boats)
	elif hung < lamps_at(step):
		folk.hang_lamps()
	elif step == BayDeeds.LAST:
		folk.string_lights()
	elif step == 5 and stall >= 0:
		folk.open_stall()
	else:
		stall_up = true
		publish()
		say_news()


## Host: the boat has come in, or a lantern is up.
func boat_stays() -> void:
	boats = boats_at(step)
	world.cafe.ways.forget()
	publish()
	if hung < lamps_at(step):
		folk.hang_lamps()
	else:
		say_news()


func lamp_up() -> void:
	hung = mini(hung + 1, lamps_at(step))
	publish()


## Host: whoever pours the tea has got there and puts up the stall, or the strings reach the nth post.
func stall_stands() -> void:
	stall_up = true
	publish()
	say_news()


func strung_to(n: int) -> void:
	if n > strung:
		strung = n
		publish()


func say_news(who := "") -> void:
	_wait = maxf(_wait, GAP)
	_tell.rpc(step, who)


@rpc("authority", "reliable", "call_local")
func _tell(n: int, who: String) -> void:
	if n < 1 or n >= BayWords.NEWS.size():
		return
	var line: String = BayWords.NEWS[n]
	told.emit(line % (CafePeople.name_of(who) if CafePeople.known(who) else "Somebody") if line.contains("%s") else line)


# ------------------------------------------------------------------ paws

func hands(p: Player) -> String:
	if step < 1 or p.swimming or p.global_position.distance_squared_to(PIER) > 60.0 ** 2:
		return ""
	var line := folk.hands(p)
	if not line.is_empty():
		return line
	var tea := stall_spot().origin
	if stall_up and tea.is_finite() and folk.pours() and world.isles.aimed(p, tea + Vector3.UP * 0.95, 3.2, 0.86, false):
		if Controls.tapped("interact"):
			if Save.room_for(TEA):
				_ask_tea.rpc_id(1)
			else:
				world.base.said.emit(BayWords.FULL)
		return BayWords.TAKE_TEA
	if step >= 3 and not market_berth().is_empty() and world.isles.aimed(p, Vector3(POST + 0.05, Scenery.DECK + 0.66, MARKET.land.z + BayLooks.MARK_Z), 2.8, 0.95, false):
		return BayWords.BERTH
	return ""


@rpc("any_peer", "reliable", "call_local")
func _ask_tea() -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Player = world.players.get(peer)
	var key := FishingContest.token(peer)
	var at := stall_spot().origin
	if p == null or p.frozen or p.asleep or key.is_empty() or not at.is_finite() or not stall_up or not folk.pours() \
			or world.isles.player_pos(p).distance_to(at) > 5.0 or limited(peer):
		return
	if int(_cups.get(key, 0)) == Clock.day():
		folk.say("tea", BayWords.TEA_AGAIN)
		return
	for old: String in _cups.keys():
		if int(_cups[old]) < Clock.day():
			_cups.erase(old)
	_cups[key] = Clock.day()
	folk.say("tea", BayWords.TEA[posmod(_cups.size() + Clock.day(), BayWords.TEA.size())])
	_tea.rpc_id(peer)


@rpc("authority", "reliable", "call_local")
func _tea() -> void:
	Sfx.play("pour", -8.0)
	world.harvest.got.emit(TEA)
	world.base.said.emit(BayWords.GOT_TEA)


func limited(peer: int, ms := 600) -> bool:
	var now := Time.get_ticks_msec()
	if now < int(_rates.get(peer, 0)):
		return true
	_rates[peer] = now + ms
	return false
