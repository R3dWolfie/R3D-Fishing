class_name DepthWords
## How deep, how long and how far back: the sums behind the air gauge and the ship's
## gauge, and what to say about them. Only reads what this player's computer has.

const SHIP_NEAR := 90.0
const BELL_NEAR := 60.0
const ON_BOARD := 1.6                # close enough to climb in, no swim left
const CAREFUL := 1.7                 # this much more air than the way back needs turns the gauge gold
const TIGHT := 1.2
const TOLD_EVERY := 7000             # ms between words about the shell

static var _told_at := -100000


## Air used each second at that depth. A tank says seconds at the surface.
static func air_rate(deep: float) -> float:
	return 1.0 + maxf(deep, 0.0) / (34.0 if Save.tools.has("rebreather") else 20.0)


## Seconds left if we stay this deep.
static func seconds_left(p: Player) -> float:
	return p.oxygen / (air_rate(p.depth) / Rules.much("air"))


## An easy swim with what we wear, no hurry. Cold water slows it, as in Player._swim.
static func pace(deep := 0.0) -> float:
	var cold := smoothstep(23.0, 73.0, deep) * 0.18 * (1.0 - Save.gear_value("suit") * 0.01)
	return maxf(1.0, Player.SWIM * Save.gear_value("fins") * 0.01 * (1.0 - cold))


## [seconds, air] for a swim from one depth to another over that many metres.
static func swim(metres: float, from_deep: float, to_deep: float) -> Vector2:
	var out := Vector2.ZERO
	for i in 6:
		var deep := lerpf(from_deep, to_deep, (i + 0.5) / 6.0)
		var seconds := metres / 6.0 / pace(deep)
		out += Vector2(seconds, seconds * air_rate(deep) / Rules.much("air"))
	return out


## The nearest way to breathe again: {air, seconds, to}. Empty when we can't tell,
## like in a cave with rock overhead.
static func way_back(p: Player) -> Dictionary:
	var w := p.world
	var eye := p.eye()
	var best := {}
	if w.cover_at(eye) < 0.2 and not w.sheltered(eye):
		best = _nearer({}, p.depth, p.depth, 0.0, "up")
	for ship: Ship in w.shipyard.ships.values():
		if not ship.dives() or ship.berth == Ship.Berth.BUILDING:
			continue
		if not ship.has_fit("bubbles") and not (ship.crew if ship.has_room() else ship.crew.slice(0, int(ship.spec.dry))).has(0):
			continue                     # no dry seat left, and no bubbles round it
		var at := ship.global_position + Vector3.UP * 0.6
		var far := eye.distance_to(at) - (3.0 if ship.has_room() else 0.0)
		if far < SHIP_NEAR:
			best = _nearer(best, maxf(0.0, far - ON_BOARD), p.depth, -at.y, "to %s" % ship.title)
	for bell: Base.Piece in w.diving.stations.values():
		if bell.kind != "air_bell" or DiveWorld.air_left(bell) < 12.0:
			continue
		var far := eye.distance_to(bell.pos + Vector3.UP)
		if far < BELL_NEAR:
			best = _nearer(best, maxf(0.0, far - ON_BOARD), p.depth, -bell.pos.y, "to the bell")
	if w.cover_at(eye) < 0.2:
		var bubbles := w.air.nearest(eye)
		if not bubbles.is_empty():
			best = _nearer(best, bubbles.gap, p.depth, bubbles.deep, bubbles.to)
	var home := w.base.reef.nearest_way(eye, SHIP_NEAR)
	if not home.is_empty():
		best = _nearer(best, eye.distance_to(home[0]), p.depth, -home[0].y, "to %s" % home[1])
	return best


static func _nearer(best: Dictionary, metres: float, from_deep: float, to_deep: float, to: String) -> Dictionary:
	var trip := swim(metres, from_deep, to_deep)
	return best if not best.is_empty() and float(best.air) <= trip.y else {"air": trip.y, "seconds": trip.x, "to": to}


