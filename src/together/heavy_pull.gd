class_name HeavyPull
extends Node
## A fish over 30 kilos is more than one pair of paws can hold. Friends who hold on stand in a row,
## each with their arms round the one in front. They all lean back, slide along the planks when it
## pulls, and fall over one after the other when it's done. Alone there's a post: walk round it and
## the line takes a turn. Then the post has the fish, and creaks, and you can breathe.

const HEAVY := 30.0                # kilos
const APART := 0.76                # from one to the next in a row
const GRABS := 1.75                # this close to a post you're going round it
const TIP := 2.8                   # and this close we say so
const SAYS := 14.0                 # seconds into a fight, after that you know there's a post
const KNOWN := 6.0                 # so far around we know them, for whoever runs
const ROUND := 2.3                 # radians round it until the line takes its turn
const PAST := 1.6                  # on a boat there's only room to go past
const LEAVES := 3.4                # further off and the line comes free
const HOLDS := 7.0                 # seconds a post is good for
const AGAIN := 7.0                 # and until the next one
const FALLS := 1.35                # lying down and getting up again
const EDGE := 0.75                 # nobody is pulled closer than this to where the planks end
const THICK := [0.165, 0.08, 0.17, 0.05]       # a post of the pier, a lamp, a tree, a twig of the Acorn

var together: Together
var tied := {}                     # angler -> [ship, place, side, kind], the same for everybody
var _since := {}                   # and for how long
var _ropes := {}
var _creaks := {}
var _slide := Vector3.ZERO
var _back := 0.0                   # seconds of a step back
var _slid := 0.0
var _swept := {}                   # post -> [which way we stood, how far round it we are]
var _posts: Array = []             # [key, ship, place, kind] around us
var _look := 0.0
var _wait := 0.0                   # until a post is any use again
var _hinted: FishFight             # the fight in which we said how
var _hint := false
var _near := false
var _leans := {}
var _fell := {}                    # peer -> when they went over, and 1 for backwards, -1 where that's the sea
var _when := {}                    # host: peer -> when they last tied


func _ready() -> void:
	process_priority = 1             # after whoever moved
	Net.ended.connect(func(_why: String) -> void:
		for peer: int in tied.keys():
			_forget(peer)
		for list: Dictionary in [_swept, _leans, _fell, _when]:
			list.clear())
	Net.left.connect(func(peer: int, _who: String) -> void: _forget(peer))


static func is_heavy(species: int, weight: float) -> bool:
	return weight >= HEAVY or not Legends.id_of(species).is_empty()


# ------------------------------------------------------------------ whoever holds the rod

## Once a step while we fight, before the fish moves.
func pull(a: Angler, delta: float) -> void:
	var p := a.player
	var f := a.fight
	_slide = Vector3.ZERO
	_wait -= delta
	_back = maxf(0.0, _back - delta)
	if tied.has(p.id):
		var at := post_of(p.id)
		f.post = at
		var far := Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() > LEAVES
		if f.strain >= 1.0 or far or f.stamina < 0.17 or f.move >= FishFight.Move.LAST_RUN:
			_loose(a, f.strain >= 1.0)
		return
	f.post = Vector3.INF
	_near = false
	if f.move >= FishFight.Move.LAST_RUN or not is_heavy(a.species, a.weight):
		return
	if _wait <= 0.0 and (f.trick == null or f.trick.stage == FishTrick.Stage.OFF) and not p.swimming:
		_go_round(a, delta)
	# It pulls us along the planks, more so with everybody hanging on to us.
	if p.is_on_floor() and p.boat() == null and not p.swimming:
		var to := Vector3(p.hook.x - p.global_position.x, 0, p.hook.z - p.global_position.z).normalized()
		var hard := smoothstep(0.46, 0.92, f.tension) * (1.0 if f.paying else 0.45)
		if _back > 0.0:
			if _floor(p.global_position - to * 0.5, p.global_position.y):
				_slide = -to * 1.3
		elif hard > 0.05 and _floor(p.global_position + to * EDGE, p.global_position.y):
			_slide = to * hard * (1.0 if f.help > 0 else 0.5)
		_slid += _slide.length() * delta
		if _slid > 0.42:
			_slid = 0.0
			Sfx.play_at("walnut_wood", p.global_position, -12.0, randf_range(1.2, 1.5), 18.0)


