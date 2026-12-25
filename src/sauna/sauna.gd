class_name Sauna
extends Node3D
## The barrel sauna. Wood goes in the stove, water on the stones makes steam, up to four sit in it and
## get rosy cheeks. Then into the sea: that keeps you warm for a long time.
##
## How hot one is follows from three numbers in its piece and the world's clock, so nothing is sent
## while it warms up. The host keeps who sits where and how rosy they are.

const KIND := SaunaLooks.KIND
const PIECES := {
	"barrel_sauna": {"name": "Barrel sauna", "tab": "Garden", "slot": "free", "cost": {"plank": 18, "stone": 8, "copper": 3, "glass": 1}, "size": Vector3(2.98, 3.00, 3.46), "dry": true,
		"about": "Light the stove, pour water on the stones, sit in the steam. Then jump in the sea and stay warm for long"},
}
const IDEAS := {
	"sauna": {"name": "Barrel sauna", "price": 110, "branch": "Garden", "card": Vector2i(1, 1), "pieces": ["barrel_sauna"],
		"about": "Steam for four, and warm for long after a dip in the sea", "tip": "Put the barrel near the water. It wants wood in the stove and a can of water for the stones"},
}
const ABOARD := "It would roll off the deck in the first wave"

const FUEL := {"wood": 80.0, "charcoal": 160.0}
const FUEL_MOST := 480.0
const WARMS := 26.0                  # seconds until it's two thirds of the way
const COOLS := 85.0
const HOT := 0.35                    # from here on it does you good, and neighbours come
const STONES_HOT := 0.45             # and from here water turns to steam
const STEAM := 26.0                  # seconds one splash lasts
const SEATS := 4
const REACH := 4.6
const GLOWS := 34.0                  # seconds in the heat until you're warm right through
const GLOW_STEAM := 2.2              # how much faster in steam
const FADES := 170.0                 # and how long your cheeks stay red
const WARM_IN := 300.0               # seconds of warmth from sitting there
const WARM_SEA := 900.0              # and from the jump in the sea after it
const PLUNGE := 0.45                 # this rosy it still counts
const STAY := Vector2(55.0, 95.0)    # how long a neighbour stays
const FAR := 46.0                    # and how far they come for it

var outings: Outings
var world: World
var seats := {}                      # piece id -> [who, who, who, who]. A player, a neighbour below zero, or 0
var glow := {}                       # who -> [how rosy, when, does it still grow]
var _guests := {}                    # host: neighbour -> {piece, seat, until, phase}
var _asked := {}                     # host: peer -> when
var _said := {}
var _tick := 0.0
var _was_wet := false
var _through := false                # told that we're warm right through
var _out_at := -99.0
var _made := {}                      # piece id -> what's drawn there: {node, fire, embers, lamp, steam, smoke, light, hum}
var _puffs := {}                     # who -> the steam that comes off them
var _bodies: Array = []              # critters we bent, to be put right
var _cleared := []                   # where no grass comes through the floor


func _init() -> void:
	name = "Sauna"


func _ready() -> void:
	world = outings.world
	Net.left.connect(func(peer: int, _who: String) -> void: _asked.erase(peer))
	Net.roster_changed.connect(_people_changed)


func reset() -> void:
	seats.clear()
	glow.clear()
	_guests.clear()
	_asked.clear()
	_said.clear()
	_through = false
	for row: Dictionary in _made.values():
		if is_instance_valid(row.root):
			row.root.queue_free()
	_made.clear()
	for node: Variant in _puffs.values():
		if is_instance_valid(node):
			node.queue_free()
	_puffs.clear()
	_bodies.clear()


func _people_changed() -> void:
	for id: int in seats:
		for n in SEATS:
			if seats[id][n] > 0 and not Net.roster.has(seats[id][n]):
				seats[id][n] = 0
	for who: int in glow.keys():
		if who > 0 and not Net.roster.has(who):
			glow.erase(who)


func send_to(peer: int) -> void:
	for id: int in seats:
		_seats_are.rpc_id(peer, id, seats[id])
	for who: int in glow:
		_glow_is.rpc_id(peer, who, glow[who][0], glow[who][1], glow[who][2])


