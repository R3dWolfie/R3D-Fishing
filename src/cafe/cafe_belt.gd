class_name CafeBelt
extends Node
## The nutshell belt: a counter with a little stream in it. Walnut halves float round and carry
## plates past whoever sits there, and guests take what they'd like. It fetches plates from the
## pass by itself, and what somebody at another table is waiting for goes back. It carries, it
## doesn't smile: the tip is small, so bringing a plate yourself stays the nicest way.
##   data.ride   one row for every shell: {item, by, name, trim, at} or {at}, when it changed
## Where a shell is comes from the shared clock (place_at), here and in shaders/nut_belt.gdshader.

const KIND := "nut_belt"
const LONG := "nut_belt_long"
const KINDS := [KIND, LONG]
const COUNT := {KIND: 7, LONG: 17}
const PACE := 0.17                  # metres a second
const FLOAT := 0.735                # how high a shell's middle is
const LANE := "ride"
const PASS_NEAR := 7.0              # it fetches from a pass this close
const FLY := 0.55                   # seconds a plate is in the air
const FEED := 1.8
const ALIKE := 2                    # of one dish at a time, so there's something to choose from
const LOOKS := 1.6                  # a guest looks along for a moment first
const GRAB := 0.16
const TIP := 0.25                   # of what they'd give somebody with paws
const BY := "staff:belt"

const PIECES := {
	"nut_belt": {"name": "Nutshell belt", "tab": "Home", "slot": "free", "cost": {"plank": 8, "copper": 4, "stone": 4}, "size": Vector3(2.30, 1.10, 2.30), "top": 0.80, "table": true, "dry": true,
		"about": "Plates float round in nutshells, and guests who sit at it take what they like"},
	"nut_belt_long": {"name": "Long nutshell belt", "tab": "Home", "slot": "free", "cost": {"plank": 16, "copper": 8, "stone": 8}, "size": Vector3(4.90, 1.10, 2.30), "top": 0.80, "table": true, "dry": true,
		"about": "The same with room for a dozen stools"},
}
var cafe: Cafe
var _wait := {}                     # belt id -> seconds until it fetches the next plate


func reset() -> void:
	_wait.clear()


# ------------------------------------------------------------------ one place for what a ship would do differently

## A spot in a restaurant's own space, in the world. The same thing on solid ground.
static func out(_s: CafeSite, at: Vector3) -> Vector3:
	return at


## A piece of this restaurant.
func piece(_place: int, id: int) -> Base.Piece:
	return cafe.world.base.pieces.get(id)


## Everybody hears what's on a piece now.
func _tell(p: Base.Piece) -> void:
	cafe.world.base._tell(p)


## Over the plates of a pass, in the world.
static func _over(p: Base.Piece) -> Vector3:
	return p.node.to_global(Vector3.UP * (CafePass.TOP + 0.1))


# ------------------------------------------------------------------ where everything is

static func length(kind: String) -> float:
	return 4.0 * float(CafeBeltLooks.STRAIGHT[kind]) + TAU * CafeBeltLooks.REACH


## A shell's place on its counter: X along the stream, Z out towards the guests.
static func place_at(kind: String, share: float, now: float) -> Transform3D:
	var h: float = CafeBeltLooks.STRAIGHT[kind]
	var r := CafeBeltLooks.REACH
	var s := fposmod(share * length(kind) + now * PACE, length(kind))
	var side := 2.0 * h
	var bend := PI * r
	var at := Vector2.ZERO
	var dir := Vector2.RIGHT
	if s < side:
		at = Vector2(s - h, r)
	elif s < side + bend:
		var a := (s - side) / r
		at = Vector2(h + r * sin(a), r * cos(a))
		dir = Vector2(cos(a), -sin(a))
	elif s < 2.0 * side + bend:
		at = Vector2(h - (s - side - bend), -r)
		dir = Vector2.LEFT
	else:
		var a := (s - 2.0 * side - bend) / r
		at = Vector2(-h - r * sin(a), -r * cos(a))
		dir = Vector2(-cos(a), sin(a))
	return Transform3D(Basis(Vector3(dir.x, 0, dir.y), Vector3.UP, Vector3(-dir.y, 0, dir.x)), Vector3(at.x, FLOAT, at.y))


static func shell_at(p: Base.Piece, n: int, now := Clock.now) -> Vector3:
	return p.node.to_global(place_at(p.kind, float(n) / COUNT[p.kind], now).origin)


