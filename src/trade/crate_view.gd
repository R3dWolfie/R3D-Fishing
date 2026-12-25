class_name CrateView
extends Node3D
## The crates on the pier: what's in them so far, whose they are and who gets them. Nothing moves by itself:
## things go in out of somebody's paw, somebody pushes the lid on, and Basil leans out of the market boat and
## heaves the crate aboard.

const LID_TIME := 0.85
const FLY := 0.30                     # a jar's way out of the paw
const NEXT := 0.075
const STANDS := [Vector3(0.40, 0.74, -1.84), Vector3(0.40, 0.74, 1.84)]   # where Basil steps up onto the edge to get it
const RIDES := [Vector3(-0.44, 0.60, -1.62), Vector3(-0.44, 0.60, 1.62)]  # and where it stands on board
const HELD := 0.70                    # how far in front of him he carries it
const HELD_AT := 1.08                 # and how high its bottom is then
const SEATED := Vector3(-0.36, 0.78, 0.02)

var trade: Trade
var stale := true
var _made := {}                      # order id -> {root, crate, goods, state, sign, ...}
var _by := {}                        # order id -> whose paws were at it last
var _slow := 0.0


func _ready() -> void:
	process_priority = 66             # after the boat, after everybody's bodies


func reset() -> void:
	for row: Dictionary in _made.values():
		if is_instance_valid(row.root):
			row.root.queue_free()
	_made.clear()
	_by.clear()
	stale = true


func by(id: int, peer: int) -> void:
	_by[id] = peer


func _process(_delta: float) -> void:
	if Net.dedicated or not Net.active or trade.world.me == null:
		return
	_slow -= _delta
	if stale or _slow <= 0.0:
		_slow = 0.5
		stale = false
		_look_round()
	for id: int in _made:
		var row: Dictionary = _made[id]
		if is_instance_valid(row.root):
			_lid(row)
			if row.state == "aboard":
				_heave(row)


func _look_round() -> void:
	var seen := {}
	for r: Dictionary in trade.orders.list:
		if r.state in ["open", "full", "packed"]:
			seen[int(r.id)] = true
			_dress(r)
		elif r.state == "aboard" and _made.has(int(r.id)):
			seen[int(r.id)] = true
			_made[int(r.id)]["state"] = "aboard"
			_made[int(r.id)]["at"] = float(r.at)
	for id: int in _made.keys():
		if not seen.has(id) or not is_instance_valid(_made[id].root):
			if is_instance_valid(_made[id].root):
				_made[id].root.queue_free()
			_made.erase(id)
			_by.erase(id)


## [across, deep, layers] for a crate of so many.
static func room(n: int) -> Array:
	if n <= 6:
		return [3, 2, 1]
	if n <= 12:
		return [3, 2, 2]
	if n <= 24:
		return [4, 3, 2]
	return [5, 3, 3]


func _dress(r: Dictionary) -> void:
	var id := int(r.id)
	var row: Dictionary = _made.get(id, {})
	var size := room(r.n)
	if row.is_empty():
		row = _new(r, size)
	var dots := hash(Companies.dots(r.company))
	if row.dots != dots:
		row.dots = dots
		row.label.mesh = GoodsLooks.crate_label(size, Companies.dots(r.company))
		row.lid.mesh = GoodsLooks.crate_lid(size, Companies.dots(r.company))
	var n := Orders.filled(r)
	if row.count != n:
		_fill(r, row, n, size)
	row.words.text = "For %s\n%s" % [OrderLetters.name_of(r.kind), "%d of %d" % [n, r.n] if r.state == "open" else "all %d" % r.n]
	if r.state == "packed" and row.state != "packed":
		row["lid_at"] = -99.0 if String(row.state).is_empty() else Clock.now
		row["lid_by"] = int(_by.get(id, 0))
	row.state = r.state


