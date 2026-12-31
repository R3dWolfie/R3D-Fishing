class_name SeaPower
extends Node
## Sparks for a home on the sea floor: making them from the sun, warm springs and scraps,
## keeping them, and living with them. Everything is an ordinary piece on the grids of
## Power, so posts, cables, switches and machines work with it as they are.
## What each piece says is in SeaWords, how it looks in SeaLooks.

const LEAF := "sun_leaf"
const CAP := "spring_cap"
const POT := "scrap_pot"
const GRANNY := "granny_jar"
const POCKET := "pocket_jar"
const DIAL := "home_dial"
const JELLY := "jelly_lamp"
const BASKET := "warm_basket"
const FISH := "bubble_fish"

## One short sentence each: that's all anybody should have to read.
const PIECES := {
	"scrap_pot": {"name": "Scrap pot", "tab": "Power", "slot": "free", "cost": {"stone": 10, "copper": 4, "glass": 1}, "size": Vector3(1.12, 1.3, 1.12), "dry": true, "about": "Feed it weeds and leftovers, and it burps sparks"},
	"sun_leaf": {"name": "Sun leaf", "tab": "Power", "slot": "free", "cost": {"plank": 2, "copper": 6, "glass": 6, "rope": 4}, "size": Vector3(0.95, 1.1, 0.95), "wet": true, "about": "Put it outside your rooms, where the water is bright"},
	"spring_cap": {"name": "Spring cap", "tab": "Power", "slot": "free", "cost": {"copper": 12, "glass": 4, "gear": 3, "stone": 4}, "size": Vector3(1.5, 1.7, 1.5), "wet": true, "about": "Put it on a warm spring for sparks day and night"},
	"granny_jar": {"name": "Granny jar", "tab": "Power", "slot": "free", "cost": {"glass": 26, "copper": 18, "fibre": 16, "crystal": 4}, "size": Vector3(1.7, 1.85, 1.7), "dry": true, "about": "Keeps enough sparks for the whole night"},
	"home_dial": {"name": "Home dial", "tab": "Power", "slot": "free", "cost": {"plank": 2, "copper": 4, "glass": 3, "gear": 2}, "size": Vector3(1.0, 2.1, 0.2), "dry": true, "wall_prop": true, "about": "Its face tells you if the home has enough sparks"},
	"jelly_lamp": {"name": "Jelly lamp", "tab": "Power", "slot": "free", "cost": {"glass": 3, "copper": 2, "rope": 1}, "size": Vector3(0.7, 1.9, 0.7), "about": "A soft lamp for the sea and for indoors"},
	"warm_basket": {"name": "Warm basket", "tab": "Power", "slot": "free", "cost": {"fibre": 10, "stone": 5, "copper": 3}, "size": Vector3(1.05, 0.75, 1.05), "dry": true, "about": "A cosy fire that runs on sparks"},
	"bubble_fish": {"name": "Bubble fish", "tab": "Power", "slot": "free", "cost": {"stone": 6, "copper": 6, "glass": 2, "gear": 2}, "size": Vector3(1.0, 1.3, 1.0), "wet": true, "about": "Blows air, so you can work outside"},
	"pocket_jar": {"name": "Pocket jar", "slot": "free", "cost": {"pocket_jar": 1}, "size": Vector3(0.4, 0.52, 0.4), "small": true, "about": "Sparks you can carry, and a light on the way"},
}
## For Power.KINDS. `rank` says who keeps their sparks when they run short: 0 to the last,
## 3 goes to sleep first. Without one, lights are 0, machines 2 and the rest 1.
const KINDS := {
	"sun_leaf": {"make": 7.0, "port": 0.86},
	"spring_cap": {"make": 18.0, "port": 1.62},
	"scrap_pot": {"make": 9.0, "port": 1.2},
	"granny_jar": {"store": 3000.0, "port": 1.76},
	"pocket_jar": {"store": 120.0},
	"home_dial": {"control": true},
	"jelly_lamp": {"draw": 0.8, "light": true, "toggle": true},
	"warm_basket": {"draw": 1.5, "toggle": true, "rank": 1},
	"bubble_fish": {"draw": 2.0, "toggle": true, "rank": 0},
}
const IDEAS := {
	"scrap_sparks": {"name": "Scrap pot", "about": "A pot that turns leftovers into sparks, and a lamp", "price": 90, "branch": "Power", "card": Vector2i(0, 2), "pieces": ["scrap_pot", "jelly_lamp"], "recipes": ["pocket_jar"], "tip": "Put the pot in or beside your room and feed it a weed. The lights come on"},
	"sea_sun": {"name": "Sun leaf", "about": "Sparks from the sun for a home under water", "price": 200, "branch": "Power", "card": Vector2i(2, 2), "pieces": ["sun_leaf", "home_dial"], "tip": "Put the leaf on the sea floor outside your room. That's all"},
	"spring_sparks": {"name": "Spring caps", "about": "Sparks day and night from the warm springs", "price": 450, "needs": "sea_sun", "branch": "Power", "card": Vector2i(3, 1), "pieces": ["spring_cap"], "tip": "Look for a warm glow and bubbles on the sea floor, and put a cap on it"},
	"easy_breath": {"name": "Air and warmth", "about": "Breathe while you work outside, and stay warm inside", "price": 260, "needs": "sea_sun", "branch": "Power", "card": Vector2i(3, 2), "pieces": ["bubble_fish", "warm_basket"], "tip": "Put the bubble fish outside your door"},
}
const ITEMS := {
	"pocket_jar": {"name": "Pocket jar", "place": "pocket_jar", "about": "Carries sparks. Fill it at any jar that has some, and pour it into yours"},
}
const RECIPES := [{"at": "workbench", "gives": "pocket_jar", "cost": {"glass": 3, "copper": 2, "rope": 1}}]
## Kept with the player: what's in the jars they carry, and the springs they have found.
const FIELDS := ["pocket_jars", "springs_found"]