func heaved() -> void:
	_back = 0.26


func _go_round(a: Angler, delta: float) -> void:
	var p := a.player
	var ship := p.boat()
	var at: Vector3 = p.deck.at if ship != null else p.global_position
	_look -= delta
	if _look <= 0.0:
		_look = 0.6
		_posts = _around(p, ship, at)
	for post: Array in _posts:
		var to := Vector2(at.x - post[2].x, at.z - post[2].z)
		var off := to.length()
		_near = _near or off < TIP
		if off > GRABS or off < 0.05:
			_swept.erase(post[0])
			continue
		var turn := to.angle()
		var had: Array = _swept.get(post[0], [turn, 0.0])
		var step := wrapf(turn - float(had[0]), -PI, PI)
		# Whoever was put down somewhere else hasn't walked round it.
		had = [turn, move_toward(float(had[1]), 0.0, 0.1 * delta) + step if absf(step) < 0.7 else 0.0]
		_swept[post[0]] = had
		if absf(had[1]) > (PAST if ship != null else ROUND):
			_swept.clear()
			var side := signf(had[1])
			var id := ship.id if ship != null else 0
			_show_tied(p.id, id, post[2], side, post[3])
			a.fight.post = post_of(p.id)
			a.fight.strain = 0.0
			_tie.rpc_id(1, id, post[2], side, post[3])
			return


## What could hold a fish around here: the posts of the pier, its lamp, trees and our own lamps, or
## the twigs that carry the Acorn's sail.
func _around(p: Player, ship: Ship, at: Vector3) -> Array:
	var out: Array = []
	if ship != null:
		if ship.kind == Ship.ACORN and p.deck.up:
			var foot := AcornModel._inside(-0.80 / AcornModel.LONG, 0.48, 1.0).x
			for s: float in [-1.0, 1.0]:
				out.append(["twig%d" % s, ship.id, Vector3(s * (foot + 0.06), 0.95, -0.80), 3])
		return out
	if absf(at.x) < 5.0 and at.z < Scenery.PIER_START + 3.0 and at.z > Scenery.PIER_END - 3.0:
		var z := Scenery.PIER_START - 1.0
		while z >= Scenery.PIER_END + 0.1:
			for x: float in [-Scenery.PIER_HALF + 0.1, Scenery.PIER_HALF - 0.1]:
				out.append(["pier%d_%d" % [roundi(z), roundi(x)], 0, Vector3(x, Scenery.DECK + 0.27, z), 0])
			z -= 6.0
		out.append(["pier_lamp", 0, Vector3(Scenery.PIER_HALF - 0.1, Scenery.DECK + 0.62, Scenery.PIER_END + 0.4), 1])
	var world := together.world
	for tree: Vector3 in world.harvest.trees_near(at, KNOWN):
		if absf(tree.y - at.y) < 1.5:
			out.append(["tree%d_%d" % [roundi(tree.x * 4.0), roundi(tree.z * 4.0)], 0, tree + Vector3.UP * 0.62, 2])
	for piece: Base.Piece in world.base.pieces.values():
		if piece.kind in ["lamp", "wire_post"] and piece.pos.distance_squared_to(at) < KNOWN * KNOWN:
			out.append(["piece%d" % piece.id, 0, piece.pos + Vector3.UP * 0.62, 1])
	return out.filter(func(post: Array) -> bool: return Vector2(post[2].x - at.x, post[2].z - at.z).length() < KNOWN)