static func ride(p: Base.Piece) -> Array:
	var list: Array = p.data.get("ride", [])
	while list.size() < int(COUNT[p.kind]):
		list.append({})
	return list


static func full(row: Dictionary) -> bool:
	return not String(row.get("item", "")).is_empty()


static func loaded(p: Base.Piece) -> bool:
	return p.kind in KINDS and p.data.get("ride", []).any(full)


## The shell nearest to a spot, -1 when none is within `reach`. `want` picks full or empty ones.
static func nearest(p: Base.Piece, at: Vector3, reach: float, want := -1, now := Clock.now) -> int:
	var list := ride(p)
	var best := reach * reach
	var out := -1
	for n in list.size():
		if want >= 0 and int(full(list[n])) != want:
			continue
		var gap := shell_at(p, n, now) - at
		gap.y = 0.0
		if gap.length_squared() < best:
			best = gap.length_squared()
			out = n
	return out


## The edge of the counter closest to a seat, for CafeSite. In the piece's own space.
static func edge(kind: String, local: Vector3) -> Vector3:
	var h: float = CafeBeltLooks.STRAIGHT[kind]
	var mid := Vector3(clampf(local.x, -h, h), 0, 0)
	var out := Vector3(local.x, 0, local.z) - mid
	return mid + out.limit_length(CafeBeltLooks.OUT)


static func is_one(p: Base.Piece) -> bool:
	return p != null and p.kind in KINDS


static func of_site(s: CafeSite) -> Array:
	return s.tables.filter(is_one) if s != null else []


## The belt somebody sits at, or null.
func of_guest(v: Dictionary) -> Base.Piece:
	var p := piece(v.place, String(v.key).get_slice(":", 0).to_int())
	return p if is_one(p) else null


static func riding(p: Base.Piece, dish: String) -> int:
	var n := 0
	for row: Dictionary in p.data.get("ride", []) if p != null else []:
		n += int(full(row) and CafeMenu.key_of(row.item) == dish)
	return n


# ------------------------------------------------------------------ on the host

## Can the place feed people with nobody there to carry? With a belt by the pass, yes.
func serves(s: CafeSite) -> bool:
	return s != null and s.counter != null and of_site(s).any(func(p: Base.Piece) -> bool: return p.pos.distance_to(s.counter.pos) < PASS_NEAR)


## With only the belt to carry, guests only sit down where it goes.
func seats(id: int, s: CafeSite, free: Array) -> Array:
	if of_site(s).is_empty() and not cafe.lively.train.serves(s) or cafe.rider_near(out(s, s.sign_piece.pos), 60.0) or not cafe.staff._duty(id, "serve").is_empty():
		return free
	return free.filter(func(row: Dictionary) -> bool: return is_one(piece(id, row.table)) or cafe.lively.train.of_seat(row.key, id) != null)


## What a guest chooses from: the menu, and at a belt whatever floats by besides.
func lines(v: Dictionary, menu: Array) -> Array:
	var p := of_guest(v)
	if p == null:
		return menu
	var out := menu.duplicate()
	for row: Dictionary in p.data.get("ride", []):
		if full(row):
			var dish := CafeMenu.key_of(row.item)
			if CafeMenu.exists(dish) and not out.any(func(line: Dictionary) -> bool: return line.dish == dish):
				out.append({"dish": dish, "name": "", "price": 1})
	return out


## They'd rather have what they can see.
func tempts(v: Dictionary, dish: String) -> float:
	var p := of_guest(v)
	return 5.0 if p != null and riding(p, dish) > 0 else 1.0


static func tip_share(server: String) -> float:
	return TIP if server in [BY, SushiTrain.BY] else 0.5


func tick(delta: float) -> void:
	for id: int in cafe.places:
		var s := cafe.site(id)
		for p: Base.Piece in of_site(s):
			_hand_out(id, p, s)
			_wait[p.id] = float(_wait.get(p.id, 0.0)) - delta
			if _wait[p.id] <= 0.0 and s.counter != null and s.counter.pos.distance_to(p.pos) < PASS_NEAR:
				_wait[p.id] = FEED
				if not _back(id, p, s):
					_fetch(id, p, s)