# ------------------------------------------------------------------ how hot it is

static func _num(d: Dictionary, key: String, otherwise := 0.0) -> float:
	var v: Variant = d.get(key, otherwise)
	return float(v) if (v is float or v is int) and is_finite(v) else otherwise


## 0 to 1, from how hot it was when somebody last put wood in, since when and until when it burns.
static func heat(d: Dictionary, now := Clock.now) -> float:
	var from := clampf(_num(d, "heat"), 0.0, 1.0)
	var at := minf(_num(d, "lit", -9999.0), now)
	var until := minf(_num(d, "until", -9999.0), at + FUEL_MOST)
	if until > at:
		from = 1.0 - (1.0 - from) * exp(-(minf(now, until) - at) / WARMS)
	return from * exp(-maxf(0.0, now - maxf(until, at)) / COOLS)


static func burns_for(d: Dictionary, now := Clock.now) -> float:
	return clampf(minf(_num(d, "until", -9999.0), minf(_num(d, "lit", -9999.0), now) + FUEL_MOST) - now, 0.0, FUEL_MOST)


## How thick the steam is.
static func steam(d: Dictionary, now := Clock.now) -> float:
	var since := now - _num(d, "splash", -9999.0)
	return smoothstep(0.0, 1.6, since) * (1.0 - smoothstep(STEAM * 0.45, STEAM, since)) if since >= 0.0 else 0.0


## How rosy somebody is right now.
func rosy(who: int) -> float:
	var row: Array = glow.get(who, [])
	if row.is_empty():
		return 0.0
	var since := maxf(0.0, Clock.now - float(row[1]))
	return clampf(float(row[0]) - since / FADES, 0.0, 1.0) if not row[2] else float(row[0])


func piece_of(who: int) -> int:
	for id: int in seats:
		if who in seats[id]:
			return id
	return 0


func _spot(p: Base.Piece, n: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, p.yaw), p.pos) * Transform3D(Basis(Vector3.UP, SaunaLooks.looks(n)), SaunaLooks.seat(n))


## In front of the doorway, on the step.
static func door(p: Base.Piece, out := 0.62) -> Vector3:
	return p.pos + Vector3(0, 0, SaunaLooks.PORCH + out).rotated(Vector3.UP, p.yaw)


# ------------------------------------------------------------------ our own paws

func hands(h: Hands, _delta: float) -> bool:
	var p := h.player
	var mine := piece_of(p.id)
	if mine != 0 and p.sitting:
		return _inside(h, world.base.pieces.get(mine))
	if p.sitting or p.asleep or p.riding != null or p.boat() != null:
		return false
	var at := _aimed(h)
	if at == null:
		return false
	if p.building():
		return false                          # X takes it away, that's the hammer's
	h.prompt = SaunaWords.state(at)
	if _tend(h, at):
		return true
	var free := _free_seat(at, h)
	if free < 0:
		h.prompt = h.prompt.get_slice("\n", 0) + ". Every seat is taken" + h.prompt.trim_prefix(h.prompt.get_slice("\n", 0))
	else:
		h.prompt += ("    " if h.prompt.contains("\n") else "\n") + "E  Sit down"
		if Controls.tapped("interact"):
			_ask_sit.rpc_id(1, at.id, free)
	return true


## The barrel we look at. Looking in through the open door counts too, there's only air to hit there.
func _aimed(h: Hands) -> Base.Piece:
	var hit := h.aimed_piece()
	if hit != null:
		return hit if hit.kind == KIND else null
	var eye := h.player.eye()
	var look := h.player.look_basis() * Vector3.FORWARD
	for p: Base.Piece in world.neighbours.rooms.kinds.get(KIND, []):
		if p.pos.distance_squared_to(eye) > 6.0 ** 2:
			continue
		var into := Transform3D(Basis(Vector3.UP, p.yaw), p.pos).affine_inverse()
		for i in range(1, 12):
			var at := into * (eye + look * 0.3 * i)
			if at.z > SaunaLooks.BACK and at.z < SaunaLooks.PORCH and at.y > 0.1 and Vector2(at.x, at.y - SaunaLooks.CY).length() < SaunaLooks.FAT:
				return p
	return null


