class_name Outings
extends Node3D
## Cosy things to do outside: snow, a barrel sauna and zip lines. The world, the paws, the players and
## the base ask this one node, and it asks the parts.

const KINDS := [Sauna.KIND, ZipLines.KIND]            # pieces that belong to one of them

var world: World
var snow := Snow.new()
var sauna := Sauna.new()
var zips := ZipLines.new()


func _init() -> void:
	name = "Outings"
	process_priority = 63                  # after the critters have moved, and after what they play
	process_physics_priority = 6


func _ready() -> void:
	for part: Node in [snow, sauna, zips]:
		part.set("outings", self)
		add_child(part)


func reset() -> void:
	snow.reset()
	sauna.reset()
	zips.reset()


func save_state() -> Dictionary:
	return {"snow": snow.save_state()}


func load_state(data: Variant) -> void:
	var state: Dictionary = data if data is Dictionary else {}
	snow.load_state(state.get("snow"))


func send_to(peer: int) -> void:
	snow.send_to(peer)
	sauna.send_to(peer)
	zips.send_to(peer)


# ------------------------------------------------------------------ paws and players

## Before friends: while both paws are taken or we ride on something.
func first(h: Hands, delta: float) -> bool:
	return zips.first(h, delta) or snow.first(h, delta)


## After friends, before everything that stands about.
func hands(h: Hands, delta: float) -> bool:
	return snow.hands(h, delta) or sauna.hands(h, delta) or zips.hands(h, delta)


## And at the very end, when nothing else was there to look at.
func ground(h: Hands) -> bool:
	return snow.ground(h)


## The line above the hotbar.
func keys(p: Player) -> String:
	return snow.keys(p)


## True when we go where something takes us, so the player doesn't walk.
func riding(p: Player, delta: float) -> bool:
	if not zips.riding(p, delta) and not snow.sleds.riding(p, delta):
		return false
	if Controls.tapped("lamp") and not p.frozen:
		p.lamp = not p.lamp
		Sfx.play("click", -6.0)
	return true


func steer(p: Player, move: Vector2, delta: float) -> Vector2:
	return snow.steer(p, move, delta)


func paws(who: Player, want: Array[Vector3], sure: Array) -> void:
	snow.paws_at(who, want, sure)
	snow.sleds.paws_at(who, want, sure)
	zips.paws_at(who, want, sure)


## The last word on where our eyes are.
func view(p: Player, delta: float) -> void:
	snow.sleds.view(p, delta)
	zips.view(p, delta)


## The thing in the paw is hidden while they are busy with one of ours.
func draw(p: Player) -> bool:
	return snow.draws(p) or snow.sleds.on(p.id) != null or zips.riders.has(p.id)


## Everything of ours that moves, for tests/facing.gd.
static func shapes() -> Dictionary:
	var out := {"snowball": SnowLooks.handful(), "big snowball": SnowLooks.rolled(), "snow feet": SnowLooks.feet(), "snow twigs": SnowLooks.arms(), "snow buttons": SnowLooks.buttons(),
		"snow carrot": SnowLooks.carrot(), "snow dab": SnowLooks.dab(), "snow crumb": SnowLooks.crumb(), "tray": SnowLooks.tray(), "sauna fire": SaunaLooks.fire(), "sauna embers": SaunaLooks.embers(),
		"sauna lamp": SaunaLooks.lamp(true), "sauna puff": SaunaLooks.puff(), "red cheek": Rosy._mesh(), "zip handle": ZipLooks.handle(false), "zip handle for two": ZipLooks.handle(true),
		"zip wheel": ZipLooks.wheel(), "zip ring": ZipLooks.own_ring(), "zip cushion": ZipLooks.pad(), "zip rope": ZipLooks.line(ZipCourse.between(Vector3(0, 9, 0), Vector3(30, 0, 8)))}
	for ears in SnowLooks.EARS.size():
		out["snow body %d" % ears] = SnowLooks.body(ears)
		out["snow head %d" % ears] = SnowLooks.head(ears)
		out["snow face %d" % ears] = SnowLooks.face(ears, ears % 2 == 0)
	return out


# ------------------------------------------------------------------ the base and the neighbours

static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	match p.kind:
		Sauna.KIND: SaunaLooks.furnish(base, p, root, body)
		ZipLines.KIND: ZipLooks.furnish(base, p, root, body)


## Taken down, whatever is in it comes along.
static func add_refund(p: Base.Piece, cost: Dictionary) -> void:
	if p.kind == Sauna.KIND:
		var wood := floori(Sauna.burns_for(p.data) / float(Sauna.FUEL.wood))
		if wood > 0:
			cost["wood"] = int(cost.get("wood", 0)) + wood


## Why it can't come along on a ship.
static func ashore(kind: String) -> String:
	return Sauna.ABOARD if kind == Sauna.KIND else ZipLines.ABOARD


## It doesn't rain in there: how high the roof is over this column of cells.
func roof(column: Vector2i) -> float:
	var high := -120.0
	world.neighbours.rooms.index()
	for p: Base.Piece in world.neighbours.rooms.kinds.get(Sauna.KIND, []):
		var cell := Pieces.cell_of(p.pos + Vector3.UP * 0.2)
		if Vector2i(cell.x, cell.z) == column:
			high = maxf(high, p.pos.y + SaunaLooks.CY)
	return high


## Is this neighbour with one of us right now? Then Neighbours leaves them alone.
func keeps(id: int) -> bool:
	return sauna.keeps(id)


## Host: somewhere nicer to be than where their day would send them.
func invite(id: int, stage: String, at: Vector3) -> bool:
	return sauna.invite(id, stage, at)


## Host: a neighbour's way that goes down a rope, or {}.
func shortcut(from: Vector3, to: Vector3, job: String, target: int, face: Vector3) -> Dictionary:
	return zips.shortcut(from, to, job, target, face)


func _process(delta: float) -> void:
	if not Net.active or Net.dedicated:
		return
	snow.pose(delta)
	snow.arms()
	sauna.pose(delta)
	zips.pose(delta)