## Whoever waits at the belt takes their dish when it comes past.
func _hand_out(id: int, p: Base.Piece, s: CafeSite) -> void:
	for v: Dictionary in cafe.of_place(id):
		if v.phase != "waiting" or float(v.wait) < LOOKS or of_guest(v) != p:
			continue
		var row := s.place(v.key)
		if row.is_empty():
			continue
		var list := ride(p)
		var at := CafeBelt.edge(p.kind, ((row.plate as Vector3) - p.pos).rotated(Vector3.UP, -p.yaw))
		for n in list.size():
			var it: Dictionary = list[n]
			if not full(it) or Clock.now < float(it.at) + 0.4 or CafeMenu.key_of(it.item) != v.dish:
				continue
			var gap := place_at(p.kind, float(n) / COUNT[p.kind], Clock.now).origin - at
			var along := place_at(p.kind, float(n) / COUNT[p.kind], Clock.now).basis.x
			gap.y = 0.0
			if gap.length() > 0.62 or absf(gap.dot(along)) > GRAB:
				continue
			list[n] = {"at": Clock.now}
			p.data["ride"] = list
			_tell(p)
			cafe.guests.serve(v, it.item, it.by, BY, it.get("trim", ""))
			_took.rpc(id, p.id, n, v.id)
			break


## Orders of people who don't sit at this belt come first: their plates stay on the pass.
func _elsewhere(id: int, p: Base.Piece) -> Dictionary:
	var out := {}
	for v: Dictionary in cafe.of_place(id):
		if v.phase == "waiting" and of_guest(v) != p:
			out[v.dish] = int(out.get(v.dish, 0)) + 1
	return out


func _fetch(id: int, p: Base.Piece, s: CafeSite) -> void:
	var hot := CafePass.hot(s.counter)
	var others := _elsewhere(id, p)
	var wanted := {}
	for v: Dictionary in cafe.of_place(id):
		if v.phase == "waiting" and of_guest(v) == p:
			wanted[v.dish] = true
	var list := ride(p)
	var best := -1
	var most := 0
	for i in hot.size():
		if int(hot[i].get("n", 0)) <= 0:
			continue
		var dish := CafeMenu.key_of(hot[i].item)
		var here := riding(p, dish)
		if CafePass.count(s.counter, dish) <= int(others.get(dish, 0)) or here >= ALIKE:
			continue
		var n := 3 if wanted.has(dish) and here == 0 else 2 - here
		if n < 3 and list.filter(full).size() * 2 > list.size():
			continue                      # half of them stay free for what somebody asks for
		if n > most:
			most = n
			best = i
	if best < 0:
		return
	# The empty shell on the pass's side of the counter, so nothing flies over people's heads.
	var n := nearest(p, _over(s.counter), Vector2(p.pos.x - s.counter.pos.x, p.pos.z - s.counter.pos.z).length(), 0, Clock.now + FLY)
	if n < 0:
		return
	var row := CafePass.take(s.counter, hot[best].item, best)
	if row.is_empty():
		return
	list[n] = {"item": row.item, "by": row.by, "name": hot[best].get("name", ""), "trim": row.trim, "at": Clock.now + FLY}
	p.data["ride"] = list
	_tell(s.counter)
	_tell(p)
	_flew.rpc(id, p.id, n, s.counter.id, row.item, true)


## Somebody at a table asked for what floats here, and the pass has none: it hops back.
func _back(id: int, p: Base.Piece, s: CafeSite) -> bool:
	var list := ride(p)
	var others := _elsewhere(id, p)
	for dish: String in others:
		if CafePass.count(s.counter, dish) >= int(others[dish]):
			continue
		for n in list.size():
			if not full(list[n]) or CafeMenu.key_of(list[n].item) != dish or Clock.now < float(list[n].at) + 1.0:
				continue
			var hot := CafePass.hot(s.counter)
			var spot := hot.find_custom(func(row: Dictionary) -> bool: return int(row.get("n", 0)) <= 0)
			if spot < 0:
				return false
			var it: Dictionary = list[n]
			if not CafePass.put(s.counter, it.item, spot, it.by, it.get("name", "")).is_empty():
				return false
			CafePass.hot(s.counter)[spot].trim = it.get("trim", "")
			list[n] = {"at": Clock.now}
			p.data["ride"] = list
			_tell(s.counter)
			_tell(p)
			_flew.rpc(id, p.id, n, s.counter.id, it.item, false)
			return true
	return false