## Wood into the stove, water on the stones. True when that's what the click was for.
func _tend(h: Hands, p: Base.Piece) -> bool:
	var who := h.player
	var click := Controls.tapped("reel")
	if who.held == "item" and FUEL.has(who.held_item):
		if burns_for(p.data) > FUEL_MOST - 20.0:
			h.prompt += ". The stove is full"
			return false
		h.prompt += "\nLMB  Put %s in the stove" % Items.name_of(who.held_item).to_lower()
		h.cooking.using_kitchen = true
		if click and Save.take({who.held_item: 1}):
			who.swing()
			_ask_wood.rpc_id(1, p.id, who.held_item)
		return click
	if who.held == "can":
		h.cooking.using_kitchen = true
		if who.can_water <= 0:
			h.prompt += ". The can is empty, the sea will do"
		elif heat(p.data) < STONES_HOT:
			h.prompt += ". The stones aren't hot enough yet"
		else:
			h.prompt += "\nLMB  Pour water on the stones"
			if click:
				who.swing()
				_ask_pour.rpc_id(1, p.id)
		return click
	if burns_for(p.data) <= 0.0 and heat(p.data) < HOT:
		h.prompt += ". It wants wood in the stove"
	return false


## The seat nearest to where we look that nobody sits on.
func _free_seat(p: Base.Piece, h: Hands) -> int:
	var row: Array = seats.get(p.id, [0, 0, 0, 0])
	var look := h.player.look_basis() * Vector3.FORWARD
	var best := -1
	var near := INF
	for n in SEATS:
		if row[n] == 0:
			var angle := look.angle_to(_spot(p, n).origin + Vector3.UP * 0.6 - h.player.eye())
			if angle < near:
				near = angle
				best = n
	return best


func _inside(h: Hands, p: Base.Piece) -> bool:
	if p == null:
		return false
	var me := h.player
	h.prompt = SaunaWords.state(p)
	if _tend(h, p):
		return true
	h.prompt += ("    " if h.prompt.contains("\n") else "\n") + "E  Get up" + (", and into the sea" if rosy(me.id) > 0.95 else "")
	if Controls.tapped("interact") or Controls.tapped("up") or Controls.move_vector() != Vector2.ZERO:
		_leave()
	return true


func _leave() -> void:
	var me := world.me
	_out_at = Clock.now
	me.stand_up()
	_ask_up.rpc_id(1)


## Where we stand when we get up: in front of the door, or between the benches if that's blocked.
func _way_out(p: Base.Piece, n: int) -> Vector3:
	for out: float in [0.62, 0.95]:
		var at := door(p, out) + Vector3.UP * 0.32
		var ball := CapsuleShape3D.new()
		ball.radius = 0.33
		ball.height = 1.4
		var ask := PhysicsShapeQueryParameters3D.new()
		ask.shape = ball
		ask.collision_mask = World.SOLID
		ask.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.75)
		if get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty():
			return at
	return p.pos + Vector3(0, SaunaLooks.FLOOR + 0.05, SaunaLooks.seat(n).z).rotated(Vector3.UP, p.yaw)


# ------------------------------------------------------------------ the host

func _who(peer: int, p: Base.Piece) -> Player:
	if not multiplayer.is_server() or not Net.active or p == null or p.kind != KIND:
		return null
	var who: Player = world.players.get(peer)
	if who == null or who.frozen or who.asleep or Together.where(who).distance_to(p.pos + Vector3.UP * 0.6) > REACH:
		return null
	return who


func _soon(peer: int, seconds := 0.25) -> bool:
	var last := float(_asked.get(peer, -99.0))
	if Clock.now < last + seconds and Clock.now >= last:
		return true
	_asked[peer] = Clock.now
	return false


@rpc("any_peer", "reliable", "call_local")
func _ask_wood(id: int, item: String) -> void:
	var peer := Net.sender()
	if not multiplayer.is_server() or not FUEL.has(item):
		return
	var p: Base.Piece = world.base.pieces.get(id)
	if _who(peer, p) == null or burns_for(p.data) > FUEL_MOST - 20.0:
		_keep_it.rpc_id(peer, item)
		return
	var left := burns_for(p.data)
	p.data["heat"] = heat(p.data)
	p.data["lit"] = Clock.now
	p.data["until"] = Clock.now + minf(FUEL_MOST, left + float(FUEL[item]))
	world.base._tell(p)
	_sounds.rpc(id, "wood")


