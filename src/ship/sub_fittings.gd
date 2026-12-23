class_name SubFittings
extends Node
## One set of parts for every submarine. Each sits in a socket, shows on the outside, and
## can be taken out at a dock or in an indoor pool, carried, and put into another ship.
## The host checks every change and keeps the sparks aboard.

const JAR := 120.0                      # sparks a jar holds
const ITEM := "fit_"                    # a fitting in the pack is an item: "fit_jar"
const TICK := 0.5
const DOCK_DRAW := 4.0                  # sparks a second from the grid of a dock or pool
const SUN_REACH := 15.0                 # metres of water a sun leaf still sees the sun through
const SUN_MAKES := 3.0
const WARM_MAKES := 4.0
const FRIEND_MAKES := 1.2               # somebody pedalling along, with a jar aboard
const LAMP_USES := 0.2
const RUSH_USES := 2.2
const BUBBLES_USE := 0.5                # for each diver breathing from the bubble pot
const DRILL_USES := 0.4                 # a blow
const AIR_REACH := 4.5
const CHARM := 9.0                      # fish this close come along with moss slippers

## Each does one thing. The first two and the tools under the bow are in Shipyard.UPGRADES.
const ORDER := ["shell", "hearth", "jar", "whirl", "bright", "roomy", "echo", "moss", "bubbles", "arm", "drill", "bowl"]
const OLD := ["shell", "hearth", "bright", "roomy", "arm", "drill", "bowl"]
const NEW := {
	"jar": {"name": "Spark jar", "detail": "Stronger bursts. Fills in the sun", "cost": {"glass": 5, "copper": 5, "fibre": 8}},
	"whirl": {"name": "Maple twirl", "detail": "Goes faster", "cost": {"plank": 6, "copper": 4, "gear": 2}},
	"echo": {"name": "Echo shell", "detail": "Ore and caves nearby glimmer", "cost": {"copper": 4, "crystal": 1, "rope": 2}},
	"moss": {"name": "Moss slippers", "detail": "Fish swim along with you", "cost": {"fibre": 12, "weed": 4}},
	"bubbles": {"name": "Bubble pot", "detail": "Divers close by can breathe", "cost": {"copper": 5, "glass": 2, "gear": 1}},
}
const IDEAS := {
	"hazelnut": {"name": "Hazelnut", "about": "A quick little submarine for one, and a friend can hold on", "price": 95, "branch": "Sea", "card": Vector2i(1, 2), "pieces": [HazelDock.KIND], "tip": "Build a Hazel branch on the water beside the pier, then look at it and press E"},
	"sub_fittings": {"name": "Submarine fittings", "about": "A spark jar, maple twirl, echo shell, moss slippers and bubble pot", "price": 180, "needs": "hazelnut", "branch": "Sea", "card": Vector2i(2, 2), "recipes": ["fit_jar", "fit_whirl", "fit_echo", "fit_moss", "fit_bubbles"], "tip": "Make them at a workbench. Hold one at a submarine in its dock and click"},
}
## Other warm places can add themselves: each is called with a point and answers 0 to 1.
static var warm_places: Array[Callable] = []

var yard: Shipyard
var stirring: Array[Dictionary] = []    # ships under way, for the fish: {at, loud, charm}
var _left := 0.0
var _put_away := ""                     # what we took out last, so it isn't offered right back


func _init(on: Shipyard) -> void:
	yard = on
	name = "Fittings"


# ------------------------------------------------------------------ what there is

static func spec(id: String) -> Dictionary:
	return NEW.get(id, Shipyard.UPGRADES.get(id, {}))


static func item_of(id: String) -> String:
	return ITEM + id


## The fitting an item is, or "".
static func of_item(item: String) -> String:
	var id := item.trim_prefix(ITEM)
	return id if item.begins_with(ITEM) and id in ORDER else ""


## Made at a workbench like any other tool.
static func recipes() -> Array:
	return ORDER.map(func(id: String) -> Dictionary: return {"at": "workbench", "gives": item_of(id), "cost": spec(id).cost})


