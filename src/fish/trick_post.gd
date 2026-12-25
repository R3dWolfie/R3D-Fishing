class_name TrickPost
extends Node
## What the fish on somebody's line is up to: from the angler to the host, who checks it and keeps
## it on the fish, and from there to everybody, so all see the same thing. TrickView draws it.

const EVERY := 0.1
const FAR := 45.0                # a second place further away than this is nonsense

var shoal: Shoal
var _told := -1                  # which piece of news the host has heard from us
var _told_for := -1
var _left := 0.0
var _last: Array = [0.0, Vector3.ZERO]


# ------------------------------------------------------------------ whoever holds the rod

## Once a step while we fight.
func tell(a: Angler, delta: float) -> void:
	var t := a.fight.trick if a.fight != null else null
	if t == null:
		return
	if _told_for != a.fish:
		_told_for = a.fish
		_told = 0
	_left -= delta
	if t.news != _told:
		_told = t.news
		_left = EVERY
		_last = [t.amount, t.spot]
		_request.rpc_id(1, a.fish, t.stage, t.amount, t.spot)
	elif _left <= 0.0 and t.stage != FishTrick.Stage.OFF and (absf(t.amount - float(_last[0])) > 0.02 or t.spot.distance_squared_to(_last[1]) > 0.01):
		_left = EVERY
		_last = [t.amount, t.spot]
		_request_more.rpc_id(1, a.fish, t.stage, t.amount, t.spot)


## Our own fish shows what our own fight says, at once and exactly.
func ours(v: FishView, fight: FishFight) -> void:
	if fight == null or fight.trick == null:
		return
	var t := fight.trick
	if t.stage != FishTrick.Stage.OFF or v.trick != null:
		_look(v, t.kind).follow(t.stage, t.amount, t.spot, world().me, t.age)


func world() -> World:
	return shoal.world


# ------------------------------------------------------------------ on the host

@rpc("any_peer", "reliable", "call_local")
func _request(id: int, stage: int, amount: float, spot: Vector3) -> void:
	_heard(id, stage, amount, spot, true)


@rpc("any_peer", "unreliable_ordered", "call_local")
func _request_more(id: int, stage: int, amount: float, spot: Vector3) -> void:
	_heard(id, stage, amount, spot, false)


func _heard(id: int, stage: int, amount: float, spot: Vector3, news: bool) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var f: Shoal.Fish = shoal.fish.get(id)
	if f == null or f.peer != peer or f.mode != Shoal.Mode.HOOKED or kind_of(f.species).is_empty():
		return
	if stage < 0 or stage > FishTrick.Stage.BAD or not is_finite(amount) or absf(amount) > 999.0 or not spot.is_finite():
		return
	if spot != Vector3.ZERO and spot.distance_to(f.pos) > FAR or not news and (stage != f.trick[0] or stage == FishTrick.Stage.OFF):
		return
	if news and shoal._too_soon(peer, 7, 0.01):
		return
	f.trick = [stage, amount, spot]
	if kind_of(f.species) == "sprat":
		_company(f, clampi(roundi(amount), 0, BayTricks.Friends.MOST) if stage == FishTrick.Stage.ON else (f.friends.size() if stage == FishTrick.Stage.TELL else 0))
	if news:
		_show.rpc(id, peer, stage, amount, spot)
	else:
		_show_more.rpc(id, stage, amount, spot)


static func kind_of(species: int) -> String:
	var s := FishDB.get_species(species)
	var kind := str(s.get("trick", s.id))
	return kind if BayTricks.has(kind) else ""


## This many of its school hang on behind it. The nearest come, wherever they were going.
func _company(f: Shoal.Fish, many: int) -> void:
	var was := f.friends.size()
	while f.friends.size() > many:
		var gone: Shoal.Fish = shoal.fish.get(f.friends.pop_back())
		if gone != null and gone.mode == Shoal.Mode.ALONG:
			shoal._flee(gone, f.pos)
	while f.friends.size() < many:
		var best: Shoal.Fish = null
		for other: Shoal.Fish in shoal.fish.values():
			if other.species == f.species and other.mode == Shoal.Mode.SWIM and other.isle < 0 and (best == null or other.pos.distance_squared_to(f.pos) < best.pos.distance_squared_to(f.pos)):
				best = other
		if best == null or best.pos.distance_to(f.pos) > 60.0:
			best = _newcomer(f)
		if best.pos.distance_to(f.pos) > 7.0:
			# From just out of sight, or they'd come too late.
			best.pos = f.pos + Vector3(shoal.rng.randf_range(-1, 1), -0.25, shoal.rng.randf_range(-1, 1)).normalized() * 5.0
			best.pos.y = clampf(best.pos.y, world().terrain.height(best.pos.x, best.pos.z) + 0.5, -0.6)
		best.mode = Shoal.Mode.ALONG
		best.peer = 0
		best.goal = f.pos
		f.friends.append(best.id)
	if f.friends.size() != was:
		_friends.rpc(f.id, f.friends)