## 0 plenty, 1 mind the way back, 2 go now.
static func hurry(oxygen: float, back: Dictionary) -> int:
	if back.is_empty() or float(back.seconds) < 3.0:
		return 0
	return 2 if oxygen < float(back.air) * TIGHT else (1 if oxygen < float(back.air) * CAREFUL else 0)


## The line over the air bar: "12 s up", "9 s to Walnut", and when it's time to go.
static func back_words(back: Dictionary, now: int) -> String:
	if back.is_empty() or float(back.seconds) < 3.0:
		return ""
	var text := "%d s %s" % [ceili(back.seconds), back.to]
	return ["%s", "Time to turn back, %s", "Go now, %s"][now] % text


# ------------------------------------------------------------------ the ship

static func ship_deep(ship: Ship) -> float:
	return maxf(0.0, Ocean.height(ship.global_position.x, ship.global_position.z) - ship.global_position.y)


static func at_limit(ship: Ship) -> bool:
	return ship_deep(ship) > ship.depth_limit() - 3.0


static func ship_words(ship: Ship) -> String:
	if at_limit(ship):
		return "%d m, as deep as this shell goes" % roundi(ship_deep(ship))
	return "%d m, safe to %d m" % [roundi(ship_deep(ship)), roundi(ship.depth_limit())]


## Said when somebody pushes on past it: what would take the ship further.
static func further(ship: Ship) -> String:
	if not ship.shell and not ship.hearth:
		return "This shell is safe to %d m. A workbench makes a thicker one" % roundi(ship.depth_limit())
	if not ship.hearth:
		return "Safe to %d m. Lined with warm stones from the Smoker Field it goes deeper" % roundi(ship.depth_limit())
	return "That's as deep as anybody has been"


static func push_on(ship: Ship) -> void:
	var me := ship.yard.world.me
	if me == null or ship.rider(me.id) != 0 or Time.get_ticks_msec() - _told_at < TOLD_EVERY:
		return
	_told_at = Time.get_ticks_msec()
	me.angler.message.emit(further(ship))


# ------------------------------------------------------------------ the lens pieces

## How to get to a lens piece from what this world has now, for the map and the window.
static func way_there(world: World, piece: int) -> String:
	var best: Ship = null
	for ship: Ship in world.shipyard.ships.values():
		if ship.dives() and (best == null or ship.depth_limit() > best.depth_limit()):
			best = ship
	var need := -world.goal._nodes[piece].position.y
	if piece == 0:
		return "A deep breath and a bigger air tank reach it"
	if best != null and best.depth_limit() >= need:
		return "%s can go down there" % best.title
	if need <= DeepData.SAFE[0]:
		return "A bigger air tank reaches it, or a Walnut"
	# A Hazelnut doesn't go as deep as a Walnut with the same shell.
	var safe: Array = best.spec.safe if best != null else DeepData.SAFE
	if best != null and need > float(safe[2]):
		return "Only a Walnut with a thicker shell goes there" if need <= DeepData.SAFE[1] else "Only a Walnut lined with warm stones goes there"
	if need <= float(safe[1]):
		return "A Walnut with a thicker shell goes there" if best == null else "%s needs a thicker shell for that" % best.title
	if best == null or not best.shell:
		# With only a Hazelnut at home: a Walnut gets there with less.
		return "A Walnut with a thicker shell goes there" if need <= DeepData.SAFE[1] else "Only a Walnut lined with warm stones goes there"
	return "%s needs warm stones in its shell. They lie by the smokers" % best.title


# ------------------------------------------------------------------ drawing