## Left out of the workbench's list until there's a submarine to put it in, and the lining
## until one goes deep enough to bring home the stones for it.
static func hidden(world: World, item: String) -> bool:
	var id := of_item(item)
	if id.is_empty():
		return false
	var subs: Array = world.shipyard.ships.values().filter(func(s: Ship) -> bool: return s.dives())
	return subs.is_empty() or id == "hearth" and not subs.any(func(s: Ship) -> bool: return s.shell)


static func install(list: Dictionary) -> void:
	for id: String in ORDER:
		list[item_of(id)] = {"name": spec(id).name, "hold": true, "about": "%s. Look at a submarine in its dock and click" % sentence(id)}


## The one thing it does. How deep depends on the ship, so the shells don't say metres.
static func sentence(id: String) -> String:
	return {"shell": "Goes deeper", "hearth": "Goes as deep as it can", "bright": "Lights farther ahead", "roomy": "Carries 24 stacks", "arm": "Picks things up from the sea floor",
		"drill": "Mines twice as fast", "bowl": "Keeps three small fish alive"}.get(id, spec(id).detail)


static func sockets(ship: Ship) -> int:
	return int(ship.spec.get("sockets", 99))


## Can this kind of ship wear it at all?
static func suits(ship: Ship, id: String) -> bool:
	return id in ORDER and not id in ship.spec.get("leaves_out", []) if ship.dives() else id in ship.spec.upgrades


static func idea_of(id: String) -> String:
	return Ideas.for_recipe(item_of(id))


static func why_not(ship: Ship, id: String) -> String:
	if not suits(ship, id):
		return "That doesn't fit this ship"
	if ship.has_fit(id):
		return "That's already fitted"
	if ship.fitted.size() >= sockets(ship):
		return "All %d places are taken. Take something out with X first" % sockets(ship)
	return ""


## Why a fitting has to stay in for now, or "".
static func why_keep(ship: Ship, id: String) -> String:
	if not ship.has_fit(id):
		return "That isn't fitted"
	if id == "roomy" and Save.slots_used(ship.items) + ship.cargo_reserved > 12:
		return "Take some things out of the basket first"
	if id == "arm" and not ship.rig.held.is_empty():
		return "The claw is still holding something"
	if id == "bowl" and not ship.rig.fish.is_empty():
		return "There are fish in the bowl. Carry them home first"
	return ""


## From a ship's card. Old worlds wrote down each upgrade by itself.
static func from_card(ship: Ship, data: Dictionary) -> Array[String]:
	var list: Variant = data.get("fits")
	if list is not Array:
		list = (["fast"] + OLD).filter(func(id: String) -> bool: return data.get(id, false) is bool and data.get(id, false))
	var out: Array[String] = []
	for id: Variant in list:
		if id is String and suits(ship, id) and not out.has(id) and out.size() < sockets(ship):
			out.append(id)
	return out


# ------------------------------------------------------------------ in and out, on the host

## Called by Shipyard once the peer is known to stand at the dock. True when the ship changed.
func change(peer: int, player: Player, receipt: int, ship: Ship, action: String, data: Dictionary) -> bool:
	var id: Variant = data.get("part") if action in ["fit", "unfit"] else action
	if id is not String or not id in ORDER and not id in ship.spec.upgrades:
		yard._result(peer, receipt, "Choose a fitting")
		return false
	if action == "unfit":
		var stay := why_keep(ship, id) if ship.dives() else "That stays where it is"
		if stay.is_empty() and ship.occupied() and ship.rider(peer) < 0:
			stay = "Only the crew can change it while they're aboard"
		if not stay.is_empty():
			yard._result(peer, receipt, stay)
			return false
		ship.put_fit(id, false)
		if id == "jar":
			ship.jar = 0.0
		yard._result(peer, 0, "", {item_of(id): 1})
		return true
	var why := why_not(ship, id)
	var idea := idea_of(id)
	if why.is_empty() and action != "fit" and not Ideas.has(idea):
		why = Ideas.price_text(idea)
	if not why.is_empty():
		yard._result(peer, receipt, why)
		return false
	var cost := {item_of(id): 1} if action == "fit" else Shipyard.price(spec(id).cost)
	if not yard._pay(peer, receipt, cost, data, player.global_position):
		return false
	ship.put_fit(id, true)
	if id == "jar":
		ship.jar = 0.0                  # the sparks stayed where it was filled last
	return true