func _loose(a: Angler, slipped: bool) -> void:
	_wait = AGAIN
	a.fight.post = Vector3.INF
	_swept.clear()
	_free(a.player.id, slipped)
	_untie.rpc_id(1, slipped)


## How it's done, in the first three fights that are heavy enough.
func words(a: Angler) -> String:
	if not Settings.now.tips or a.fight == null or not (_near or tied.has(a.player.id)) or _wait > 0.0:
		return ""
	if _hinted != a.fight:
		_hinted = a.fight
		_hint = int(Save.tally.get("trick_post", 0)) < 3
		if _hint:
			Save.tally_up("trick_post")
	if not _hint or not tied.has(a.player.id) and a.fight.elapsed > SAYS:
		return ""
	return "The post has it. Breathe" if tied.has(a.player.id) else "Walk round the post, line and all"


# ------------------------------------------------------------------ the row

func row_of(peer: int) -> int:
	for angler: int in together.landing.helpers:
		if peer in together.landing.helpers[angler]:
			return angler
	return 0


## Away from the fish, flat.
func _backwards(angler: Player) -> Vector3:
	var back := Vector3(angler.global_position.x - angler.hook.x, 0, angler.global_position.z - angler.hook.z)
	return back.normalized() if back.length_squared() > 0.04 else Basis(Vector3.UP, angler.yaw) * Vector3.BACK


func _floor(at: Vector3, high: float) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, high + 0.7, at.z), Vector3(at.x, high - 0.6, at.z), World.SOLID)
	return not together.world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Where we stand if we hold on: behind the last one, round the corner where the planks end.
func _place(p: Player, angler: Player) -> Vector3:
	var all: Array = together.landing.helpers.get(angler.id, [])
	var i := all.find(p.id)
	var front := angler
	if i > 0 and together.world.players.has(all[i - 1]):
		front = together.world.players[all[i - 1]]
	if i < 0 or front.boat() != null or p.boat() != null:
		return Vector3.INF
	var back := _backwards(angler)
	for turn: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.5, -1.5]:
		var at := front.global_position + back.rotated(Vector3.UP, turn) * APART
		if _floor(at, front.global_position.y):
			return at
	return Vector3.INF


## Added to where our feet want to go.
func steer(p: Player, wish: Vector3) -> Vector3:
	if p.line == Player.Line.FIGHT:
		return wish + _slide
	var mine := together.landing.mine
	var angler: Player = together.world.players.get(mine)
	if mine == 0 or angler == null:
		return wish
	var at := _place(p, angler)
	if not at.is_finite():
		return wish
	if together.landing._since < 0.8:
		var back := _backwards(angler)
		p.yaw = lerp_angle(p.yaw, atan2(back.x, back.z), 0.10)
	var go := (Vector3(at.x - p.global_position.x, 0, at.z - p.global_position.z) * 7.0).limit_length(3.2)
	if go.length() > 0.3 and p.is_on_floor() and not _floor(p.global_position + go.normalized() * 0.4, p.global_position.y):
		return wish                   # not across a corner of the pier
	return wish * 0.4 + go


## They were holding on, and now there's nothing to hold.
func over(angler: int, row: Array) -> void:
	var who: Player = together.world.players.get(angler)
	if who == null or row.is_empty():
		return
	var all := row.duplicate()
	if not together.gestures.fish.has(angler):
		all.push_front(angler)       # with a fish in the paws one stays on one's feet
	var back := _backwards(who)
	for i in all.size():
		var p: Player = together.world.players.get(all[i])
		if p != null and p.boat() == null and not p.swimming:
			_fell[all[i]] = [Clock.now + 0.13 * i, 1.0 if _floor(p.global_position + back * 0.9, p.global_position.y) else -1.0]


func _tumble(peer: int) -> float:
	var t := Clock.now - float(_fell.get(peer, [-99.0])[0])
	if t < 0.0 or t > FALLS:
		return 0.0
	return pow(clampf(t / 0.30, 0.0, 1.0), 2.0) * (1.0 - smoothstep(0.80, FALLS, t)) + 0.10 * sin(PI * clampf((t - 0.30) / 0.22, 0.0, 1.0))