## Air, depth and the way back. Returns how much higher the next line should sit.
static func draw_air(g: Gauges, me: Player, foot: float) -> void:
	var tank := Save.tank_seconds()
	var left := me.oxygen / tank
	var back := way_back(me) if me.under else {}
	var now := hurry(me.oxygen, back)
	var low := left <= 0.3 or now == 2
	var color := UiKit.alarm() if low else (UiKit.GOLD if now == 1 else UiKit.FOAM)
	if low and Settings.now.flashes and fmod(Time.get_ticks_msec() * 0.001, 0.5) < 0.25:
		color = UiKit.GOLD
	var bar := Rect2(28, foot - 72, 260, 22)
	g._bar(bar, left, color)
	_shimmer(g, bar, left, me.world.air.filling)
	if not back.is_empty() and float(back.seconds) >= 3.0:
		# A notch where the way back begins: past it there isn't enough air for an easy swim.
		var x := bar.position.x + bar.size.x * clampf(float(back.air) / tank, 0.0, 1.0)
		g.draw_rect(Rect2(x - 3, bar.position.y - 5, 6, bar.size.y + 10), UiKit.INK)
		g.draw_rect(Rect2(x - 1, bar.position.y - 3, 2, bar.size.y + 6), UiKit.GOLD)
	g._text(Vector2(28, foot - 86), "Air %d s" % ceili(seconds_left(me)), 24, UiKit.FOAM)
	g._text(Vector2(170, foot - 86), "%d m" % maxi(0, roundi(me.depth)), 24, UiKit.FOAM, HORIZONTAL_ALIGNMENT_RIGHT, 118)
	var words := back_words(back, now)
	if words:
		g._text(Vector2(28, foot - 114), words, 18, color if now > 0 else UiKit.FOAM)


## Light runs along the air bar and small bubbles climb in it while the tank fills.
static func _shimmer(g: Gauges, bar: Rect2, left: float, much: float) -> void:
	if much <= 0.02:
		return
	var full := bar.size.x * clampf(left, 0.0, 1.0)
	var t := Time.get_ticks_msec() * 0.001
	var head := fposmod(t * 0.75, 1.35) * bar.size.x
	for i in 6:
		var x := head - i * 7.0
		if x > 0.0 and x < full - 6.0:
			g.draw_rect(Rect2(bar.position + Vector2(x, 2), Vector2(7, bar.size.y - 4)), Color(1, 1, 1, 0.34 * much * (1.0 - i / 6.0)))
	for i in 5:
		var life := fposmod(t * 0.8 + i * 0.37, 1.0)
		var at := bar.position + Vector2(full * (0.12 + 0.19 * i) + 2.0 * sin(t * 5.0 + i), bar.size.y - 4.0 - life * (bar.size.y - 8.0))
		if at.x < bar.position.x + full - 4.0:
			g.draw_circle(at, 2.6, Color(1, 1, 1, 0.75 * much * sin(life * PI)), false, 1.2, true)


## For everybody in a diving ship: how deep, and how deep this shell may go.
static func draw_ship(g: Gauges, ship: Ship, foot: float) -> void:
	var bar := Rect2(28, foot - 22, 260, 12)
	var share := ship_deep(ship) / ship.depth_limit()
	var color := Color("7cc4d8") if share < 0.85 else UiKit.GOLD
	g._bar(bar, share, color)
	g._text(Vector2(28, foot - 34), ship_words(ship), 20, UiKit.FOAM if share < 0.85 else UiKit.GOLD)
	if ship.has_fit("jar"):
		_draw_sparks(g, ship, foot)


## How full the jar aboard is, and what fills it.
static func _draw_sparks(g: Gauges, ship: Ship, foot: float) -> void:
	var full := ship.jar
	g._bar(Rect2(28, foot - 80, 260, 12), full, Color("9ff0dc") if full > 0.12 else UiKit.GOLD)
	var words := "%d sparks" % roundi(ship.sparks()) if full > 0.004 else "Jar empty, pedalling"
	if ship.outfit.flow > 0.05 and full < 0.995:
		words += ", %s fills it" % ship.outfit.flow_word if not " and " in ship.outfit.flow_word else ", %s fill it" % ship.outfit.flow_word
	g._text(Vector2(28, foot - 92), words, 20, UiKit.FOAM if full > 0.12 else UiKit.GOLD)
