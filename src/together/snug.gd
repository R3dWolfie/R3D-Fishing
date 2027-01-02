class_name Snug
extends Node3D
## Two on one seat. A sofa, a bench, a swing or a hammock has a place on either side, and whoever
## sat in the middle scoots over when a friend sits down. You can sit on the edge of a pier or a
## roof too, and somebody beside you. Side by side, and only when both like it, the two lean on
## each other, share a blanket and doze off. A bed for two works the same way.
## The host keeps who sits where.

## Seats for two, and how far from the middle each of them sits.
const WIDE := {"sofa": 0.60, "porch_swing": 0.61, "hammock": 0.60, "window_seat": 0.61, "bench": 0.61, "tuck_bench": 0.60, "hot_tub": 0.61, CosyCorner.NEST: 0.61, ReefHome.WINDOW: 0.56, "grand_piano": 0.56}
const BED_SIDE := 0.56            # the same in a bed for two
const REACH := 5.0                # from a seat, on the host
const DROP := 0.55                # an edge is where the ground falls this much
const EDGE_IN := 0.13             # how far from the edge we sit
const EDGE_LOW := 0.115           # and how far a body sinks when it does
const DOZE := 9.0                 # seconds under a blanket without stirring
const STIR := 0.05

var together: Together
var _made := {}                   # beds somebody was in a moment ago
var rows := {}                    # piece -> [peer on the left, peer on the right], and two more on a corner sofa
var edges := {}                   # peer -> [where, which way they face]
var _mine := 0                    # the piece we sit on
var _side := 0
var _shift := 0.0
var _left := 0.0
var _away := {}                   # host: peer -> seconds they haven't been sitting
var _stirred := {}                # peer -> [yaw, pitch, when]
var _covers := {}                 # tie -> the blanket over it
var _look_wait := 0.0
var _edge := {}                   # the edge we could sit on
var _exit_from := Vector3.INF
var _turned := {}                 # peers whose body we turned to their seat


func _ready() -> void:
	process_priority = 61
	Net.ended.connect(func(_why: String) -> void:
		rows.clear()
		edges.clear()
		_away.clear()
		_stirred.clear()
		_mine = 0
		for node: Node3D in _covers.values():
			node.queue_free()
		_covers.clear())
	Net.roster_changed.connect(_forget_gone)


func _forget_gone() -> void:
	for id: int in rows.keys():
		rows[id] = rows[id].duplicate()
		for i: int in rows[id].size():
			if rows[id][i] != 0 and not Net.roster.has(rows[id][i]):
				rows[id][i] = 0
		if nobody(rows[id]):
			rows.erase(id)
	for list: Dictionary in [edges, _away, _stirred]:
		for peer: int in list.keys():
			if not Net.roster.has(peer):
				list.erase(peer)


# ------------------------------------------------------------------ who sits where

static func wide(kind: String) -> bool:
	return WIDE.has(kind) or GrandLooks.SEATS.has(kind) or Bedding.for_two(kind) or Picnic.is_one(kind)


static func nobody(row: Array) -> bool:
	return row.all(func(peer: int) -> bool: return peer == 0)


static func empty(kind: String) -> Array:
	var out: Array = []
	out.resize(GrandLooks.many(kind))
	out.fill(0)
	return out


## Which way we look from the place we just took.
func my_turn(piece: Base.Piece) -> float:
	return piece_turn(piece, _side)


## Where we sit on a sofa round a corner.
func my_seat(piece: Base.Piece) -> Vector3:
	return GrandLooks.seat(piece, _side if _mine == piece.id else 0)


## The place we took on a piece, 0 for the only one or the left one.
func side_of(peer: int) -> int:
	var id := row_of(peer)
	return maxi(0, rows[id].find(peer)) if id != 0 else 0


static func half(kind: String) -> float:
	return Picnic.SIDE if Picnic.is_one(kind) else (BED_SIDE if Bedding.for_two(kind) else float(WIDE.get(kind, 0.0)))