@rpc("any_peer", "reliable", "call_local")
func _ask_pour(id: int) -> void:
	var peer := Net.sender()
	if not multiplayer.is_server():
		return
	var p: Base.Piece = world.base.pieces.get(id)
	var who := _who(peer, p)
	if who == null or who.held != "can" or who.can_water <= 0 or heat(p.data) < STONES_HOT or _soon(peer, 0.5):
		return
	who.can_water -= 1
	who.can_salt = who.can_salt and who.can_water > 0
	world.base.water._can.rpc_id(peer, who.can_water, who.can_salt)
	p.data["splash"] = Clock.now - (0.9 if steam(p.data) > 0.5 else 0.0)       # more on top of what's there
	world.base._tell(p)
	_sounds.rpc(id, "hiss")
	for n in SEATS:
		if seats.has(id) and seats[id][n] < 0 and randf() < 0.6:
			_words.rpc(-seats[id][n], 1, randi())
			break


@rpc("any_peer", "reliable", "call_local")
func _ask_sit(id: int, n: int) -> void:
	var peer := Net.sender()
	if not multiplayer.is_server():
		return
	var p: Base.Piece = world.base.pieces.get(id)
	if _who(peer, p) == null or n < 0 or n >= SEATS or piece_of(peer) != 0:
		return
	var row: Array = (seats.get(id, [0, 0, 0, 0]) as Array).duplicate()
	if row[n] != 0:
		n = row.find(0)                       # somebody was quicker: the next one
		if n < 0:
			return
	row[n] = peer
	_seats_are.rpc(id, row)


@rpc("any_peer", "reliable", "call_local")
func _ask_up() -> void:
	if multiplayer.is_server():
		_gets_up(Net.sender())


func _gets_up(who: int) -> void:
	var id := piece_of(who)
	if id == 0:
		return
	var row: Array = (seats[id] as Array).duplicate()
	row[row.find(who)] = 0
	_seats_are.rpc(id, row)
	if glow.has(who):
		_glow_is.rpc(who, rosy(who), Clock.now, false)


@rpc("any_peer", "reliable", "call_local")
func _ask_plunge() -> void:
	var peer := Net.sender()
	if not multiplayer.is_server() or rosy(peer) < PLUNGE * 0.8 or not world.players.has(peer) or _soon(peer, 1.0):
		return
	_glow_is.rpc(peer, 0.42, Clock.now, false)
	_plunged.rpc(peer)


func _physics_process(delta: float) -> void:
	if not Net.active:
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		_mind(0.5)
		if world.hosting:
			_host(0.5)
	if world.me != null:
		var wet := world.me.swimming
		if wet and not _was_wet and rosy(world.me.id) >= PLUNGE:
			_ask_plunge.rpc_id(1)
		_was_wet = wet


## Our own half second: the warmth, and whether what we sit in still stands.
func _mind(step: float) -> void:
	world.neighbours.rooms.index()
	var me := world.me
	if me == null:
		return
	var id := piece_of(me.id)
	if id != 0 and me.sitting:
		var p: Base.Piece = world.base.pieces.get(id)
		if p == null or p.kind != KIND:
			me.stand_up()
			return
		if heat(p.data) >= HOT:
			var much := rosy(me.id)
			Save.buffs["warm"] = maxf(float(Save.buffs.get("warm", 0.0)), WARM_IN * much + step)
			if much > 0.98 and not _through:
				_through = true
				world.together.noted.emit("Warm right through. Now the sea")
	elif Clock.now > _out_at + 5.0:
		_through = false