## A room, for Power.KINDS: it uses next to nothing, and passes sparks on. Any other kind of
## room a home is made of can say the same.
const ROOM := {"draw": 0.1, "light": true, "room": true}
const LINE := 12.0                 # how far up a sun leaf's line reaches
const STILL := 0.0                 # the middle of the waves, where a leaf floats
const FADE := 0.09                 # light lost with every metre over the leaf
const RAIN_DIMS := 0.4
const AIR_REACH := 6.0
const WAKE_REACH := 14.0           # it sleeps until somebody swims this close
const ARM := 4.2
const LOW := 1.02                  # furniture up to here fits under the dial

var base: Base
var _blowing := {}                 # bubble fish that are blowing right now
var _look_left := 0.0
var _told := {}                    # host: grid -> when we last said it runs short
var _lantern: OmniLight3D          # a full jar in the paw lights the way


func _ready() -> void:
	base = get_parent()


func reset() -> void:
	_blowing.clear()
	_told.clear()
	PocketJars.on_the_way.clear()
	HomeDial.forget()


static func install(list: Dictionary) -> void:
	list.merge(ITEMS)


static func rank(kind: String) -> int:
	var spec: Dictionary = Power.KINDS.get(kind, {})
	if spec.has("rank"):
		return clampi(int(spec.rank), 0, 3)
	if spec.get("light", false) or kind == "air_bell":
		return 0
	if kind == "music_box":
		return 3
	return 2 if spec.has("speed") or kind == SparkMill.KIND or kind in ElectricData.KINDS else 1


# ------------------------------------------------------------------ the sun

## The share of the day's light that gets this deep.
static func light_at(deep: float) -> float:
	var share := exp(-maxf(deep, 0.0) * FADE)
	return share if share >= 0.05 else 0.0


## How deep the leaf hangs over this spot on the sea floor. 0 floats on top.
static func leaf_depth(foot: Vector3) -> float:
	return maxf(0.0, STILL - foot.y - LINE)


static func leaf_at(foot: Vector3) -> Vector3:
	return Vector3(foot.x, STILL - leaf_depth(foot), foot.z)


