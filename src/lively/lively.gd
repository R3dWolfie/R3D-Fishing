class_name Lively
extends Node3D
## The evening things of a restaurant, on the host and on every computer: src/lively. Each one has a
## file of its own that knows its rules and its looks. What they need of each other is here:
## sparks, what somebody asks for with a click, and the few places the restaurant asks.

const TICK := 0.5
const PATIENT := 3                  # looks without sparks before something stops
const SAVES_UP := 5.0               # looks' worth of sparks before it goes on, so it doesn't flicker
const REACH := 4.4
const ASK_FRAMES := 5
const WHATS := ["switch", "crank", "toss", "neon", "song", "hush", "wash"]

var cafe: Cafe
var train := SushiTrain.new()
var popcorn := Popcorn.new()
var neon := NeonSign.new()
var jukebox := Jukebox.new()
var washer := Washer.new()
var fridge := BigFridge.new()
var _asked := {}                    # host: peer -> physics frame of their last request
var _drawings := 0


func _init() -> void:
	name = "Lively"
	Works.join(LivelyData.POPCORN, Popcorn.Face.new())


func _ready() -> void:
	process_priority = 63             # after the paws and the music have moved everybody
	for row: Array in [[train, "Train"], [popcorn, "Popcorn"], [neon, "Neon"], [jukebox, "Jukebox"], [washer, "Washer"], [fridge, "Fridge"]]:
		row[0].set("lively", self)
		row[0].set("cafe", cafe)
		(row[0] as Node).name = row[1]
		add_child(row[0])
	Net.left.connect(func(peer: int, _who: String) -> void:
		_asked.erase(peer)
		washer.forget(peer))
	Settings.changed.connect(func(which: String) -> void:
		if which == "labels":
			neon.redraw_all())


func reset() -> void:
	_asked.clear()
	train.reset()
	popcorn.reset()
	neon.reset()
	jukebox.reset()
	washer.reset()


func send_to(peer: int) -> void:
	washer.send_to(peer)


func pieces(kind: String) -> Array:
	cafe.world.neighbours.rooms.index()
	return cafe.world.neighbours.rooms.kinds.get(kind, [])


## The ones of a kind that belong to a restaurant.
func of_place(kind: String, id: int) -> Array:
	return pieces(kind).filter(func(p: Base.Piece) -> bool: return cafe.place_of(p) == id)


# ------------------------------------------------------------------ sparks

## Host, twice a second: takes what it needs. True while there are enough.
func sparks(p: Base.Piece, wants: bool, draw := 0.0) -> bool:
	var need: float = (draw if draw > 0.0 else float(LivelyData.DRAW[p.kind])) * TICK
	var low: bool = p.data.get("low", false)
	var was: bool = p.parts.get("fed_sparks", false)
	var on := false
	if wants:
		var bank := float(p.parts.get("bank", 0.0)) + Power.take(p.id, need)
		var dry := int(p.parts.get("dry", 0))
		if bank >= need * (SAVES_UP if low else 0.98):
			on = true
			low = false
			dry = 0
			bank -= need
		elif not low:
			dry += 1
			on = was and dry < PATIENT      # the grid adds up once a second
			low = dry >= PATIENT
		p.parts["bank"] = minf(bank, need * SAVES_UP * 1.5)
		p.parts["dry"] = dry
	else:
		low = false
		p.parts["dry"] = 0
		p.parts["bank"] = minf(float(p.parts.get("bank", 0.0)), need)
	p.parts["fed_sparks"] = on
	if low != bool(p.data.get("low", false)):
		p.data["low"] = low
		p.parts["low_changed"] = true
	return on


## Did it run low, or get enough again, since the last look?
func changed(p: Base.Piece) -> bool:
	return p.parts.erase("low_changed")