func _host(step: float) -> void:
	for id: int in seats.keys():
		var p: Base.Piece = world.base.pieces.get(id)
		if p == null or p.kind != KIND:
			for who: int in seats[id]:
				if who < 0:
					_guest_free(-who)
			_seats_are.rpc(id, [])
			continue
		var hot := heat(p.data)
		for n in SEATS:
			var who: int = seats[id][n]
			if who == 0:
				continue
			if who > 0:
				var pl: Player = world.players.get(who)
				var far := pl == null or pl.frozen or Together.where(pl).distance_to(_spot(p, n).origin) > 2.2
				pl = pl if pl != null else world.me
				if far and pl != null:
					var away := float(pl.get_meta("off_bench", 0.0)) + step
					pl.set_meta("off_bench", away)
					if away > 1.6:
						pl.remove_meta("off_bench")
						_gets_up(who)
						continue
				elif pl != null and pl.has_meta("off_bench"):
					pl.remove_meta("off_bench")
			var now := rosy(who)
			if hot >= HOT and now < 1.0:
				_glow_is.rpc(who, minf(1.0, now + step / GLOWS * hot * (GLOW_STEAM if steam(p.data) > 0.25 else 1.0)), Clock.now, true)
			elif hot < HOT and glow.has(who) and glow[who][2]:
				_glow_is.rpc(who, now, Clock.now, false)
	for who: int in glow.keys():
		if rosy(who) <= 0.0 and not glow[who][2]:
			glow.erase(who)
	_host_guests()


# ------------------------------------------------------------------ neighbours come in too

## Neighbours.gd asks: is this one with us right now?
func keeps(id: int) -> bool:
	return _guests.has(id)


## Host, from Neighbours._choose: is there a warm one with room? Sends them there and says so.
func invite(id: int, stage: String, at: Vector3) -> bool:
	if stage not in ["visit", "fire", "seat", "tank"] or int(_said.get("went%d" % id, 0)) == Clock.day() or _guests.has(id):
		return false
	var village := world.neighbours
	village.rooms.index()
	for p: Base.Piece in village.rooms.kinds.get(KIND, []):
		if heat(p.data) < HOT or burns_for(p.data) < 40.0 or p.pos.distance_to(at) > FAR:
			continue
		var row: Array = (seats.get(p.id, [0, 0, 0, 0]) as Array).duplicate()
		# One place always stays free for a player.
		if row.count(0) < 2:
			continue
		var n := row.find(0)
		var front := village.walk.stand(NeighbourRoom.cell_at(door(p, 0.7)))
		if not front.is_finite() or front.distance_to(door(p, 0.7)) > 2.4:
			continue
		var trail := village.walk.route(at, front)
		if trail.is_empty():
			continue
		for point: Vector3 in _way_in(p, n):
			trail.points.append(point)
		_said["went%d" % id] = Clock.day()
		row[n] = -id
		_seats_are.rpc(p.id, row)
		var spot := _spot(p, n)
		var plan := NeighbourPose.make(trail, NeighbourPose.SIT, 0, -spot.basis.z)
		plan["rest"] = spot.origin
		_guests[id] = {"piece": p.id, "seat": n, "until": Clock.now + float(plan.times[-1]) + randf_range(STAY.x, STAY.y), "front": front, "phase": "in"}
		village._set_plan(id, plan)
		return true
	return false


## Over the step, through the door and between the benches.
func _way_in(p: Base.Piece, n: int) -> PackedVector3Array:
	var turn := Basis(Vector3.UP, p.yaw)
	return PackedVector3Array([door(p, 0.45), p.pos + turn * Vector3(0, SaunaLooks.FLOOR, SaunaLooks.FRONT + 0.1), p.pos + turn * Vector3(0, SaunaLooks.FLOOR, SaunaLooks.seat(n).z)])


func _guest_free(id: int) -> void:
	_guests.erase(id)
	if world.neighbours.homes.has(id):
		world.neighbours.homes[id].phase = ""