## The same for these two: wide hats and hair push them a little further out.
static func half_for(kind: String, a: Critter, b: Critter) -> float:
	return half(kind) + clampf((ClosePose.half(a) + ClosePose.half(b)) * 0.5 - half(kind), 0.0, 0.02 if kind == ReefHome.WINDOW else 0.08)


func row_of(peer: int) -> int:
	for id: int in rows:
		if peer in rows[id]:
			return id
	return 0


func shared(peer: int) -> bool:
	var id := row_of(peer)
	return id != 0 and rows[id][side_of(peer) ^ 1] != 0


## Whoever sits right beside this player, wherever that is: on a sofa, a boat, a log, the pier.
func neighbour(peer: int) -> int:
	var p: Player = together.world.players.get(peer)
	if p == null or not _sits(p):
		return 0
	var id := row_of(peer)
	if id != 0:
		return rows[id][side_of(peer) ^ 1]
	var best := 0
	var near := 1.42
	var at := Together.where(p)
	for q: Player in together.world.players.values():
		if q == p or not _sits(q) or row_of(q.id) != 0:
			continue
		var to := Together.where(q) - at
		var flat := Vector2(to.x, to.z).length()
		if flat < near and flat > 0.6 and absf(to.y) < 0.4 and _in_line(p, q, to):
			near = flat
			best = q.id
	return best


## Beside each other, not one in front of the other.
func _in_line(p: Player, q: Player, to: Vector3) -> bool:
	var turn := _facing(p)
	if is_nan(turn):
		turn = _facing(q)
	if is_nan(turn):
		return true
	return absf(to.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP, turn))) < 0.45


func beside(a: int, b: int) -> bool:
	return b != 0 and (neighbour(a) == b or neighbour(b) == a)


func _sits(p: Player) -> bool:
	if p.sitting:
		return true
	var ship := together.world.shipyard.aboard(p.id)
	return ship != null and not p.deck.up and ship.sits(ship.rider(p.id)) and not ship.in_cabin(ship.rider(p.id))


## Which way their seat faces, as far as we know.
func _facing(p: Player) -> float:
	var id := row_of(p.id)
	var piece: Base.Piece = together.world.base.pieces.get(id)
	if piece != null:
		return piece_turn(piece, side_of(p.id))
	if edges.has(p.id):
		return edges[p.id][1]
	var ship := together.world.shipyard.aboard(p.id)
	if ship != null and not p.deck.up:
		return ship.rotation.y + ship.seat_turn(ship.rider(p.id))
	return NAN


func piece_turn(piece: Base.Piece, side := 0) -> float:
	if GrandLooks.SEATS.has(piece.kind):
		return GrandLooks.turn(piece, side)
	if piece.kind == ReefHome.WINDOW:
		return ReefFittings.seat_frame(together.world.base, piece).basis.get_euler().y
	var turned := piece.kind in Homely.SEAT_IN or piece.kind in RoomFurniture.SEAT_IN or Bedding.is_bed(piece.kind)
	return piece.yaw + (PI if turned else 0.0)


# ------------------------------------------------------------------ sitting down

## Whether there's a place for us, and which. Says why not.
func take(p: Player, piece: Base.Piece) -> bool:
	var row: Array = rows.get(piece.id, empty(piece.kind))
	var free := range(row.size()).filter(func(i: int) -> bool: return row[i] in [0, p.id])
	if free.is_empty() or not wide(piece.kind) and free.size() < 2:
		var who: int = row[0] if row[0] != 0 else row[1]
		p.angler.message.emit(("Every place is taken" if row.size() > 2 else "There's room for two") if wide(piece.kind) else "%s sits there" % Net.name_of(who))
		return false
	var local := (p.global_position - piece.pos).rotated(Vector3.UP, -piece.yaw)
	if piece.kind == ReefHome.WINDOW:
		local = ReefFittings.seat_frame(together.world.base, piece).affine_inverse() * p.global_position
	if row.size() > 2:
		_side = GrandLooks.nearest(piece, free, p.global_position)
	else:
		_side = (1 if local.x > 0.0 else 0) if free.size() == 2 else free[0]
	_mine = piece.id
	_shift = 0.0
	_exit_from = p.global_position
	_sit.rpc_id(1, piece.id, _side)
	return true