## Why it has no sparks, in one line, or "". The same on every computer.
static func why(power: Power, p: Base.Piece) -> String:
	var grid: Power.Grid = power._grid_of.get(p.id) if Power.available() else null
	if grid == null or not PowerWords.supplied(grid):
		if not Ideas.has("first_sparks"):
			return "It needs sparks. See First sparks in Ideas"
		return "It needs sparks. Put something that makes them close by"
	if PowerWords._switched_off(power, grid):
		return "The switch has this grid off"
	if PowerWords._why_dark(power, grid):
		return "The grid is out of sparks"
	return "There are too few sparks for it right now" if p.data.get("low", false) else ""


# ------------------------------------------------------------------ on the host

## From Base, twice a second. True when the others need to hear about it.
func advance(p: Base.Piece) -> bool:
	match p.kind:
		LivelyData.STATION: return train.advance(p)
		LivelyData.POPCORN: return popcorn.advance(p)
		LivelyData.NEON: return neon.advance(p)
		LivelyData.JUKEBOX: return jukebox.advance(p)
		LivelyData.WASHER: return washer.advance(p)
		LivelyData.FRIDGE: return fridge.advance(p)
	return false


## Four times a second, with the restaurants.
func tick(delta: float) -> void:
	train.tick()
	popcorn.tick(delta)
	jukebox.tick(delta)
	washer.tick(delta)


## How much sooner the next guests come: a lit sign in the evening.
func pull(s: CafeSite) -> float:
	return neon.pull(s)


## How much longer somebody waits without a yawn.
func patience(v: Dictionary) -> float:
	return popcorn.patience(v)


func hearts(v: Dictionary) -> float:
	return jukebox.hearts(v)


# ------------------------------------------------------------------ asking

func ask(id: int, what: String, data: Variant = null) -> void:
	_ask.rpc_id(1, id, what, data)


## A click on one of them. Only known words, from close by, with paws free.
@rpc("any_peer", "reliable", "call_local")
func _ask(id: int, what: String, data: Variant) -> void:
	if not multiplayer.is_server() or not Net.active or not what in WHATS:
		return
	var peer := Net.sender()
	var who: Player = cafe.world.players.get(peer)
	if who == null or who.frozen or who.asleep or who.swimming:
		return
	var frame := Engine.get_physics_frames()
	if frame < int(_asked.get(peer, -100)) + ASK_FRAMES and frame >= int(_asked.get(peer, -100)):
		return
	_asked[peer] = frame
	if what == "toss":
		popcorn.toss(peer, who)
		return
	var p: Base.Piece = cafe.world.base.pieces.get(id)
	if p == null or not p.kind in LivelyData.KINDS:
		return
	if not cafe._by(who, p.pos + Vector3.UP * 0.9, REACH):
		_no.rpc_id(peer, "Come closer")
		return
	var no := _do(peer, p, what, data)
	if no.is_empty():
		cafe.world.base._tell(p)
	elif no != "-":
		_no.rpc_id(peer, no)


## "" when something changed, "-" when nothing did, else why not.
func _do(peer: int, p: Base.Piece, what: String, data: Variant) -> String:
	match what:
		"switch":
			if not p.kind in [LivelyData.STATION, LivelyData.NEON]:
				return "-"
			p.data["off"] = not p.data.get("off", false)
			advance(p)
			return ""
		"crank":
			return popcorn.crank(p) if p.kind == LivelyData.POPCORN else "-"
		"neon":
			return neon.write(peer, p, data) if p.kind == LivelyData.NEON else "-"
		"song":
			return jukebox.choose(p, data) if p.kind == LivelyData.JUKEBOX else "-"
		"hush":
			return jukebox.stop(p) if p.kind == LivelyData.JUKEBOX else "-"
		"wash":
			return washer.put(peer, p) if p.kind == LivelyData.WASHER else "-"
	return "-"


@rpc("authority", "reliable", "call_local")
func _no(words: String) -> void:
	cafe.world.base.said.emit(words)


# ------------------------------------------------------------------ things that change hands

func near(peer: int, p: Base.Piece, lane: String, spot: int) -> bool:
	var who: Player = cafe.world.players.get(peer)
	if who == null or p == null or who.sitting or who.frozen or who.asleep or who.swimming:
		return false
	if lane == LivelyData.WAGON:
		return train.near(who, p, spot)
	return p.kind == LivelyData.POPCORN and cafe._by(who, p.pos + Vector3.UP)