func _new(r: Dictionary, size: Array) -> Dictionary:
	var root := Node3D.new()
	root.position = Orders.crate_at(r.spot)
	root.rotation.y = -PI / 2
	add_child(root)
	var row := {"root": root, "count": -1, "state": "", "dots": 0, "spot": int(r.spot), "size": GoodsLooks.crate_size(size)}
	row["crate"] = trade.view._drawn(root, GoodsLooks.crate(size))
	var goods := Node3D.new()
	root.add_child(goods)
	row["goods"] = goods
	row["label"] = trade.view._drawn(root, null, null, false)
	row["lid"] = trade.view._drawn(root, null)
	var words := Label3D.new()
	words.font = UiKit.FONT
	words.font_size = 48 if size[2] == 1 else 60
	words.pixel_size = 0.0021
	words.line_spacing = -10
	words.modulate = Color("4a3428")
	words.outline_size = 0
	words.position = GoodsLooks.crate_words(size)
	root.add_child(words)
	row["words"] = words
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = row.size
	shape.shape = box
	shape.position.y = box.size.y * 0.5
	body.add_child(shape)
	root.add_child(body)
	row["body"] = body
	_made[int(r.id)] = row
	root.scale = Vector3.ONE * 0.05
	root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return row


## The paw a thing comes out of, for whoever it is.
func _paw(peer: int) -> Vector3:
	var who: Player = trade.world.players.get(peer)
	if who == null:
		return Vector3.INF
	if who.local:
		return who.camera.global_transform * Vector3(0.30, -0.22, -0.60)
	return who._critter.hand.global_position if who._critter != null else Vector3.INF


## Out of the paw, one after the other, in a bow into its place.
func _fill(r: Dictionary, row: Dictionary, n: int, size: Array) -> void:
	var first := int(row.count) < 0
	var had: int = maxi(0, row.count)
	row.count = n
	var all: Array = []
	for item: String in r.got:
		for i in int(r.got[item]):
			all.append(item)
	var paw := _paw(int(_by.get(int(r.id), 0)))
	row["busy_until"] = Clock.now + minf(n - had, 20) * NEXT + FLY if not first else 0.0
	for i in range(row.goods.get_child_count(), n):
		var m := trade.view._drawn(row.goods, Items.mesh_of(all[i] if i < all.size() else all[-1]))
		var box := m.mesh.get_aabb()
		var k := GoodsLooks.IN_CRATE / maxf(box.size.x, 0.01)
		var at := GoodsLooks.in_crate(size, i, int(r.n)) - Vector3(0, box.position.y * k, 0)
		m.scale = Vector3.ONE * k
		m.position = at
		m.rotation.y = 0.2 * sin(i * 1.9)
		if first or not paw.is_finite():
			continue
		var from: Vector3 = row.root.global_transform.affine_inverse() * paw
		m.hide()
		var tw := m.create_tween()
		tw.tween_interval(NEXT * minf(i - had, 20))
		tw.tween_callback(m.show)
		tw.tween_method(func(t: float) -> void:
			m.position = from.lerp(at, t) + Vector3.UP * 0.30 * sin(PI * t), 0.0, 1.0, FLY)
		tw.tween_callback(func() -> void: Sfx.play_at("goods_in", row.root.global_position, -9.0, randf_range(1.0, 1.35), 16.0))


# ------------------------------------------------------------------ the lid

## It leans against the crate from the start. Then it goes up over the edge and down on top, paws on it.
func _lid(row: Dictionary) -> void:
	var s: Vector3 = row.size
	# On edge: what's its depth points up, its top looks away from the crate.
	var leans := Transform3D(Basis(Vector3.BACK, 0.17) * Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(s.x * 0.5 + 0.10, s.z * 0.5 + 0.03, 0.0))
	var rests := Transform3D(Basis.IDENTITY, Vector3.UP * s.y)
	if row.state in ["open", "full"]:
		row.lid.transform = leans
		return
	var t := clampf((Clock.now - float(row.get("lid_at", -99.0))) / LID_TIME, 0.0, 1.0)
	# Up onto the near edge, and from there it's pushed home.
	var up := smoothstep(0.0, 0.45, t)
	var push := smoothstep(0.50, 0.94, t)
	var near := Transform3D(Basis(Vector3.RIGHT, 0.20), Vector3(0, s.y + 0.055, s.z * 0.74))
	var now := leans.interpolate_with(near, up)
	now.origin += Vector3.UP * 0.18 * sin(PI * up)
	row.lid.transform = now.interpolate_with(rests, push)
	if t >= 1.0 and not row.get("closed", false):
		row["closed"] = true
		if Clock.now - float(row.lid_at) < 2.0:
			Sfx.play_at("goods_plomp", row.root.global_position, 0.0, 0.8, 26.0)
			TradeView._squash(row.root.create_tween(), row.root, 1.0, 0.14)
	if t < 1.0:
		var who: Player = trade.world.players.get(int(row.get("lid_by", 0)))
		if who != null and not who.local and who._critter != null:
			for i in 2:
				ClosePose.arm_to(who._critter, i, _lid_edge(row, i), 1.0)