func stood() -> void:
	if _mine != 0 or edges.has(Net.my_id()):
		_mine = 0
		if Net.active:
			_stand.rpc_id(1)


@rpc("any_peer", "reliable", "call_local")
func _sit(id: int, side: int) -> void:
	if not multiplayer.is_server() or not Net.active or side < 0 or side > 15:
		return
	var peer := Net.sender()
	var p: Player = together.world.players.get(peer)
	var piece: Base.Piece = together.world.base.pieces.get(id)
	if p == null or piece == null or not (Pieces.LIST[piece.kind].has("seat") or piece.kind == FairData.WHEEL or Bedding.is_bed(piece.kind)) or Together.where(p).distance_to(piece.at()) > REACH:
		return
	if piece.kind == FairData.WHEEL and not together.world.fair.wheel.may_sit(piece, side):
		_full.rpc_id(peer, id)
		return
	_leave(peer)
	var row: Array = rows.get(id, empty(piece.kind))
	if side >= row.size():
		return
	if not wide(piece.kind):
		if not nobody(row):
			_full.rpc_id(peer, id)
			return
		side = 0
	elif row[side] != 0:
		side = side ^ 1 if row.size() == 2 or row[side ^ 1] == 0 else row.find(0)
		if side < 0:
			_full.rpc_id(peer, id)
			return
	if row[side] != 0 or Bedding.for_two(piece.kind) and row[side ^ 1] != 0 and not together.sweet.may(peer, row[side ^ 1]):
		_full.rpc_id(peer, id)
		return
	row = row.duplicate()
	row[side] = peer
	_away[peer] = 0.0
	_row.rpc(id, row)


@rpc("any_peer", "reliable", "call_local")
func _stand() -> void:
	if multiplayer.is_server():
		_leave(Net.sender())


func _leave(peer: int) -> void:
	for id: int in rows.keys():
		if peer in rows[id]:
			var row: Array = rows[id].duplicate()
			row[row.find(peer)] = 0
			_row.rpc(id, row)
	if edges.has(peer):
		_edge_of.rpc(peer, Vector3.ZERO, 0.0, false)


@rpc("any_peer", "reliable", "call_local")
func _sit_edge(at: Vector3, turn: float) -> void:
	if not multiplayer.is_server() or not Net.active or not at.is_finite() or not is_finite(turn):
		return
	var p: Player = together.world.players.get(Net.sender())
	if p == null or Together.where(p).distance_to(at) > 3.5:
		return
	_leave(Net.sender())
	_away[Net.sender()] = 0.0
	_edge_of.rpc(Net.sender(), at, wrapf(turn, -PI, PI), true)


@rpc("authority", "reliable", "call_local")
func _row(id: int, row: Array) -> void:
	if nobody(row):
		rows.erase(id)
	else:
		rows[id] = row
	var at := row.find(Net.my_id())
	if id == _mine and at >= 0:
		_side = at


@rpc("authority", "reliable", "call_local")
func _edge_of(peer: int, at: Vector3, turn: float, sits: bool) -> void:
	if sits:
		edges[peer] = [at, turn]
	else:
		edges.erase(peer)


## Somebody was quicker.
@rpc("authority", "reliable", "call_local")
func _full(id: int) -> void:
	var me := together.world.me
	if me == null or _mine != id:
		return
	_mine = 0
	me.angler.message.emit("That side is taken")
	if me.asleep:
		me.hands.get_up()
		if _exit_from.is_finite():
			me.teleport(_exit_from)
	elif me.sitting:
		me.stand_up()