## How far something can go straight up from here before it meets a room, a deck or `high`.
static func clear_above(on: Base, foot: Vector3, high: float) -> float:
	var c := Pieces.cell_of(foot + Vector3.UP * 0.2)
	for level in range(c.y, Pieces.cell_of(foot + Vector3.UP * high).y + 1):
		var cell := Vector3i(c.x, level, c.z)
		if on.is_room(cell) or on.slots.has(Base.key(cell, 0)):
			var under := Pieces.level_y(level) - 0.25 - foot.y
			if under > 0.0:
				return minf(high, under)
	return high


## Does the snail's line get all the way up, or does it end under somebody's floor?
static func line_free(on: Base, foot: Vector3) -> bool:
	var high := leaf_at(foot).y - foot.y
	return clear_above(on, foot, high) >= high - 0.05


## Light over a leaf at noon on a clear day, 0 to 1. Decks, piers and rock shade it.
static func leaf_share(on: Base, foot: Vector3) -> float:
	return light_at(leaf_depth(foot)) if on.under_sky(leaf_at(foot)) and line_free(on, foot) else 0.0


static func leaf_weather(time: float) -> float:
	return 1.0 - RAIN_DIMS * Weather.intensity(time)


# ------------------------------------------------------------------ placing

## Where a piece of ours goes when the hammer points there. False leaves it to the builder.
static func aim(builder: Builder, eye: Vector3, look: Vector3, hit: Dictionary) -> bool:
	var kind := builder.kind
	var on := builder.player.world.base
	var at: Vector3 = hit.position if not hit.is_empty() else eye + look * 5.0
	match kind:
		CAP:
			var spring := on.world.springs.near(at, 6.0)
			if spring < 0:
				return false                                 # follows the look, and says what it wants
			builder._pos = on.world.springs.spots[spring]
			builder._yaw = snappedf(builder.player.yaw + PI, PI / 4) + builder._turns * PI / 4
		DIAL:
			var foot := on._surface_under(Vector3(at.x, at.y + 0.2, at.z)) if hit.is_empty() or hit.normal.y > 0.5 else Pieces.level_y(Pieces.cell_of(at - look * 0.2).y)
			var spot := wall_spot(on, kind, Vector3(at.x, foot, at.z) - look * 0.12, 1.3)
			if spot.is_empty():
				return false
			builder._pos = spot[0]
			builder._yaw = spot[1]
		_:
			return false
	builder.why = on.why_not(kind, Vector3i.ZERO, 0, builder._pos, builder._yaw)
	return true


## [foot, yaw] flat against the nearest wall, window or glass side of a room, or [].
static func wall_spot(on: Base, kind: String, at: Vector3, reach: float) -> Array:
	var c := Pieces.cell_of(at + Vector3.UP * 0.2)
	var middle := Pieces.center(c)
	var best := -1
	var nearest := reach
	for d in 4:
		if not _has_side(on, c, d):
			continue
		var gap := Pieces.CELL * 0.5 - (at - middle).dot(Vector3(Pieces.DIRS[d]))
		if gap < nearest:
			nearest = gap
			best = d
	if best < 0:
		return []
	var out := Vector3(Pieces.DIRS[best])
	var along := Vector3(-out.z, 0, out.x)
	var size: Vector3 = PIECES[kind].size
	var room := Pieces.CELL * 0.5 - size.x * 0.5 - 0.1
	var shift := clampf(snappedf((at - middle).dot(along), 0.25), -room, room)
	var foot := middle + out * (Pieces.CELL * 0.5 - 0.12 - size.z * 0.5) + along * shift
	foot.y = Pieces.level_y(c.y)
	return [foot, atan2(-out.x, -out.z)]


static func _has_side(on: Base, c: Vector3i, d: int) -> bool:
	var wall := on.piece_in(Base.edge_key(c, d))
	if wall != null and Pieces.role(wall.kind) in ["wall", "window"]:
		return true
	return on.is_room(c) and not on.side_open(c, d)