## The body, after everything else has had its say about it.
func pose(p: Player, critter: Critter, delta: float) -> void:
	var angler := row_of(p.id)
	var first: bool = together.landing.helpers.has(p.id) and p.line == Player.Line.FIGHT
	var want := 0.0
	if angler != 0 or first:
		var who: Player = together.world.players.get(p.id if first else angler)
		var tight := who.tension if who != null else 0.4
		want = 0.24 + 0.40 * tight + 0.20 * together.landing.tug(p.id)
	elif tied.has(p.id):
		want = -0.06
	var lean: float = lerpf(_leans.get(p.id, 0.0), want, 1.0 - exp(-9.0 * delta))
	if absf(lean) < 0.003 and want == 0.0:
		_leans.erase(p.id)
		lean = 0.0
	else:
		_leans[p.id] = lean
	var falls := _tumble(p.id)
	if lean == 0.0 and falls == 0.0:
		return
	var body: Critter = p._shadow if p.local else critter
	if angler != 0 and together.world.players.has(angler) and p.boat() == null:
		var back := _backwards(together.world.players[angler])
		body.global_rotation = Vector3(0, atan2(back.x, back.z), 0)
	var side: float = _fell[p.id][1] if falls > 0.0 else 1.0
	body.rotation.x = lean * (1.0 - falls) + 1.30 * falls * side
	if falls > 0.0:
		body.position.y += 0.13 * falls


# ------------------------------------------------------------------ the post, for everybody

func post_of(peer: int) -> Vector3:
	var row: Array = tied[peer]
	var ship: Ship = together.world.shipyard.ships.get(row[0]) if row[0] != 0 else null
	return ship.global_transform * (row[1] as Vector3) if ship != null else row[1]