## A player puts a plate in a shell or takes one out: the kitchen's exchange, lane "ride".
func apply(peer: int, p: Base.Piece, action: String, item: String, spot: int, reply: Dictionary, tray: bool) -> String:
	if not is_one(p) or spot < 0 or spot >= int(COUNT[p.kind]):
		return "Look at a nutshell"
	var list := ride(p)
	if action == "serve":
		if CafeMenu.key_of(item).is_empty():
			return "Only finished dishes ride along"
		if Baking.whole(item):
			return "Put it on the pass first. It's cut there"
		if full(list[spot]):
			spot = list.find_custom(func(row: Dictionary) -> bool: return not full(row))
		if spot < 0:
			return "Every nutshell has a plate"
		list[spot] = {"item": item, "by": Cafe.key_of(peer), "name": Net.name_of(peer).left(16), "trim": "", "at": Clock.now}
		p.data["ride"] = list
		return ""
	if action != "take" or not full(list[spot]) or list[spot].item != item:
		return "Someone took that one"
	cafe.guests.carried(Cafe.key_of(peer), {"item": item, "by": list[spot].by, "trim": list[spot].get("trim", "")})
	list[spot] = {"at": Clock.now}
	p.data["ride"] = list
	reply.give = item
	reply.hold = not tray
	if tray:
		reply.tray = true
	return ""


# ------------------------------------------------------------------ in a player's paws

func under_look(h: Hands) -> bool:
	var on: Object = h._piece_hit.get("collider")
	return on != null and is_one(piece(0, on.get_meta("piece", 0)))


func hands(h: Hands, p: Base.Piece) -> void:
	var hit: Vector3 = h._piece_hit.get("position", p.pos)
	var item := h.player.held_item
	var tray := cafe.hands.on_tray() if item == CafeData.TRAY else []
	var put: String = tray.back() if not tray.is_empty() else item
	var dish := CafeMenu.key_of(put)
	var on := nearest(p, hit, 0.42, 1)
	if on >= 0:
		var row: Dictionary = ride(p)[on]
		h.prompt = "E  Take %s  %s" % [Cookbook.name_of(row.item).to_lower(), CafeHands.STARS.repeat(CafeMenu.stars(row.item))]
		var for_who := cafe.hands._waiting_for(cafe.place_of(p), CafeMenu.key_of(row.item))
		if not for_who.is_empty():
			h.prompt += "\n%s is waiting for this" % for_who
		elif not said(p, on).is_empty():
			h.prompt += "\n" + said(p, on)
	else:
		h.prompt = "Nutshells carry plates past whoever sits here" if loaded(p) else "Put a plate in a nutshell. Guests take what they like"
		var s := cafe.site(cafe.place_of(p))
		if s == null:
			h.prompt = "Put it near your restaurant sign"
		elif serves(s) and not loaded(p):
			h.prompt = "It fetches plates from the pass by itself"
		elif s.counter != null and not serves(s):
			h.prompt = "Closer to the pass it fetches plates by itself"
	if not dish.is_empty():
		var free := nearest(p, hit, 9.0, 0)
		h.keys = ("LMB  Send %s round" if tray.is_empty() else "LMB  Put back %s") % Cookbook.name_of(put).to_lower() if free >= 0 else "Every nutshell has a plate"
		if free >= 0 and Controls.tapped("reel"):
			cafe.world.base.kitchen.exchange(p, "serve", LANE, put, free)
			if not tray.is_empty():
				cafe.hands._off_tray(put)
			h.player.swing()
			return
	if on >= 0 and Controls.tapped("interact"):
		if item == CafeData.TRAY and tray.size() >= cafe.hands.tray_room():
			h._say("The tray is full")
		else:
			cafe.world.base.kitchen.exchange(p, "take", LANE, ride(p)[on].item, on)


## "Caught by Hazel today" for a plate in a shell. The first ones round get it.
func said(p: Base.Piece, n: int) -> String:
	var list := ride(p)
	var before := 0
	var dish := CafeMenu.key_of(list[n].get("item", ""))
	for i in n:
		before += int(full(list[i]) and CafeMenu.key_of(list[i].item) == dish)
	return CafeHands._first_big(cafe.caught.said(dish, before)) if not dish.is_empty() else ""


# ------------------------------------------------------------------ how it looks