## Where a paw goes on it: the near corners.
func _lid_edge(row: Dictionary, i: int) -> Vector3:
	var s: Vector3 = row.size
	var a: Vector3 = row.lid.global_transform * Vector3(-s.x * 0.36, 0.0, s.z * 0.5)
	var b: Vector3 = row.lid.global_transform * Vector3(s.x * 0.36, 0.0, s.z * 0.5)
	var who: Player = trade.world.players.get(int(row.get("lid_by", 0)))
	if who == null:
		return a if i == 0 else b
	var right := who.look_basis() * Vector3.RIGHT
	return (a if a.dot(right) < b.dot(right) else b) if i == 0 else (b if a.dot(right) < b.dot(right) else a)


## Paws that are pushing a lid or handing things in have nothing else in them.
func busy(peer: int) -> bool:
	for id: int in _made:
		var row: Dictionary = _made[id]
		if int(row.get("lid_by", 0)) == peer and row.state == "packed" and Clock.now - float(row.get("lid_at", -99.0)) < LID_TIME + 0.12 and Clock.now >= float(row.lid_at):
			return true
	return false


## Our own two, as we see them. True while they push a lid.
func paws(who: Player, want: Array[Vector3], sure: Array) -> bool:
	if not busy(who.id):
		return false
	var reach := 1.18
	for row: Dictionary in _made.values():
		if int(row.get("lid_by", 0)) == who.id and row.state == "packed" and is_instance_valid(row.root):
			for i in 2:
				var arm: Vector3 = Paws.SHOULDERS[i]
				want[i] = arm + (who._paws.to_local(_lid_edge(row, i)) - arm).limit_length(reach)
				sure[i] = true
	return true


# ------------------------------------------------------------------ Basil and the crate

