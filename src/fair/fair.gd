class_name Fair
extends Node3D
## The ferris wheel and the arcade: src/fair. The world, the base, the paws and the players ask this one
## node, and it asks the part that knows.

const STEP := 0.25
const ASK_FRAMES := 5

var world: World
var wheel := FairWheel.new()
var arcade := Arcade.new()
var crowd := FairCrowd.new()
var _tick := 0.0
var _asked := {}                    # host: peer -> physics frame of their last request
var _again := 0.0


func _init() -> void:
	name = "Fair"
	process_priority = -5              # the wheel turns first, then everybody in it is drawn


func _ready() -> void:
	wheel.fair = self
	wheel.name = "Wheel"
	add_child(wheel)
	arcade.fair = self
	arcade.name = "Arcade"
	add_child(arcade)
	crowd.fair = self
	crowd.world = world
	add_child(crowd)
	Net.left.connect(func(peer: int, _who: String) -> void: _asked.erase(peer))


func reset() -> void:
	_asked.clear()
	wheel.reset()
	arcade.reset()
	crowd.reset()


func send_to(peer: int) -> void:
	arcade.send_to(peer)
	crowd.send_to(peer)


func pieces(kind: String) -> Array:
	world.neighbours.rooms.index()
	return world.neighbours.rooms.kinds.get(kind, [])


# ------------------------------------------------------------------ on the host

## From Base, twice a second.
func advance(p: Base.Piece) -> bool:
	return wheel.advance(p) if p.kind == FairData.WHEEL else arcade.advance(p)


func sparks(p: Base.Piece, wants: bool, draw: float) -> bool:
	return world.cafe.lively.sparks(p, wants, draw)


func changed(p: Base.Piece) -> bool:
	return world.cafe.lively.changed(p)


func _physics_process(delta: float) -> void:
	_again -= delta
	if not Net.active or not world.hosting:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = STEP
	for p: Base.Piece in pieces(FairData.WHEEL):
		wheel.tick(p)
	arcade.tick(STEP)


func by(who: Player, at: Vector3, reach := 4.4) -> bool:
	return (world.isles.player_pos(who) + Vector3.UP * 0.9).distance_to(at) < reach + (0.0 if who.local else 0.4)


## Coins go to somebody through the restaurant's own totals, so none is lost or paid twice.
func pay(peer: int, n: int, from: String) -> bool:
	var key := Cafe.key_of(peer)
	if n <= 0 or key.is_empty():
		return false
	world.cafe.earned[key] = int(world.cafe.earned.get(key, 0)) + n
	world.cafe.pay_out(peer, from)
	return true


func ask(id: int, what: String) -> void:
	_ask.rpc_id(1, id, what)


## The same while a button is held, not more often than that.
func ask_again(id: int, what: String, every: float) -> void:
	if _again <= 0.0:
		_again = every
		ask(id, what)


## A click on one of ours. Only known words, from close by.
@rpc("any_peer", "reliable", "call_local")
func _ask(id: int, what: String) -> void:
	if not multiplayer.is_server() or not Net.active or not (what in FairWheel.WHATS or what in Arcade.WHATS):
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	var p: Base.Piece = world.base.pieces.get(id)
	if who == null or p == null or who.frozen or who.asleep or who.swimming:
		return
	var frame := Engine.get_physics_frames()
	if frame < int(_asked.get(peer, -100)) + ASK_FRAMES and frame >= int(_asked.get(peer, -100)):
		return
	_asked[peer] = frame
	var no := "-"
	if p.kind == FairData.WHEEL and what in FairWheel.WHATS:
		no = wheel.ask(peer, p, what)
	elif p.kind in FairData.CABINETS and what in Arcade.WHATS:
		no = arcade.ask(peer, p, what)
	if no.is_empty():
		world.base._tell(p)
	elif no != "-":
		_no.rpc_id(peer, no)


@rpc("authority", "reliable", "call_local")
func _no(words: String) -> void:
	world.base.said.emit(words)


static func why_keep(p: Base.Piece) -> String:
	if p.kind == FairData.WHEEL and FairWheel.jar(p) > 0:
		return "Take the coins out of the jar first"
	if p.kind in FairData.CABINETS and FairData.coins(p) > 0:
		return "Empty the coin box first"
	return ""


# ------------------------------------------------------------------ paws and players

## Before friends: while we play, every key is the game's.
func first(h: Hands) -> bool:
	return arcade.playing_hands(h)


## After friends: while we sit in an acorn.
func riding(h: Hands) -> bool:
	return wheel.riding_hands(h)


## Looking at one of ours, or at somebody in the queue.
func hands(h: Hands, p: Base.Piece) -> bool:
	if (p == null or not p.kind in FairData.KINDS) and wheel.people(h):
		return true
	if p == null or not p.kind in FairData.KINDS or h.player.held in ["brush", "bucket", "paper_roller"] or h.player.swimming:
		return false
	var bare := h.player.held == "hammer" and h.builder.kind.is_empty() and not Controls.tapped("interact")
	if h.player.building() and not bare and not Controls.tapped("interact"):
		return false
	if p.kind == FairData.WHEEL:
		wheel.hands(h, p)
	else:
		arcade.hands(h, p)
	if bare:
		h.keys = "RMB  Pieces    X  Take away"
		return false
	return true


## True when our feet stay where they are.
func holds(p: Player, delta: float) -> bool:
	wheel.mind_paws(p)
	return arcade.holds(p, delta)


func keeps(p: Player) -> bool:
	return wheel.keeps(p)


## Somebody else who rides or plays is drawn where the wheel is, not where their last word was.
func carry(p: Player) -> void:
	var w := wheel.ridden(p)
	if w != null:
		p.global_position = FairWheel.seat(w, world.together.snug.side_of(p.id))


## Where our own body is drawn, and our eyes with it.
func drawn(p: Player, at: Vector3) -> Vector3:
	var w := wheel.ridden(p)
	return FairWheel.seat(w, world.together.snug.side_of(p.id)) if w != null else at


## The last word on where our eyes are.
func view(p: Player, delta: float) -> void:
	arcade.lean(p, delta)


## The thing in the paw is hidden while both paws are on a cabinet.
func draw(p: Player) -> bool:
	return arcade.plays(p.id)


# ------------------------------------------------------------------ how they look

func furnish(p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	if p.kind == FairData.WHEEL:
		WheelLooks.furnish(world.base, p, root, body)
	else:
		ArcadeLooks.furnish(world.base, p, root, body)


func _process(delta: float) -> void:
	if not Net.active or world.base == null:
		return
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else Vector3.ZERO
	for p: Base.Piece in pieces(FairData.WHEEL):
		wheel.view(p, eye, delta)
	arcade.view(eye, delta)