func apply(peer: int, p: Base.Piece, action: String, lane: String, item: String, spot: int, reply: Dictionary) -> String:
	var who: Player = cafe.world.players[peer]
	var trayed := who.held_item == CafeData.TRAY
	if action == "serve" and who.held_item != item and not (trayed and lane == LivelyData.WAGON):
		return "Hold it in your paws"
	return train.apply(peer, p, action, item, spot, reply, trayed) if lane == LivelyData.WAGON else popcorn.apply(peer, p, action, item, reply)


static func why_keep(p: Base.Piece) -> String:
	if SushiTrain.loaded(p):
		return "Take the plates off the wagons first"
	return ""


static func add_refund(p: Base.Piece, cost: Dictionary) -> void:
	if p.kind == LivelyData.POPCORN:
		Popcorn.add_refund(p, cost)


## The length of a day changed: every time in it moves along.
static func shift(d: Dictionary, by: float) -> void:
	for key: String in ["run", "pop", "juke", "dish"]:
		var row: Variant = d.get(key)
		if row is Dictionary:
			for time: String in ["at", "since", "until"]:
				if float(row.get(time, 0.0)) > 0.0:
					row[time] = float(row[time]) + by
	if d.has("lit_at"):
		d["lit_at"] = float(d.lit_at) + by
	for one: Variant in d.get("ride", []):
		if one is Dictionary and one.has("at"):
			one["at"] = float(one.at) + by


# ------------------------------------------------------------------ paws

## True when the piece used the keys.
func hands(h: Hands, p: Base.Piece) -> void:
	h.keys = ""
	match p.kind:
		LivelyData.POPCORN: popcorn.hands(h, p)
		LivelyData.NEON: neon.hands(h, p)
		LivelyData.JUKEBOX: jukebox.hands(h, p)
		LivelyData.WASHER: washer.hands(h, p)
		LivelyData.FRIDGE: fridge.hands(h, p)
		_: train.hands(h, p)


## Something of ours in the paws, and nothing to use it on.
func held(h: Hands) -> bool:
	return popcorn.held(h)


# ------------------------------------------------------------------ how they look

func furnish(p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var base := cafe.world.base
	match p.kind:
		LivelyData.STATION, LivelyData.RAIL, LivelyData.CORNER:
			base._mesh(root, LivelyLooks.cached("body " + p.kind, func(k: MeshKit) -> void:
				TrainLooks._counter(k, p.kind)
				if p.kind == LivelyData.STATION:
					TrainLooks._signal(k)))
			TrainLooks.solid(base, p, body)
			if p.kind == LivelyData.STATION:
				train.furnish(p, root)
		LivelyData.POPCORN: popcorn.furnish(p, root, body)
		LivelyData.NEON: neon.furnish(p, root, body)
		LivelyData.JUKEBOX: jukebox.furnish(p, root, body)
		LivelyData.WASHER: washer.furnish(p, root, body)
		LivelyData.FRIDGE: fridge.furnish(p, root, body)


func dress(p: Base.Piece, was: Dictionary) -> void:
	match p.kind:
		LivelyData.STATION: train.dress(p)
		LivelyData.POPCORN: popcorn.dress(p, was)
		LivelyData.NEON: neon.dress(p, was)
		LivelyData.JUKEBOX: jukebox.dress(p, was)
		LivelyData.WASHER: washer.dress(p, was)
		LivelyData.FRIDGE: fridge.dress(p, was)


func _process(delta: float) -> void:
	if not Net.active or cafe.world.base == null:
		return
	jukebox.sync()
	if Net.dedicated or cafe.world.me == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	train.view(eye, delta)
	popcorn.view(eye, delta)
	neon.view(eye, delta)
	jukebox.view(eye, delta)
	washer.view(eye, delta)
	fridge.view(eye, delta)