func send_to(peer: int) -> void:
	for id: int in rows:
		_row.rpc_id(peer, id, rows[id])
	for other: int in edges:
		_edge_of.rpc_id(peer, other, edges[other][0], edges[other][1], true)
	for tie in together.sweet.ties:
		if tie.has_meta("cover"):
			_covered.rpc_id(peer, tie.a, tie.get_meta("cover"))


## Our own place on the seat, each tick: in the middle, or to our side with a friend there.
func hold(p: Player, delta: float) -> void:
	if _mine == 0:
		return
	var piece: Base.Piece = together.world.base.pieces.get(_mine)
	if piece == null:
		_mine = 0
		return
	if GrandLooks.SEATS.has(piece.kind):
		p.global_position = GrandLooks.seat(piece, _side)
		return
	var row: Array = rows.get(_mine, [0, 0])
	var to := 0.0
	if wide(piece.kind) and (row[0] != 0 and row[1] != 0 or Bedding.for_two(piece.kind) or Picnic.is_one(piece.kind)):
		to = half(piece.kind) * (_side * 2 - 1)
		var by: Player = together.world.players.get(row[1 - _side])
		if by != null and by != p and p.sitting:
			to = half_for(piece.kind, Sweet.body_of(p), Sweet.body_of(by)) * (_side * 2 - 1)
	_shift = to if p.asleep and _shift == 0.0 else lerpf(_shift, to, 1.0 - exp(-5.0 * delta))
	var at := piece.pos
	if p.asleep:
		at += Vector3(_shift, 0.5, -0.36 if Bedding.for_two(piece.kind) else 0.0).rotated(Vector3.UP, piece.yaw)
	elif piece.kind == ReefHome.WINDOW:
		at = ReefFittings.seat_frame(together.world.base, piece) * Vector3(_shift, 0, 0)
	elif piece.kind in Homely.SEAT_IN or piece.kind in RoomFurniture.SEAT_IN:
		at = Homely.seat_pose(piece, together.world) + Vector3(_shift, 0, 0).rotated(Vector3.UP, piece.yaw)
	else:
		at += Vector3(_shift, float(Pieces.LIST[piece.kind].seat) - 0.34, 0.02).rotated(Vector3.UP, piece.yaw) if not Picnic.is_one(piece.kind) else Picnic.seat(piece, _shift)
	p.global_position = at


func _physics_process(delta: float) -> void:
	_look_wait -= delta
	if not Net.active or not multiplayer.is_server():
		return
	_left -= delta
	if _left > 0.0:
		return
	_left = 0.5
	var all := edges.keys()
	for id: int in rows.keys():
		if not together.world.base.pieces.has(id):
			_row.rpc(id, [0, 0])
			continue
		all.append_array(rows[id].filter(func(peer: int) -> bool: return peer != 0))
	for peer: int in all:
		var p: Player = together.world.players.get(peer)
		_away[peer] = 0.0 if p != null and (p.sitting or p.asleep) else float(_away.get(peer, 0.0)) + 0.5
		if float(_away[peer]) > 1.6:
			_leave(peer)


# ------------------------------------------------------------------ the edge of a pier

## Looking down over an edge with nothing else to do: sit there, beside a friend if one does.
func edge_hands(h: Hands) -> bool:
	var p := h.player
	if together.world.me == null or p.pitch > -0.52 or not p.is_on_floor() or p.swimming or p.building() or p.held not in ["hand", "rod", "item"] or p.angler.state != Angler.State.IDLE or p.boat() != null:
		return false
	if _look_wait <= 0.0:
		_look_wait = 0.12
		_edge = _find_edge(p)
	if _edge.is_empty():
		return false
	h.prompt = "E  Sit %s" % ("beside %s" % Net.name_of(_edge.by) if _edge.by != 0 else "on the edge")
	if Controls.tapped("interact"):
		var it := _edge
		_edge = {}
		_look_wait = 0.4
		p.sit_at(it.at, it.turn, it.exit)
		_sit_edge.rpc_id(1, it.at, it.turn)
		Sfx.play("step", -14.0, 0.8)
	return true


