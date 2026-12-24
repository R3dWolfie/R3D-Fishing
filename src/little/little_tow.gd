class_name LittleTow
extends Node3D
## One of them with a rope round its middle, in front of the Willow or the Coconut. The ship goes
## half as fast again, and whoever steers it steers as always. Where it swims follows from where
## the ship is drawn, so the rope never stretches or shakes.

const FASTER := 1.5
const KINDS := [Ship.WILLOW, Ship.COCONUT]
const BOW := {Ship.WILLOW: Vector3(0, 0.52, -3.95), Ship.COCONUT: Vector3(0, 0.35, -2.95)}
const APART := {Ship.WILLOW: 0.10, Ship.COCONUT: 1.28}       # how far left and right of that the ropes are tied
const SLACK := 3.1                      # metres of rope in front of the bow, behind its tail
const REACH := 26.0                     # from us to the ship it's asked to pull

var little: Little
var _ropes: Array[MeshInstance3D] = []
var _loops: Array[MeshInstance3D] = []
static var _aside := {}                 # ship -> which way round something in front it went last


func _ready() -> void:
	name = "Tow"
	if Net.dedicated:
		return
	var k := MeshKit.new()
	k.rod(Vector3.ZERO, Vector3.FORWARD, 1.0, 1.0, 7, LittleNest.ROPE)
	var stick := k.commit()
	k = MeshKit.new()
	k.hoop(Vector3.ZERO, 1.0, 0.055, LittleNest.ROPE, Basis(Vector3.RIGHT, PI * 0.5), 26, 7)
	k.hoop(Vector3(0, 0, 0.09), 1.0, 0.05, LittleNest.ROPE.darkened(0.12), Basis(Vector3.RIGHT, PI * 0.5), 26, 7)
	k.soften()
	var loop := k.commit()
	for i in 9:
		var mi := MeshInstance3D.new()
		mi.mesh = loop if i < 3 else stick
		mi.material_override = Scenery.material()
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.hide()
		add_child(mi)
		(_loops if i < 3 else _ropes).append(mi)


func hide_all() -> void:
	for mi: MeshInstance3D in _loops + _ropes:
		mi.hide()


## How much faster that ship goes just now.
static func help(ship: Ship) -> float:
	if ship.yard == null or ship.kind not in KINDS:
		return 1.0
	for one in ship.yard.world.little.ones:
		if int(one.record.pulls) == ship.id and one.doing == LittleOne.Do.PULL:
			return FASTER
	return 1.0


## Host: whoever steers a ship whistles, and one of them comes with a rope. The second time it lets go.
func whistled(who: Player, ship: Ship) -> String:
	for one in little.ones:
		if int(one.record.pulls) == ship.id:
			one.drop_rope()
			return "%s lets go of the rope" % LittleHands._called(one)
	var best := next(ship)
	if best == null:
		return ""
	var why := little._told(who, best, "pull")
	return why if why else "%s takes the rope" % LittleHands._called(best)


## The one that would come: the nearest that has nothing else to do. The bigger ones have other uses.
func next(ship: Ship) -> LittleOne:
	var best: LittleOne = null
	var least := 420.0
	for one in little.ones:
		if one.small() or int(one.record.pulls) > 0 or not one.record.lies.is_empty() or one.doing in [LittleOne.Do.OUT, LittleOne.Do.CARRY]:
			continue
		var far := one.at.distance_to(ship.global_position) + 100.0 * float(one.carries()) + 100.0 * float(one.big())
		if one.at.distance_to(ship.global_position) < 420.0 and far < least + 200.0 and (best == null or far < least):
			best = one
			least = far
	return best


## A line under what E does at the helm, while the ship lies still and one of them could pull it.
func words(ship: Ship) -> String:
	if ship.kind not in KINDS or ship.berth != Ship.Berth.FREE or Vector2(ship.motion.x, ship.motion.z).length() > 0.6:
		return ""
	for one in little.ones:
		if int(one.record.pulls) == ship.id:
			return "\nH  Let go of the rope"
	var one := next(ship)
	return "" if one == null else "\nH  Whistle for %s to pull" % (one.title() if one.title() else "the little one")


## Which ship somebody means: the one they're on, or the nearest that isn't at its dock.
func ship_for(who: Player) -> Ship:
	var on := little.world.shipyard.aboard(who.id)
	if on != null:
		return on if on.kind in KINDS and on.berth == Ship.Berth.FREE else null
	var best: Ship = null
	var least := REACH
	for ship: Ship in little.world.shipyard.ships.values():
		var far := ship.global_position.distance_to(Together.where(who))
		if ship.kind in KINDS and ship.berth == Ship.Berth.FREE and far < least:
			best = ship
			least = far
	return best