## No school about: a small one from further off.
func _newcomer(f: Shoal.Fish) -> Shoal.Fish:
	var one := Shoal.Fish.new()
	var range_: Vector2 = FishDB.get_species(f.species).weight
	one.id = shoal._next_id
	shoal._next_id = shoal._next_id % 65000 + 1
	one.species = f.species
	one.weight = snappedf(lerpf(range_.x, range_.y, shoal.rng.randf_range(0.05, 0.4)), 0.01)
	one.pos = f.pos + Vector3(shoal.rng.randf_range(-6, 6), -0.5, shoal.rng.randf_range(-6, 6))
	one.home = f.pos
	one.visitor = true
	shoal.fish[one.id] = one
	shoal._spawn.rpc(one.id, one.species, one.weight, one.pos)
	return one


## It got away, or somebody has it.
func ended(f: Shoal.Fish) -> void:
	if f.trick[0] != FishTrick.Stage.OFF:
		f.trick = [0, 0.0, Vector3.ZERO]
		_show.rpc(f.id, 0, 0, 0.0, Vector3.ZERO)
	if not f.friends.is_empty():
		_company(f, 0)


## Landed with others on its tail: they come along, as many as there's room for.
func bring_friends(f: Shoal.Fish) -> PackedFloat32Array:
	var weights := PackedFloat32Array()
	for id: int in f.friends:
		var other: Shoal.Fish = shoal.fish.get(id)
		if other != null and other.mode == Shoal.Mode.ALONG:
			weights.append(other.weight)
			shoal._take(other)
	f.friends.clear()
	return weights


## After the first one is in the box, or there'd be no room for it.
func came_along(f: Shoal.Fish, peer: int, weights: PackedFloat32Array) -> void:
	if not weights.is_empty():
		_came_along.rpc(peer, f.species, weights, f.pos)


func send_to(peer: int) -> void:
	for f: Shoal.Fish in shoal.fish.values():
		if f.trick[0] != FishTrick.Stage.OFF:
			_show.rpc_id(peer, f.id, f.peer, f.trick[0], f.trick[1], f.trick[2])
		if not f.friends.is_empty():
			_friends.rpc_id(peer, f.id, f.friends)


# ------------------------------------------------------------------ everyone

func _look(v: FishView, kind: String) -> TrickView:
	if v.trick == null:
		v.trick = LegendView.new() if LegendTricks.KINDS.has(kind) else TrickView.new()
		v.trick.v = v
		v.trick.kind = kind
		add_child(v.trick)
	return v.trick


@rpc("authority", "reliable", "call_local")
func _show(id: int, peer: int, stage: int, amount: float, spot: Vector3) -> void:
	var v: FishView = shoal.views.get(id)
	if v == null or v.pinned or stage == FishTrick.Stage.OFF and v.trick == null:
		return
	_look(v, kind_of(v.species)).follow(stage, amount, spot, world().players.get(peer))


@rpc("authority", "unreliable_ordered", "call_local")
func _show_more(id: int, stage: int, amount: float, spot: Vector3) -> void:
	var v: FishView = shoal.views.get(id)
	if v != null and not v.pinned and v.trick != null and v.trick.stage == stage:
		v.trick.follow(stage, amount, spot, v.trick.angler)


@rpc("authority", "reliable", "call_local")
func _friends(id: int, ids: Array) -> void:
	var v: FishView = shoal.views.get(id)
	if v != null:
		_look(v, "sprat").with(ids.map(func(n: int) -> FishView: return shoal.views.get(n)))


@rpc("authority", "reliable", "call_local")
func _came_along(peer: int, species: int, weights: PackedFloat32Array, from: Vector3) -> void:
	var who: Player = world().players.get(peer)
	if who != null and DisplayServer.get_name() != "headless":
		var row := TrickLooks.Row.new()
		row.who = who
		row.from = from
		add_child(row)
		row.fill(species, weights)
	if peer != Net.my_id():
		return
	var kept := 0
	for w in weights:
		if Save.fish_room() > 0 and is_finite(w):
			Save.add_fish(species, w)
			kept += 1
	if kept > 0:
		shoal.came_along.emit(species, kept)


## Where a line ends that somebody has a fish on. Mostly at the fish.
func line_end(p: Player) -> Vector3:
	for show: Node in get_children():
		if show is TrickView and show.angler == p:
			return show.line_end(p.hook)
	return p.hook


## How much somebody big needs the middle of our picture just now, 0 to 1: the rod makes room then.
func close_up(p: Player) -> float:
	var into := p.camera.global_transform.affine_inverse()
	var most := 0.0
	var mine: FishView = shoal.views.get(p.angler.fish) if p.line == Player.Line.FIGHT else null
	if mine != null and is_instance_valid(mine):
		var half := mine.trick.glass_round() - 0.45 if mine.trick != null else mine._size.z * 0.42
		if mine.trick.sticks_out() if mine.trick != null else mine.position.y + half * 0.5 > Ocean.height(mine.position.x, mine.position.z):
			most = _fills(into * mine.position, half)
	for show: Node in shoal.get_children():
		if show is LegendShow:
			most = maxf(most, _fills(into * (show as LegendShow)._fish.global_position, (show as LegendShow)._size * 0.45))
	return most


static func _fills(at: Vector3, half: float) -> float:
	if at.z > -0.6:
		return 0.0
	var big := half / -at.z
	var off := Vector2(at.x, at.y).length() / -at.z
	return smoothstep(0.07, 0.17, big) * (1.0 - smoothstep(0.55, 1.0, off - big))