## Four times a second from CafeView, and only made again when a plate comes or goes.
func dress(p: Base.Piece, row: Dictionary) -> void:
	var list := ride(p)
	var today: Array = []
	for n in list.size():
		today.append(full(list[n]) and not said(p, n).is_empty())
	var state := "%s %s" % [list, today]
	if row.state == state:
		return
	row.state = state
	cafe.view._clear(row.root)
	var groups := {}                  # what lies in a shell -> which shells
	for n in list.size():
		var key: String = "dish:" + list[n].item if full(list[n]) else "flowers:%d" % (n % 3)
		groups.get_or_add(key, []).append(n)
		if today[n]:
			groups.get_or_add("spark", []).append(n)
	var all := range(list.size())
	_batch(row.root, p.kind, CafeBeltLooks.shell(), all, list, false, 0.0)
	_batch(row.root, p.kind, CafeBeltLooks.lid(), all, list, true, 0.0)
	for key: String in groups:
		var mesh: Mesh = CafeBeltLooks.sparks() if key == "spark" else (CafeBeltLooks.dish(key.trim_prefix("dish:")) if key.begins_with("dish:") else CafeBeltLooks.flowers(key.trim_prefix("flowers:").to_int()))
		_batch(row.root, p.kind, mesh, groups[key], list, false, 1.0)


func _batch(root: Node3D, kind: String, mesh: Mesh, which: Array, list: Array, lid: bool, food: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = which.size()
	for i in which.size():
		var it: Dictionary = list[which[i]]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, FLOAT, 0)))
		mm.set_instance_custom_data(i, Color(float(which[i]) / COUNT[kind], float(it.get("at", -100.0)), float(full(it)), food))
	var one := MultiMeshInstance3D.new()
	one.multimesh = mm
	one.material_override = CafeBeltLooks.material(kind, lid)
	var size: Vector3 = PIECES[kind].size
	one.custom_aabb = AABB(Vector3(-size.x * 0.5, 0.55, -size.z * 0.5), Vector3(size.x, 0.75, size.z))
	Settings.draw_until(one, 60.0)
	root.add_child(one)


## Somebody took a plate: it hops from the shell to their place.
@rpc("authority", "reliable", "call_local")
func _took(place: int, belt: int, n: int, visit: int) -> void:
	var p := piece(place, belt)
	var row: Dictionary = cafe.view._table.get(visit, {})
	if Net.dedicated or not is_one(p) or row.is_empty():
		return
	_hop(row.root, (row.root.get_parent() as Node3D).to_local(shell_at(p, n) + Vector3.UP * 0.05), row.root.position, func() -> void: pass)
	Sfx.play_at("nut_knock", shell_at(p, n), -10.0, 1.15, 14.0)


## A plate on its way between the pass and a shell.
@rpc("authority", "reliable", "call_local")
func _flew(place: int, belt: int, n: int, counter: int, item: String, onto: bool) -> void:
	var p := piece(place, belt)
	var from := piece(place, counter)
	if Net.dedicated or not is_one(p) or from == null or not Present.known(item) or cafe.world.me == null or cafe.world.me.global_position.distance_squared_to(p.node.global_position) > 30.0 ** 2:
		return
	var pass_at := _over(from)
	var m := MeshInstance3D.new()
	m.mesh = CafeBeltLooks.dish(item)
	m.material_override = Scenery.material()
	add_child(m)
	var shell := shell_at(p, n, Clock.now + (FLY if onto else 0.0))
	_hop(m, pass_at if onto else shell, shell if onto else pass_at, m.queue_free)
	Sfx.play_at("clink", pass_at if onto else shell, -14.0, 1.3, 14.0)


func _hop(node: Node3D, from: Vector3, to: Vector3, done: Callable) -> void:
	var high := 0.22 + from.distance_to(to) * 0.16
	node.position = from
	var t := node.create_tween()
	t.tween_method(func(u: float) -> void: node.position = from.lerp(to, u) + Vector3.UP * high * 4.0 * u * (1.0 - u), 0.0, 1.0, FLY).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(done)


## A guest at the belt looks along it, at the shell with their dish when there is one.
func watch(actor: NeighbourActor, v: Dictionary) -> void:
	var p := of_guest(v)
	if p == null or p.node == null:
		return
	var at := actor.global_position
	var best := Vector3.INF
	var list: Array = p.data.get("ride", [])
	for n in list.size():
		if full(list[n]) and CafeMenu.key_of(list[n].item) == v.dish:
			var where := shell_at(p, n)
			if where.distance_squared_to(at) < best.distance_squared_to(at) or not best.is_finite():
				best = where
	var head := actor.critter.head
	if not best.is_finite():
		head.rotation.y = lerp_angle(head.rotation.y, 0.5 * sin(Clock.now * 0.7 + v.id), 0.30)
		return
	var to := actor.global_basis.inverse() * (best - at)
	head.rotation.y = lerp_angle(head.rotation.y, clampf(atan2(-to.x, -to.z), -0.95, 0.95), 0.35)
	head.rotation.x = lerpf(head.rotation.x, -0.16, 0.10)