## He gets up, leans out over the edge, takes it with both paws, the boat goes down with the two of them, and
## then it stands on the end of his boat until he has rowed away with it.
func _heave(row: Dictionary) -> void:
	var stock: StockView = trade.world.cafe.stock.view
	var boat: Node3D = stock._boat
	if boat == null or stock._seller == null:
		row.root.visible = not row.get("rode", false)
		return
	row["rode"] = true
	if row.has("body") and is_instance_valid(row.body):
		row.body.queue_free()
		row.erase("body")
	var t := Clock.now - float(row.at)
	if t < 0.0:
		return                           # he's still busy with the other one
	var spot := int(row.spot) % 2
	var side := -1.0 if spot == 0 else 1.0
	# The boat feels it: down at that end while he lifts, and a little for good.
	var weight := smoothstep(1.10, 1.60, t) * (1.0 - 0.62 * smoothstep(2.3, 2.9, t)) + 0.35 * sin(clampf((t - 2.55) / 0.5, 0.0, 1.0) * PI) if t < 3.2 else 0.38
	boat.position.y -= 0.16 * weight
	boat.rotation.x += side * 0.085 * weight
	boat.rotation.z -= 0.07 * smoothstep(0.6, 1.2, t) * (1.0 - smoothstep(1.7, 2.3, t))
	var sea := boat.global_transform.orthonormalized()
	var pier := Transform3D(Basis(Vector3.UP, -PI / 2), Orders.crate_at(row.spot))
	var stand: Vector3 = STANDS[spot]
	# He turns round with it: from the pier, past the end of the boat, to where it goes.
	var turned := smoothstep(1.66, 2.36, t)
	var yaw := -PI * 0.5 - side * PI * turned
	var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
	var carried := sea * Transform3D(Basis(Vector3.UP, PI / 2 + yaw + PI * 0.5), Vector3(stand.x, HELD_AT, stand.z) + ahead * (HELD + float(row.size.z) * 0.5 - 0.25))
	var rides := sea * Transform3D(Basis(Vector3.UP, PI / 2 + PI), RIDES[spot])
	# Up and out over the edge of the planks before it goes down with him and the boat.
	var out := carried
	out.origin.y = pier.origin.y + 0.18
	var now := pier.interpolate_with(out, smoothstep(0.95, 1.46, t))
	now.origin += Vector3.UP * 0.20 * sin(PI * smoothstep(0.95, 1.46, t))
	now = now.interpolate_with(carried, smoothstep(1.46, 1.66, t)).interpolate_with(rides, smoothstep(2.34, 2.62, t))
	row.root.global_transform = now
	if t >= 2.62 and not row.get("landed", false):
		row["landed"] = true
		if t < 4.4:
			Sfx.play_at("goods_plomp", now.origin, -3.0, 0.7, 26.0)
	if t < Orders.LOADS:
		_basil(stock._seller, row, t, stand, yaw)
		_says_above(stock, stock._seller, 1.95)          # what he says comes along with him
	elif not row.get("sat", false):
		row["sat"] = true
		stock._seller.position = SEATED
		stock._seller.rotation = Vector3(0, -PI * 0.5, 0)
		stock._seller.sitting = true
		stock._seller.load = 0.0
		_says_above(stock, boat, 2.25)


static func _says_above(stock: StockView, node: Node3D, lift: float) -> void:
	if stock._speech != null and stock._speech.bubble != null:
		stock._speech.bubble.above = node
		stock._speech.bubble.lift = lift


func _basil(c: Critter, row: Dictionary, t: float, stand: Vector3, yaw: float) -> void:
	var out := smoothstep(0.0, 0.50, t)                     # off the seat, and back at the end
	var home := smoothstep(2.80, 3.35, t)
	var there := out * (1.0 - home)
	c.sitting = there < 0.08
	c.position = SEATED.lerp(stand, there) + Vector3.UP * (0.24 * sin(PI * out) + 0.24 * sin(PI * home))
	c.pace = 0.0
	var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
	var lean := smoothstep(0.48, 0.90, t) * (1.0 - smoothstep(1.15, 1.62, t)) + 0.55 * smoothstep(2.30, 2.56, t) * (1.0 - smoothstep(2.62, 2.80, t))
	c.position += ahead * 0.16 * lean
	c.head.rotation.x = 0.40 * lean + 0.10 * c.load              # his nose stays up, or the hat is all one sees
	c.basis = (Basis(Vector3.UP, lerp_angle(yaw, -PI * 0.5, home)) * Basis(Vector3.RIGHT, -0.36 * lean)).scaled(Vector3.ONE * 0.90)
	c.load = smoothstep(1.0, 1.3, t) * (1.0 - smoothstep(2.5, 2.7, t))
	var grip := smoothstep(0.55, 0.92, t) * (1.0 - smoothstep(2.62, 2.82, t))
	if grip > 0.01:
		var box: Vector3 = row.size
		var root: Transform3D = (row.root as Node3D).global_transform
		var right := c.global_basis.x.normalized()
		var from := c.global_position + Vector3.UP * 0.7
		# The two corners nearest to him, one for each paw.
		var ends: Array = []
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				ends.append(root * Vector3(box.x * x * 0.94, box.y * 0.42, box.z * z * 0.94))
		ends.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
		var left_first: bool = ends[0].dot(right) < ends[1].dot(right)
		ClosePose.arm_to(c, 0, ends[0 if left_first else 1], grip)
		ClosePose.arm_to(c, 1, ends[1 if left_first else 0], grip)