## Why a piece of ours can't stand there. Null when the usual rules should decide.
static func why_not(on: Base, kind: String, pos: Vector3, yaw: float) -> Variant:
	if kind == CAP:
		var springs := on.world.springs
		var spring := springs.near(pos, 0.3)
		if spring < 0:
			return "Look for a warm spring on the sea floor"
		for p: Base.Piece in on.pieces.values():
			if Pieces.LIST[p.kind].slot == "free" and p.pos.distance_squared_to(pos) < 1.0:
				return "This spring has a cap already" if p.kind == CAP else "The %s is in the way" % Pieces.LIST[p.kind].name.to_lower()
		return ""
	if not kind in [DIAL] and on.world.springs.near(pos, 1.5) >= 0 and not on.is_room(Pieces.cell_of(pos + Vector3.UP * 0.2)):
		return "The warm spring is in the way"
	if kind == LEAF and not line_free(on, pos):
		return "Its line would go through the room above"
	if kind in [DIAL]:
		var out := -(Basis(Vector3.UP, yaw) * Vector3.BACK)
		var c := Pieces.cell_of(pos + Vector3.UP * 0.2)
		var backed := false
		for d in 4:
			backed = backed or out.dot(Vector3(Pieces.DIRS[d])) > 0.9 and _has_side(on, c, d) and (pos - Pieces.center(c)).dot(out) > 1.1
		if not backed or absf(pos.y - on._surface_under(pos)) > 0.35 or on.is_wet(pos + Vector3.UP * 0.6):
			return "Hang it on a wall"
		var half: Vector3 = PIECES[kind].size * 0.5
		for p: Base.Piece in on.pieces.values():
			var info: Dictionary = Pieces.LIST[p.kind]
			if info.slot != "free" or absf(p.pos.y - pos.y) > 1.5:
				continue
			var size := Base.size_of(p.kind, p.data)
			if size.y > LOW and Base._overlap(pos, yaw, half, p.pos, p.yaw, size * 0.5):
				return "The %s is in the way" % str(info.name).to_lower()
		return ""
	return null


## Low furniture stands under what hangs on the wall.
static func hangs_over(kind: String, tall: float) -> bool:
	return kind in [DIAL] and tall <= LOW


# ------------------------------------------------------------------ what the paws do

## The look-at line and keys for a piece of ours. False lets the builder have its turn.
func hands(h: Hands, p: Base.Piece, go: bool) -> bool:
	var grid := base.power
	h.prompt = grid.title(p) if Power.available() else str(PIECES[p.kind].name)
	if p.kind == DIAL and Power.available() and grid._grid_of.has(p.id):
		h.power_hint = HomeDial.table(grid, p, grid._grid_of[p.id])       # this is where the sums are, for whoever keeps looking
	match p.kind:
		POT:
			ScrapPot.use(self, h, p, go)
			return true
		POCKET:
			PocketJars.on_piece(self, h, p, go)
		JELLY, BASKET, FISH:
			h.prompt = "E  Turn off" if p.data.get("power_on", true) else "E  Turn on"
			if go:
				base.ask(p.id, "power_toggle")
	return not h.player.building() or go


## Host: is there somebody in the water to blow bubbles for?
func somebody_swims(at: Vector3) -> bool:
	if base.world == null:
		return false
	for who: Player in base.world.players.values():
		if who.global_position.distance_squared_to(at) < WAKE_REACH * WAKE_REACH and DiveWorld.wet(who):
			return true
	return false


## Slow, on every player's computer: who blows bubbles, and what the dials show.
func _process(delta: float) -> void:
	_carry_light()
	_look_left -= delta
	if _look_left > 0.0 or base.world == null or base.power.devices.is_empty() and _blowing.is_empty():
		return
	_look_left = 0.5
	var before := _blowing
	_blowing = {}
	var cam := get_viewport().get_camera_3d() if DisplayServer.get_name() != "headless" else null
	for p: Base.Piece in base.power.devices.values():
		if p.kind == FISH:
			if base.power._meters.get(p.id, Vector4i.ZERO).y >= 50:
				_blowing["fish%d" % p.id] = true
				base.world.air.put("fish%d" % p.id, p.pos + Vector3.UP * 1.2, 1.0, AIR_REACH, SeaAir.MAKER, "to the bubble fish")
		elif p.kind == DIAL and cam != null and cam.global_position.distance_squared_to(p.pos) < 400.0:
			HomeDial.show(base.power, p)
	for key: String in before:
		if not _blowing.has(key):
			base.world.air.drop(key)