# ------------------------------------------------------------------ with our own paws

## Hands calls this while we look at a submarine in its dock. What we carry goes in with
## a click, also straight from the pack, and what we look at comes out with X.
func hands(h: Hands, ship: Ship) -> bool:
	if not ship.dives() or ship.berth != Ship.Berth.HELD:
		return false
	var p := h.player
	var id := of_item(p.held_item) if p.held == "item" else ""
	var why := why_not(ship, id) if id else ""
	if id.is_empty():
		id = _spare(ship)
	if why:
		h.prompt = why
	elif id:
		ship.outfit.point_at(id)
		h.keys = ""                     # the click is for this now, not for the rod or the axe
		h.prompt = "LMB  Fit the %s, %d of %d" % [spec(id).name.to_lower(), ship.fitted.size() + 1, sockets(ship)]
		if Controls.tapped("reel") and h._cooldown <= 0.0:
			h._cooldown = 0.4
			p.swing()
			var no := yard.buy(ship.id, "fit", {item_of(id): 1}, {"part": id})
			if no:
				h._say(no)
			return true
	var seen := looked_at(ship, p.eye(), p.look_basis() * Vector3.FORWARD)
	if seen.is_empty():
		return Controls.tapped("reel") and not why.is_empty()
	if id.is_empty():
		ship.outfit.point_at(seen)
	h.prompt += "    X  Take out the %s" % spec(seen).name.to_lower()
	if not Controls.tapped("take_down") or h._cooldown > 0.0:
		return false
	h._cooldown = 0.4
	var stay := why_keep(ship, seen)
	if stay.is_empty() and not Save.room_for({item_of(seen): 1}):
		stay = "Your pack is full"
	if stay:
		h._say(stay)
	else:
		p.swing()
		_put_away = seen
		yard.order(ship.id, "unfit", {"part": seen})
	return true


## A fitting in the pack that would go in, but not the one we just took out.
func _spare(ship: Ship) -> String:
	for id: String in ORDER:
		if id != _put_away and Save.count(item_of(id)) > 0 and why_not(ship, id).is_empty():
			return id
	return ""


## The fitting we look at, or "".
static func looked_at(ship: Ship, eye: Vector3, look: Vector3) -> String:
	var best := ""
	var least := 0.17
	for id: String in ship.fitted:
		var to := ship.outfit.spot(id, eye) - eye
		if to.length() > 4.2:
			continue
		var off := look.angle_to(to)
		if off < least:
			least = off
			best = id
	return best


# ------------------------------------------------------------------ sparks aboard

## Puts sparks in the jar and answers how many went in.
func pour(ship: Ship, sparks: float) -> float:
	if ship == null or not ship.has_fit("jar") or not is_finite(sparks) or sparks <= 0.0:
		return 0.0
	var got := minf(sparks, JAR - ship.sparks())
	ship.jar = clampf(ship.jar + got / JAR, 0.0, 1.0)
	return got


## Takes sparks out of the jar and answers how many there were.
func draw(ship: Ship, sparks: float) -> float:
	if ship == null or not is_finite(sparks) or sparks <= 0.0:
		return 0.0
	var got := minf(sparks, ship.sparks())
	if got > 0.0:
		ship.jar = clampf(ship.jar - got / JAR, 0.0, 1.0)
	return got


## How much sun reaches a point in the water, 0 to 1.
static func sun_at(world: World, at: Vector3) -> float:
	var deep := maxf(0.0, Ocean.height(at.x, at.z) - at.y)
	if deep > SUN_REACH or world.cover_at(at) > 0.2:
		return 0.0
	return maxf(0.0, Clock.sun()) * (1.0 - deep / SUN_REACH)


## How warm the water is: next to a smoker, or wherever somebody added a warm place.
static func warm_at(world: World, at: Vector3) -> float:
	var best := 0.0
	if at.y < -30.0:
		for c: Transform3D in world.scenery.chimneys:
			var off := at - c.origin
			if absf(off.x) < 8.0 and absf(off.z) < 8.0 and absf(off.y) < 11.0:
				best = maxf(best, 1.0 - smoothstep(3.5, 8.0, Vector2(off.x, off.z).length()))
	for place: Callable in warm_places:
		if place.is_valid():
			best = maxf(best, clampf(float(place.call(at)), 0.0, 1.0))
	return best