func _host_guests() -> void:
	var village := world.neighbours
	for id: int in _guests.keys():
		var g: Dictionary = _guests[id]
		var p: Base.Piece = world.base.pieces.get(g.piece)
		if not village.homes.has(id) or p == null:
			_guest_free(id)
			continue
		if g.phase == "in":
			if NeighbourPose.finished(village.homes[id].plan) and not g.has("spoke"):
				g["spoke"] = true
				_words.rpc(id, 0, randi())
			if Clock.now < float(g.until) and (heat(p.data) > HOT * 0.7) and village.homes[id].plan.job == NeighbourPose.SIT:
				continue
			var way := _way_in(p, g.seat)
			way.reverse()
			way.append(g.front)
			g.phase = "out"
			_gets_up(-id)
			_words.rpc(id, 2, randi())
			var plan := NeighbourPose.make({"points": way, "doors": {}}, NeighbourPose.WAIT, 0, door(p, 3.0) - door(p))
			g.until = Clock.now + float(plan.times[-1]) + 0.4
			village._set_plan(id, plan)
		elif Clock.now > float(g.until):
			_guest_free(id)


@rpc("authority", "reliable", "call_local")
func _words(id: int, what: int, n: int) -> void:
	if Net.dedicated or world.me == null or not world.neighbours.actors.has(id):
		return
	var actor: NeighbourActor = world.neighbours.actors[id]
	if actor.position.distance_to(world.me.global_position) < 9.0:
		var lines: Array = [SaunaWords.IN, SaunaWords.STEAM, SaunaWords.OUT][clampi(what, 0, 2)]
		actor.speak(lines[posmod(n, lines.size())])


# ------------------------------------------------------------------ everybody hears

@rpc("authority", "reliable", "call_local")
func _keep_it(item: String) -> void:
	if FUEL.has(item):
		Save.give({item: 1})


@rpc("authority", "reliable", "call_local")
func _seats_are(id: int, row: Array) -> void:
	var before: Array = seats.get(id, [0, 0, 0, 0])
	if row.size() == SEATS:
		seats[id] = row
	else:
		seats.erase(id)
	if row.all(func(who: int) -> bool: return who == 0):
		seats.erase(id)
	var me := world.me
	if me == null:
		return
	var p: Base.Piece = world.base.pieces.get(id)
	var now := row.find(me.id)
	if now >= 0 and not me.id in before and p != null:
		var spot := _spot(p, now)
		me.sit_at(spot.origin, spot.basis.get_euler().y, _way_out(p, now))
		me.pitch = -0.06
		Sfx.play("step", -12.0, 0.7)
	elif now < 0 and me.id in before and me.sitting:
		me.stand_up()


@rpc("authority", "reliable", "call_local")
func _glow_is(who: int, much: float, at: float, grows: bool) -> void:
	glow[who] = [clampf(much, 0.0, 1.0), at, grows]


@rpc("authority", "reliable", "call_local")
func _sounds(id: int, what: String) -> void:
	var p: Base.Piece = world.base.pieces.get(id)
	if Net.dedicated or p == null:
		return
	var at := Transform3D(Basis(Vector3.UP, p.yaw), p.pos) * (SaunaLooks.STOVE + Vector3.UP * 0.8)
	Sfx.play_at("sauna_hiss" if what == "hiss" else "sauna_wood", at, -2.0 if what == "hiss" else -5.0, randf_range(0.94, 1.06), 26.0)
	if what == "hiss" and Settings.now.captions and world.me != null and world.me.global_position.distance_to(at) < 18.0:
		Sfx.captioned.emit("water hisses on hot stones")


@rpc("authority", "reliable", "call_local")
func _plunged(peer: int) -> void:
	var p: Player = world.players.get(peer)
	if Net.dedicated or p == null:
		return
	var at := p.global_position
	at.y = Ocean.height(at.x, at.z)
	Sfx.play_at("sauna_hiss", at, -5.0, 1.35, 30.0)
	outings.snow.fx.puff(at + Vector3.UP * 0.2, 26, Vector3.UP * 1.6, 1.8, 0.075)
	if p.local:
		Save.buffs["warm"] = maxf(float(Save.buffs.get("warm", 0.0)), WARM_SEA)
		Save.tally_up("plunges")
		world.together.noted.emit("Brr. You'll stay warm for %d minutes" % roundi(WARM_SEA / 60.0))


# ------------------------------------------------------------------ what it looks like