## The jar you carry glows, brighter the fuller it is.
func _carry_light() -> void:
	var me := base.world.me if base.world != null else null
	var on := me != null and me.held == "item" and me.held_item == POCKET and not me.frozen and not me.asleep
	var share := PocketJars.held() / PocketJars.HOLDS if on else 0.0
	if share <= 0.01:
		if _lantern != null:
			_lantern.visible = false
		return
	if _lantern == null:
		_lantern = OmniLight3D.new()
		_lantern.light_color = SeaLooks.SPARK
		_lantern.omni_range = 9.0
		add_child(_lantern)
	_lantern.visible = true
	_lantern.light_energy = 0.35 + 0.75 * share
	_lantern.global_position = me.eye() + me.look_basis() * Vector3(0.35, -0.2, -0.7)


# ------------------------------------------------------------------ on the host

## May this player put a piece of ours there? "" when they may.
func why_wait(peer: int, who: Player, pos: Vector3) -> String:
	if who.frozen or who.asleep or who.eye().distance_squared_to(pos) > (Builder.REACH + 0.5) ** 2:
		return "Stand close to where you want to build"
	return "Give it a moment" if base.power.limited(peer, "sea power build", 0.18) else ""


## Feeding the pot, and filling, pouring and lifting jars. Anything paid comes back
## through the receipt when it's refused.
func request(peer: int, p: Base.Piece, who: Player, what: String, with: Dictionary) -> void:
	var receipt: Variant = with.get("receipt", 0)
	var why := "It's gone"
	if p != null and who != null:
		if not base.power._near(peer, p, ARM + (0.0 if who.local else 0.4)):
			why = "Move closer"
		elif base.power.limited(peer, what, 0.1 if what == "sea_feed" else 0.35):
			why = "One thing at a time"
		else:
			match what:
				"sea_feed": why = ScrapPot.feed(self, p, with)
				"sea_fill", "sea_pour", "sea_lift": why = PocketJars.request(self, p, who, peer, what, with)
				_: why = "That won't work"
	if what == "sea_pour" and not why.is_empty():
		jar_sparks.rpc_id(peer, PocketJars.clean(with.get("sparks")), false)
	if receipt is int and int(receipt) > 0:
		base._use_answer.rpc_id(peer, receipt, why)
	elif not why.is_empty():
		base._refund.rpc_id(peer, {}, why)


## The jars ran low and the machines rest. Whoever is at home hears it, once in a while.
func tell_short(grid: Power.Grid) -> void:
	if base.world == null or Clock.now < float(_told.get(grid.id, -1000.0)) + 180.0:
		return
	_told[grid.id] = Clock.now
	for who: Player in base.world.players.values():
		for id: int in grid.members:
			if base.power.devices[id].at().distance_squared_to(who.global_position) < 144.0:
				note.rpc_id(who.id, "Few sparks left. The machines rest so the lamps last")
				break


@rpc("authority", "reliable", "call_local")
func note(words: String) -> void:
	base.said.emit(words.left(120))


## Sparks that end up in a jar this player carries. `fresh` is a jar that just came in.
@rpc("authority", "reliable", "call_local")
func jar_sparks(amount: float, fresh: bool) -> void:
	PocketJars.receive(amount, fresh)


## The jar we sent off with a build stands where we put it.
@rpc("authority", "reliable", "call_local")
func jar_landed() -> void:
	PocketJars.on_the_way.pop_front()


@rpc("authority", "unreliable", "call_local")
func burped(id: int, loud: bool) -> void:
	var p: Base.Piece = base.pieces.get(id)
	if p != null and p.node != null:
		SeaLooks.burp(base, p, loud)