## Where its head is in front of the ship: as far ahead as its own length and a bit of rope. If
## there's a pier or land there it goes a little to one side.
static func spot(one: LittleOne, ship: Ship, at: Transform3D) -> Transform3D:
	var h := one.shape.h
	var long := one.shape.back + one.shape.fan * 0.8 + SLACK
	var bow: Vector3 = BOW.get(ship.kind, Vector3(0, 0, -3))
	var from := at * bow
	var lead := clampf(-ship.spin * 0.55, -0.5, 0.5)
	var last: float = _aside.get(ship.id, 0.0)
	for turn: float in [last, 0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		var way := (at.basis * Vector3.FORWARD).rotated(Vector3.UP, lead + turn)
		way.y = 0.0
		way = way.normalized()
		var to := from + way * long
		to.y = minf(at.origin.y + (0.0 if ship.dives() else h * 0.1), h * 0.25) if ship.dives() else h * 0.22
		if _open(one.little.world, to, h) and _open(one.little.world, from + way * long * 0.5, h) or turn == -1.6:
			_aside[ship.id] = turn
			return Transform3D(Basis.looking_at(way, Vector3.UP), to)
	return at


static func _open(world: World, p: Vector3, h: float) -> bool:
	return world.terrain.height(p.x, p.z) < p.y - h * 1.1 and world.base.is_wet(Vector3(p.x, minf(p.y, -0.4), p.z)) \
		and not world.base.slots.has(Base.key(Pieces.cell_of(Vector3(p.x, Scenery.DECK + 0.2, p.z)), 0)) and (p.y < -2.5 or Reef.pier_distance(Vector2(p.x, p.z)) > h + 0.4)


## On screen. False while there's no such ship here yet.
func draw(one: LittleOne, delta: float) -> bool:
	var ship: Ship = little.world.shipyard.ships.get(int(one.record.pulls))
	if ship == null:
		return false
	var body := one.body
	var at := ship.drawn()
	var to := spot(one, ship, Transform3D(Basis(Vector3.UP, ship.get_global_transform_interpolated().basis.get_euler().y), at.origin))
	if one.seen.distance_to(to.origin) > 9.0:
		one.seen = to.origin
		one.seen_yaw = to.basis.get_euler().y
	var before := one.seen
	one.seen = one.seen.lerp(to.origin, 1.0 - exp(-5.0 * delta))
	one.seen_yaw = lerp_angle(one.seen_yaw, to.basis.get_euler().y, 1.0 - exp(-4.0 * delta))
	one._pace = lerpf(one._pace, before.distance_to(one.seen) / maxf(delta, 0.001), 1.0 - exp(-5.0 * delta))
	one._mood(delta, false)
	body.flare = lerpf(body.flare, 0.35, 1.0 - exp(-4.0 * delta))
	var wave := Ocean.height(one.seen.x, one.seen.z) * smoothstep(-1.5, 0.0, one.seen.y) * 0.7
	body.global_transform = Transform3D(Basis(Vector3.UP, one.seen_yaw) * Basis(Vector3.BACK, clampf(-ship.spin * 0.4, -0.3, 0.3)), one.seen + Vector3.UP * wave)
	body.fins = LittleBody.Fins.SWIM
	body.pace = clampf(0.3 + one._pace / 9.0, 0.3, 1.0)
	body.follow(delta)
	_rope(one, ship, at)
	return true


## Two ropes from the loop behind its neck fins to the bow, a little slack when it stands still.
func _rope(one: LittleOne, ship: Ship, at: Transform3D) -> void:
	if _loops.is_empty():
		return
	var s := one.shape.h * 1.75
	var on := one.body.on_back(s)
	var thick := one.shape.thick(s / one.shape.back) * one.shape.h
	var loop := _loops[one.n]
	loop.show()
	loop.global_transform = Transform3D(on.basis.scaled_local(Vector3(thick * one.shape.wide * 1.04, thick * one.shape.high * 1.12, 1.0)), on.origin - on.basis.y * one.shape.top(s) * 0.96)
	for i in 2:
		var side := i * 2.0 - 1.0
		var from := loop.global_position + on.basis.x * side * thick * one.shape.wide * 1.02
		var rope := _ropes[one.n * 2 + i]
		var bow: Vector3 = at * ((BOW.get(ship.kind, Vector3.ZERO) as Vector3) + Vector3(side * float(APART.get(ship.kind, 0.1)), 0, 0))
		var way := bow - from
		rope.show()
		var dip := Vector3.DOWN * 0.02 * (1.0 - smoothstep(0.3, 1.5, ship.motion.length()))
		rope.global_transform = Transform3D(Basis.looking_at(way.normalized() + dip, Vector3.UP).scaled_local(Vector3(0.035, 0.035, way.length())), from)