func pose(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	world.neighbours.rooms.index()
	var there := {}
	for p: Base.Piece in world.neighbours.rooms.kinds.get(KIND, []):
		if p.node != null and p.pos.distance_squared_to(cam.global_position) < 90.0 ** 2:
			there[p.id] = true
			_show(p, delta)
	for id: int in _made.keys():
		if not there.has(id):
			if is_instance_valid(_made[id].root):
				_made[id].root.queue_free()
			_made.erase(id)
	_clear_grass(there.keys())
	_pose_bodies()
	_steam_off(cam.global_position)


## Grass and flowers don't come up through the boards: shaders/plant.gdshader.
func _clear_grass(near: Array) -> void:
	near = near.filter(func(id: int) -> bool: return world.base.pieces.has(id))
	near.sort()
	var now := near.slice(0, 8).map(func(id: int) -> Vector4:
		var at: Vector3 = world.base.pieces[id].pos
		return Vector4(at.x, at.y, at.z, 1.82))
	if now == _cleared:
		return
	_cleared = now
	var all := PackedVector4Array(now)
	all.resize(8)
	world.scenery.plants.set_shader_parameter("clearings", all)
	world.scenery.plants.set_shader_parameter("clearings_many", now.size())


func _many(n: int, size: float) -> MultiMeshInstance3D:
	var out := MultiMeshInstance3D.new()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = SaunaLooks.puff()
	many.instance_count = n
	for i in n:
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO))
		many.set_instance_custom_data(i, Color(fposmod(i * 0.6180339, 1.0), 0, 0, 0))
	out.multimesh = many
	if _mist == null:
		_mist = ShaderMaterial.new()
		_mist.shader = preload("res://shaders/sauna_steam.gdshader")
	out.material_override = _mist
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.custom_aabb = AABB(Vector3(-4, -1, -4) / size, Vector3(8, 9, 8) / size)
	return out


static var _mist: ShaderMaterial


func _show(p: Base.Piece, delta: float) -> void:
	var row: Dictionary = _made.get(p.id, {})
	if row.is_empty() or not is_instance_valid(row.root) or row.node != p.node:
		if not row.is_empty() and is_instance_valid(row.root):
			row.root.queue_free()
		var root := Node3D.new()
		p.node.add_child(root)
		row = {"root": root, "node": p.node, "on": null}
		for part: String in ["fire", "embers", "lamp"]:
			var mi := MeshInstance3D.new()
			mi.material_override = Scenery.material()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			row[part] = mi
		row.fire.mesh = SaunaLooks.fire()
		row.embers.mesh = SaunaLooks.embers()
		row["steam"] = _many(30, 0.42)
		row.steam.position = SaunaLooks.STOVE + Vector3(0, 0.72, 0.95)
		row["smoke"] = _many(7, 0.21)
		row.smoke.position = Vector3(SaunaLooks.PIPE.x, SaunaLooks.PIPE_TOP + 0.22, SaunaLooks.PIPE.z)
		row.smoke.set_instance_shader_parameter("outside", 1.0)
		for n: Node in [row.steam, row.smoke]:
			root.add_child(n)
		var light := OmniLight3D.new()
		light.light_color = Color("ffad66")
		light.omni_range = 4.2
		light.position = SaunaLooks.STOVE + Vector3(0, 0.62, 0.72)
		light.shadow_enabled = false
		root.add_child(light)
		row["light"] = light
		_made[p.id] = row
	var hot := heat(p.data)
	var burns := burns_for(p.data) > 0.0
	var thick := steam(p.data)
	row.fire.visible = burns
	row.fire.scale = Vector3(1, 1, 1)
	row.embers.visible = hot > 0.30
	var on := hot >= HOT
	if row.on != on:
		row.on = on
		row.lamp.mesh = SaunaLooks.lamp(on)
	var flick := 0.9 + 0.1 * sin(Clock.now * 9.0 + p.id) * sin(Clock.now * 5.3)
	row.light.light_energy = lerpf(row.light.light_energy, (1.15 if burns else 0.35 * hot) * flick, 1.0 - exp(-6.0 * delta))
	row.light.visible = row.light.light_energy > 0.02
	row.steam.set_instance_shader_parameter("steam", Vector4(clampf(0.035 * smoothstep(0.35, 0.8, hot) + 0.24 * thick, 0.0, 0.28), 1.10, 0.82, 0.15))
	row.steam.visible = hot > 0.35 or thick > 0.01
	row.smoke.set_instance_shader_parameter("steam", Vector4(0.34 if burns else 0.0, 1.7, 0.16, 0.16))
	row.smoke.visible = burns