func _floor(at: Vector3, low: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.35, at - Vector3.UP * low, together.world.me.collision_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if not hit.is_empty() and hit.normal.y > 0.6 else NAN


## Where the ground ends along a line, NAN when it doesn't within a step or so.
func _end_along(from: Vector3, way: Vector3, far := 1.25) -> float:
	if is_nan(_floor(from, 0.35)) or not is_nan(_floor(from + way * far, DROP)):
		return NAN
	var low := 0.0
	var high := far
	for i in 7:
		var mid := (low + high) * 0.5
		if is_nan(_floor(from + way * mid, DROP)):
			high = mid
		else:
			low = mid
	return low


func _find_edge(p: Player) -> Dictionary:
	var look := Vector3.FORWARD.rotated(Vector3.UP, p.yaw)
	var side := look.rotated(Vector3.UP, -PI * 0.5)
	var from := p.global_position + Vector3.UP * 0.03
	# Two lines side by side say which way the edge runs.
	var one := _end_along(from - side * 0.22, look)
	var two := _end_along(from + side * 0.22, look)
	if is_nan(one) or is_nan(two) or absf(one - two) > 0.5:
		return {}
	var a := from - side * 0.22 + look * one
	var b := from + side * 0.22 + look * two
	var along := (b - a).normalized()
	var out := along.rotated(Vector3.UP, PI * 0.5)
	if out.dot(look) < 0.0:
		out = -out
	var ground := _floor((a + b) * 0.5 - out * 0.15, 0.4)
	if is_nan(ground):
		return {}
	var spot := (a + b) * 0.5
	var by := 0
	# A friend who sits here already: right beside them, on our side of them.
	for peer: int in edges:
		var seat: Vector3 = edges[peer][0]
		var q: Player = together.world.players.get(peer)
		if peer == p.id or q == null or seat.distance_to(p.global_position) > 2.6 or absf(seat.y + EDGE_LOW - ground) > 0.25 or neighbour(peer) != 0:
			continue
		var turn: float = edges[peer][1]
		var theirs := Vector3.FORWARD.rotated(Vector3.UP, turn)
		if theirs.dot(out) < 0.9:
			continue
		var right := theirs.rotated(Vector3.UP, -PI * 0.5)
		var s := signf((p.global_position - seat).dot(right))
		var gap := clampf(ClosePose.half(Sweet.body_of(p)) + ClosePose.half(Sweet.body_of(q)) + 0.10, 1.14, 1.34)
		var next := seat + right * (s if s != 0.0 else 1.0) * gap
		if not is_nan(_floor(Vector3(next.x, ground, next.z) - theirs * 0.1, 0.4)):
			spot = next + theirs * EDGE_IN
			out = theirs
			by = peer
	var at := Vector3(spot.x, ground - EDGE_LOW, spot.z) - out * EDGE_IN
	var back := Vector3(spot.x, ground + 0.06, spot.z) - out * 0.55
	if is_nan(_floor(back, 0.4)):
		return {}
	return {"at": at, "turn": atan2(-out.x, -out.z), "exit": back, "by": by}


## On a picnic blanket you eat where you sit.
func meal(h: Hands, delta: float) -> bool:
	var piece: Base.Piece = together.world.base.pieces.get(_mine)
	return h.player.sitting and piece != null and Picnic.hands(h, delta, piece)


# ------------------------------------------------------------------ leaning

## Our keys while we lean on somebody.
func lean_hands(h: Hands, tie: Sweet.Tie, who: String) -> bool:
	var p := h.player
	if Controls.tapped("up") or Controls.move_vector() != Vector2.ZERO:
		together.sweet.let_go()
		if p.sitting:
			p.stand_up()
		return true
	var covered := tie.has_meta("cover")
	h.prompt = "Leaning on %s\n%s" % [who, "E  Kiss %s's cheek" % who if covered else "E  Share a blanket"]
	h.keys = "X  Sit up    Space  Stand up"
	if Controls.tapped("take_down"):
		together.sweet.let_go()
	elif Controls.tapped("interact") and covered:
		together.sweet.ask(Sweet.KISS, tie.other(p.id))
	elif Controls.tapped("interact"):
		_cover.rpc_id(1)
	return true


@rpc("any_peer", "reliable", "call_local")
func _cover() -> void:
	if not multiplayer.is_server():
		return
	var tie := together.sweet.tie_of(Net.sender())
	if tie != null and tie.kind == Sweet.LEAN and not tie.has_meta("cover"):
		_covered.rpc(tie.a, Clock.now)


@rpc("authority", "reliable", "call_local")
func _covered(a: int, since: float) -> void:
	var tie := together.sweet.tie_of(a)
	if tie == null:
		return
	tie.set_meta("cover", since)
	var p: Player = together.world.players.get(a)
	if p != null and DisplayServer.get_name() != "headless" and absf(Clock.now - since) < 2.0:
		Sfx.play_at("hug", p.global_position + Vector3.UP, -14.0, 0.7, 12.0)


## Seconds since somebody last looked around.
func _quiet(p: Player) -> float:
	var was: Array = _stirred.get(p.id, [99.0, 0.0, Clock.now])
	if absf(angle_difference(float(was[0]), p.yaw)) > STIR or absf(float(was[1]) - p.pitch) > STIR:
		was = [p.yaw, p.pitch, Clock.now]
		_stirred[p.id] = was
	return Clock.now - float(was[2])


## Which way the two of them face.
func pair_turn(a: Player, b: Player) -> float:
	for p: Player in [a, b]:
		var turn := _facing(p)
		if not is_nan(turn):
			return turn
	var line := Sweet.seen_at(b) - Sweet.seen_at(a)
	var out := Vector3(line.x, 0, line.z).normalized().rotated(Vector3.UP, PI * 0.5)
	var look := Vector3.FORWARD.rotated(Vector3.UP, a.yaw) + Vector3.FORWARD.rotated(Vector3.UP, b.yaw)
	if out.dot(look) < 0.0:
		out = -out
	return atan2(-out.x, -out.z)


static func _lean_of(i: int, s: float) -> Vector3:
	return Vector3(0, 0, -s * (0.03 + 0.025 * float(i == 0)))


static func _nod_of(i: int, s: float, tip: float) -> Vector3:
	return Vector3(0.06, s * 0.10, -s * (tip if i == 0 else tip * 0.62))


## How far the heads can tip to each other until fur meets fur. Wide hats and hair meet sooner, and
## the widest make two people sit up straight.
func _tip(tie: Sweet.Tie, a: Critter, b: Critter, apart: float, sa: float) -> float:
	var key := hash([a.look, b.look, snappedf(apart, 0.04), sa])
	if int(tie.get_meta("fits", 0)) == key:
		return tie.get_meta("tip")
	var tip := -0.30
	var most := 0.30
	for step in 5:
		var mid := (tip + most) * 0.5
		var ta := ClosePose.head_place(_lean_of(0, sa), _nod_of(0, sa, mid))
		var tb := Transform3D(Basis.IDENTITY, Vector3(sa * apart, 0, 0)) * ClosePose.head_place(_lean_of(1, -sa), _nod_of(1, -sa, mid))
		if ClosePose.room_for(a, ta, b, tb, Vector3(-sa, 0, 0), 0.020) <= 0.0:
			tip = mid
		else:
			most = mid
	tie.set_meta("fits", key)
	tie.set_meta("tip", tip)
	return tip


func draw_lean(tie: Sweet.Tie, a: Player, b: Player, on: float, delta: float) -> void:
	var turn := pair_turn(a, b)
	var pa := Sweet.seen_at(a)
	var pb := Sweet.seen_at(b)
	var right := Vector3.RIGHT.rotated(Vector3.UP, turn)
	var sa := signf((pb - pa).dot(right))
	if sa == 0.0:
		sa = 1.0
	var ca := Sweet.body_of(a)
	var cb := Sweet.body_of(b)
	var apart := Vector2(pb.x - pa.x, pb.z - pa.z).length()
	# On a narrow bench in a boat two round heads don't fit side by side: each makes a little room.
	var more := clampf(ClosePose.half(ca) + ClosePose.half(cb) + 0.08 - apart, 0.0, 0.34) if row_of(a.id) == 0 else 0.0
	if more > 0.0:
		for i in 2:
			var p: Player = [a, b][i]
			if p.local:
				continue
			var out := right * (-sa if i == 0 else sa) * more * (1.0 if a.local or b.local else 0.5) * on
			var by := p.global_basis.orthonormalized().inverse() * out
			p._critter.position.x = by.x
			p._critter.position.z = by.z
		apart += more
	var tip := _tip(tie, ca, cb, apart, sa)
	var covered := tie.has_meta("cover") and not tie.gone
	var under := move_toward(float(tie.get_meta("under", 0.0)), 1.0 if covered else 0.0, delta * 1.6)
	tie.set_meta("under", under)
	for i in 2:
		var p: Player = [a, b][i]
		var c: Critter = [ca, cb][i]
		var s := sa if i == 0 else -sa
		var sleepy := 0.0
		if covered and Clock.now - float(tie.get_meta("cover")) > DOZE:
			sleepy = smoothstep(DOZE, DOZE + 2.5, _quiet(p))
		tie.set_meta("doze%d" % i, sleepy)
		var breath := sin(Clock.now * (1.1 if sleepy > 0.5 else 1.7) + i * 0.7) * 0.012
		if not p.local:
			c.rotation.y = angle_difference(p.rotation.y, turn) * on
			ClosePose.lean(c, _lean_of(i, s) * on)
		ClosePose.nod(c, _nod_of(i, s, tip) + Vector3(-0.17 * sleepy + breath, 0, 0), on)
		ClosePose.shut_eyes(c, sleepy * on, true)
		# Inner paws hold each other between them, under the blanket or on it.
		var inner := 1 if s > 0.0 else 0
		var middle := (ClosePose.shoulder(ca, 1 if sa > 0.0 else 0) + ClosePose.shoulder(cb, 0 if sa > 0.0 else 1)) * 0.5
		var hold := middle + Vector3.DOWN * 0.16 + Vector3.FORWARD.rotated(Vector3.UP, turn) * 0.13
		ClosePose.arm_to(c, inner, hold.lerp(Bedding.on_wool(hold, (pa + pb) * 0.5), under), on)
		var out := -1.0 if inner == 1 else 1.0
		var lap := Vector3(0.10 * out, 0.34, -c.fig.girth(0.34).y - 0.05)
		ClosePose.arm_to(c, 1 - inner, c._body.global_transform * lap.lerp(Bedding.under_wool(c, out), under), on)
	ClosePose.ears_apart(ca, cb, on)
	_blanket(tie, ca, cb, (pa + pb) * 0.5, turn, apart, under * on, sa)


func _blanket(tie: Sweet.Tie, ca: Critter, cb: Critter, at: Vector3, turn: float, apart: float, on: float, sa: float) -> void:
	var key := tie.get_instance_id()
	var node: Node3D = _covers.get(key)
	if on <= 0.01:
		if node != null:
			node.queue_free()
			_covers.erase(key)
		return
	if DisplayServer.get_name() == "headless":
		return
	if node == null:
		var seat: Base.Piece = together.world.base.pieces.get(row_of(tie.a))
		node = Bedding.blanket(ca if sa > 0.0 else cb, cb if sa > 0.0 else ca, apart, seat != null and seat.kind in [ReefHome.WINDOW, CosyCorner.NEST])
		add_child(node)
		_covers[key] = node
	node.global_transform = Transform3D(Basis(Vector3.UP, turn), at + Vector3.UP * (-0.42 * (1.0 - on)))
	node.scale = Vector3(1.0, 0.35 + 0.65 * on, 1.0)
	var doze := minf(float(tie.get_meta("doze0", 0.0)), float(tie.get_meta("doze1", 0.0)))
	Bedding.dream(node.get_child(1), doze)


func _process(_delta: float) -> void:
	if Net.dedicated:
		return
	for key: int in _covers.keys():
		var tie := instance_from_id(key)
		if tie == null or not together.sweet.ties.has(tie) and not together.sweet.fading.has(tie):
			_covers[key].queue_free()
			_covers.erase(key)
	# Whoever sits or sleeps faces the way the seat does, and only their head looks around.
	var before := _turned
	_turned = {}
	for id: int in rows:
		var piece: Base.Piece = together.world.base.pieces.get(id)
		if piece == null:
			continue
		for i: int in rows[id].size():
			var turn := piece_turn(piece, i)
			var p: Player = together.world.players.get(rows[id][i])
			if p == null:
				continue
			if p.asleep:
				Bedding.lay_down(p, piece, i, rows[id])
				_turned[p.id] = true
			elif p.sitting and not p.local and together.sweet.tie_of(p.id) == null:
				_sit_straight(p, turn)
				_turned[p.id] = true
			if p.sitting and not p.in_hammock():
				ClosePose.feet_out(Sweet.body_of(p))
				_turned[p.id] = true
			if p.sitting:
				for c: Critter in [p._critter, p._shadow] if p.local else [p._critter]:
					ClosePose.lean_back(c)
				_turned[p.id] = true
		Bedding.tuck_in(piece, rows[id], together.world)
		if Bedding.is_bed(piece.kind):
			_made[id] = true
	for id: int in _made.keys():
		if not rows.has(id):                    # everybody is up: make the bed
			_made.erase(id)
			var bed: Base.Piece = together.world.base.pieces.get(id)
			if bed != null:
				Bedding.tuck_in(bed, [0, 0], together.world)
	for peer: int in edges:
		var p: Player = together.world.players.get(peer)
		if p == null or not p.sitting:
			continue
		if not p.local and together.sweet.tie_of(peer) == null:
			_sit_straight(p, edges[peer][1])
			_turned[peer] = true
		# Legs over the edge, swinging a little.
		for c: Critter in [p._critter, p._shadow] if p.local else [p._critter]:
			if c.seen != Critter.Seen.INSIDE:
				ClosePose.feet_out(c)
				_turned[peer] = true
			for i in 2:
				c._legs[i].rotation.x = 0.98 + 0.17 * sin(Clock.now * 1.9 + i * 2.1 + peer % 5) + (0.25 - Critter.LEAN if c.seen == Critter.Seen.INSIDE else 0.0)


	for peer: int in before:
		if not _turned.has(peer) and together.world.players.has(peer):
			var p: Player = together.world.players[peer]
			if not p.asleep:
				Bedding.get_up(p)
			if together.sweet.tie_of(peer) == null:
				ClosePose.let_be(Sweet.body_of(p))


static func _sit_straight(p: Player, turn: float) -> void:
	var off := angle_difference(p.rotation.y, turn)
	p._critter.rotation.y = off
	p._critter.head.rotation.y = clampf(-off, -1.15, 1.15)


## Nothing to hold: both paws are in our lap.
func paws(want: Array[Vector3]) -> void:
	want[0] = Paws.AWAY[0]
	want[1] = Paws.AWAY[1]


## Leaning on somebody tips our own view a little their way.
func tilt(p: Player) -> float:
	var tie := together.sweet.tie_of(p.id)
	if tie == null or tie.kind != Sweet.LEAN or not together.world.players.has(tie.other(p.id)):
		return 0.0
	var to: Vector3 = together.world.players[tie.other(p.id)].global_position - p.global_position
	return -0.10 * to.rotated(Vector3.UP, -p.yaw).normalized().x