@rpc("any_peer", "reliable", "call_local")
func _tie(ship: int, place: Vector3, side: float, kind: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var p: Player = together.world.players.get(peer)
	if p == null or p.line != Player.Line.FIGHT or not place.is_finite() or kind < 0 or kind >= THICK.size() or Clock.now < float(_when.get(peer, -9.0)) + 2.0:
		return
	if ship == 0 and place.distance_to(p.global_position) > LEAVES + 2.0 or ship != 0 and (not together.world.shipyard.ships.has(ship) or place.length() > 9.0):
		return
	_when[peer] = Clock.now
	_tied.rpc(peer, ship, place, -1.0 if side < 0.0 else 1.0, kind)


@rpc("any_peer", "reliable", "call_local")
func _untie(slipped: bool) -> void:
	if multiplayer.is_server() and tied.has(Net.sender()):
		_freed.rpc(Net.sender(), slipped)
	elif multiplayer.is_server():
		_freed.rpc(Net.sender(), false)


func send_to(peer: int) -> void:
	for angler: int in tied:
		_tied.rpc_id(peer, angler, tied[angler][0], tied[angler][1], tied[angler][2], tied[angler][3])


@rpc("authority", "reliable", "call_local")
func _tied(peer: int, ship: int, place: Vector3, side: float, kind: int) -> void:
	if peer != Net.my_id():            # we knew
		_show_tied(peer, ship, place, side, kind)


@rpc("authority", "reliable", "call_local")
func _freed(peer: int, slipped: bool) -> void:
	if peer != Net.my_id():
		_free(peer, slipped)


func _show_tied(peer: int, ship: int, place: Vector3, side: float, kind: int) -> void:
	_forget(peer)
	tied[peer] = [ship, place, side, kind]
	_since[peer] = 0.0
	_creaks[peer] = 0.4
	var at := post_of(peer)
	Sfx.play_at("wrap", at, 0.0, 0.8, 30.0)
	Sfx.play_at("creak", at, -3.0, 0.7, 30.0)
	if DisplayServer.get_name() == "headless":
		return
	var rope := MeshInstance3D.new()
	var s := Soft.new()
	for i in 3:
		s.ring(Vector3(0, 0.050 - 0.045 * i, 0), Vector2.ONE * (THICK[kind] + 0.012), 0.024, Color("f3e6c8").darkened(0.05 * (i % 2)), Basis(Vector3.RIGHT, 0.10 * (i - 1)))
	rope.mesh = s.commit()
	rope.material_override = Scenery.material()
	rope.top_level = true
	rope.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(rope)
	_ropes[peer] = rope


func _free(peer: int, slipped: bool) -> void:
	if not tied.has(peer):
		return
	var at := post_of(peer)
	Sfx.play_at("trick_pling" if slipped else "wrap", at, 0.0 if slipped else -6.0, 0.75 if slipped else 1.2, 30.0)
	_forget(peer)


func _forget(peer: int) -> void:
	tied.erase(peer)
	_since.erase(peer)
	_creaks.erase(peer)
	if _ropes.has(peer):
		_ropes[peer].queue_free()
		_ropes.erase(peer)


func strain_of(peer: int) -> float:
	var p: Player = together.world.players.get(peer)
	if p != null and p.local and p.angler.fight != null:
		return p.angler.fight.strain
	return clampf(float(_since.get(peer, 0.0)) / HOLDS, 0.0, 1.0)


func _process(delta: float) -> void:
	for peer: int in _fell.keys():
		var t := Clock.now - float(_fell[peer][0])
		if t > FALLS + 0.2:
			_fell.erase(peer)
		elif t >= 0.22 and t - delta < 0.22 and together.world.players.has(peer):
			var p: Player = together.world.players[peer]
			Sfx.play_at("trick_thump", p.global_position, -5.0, randf_range(0.9, 1.25), 22.0)
			if p.local:
				p.kick.x += 0.42 * float(_fell[peer][1])
	for peer: int in tied.keys():
		var p: Player = together.world.players.get(peer)
		_since[peer] += delta
		if p == null or p.line != Player.Line.FIGHT or tied[peer][0] != 0 and not together.world.shipyard.ships.has(tied[peer][0]):
			_forget(peer)
			continue
		var strain := strain_of(peer)
		var at := post_of(peer)
		_creaks[peer] -= delta
		if _creaks[peer] <= 0.0:
			_creaks[peer] = lerpf(1.25, 0.34, strain)
			Sfx.play_at("creak", at, lerpf(-9.0, -1.0, strain), lerpf(0.62, 1.25, strain), 30.0)
		if _ropes.has(peer):
			# It creeps up the post, and shakes the more the less it likes it.
			var shake := 0.012 * strain * sin(Clock.now * 41.0)
			var tilt := Basis.from_euler(Vector3(shake * 4.0, float(tied[peer][2]) * _since[peer] * 0.25, shake * 3.0))
			_ropes[peer].global_transform = Transform3D(tilt, at + Vector3(shake, 0.06 * strain, 0))


## The line from the rod once round the post and out to the fish, or nothing if there's no post.
func way(p: Player, tip: Vector3, end: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not tied.has(p.id):
		return out
	var at := post_of(p.id)
	var side: float = tied[p.id][2]
	var r: float = THICK[tied[p.id][3]] + 0.02
	var from := atan2(tip.z - at.z, tip.x - at.x) + side * 1.3
	var to := atan2(end.z - at.z, end.x - at.x) - side * 1.3
	var turns := fposmod((to - from) * side, TAU) + TAU
	out.append(tip)
	for i in 29:
		var t := i / 28.0
		var a := from + side * turns * t
		out.append(at + Vector3(cos(a) * r, 0.05 - 0.09 * t, sin(a) * r))
	var last := out[out.size() - 1]
	for i in range(1, 11):
		var t := i / 10.0
		out.append(last.lerp(end, t) + Vector3(0, sin(PI * t) * 0.02 * sin(Clock.now * 38.0), 0))
	return out