## Tails, capes and bags have no room between a back and a wall, and hats hang on the peg outside.
func _pose_bodies() -> void:
	var here: Array = []
	for id: int in seats:
		var p: Base.Piece = world.base.pieces.get(id)
		if p == null:
			continue
		for n in SEATS:
			var who: int = seats[id][n]
			if who > 0:
				var pl: Player = world.players.get(who)
				if pl != null and pl.sitting:
					for c: Critter in ([pl._critter, pl._shadow] if pl.local else [pl._critter]):
						here.append(c)
						ClosePose.lean_back(c)
						_hat_off(c, true)
			elif who < 0:
				var actor: NeighbourActor = world.neighbours.actors.get(-who)
				if actor != null and actor.critter != null and actor.critter.sitting:
					here.append(actor.critter)
					ClosePose.lean_back(actor.critter)
					_hat_off(actor.critter, true)
	_bodies = _bodies.filter(func(c: Variant) -> bool: return is_instance_valid(c))
	for c: Critter in _bodies:
		if c not in here:
			_hat_off(c, false)
			ClosePose.let_be(c)
	_bodies = here
	for who: int in glow:
		var c: Critter = null
		if who > 0 and world.players.has(who):
			c = world.players[who]._critter
		elif who < 0 and world.neighbours.actors.has(-who):
			c = world.neighbours.actors[-who].critter
		if c != null:
			Rosy.cheeks(c, rosy(who))


## Wide hats would go through the wall. In there everybody has a folded towel on their head.
func _hat_off(c: Critter, off: bool) -> void:
	if off == c.has_meta("sauna_hat"):
		if not off or not c.look.wear.has("hat"):
			return
		c.remove_meta("sauna_hat")                # they changed clothes in there
	if off:
		var look := c.look.duplicate(true)
		c.set_meta("sauna_hat", look)
		var bare: Dictionary = c.look.duplicate(true)
		bare.wear.erase("hat")
		c.dress(bare)
		if c.seen == Critter.Seen.WHOLE and not c.has_meta("sauna_towel"):
			var towel := MeshInstance3D.new()
			towel.mesh = SaunaTowel.on_head(c)
			towel.material_override = Critter.felt()
			c.head.add_child(towel)
			c.set_meta("sauna_towel", towel)
	else:
		var look: Dictionary = c.get_meta("sauna_hat")
		c.remove_meta("sauna_hat")
		if c.has_meta("sauna_towel"):
			if is_instance_valid(c.get_meta("sauna_towel")):
				c.get_meta("sauna_towel").queue_free()
			c.remove_meta("sauna_towel")
		c.dress(look)


## Somebody rosy steams a little when they come out in the cold air.
func _steam_off(eye: Vector3) -> void:
	for who: int in _puffs.keys():
		if rosy(who) < 0.15 or piece_of(who) != 0 or not is_instance_valid(_puffs[who]):
			if is_instance_valid(_puffs[who]):
				_puffs[who].queue_free()
			_puffs.erase(who)
	for who: int in glow:
		var much := rosy(who)
		if much < 0.15 or piece_of(who) != 0:
			continue
		var body: Node3D = world.players.get(who) if who > 0 else world.neighbours.actors.get(-who)
		if body == null or body.global_position.distance_squared_to(eye) > 40.0 ** 2:
			continue
		if not _puffs.has(who):
			var node := _many(6, 0.15)
			node.top_level = true
			node.set_instance_shader_parameter("outside", 0.6)
			add_child(node)
			_puffs[who] = node
		var local: bool = body is Player and body.local
		_puffs[who].visible = not local and not (body is Player and body.under)
		_puffs[who].global_position = body.global_position + Vector3.UP * (1.35 if not (body is Player and body.swimming) else 0.95)
		_puffs[who].set_instance_shader_parameter("steam", Vector4(0.26 * much, 0.75, 0.22, 0.24))