## What fills the jar where the ship is now, apart from a dock: [sparks a second, word].
func inflow(ship: Ship) -> Array:
	if not ship.has_fit("jar"):
		return [0.0, ""]
	var out := 0.0
	var words := PackedStringArray()
	if ship.berth == Ship.Berth.FREE:                               # its leaf stays rolled up at a dock
		var sun := sun_at(yard.world, ship.global_position + Vector3.UP) * SUN_MAKES
		if sun > 0.05:
			out += sun
			words.append("sun")
	var warm := warm_at(yard.world, ship.global_position) * WARM_MAKES
	if warm > 0.05:
		out += warm
		words.append("warm water")
	if ship.pedalling.size() > 0:
		out += FRIEND_MAKES * ship.pedalling.size()
		words.append("pedals")
	return [out, " and ".join(words)]


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left += TICK
	stirring.clear()
	if not Net.active or not multiplayer.is_server():
		return
	for ship: Ship in yard.ships.values():
		if not ship.dives():
			continue
		var free := ship.berth == Ship.Berth.FREE
		if free and ship.occupied():
			var pace := ship.motion.length()
			var charm := ship.has_fit("moss")
			if charm or pace > 3.6:
				stirring.append({"at": ship.global_position, "loud": not charm and pace > 3.6, "charm": charm and pace < 7.5, "heading": ship.motion})
		if ship.has_fit("jar"):
			_run(ship, free)


func _run(ship: Ship, free: bool) -> void:
	var before := ship.sparks()
	pour(ship, float(inflow(ship)[0]) * TICK)
	if ship.berth == Ship.Berth.HELD:
		if ship.jar < 0.999:
			pour(ship, yard._take_power.call(ship.dock, minf(DOCK_DRAW * TICK, JAR - ship.sparks())))
		return
	if not free:
		return
	var use := 0.0
	if ship.lamp:
		use += LAMP_USES
	if ship.crew[0] != 0 and ship.motion.length() > ship.top_speed(false) + 0.35:
		use += RUSH_USES
	if ship.has_fit("bubbles"):
		use += BUBBLES_USE * _breathing(ship)
	draw(ship, use * TICK)
	if before > 0.0 and ship.sparks() <= 0.0 and ship.crew[0] > 0:
		yard._result(ship.crew[0], 0, "The spark jar is empty. The pedals still work")


func _breathing(ship: Ship) -> int:
	var n := 0
	for p: Player in yard.world.players.values():
		var at := p.eye() if p.local else p.net_position + Vector3.UP * Player.EYE
		if at.distance_squared_to(ship.global_position) < AIR_REACH * AIR_REACH and yard.world.base.is_wet(at) and not ship.in_cabin(ship.rider(p.id)):
			n += 1
	return n


# ------------------------------------------------------------------ divers and fish

## A bubble pot nearby is as good as the surface.
func gives_air(at: Vector3) -> bool:
	for ship: Ship in yard.ships.values():
		if ship.has_fit("bubbles") and ship.berth == Ship.Berth.FREE and ship.global_position.distance_squared_to(at) < AIR_REACH * AIR_REACH:
			return true
	return false


## A fish minding its own business meets a ship: it darts off, or with moss it comes along.
func stir(f: Shoal.Fish, shoal: Shoal) -> void:
	for s: Dictionary in stirring:
		var off: Vector3 = f.pos - s.at
		var far := off.length_squared()
		if s.loud and far < 7.0:
			shoal._flee(f, s.at)
			return
		if s.charm and far < CHARM * CHARM and far > 2.0:
			# Beside the ship and a little ahead, each at its own place.
			var a := f.id * 2.4
			f.goal = s.at + Vector3(cos(a), 0.25 * sin(a * 1.7), sin(a)) * (2.3 + 0.7 * sin(f.id * 1.3)) + s.heading * 0.7
			f.goal_left = 1.2
			return
