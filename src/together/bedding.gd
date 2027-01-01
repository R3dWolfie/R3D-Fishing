class_name Bedding
## Beds and blankets: a bed for two, the quilt that lies over whoever sleeps in it, the blanket two
## people share on a sofa, and the little sleepy signs over them. A sleeper lies with their head on
## the pillow, whichever way they looked when they lay down.

const TWO := "big_bed"
const PIECES := {TWO: {"name": "Bed for two", "tab": "Home", "slot": "free", "cost": {"plank": 9, "fibre": 14}, "size": Vector3(2.42, 0.86, 2.64), "dry": true,
	"about": "A side for each of you, under one quilt. You both wake up here from now on"}}
const QUILT := Color("e2604f")
const LINEN := Color("f7e9c8")
const TOP := 0.545                 # the quilt over an empty mattress
const HEAD := Vector3(0, 0.85, -0.40)      # where the middle of a sleeping head lies, sunk in its pillow
const BOARD := {"bed": 1.02, TWO: 1.17}    # how far the headboard is from the middle
const ROLL := 0.92                 # how far two turn to each other
const NOD := 0.16                  # a pillow lifts the top of the head a little

static var _quilts := {}
static var _zed: ArrayMesh


static func is_bed(kind: String) -> bool:
	return kind == "bed" or kind == TWO


static func for_two(kind: String) -> bool:
	return kind == TWO


# ------------------------------------------------------------------ whose bed it is

static func owned(data: Dictionary, name_: String) -> bool:
	return data.get("who", "") == name_ or data.get("who2", "") == name_


static func disown(data: Dictionary, name_: String) -> void:
	for key: String in ["who", "who2"]:
		if data.get(key, "") == name_:
			data.erase(key)


## The last two who said so wake up in a bed for two, one in a narrow one.
static func claim(p: Base.Piece, name_: String) -> void:
	if owned(p.data, name_):
		return
	if not for_two(p.kind):
		p.data["who"] = name_
	elif not p.data.has("who"):
		p.data["who"] = name_
	elif not p.data.has("who2"):
		p.data["who2"] = name_
	else:
		p.data["who"] = p.data.who2
		p.data["who2"] = name_


## Where they stand when they wake up.
static func wake_at(p: Base.Piece, name_: String) -> Vector3:
	var x := 0.0
	if for_two(p.kind):
		x = Snug.BED_SIDE * (1.0 if p.data.get("who2", "") == name_ else -1.0)
	return p.pos + Basis(Vector3.UP, p.yaw) * Vector3(x, 0.9, 0)


## Out of bed: onto the floor beside it, where there's room, or a wall and a roof can leave no way off it.
## To the side they look first, then the other one, then over the foot of it.
static func step_out(who: Player) -> void:
	if who.swimming or who.boat() != null:
		return
	for p: Base.Piece in who.world.base.pieces.values():
		if not is_bed(p.kind):
			continue
		var on := (who.global_position - p.pos).rotated(Vector3.UP, -p.yaw)
		var half: Vector3 = Pieces.LIST[p.kind].size * 0.5
		if absf(on.x) > half.x or absf(on.z) > half.z or on.y < -0.1 or on.y > 1.2:
			continue
		var side := half.x + 0.46
		if for_two(p.kind):
			side *= signf(on.x) if on.x != 0.0 else 1.0
		elif (who.look_basis() * Vector3.FORWARD).rotated(Vector3.UP, -p.yaw).x < 0.0:
			side = -side
		for spot: Vector3 in [Vector3(side, 0, 0.2), Vector3(side, 0, -0.5), Vector3(-side, 0, 0.2), Vector3(-side, 0, -0.5), Vector3(0, 0, half.z + 0.46)]:
			var at := Homely.stands(who, p.pos + spot.rotated(Vector3.UP, p.yaw), p.id)
			# Not through a thin wall into the room next door.
			if at.is_finite() and _open(who, p.pos + Vector3.UP * 1.0, at + Vector3.UP * 1.0):
				who.teleport(at)
				return
		return


static func _open(who: Player, from: Vector3, to: Vector3) -> bool:
	return who.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, World.SOLID)).is_empty()


# ------------------------------------------------------------------ models

## The head is at -Z, like the narrow bed's.
static func build(k: MeshKit) -> void:
	var oak := HomeLooks.OAK
	var honey := HomeLooks.HONEY
	for x: float in [-1.06, 1.06]:
		for z: float in [-1.14, 1.14]:
			k.blob(Vector3(x, 0.07, z), Vector3(0.12, 0.09, 0.12), HomeLooks.BARK, 5, 10)
	Homely._soft(k, Vector3(0, 0.2, 0.0), Vector3(2.32, 0.21, 2.44), 0.09, oak)
	Homely._cushion(k, Vector3(0, 0.36, 0.0), Vector3(2.2, 0.24, 2.34), HomeLooks.MILK)
	for s: float in [-1.0, 1.0]:
		Homely._cushion(k, Vector3(s * 0.555, 0.57, -0.70), Vector3(1.08, 0.26, 0.86), Color.WHITE, Basis(Vector3.RIGHT, -0.10))
		k.rod(Vector3(s * 1.13, 0.12, -1.23), Vector3(s * 1.13, 1.06, -1.23), 0.07, 0.062, 10, oak)
		k.blob(Vector3(s * 1.13, 1.12, -1.23), Vector3.ONE * 0.09, oak.lightened(0.08), 6, 12)
		k.rod(Vector3(s * 1.13, 0.12, 1.23), Vector3(s * 1.13, 0.52, 1.23), 0.062, 0.056, 10, oak)
		k.blob(Vector3(s * 1.13, 0.57, 1.23), Vector3.ONE * 0.078, oak.lightened(0.08), 6, 12)
	# The headboard is two round hills with a heart where they meet.
	Homely._soft(k, Vector3(0, 0.62, -1.23), Vector3(2.16, 0.70, 0.10), 0.045, honey)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 0.55, 0.95, -1.23), Vector3(0.56, 0.33, 0.052), honey, 7, 20)
	_heart(k, Vector3(0, 1.0, -1.165), 0.12, Color("e98b7a"))
	k.rod(Vector3(-1.10, 0.45, 1.24), Vector3(1.10, 0.45, 1.24), 0.05, 0.05, 9, honey)


static func _heart(k: MeshKit, at: Vector3, size: float, c: Color) -> void:
	var soft := Soft.new()
	CoupleLooks.heart(soft, at, size, c)
	k.verts.append_array(soft.verts)
	k.norms.append_array(soft.norms)
	k.cols.append_array(soft.cols)


## One quilt over the whole bed. Whoever lies there is a low soft rise under it, from the chin
## down to the toes; an empty side stays flat and reaches up to the pillow.
static func quilt(two: bool, left: bool, right: bool) -> ArrayMesh:
	var key := "%s %s %s" % [two, left, right]
	if _quilts.has(key):
		return _quilts[key]
	var wide := 1.17 if two else 0.645
	var far := 1.20 if two else 1.05
	var rows: Array = []
	var bodies: Array = [[-Snug.BED_SIDE, left], [Snug.BED_SIDE, right]] if two else [[0.0, left or right]]
	for i in 21:
		var t := i / 20.0
		var row: Array[Vector3] = []
		for j in 41:
			var u := j / 40.0 * 2.0 - 1.0
			var x := u * wide
			var flat := 1.0
			var chin := 0.0
			for body: Array in bodies:
				if body[1]:
					var d := absf(x - float(body[0]))
					flat *= 1.0 - exp(-pow(d / 0.36, 2.0))
					chin = maxf(chin, 1.0 - smoothstep(0.30, 0.62, d))
			var z := lerpf(lerpf(-0.36, -0.03, chin), far, t)
			var y := TOP + 0.012 * cos(x * 7.0) * cos(z * 7.0) + (1.0 - flat) * _rise(z, far)
			# The sides hang down over the edge of the mattress.
			var hang := smoothstep(0.91 if two else 0.95, 1.0, absf(u))
			y = lerpf(y, 0.25 + 0.015 * sin(z * 15.0), hang)
			y = lerpf(y, minf(y, 0.36), smoothstep(0.93, 1.0, t))
			row.append(Vector3(x * (1.0 + 0.02 * hang), y, z))
		rows.append(row)
	var k := Soft.new()
	k.sheet(rows, func(i: int, j: int) -> Color:
		if i < 2:
			return LINEN
		if not two:
			return QUILT if (i / 4 + j / 8) % 2 == 0 else QUILT.lightened(0.07)
		return [QUILT, QUILT.lightened(0.14), QUILT.lerp(Color("f2c14e"), 0.35)][(i / 4 + j / 6) % 3], Vector3(0, -3.0, 0.3), false)
	# A soft roll along the top, where it's folded back.
	var fold: Array = []
	var fat: Array = []
	for j in 41:
		fold.append(rows[0][j] as Vector3)
		fat.append(0.048 * (1.0 - 0.55 * smoothstep(0.86, 1.0, absf(j / 20.0 - 1.0))))
	k.chain(fold, fat, func(_i: int) -> Color: return LINEN)
	_quilts[key] = k.commit()
	return _quilts[key]


## How high somebody lifts the quilt, from their chin down to their toes.
static func _rise(z: float, far: float) -> float:
	return 0.205 * (1.0 - smoothstep(0.15, 0.62, z)) + 0.115 * smoothstep(0.15, 0.62, z) * (1.0 - smoothstep(far - 0.38, far - 0.10, z))


static var unseen := DisplayServer.get_name() == "headless"      # no quilts without a screen, only a test wants them


## Called every frame for a bed somebody is in, and once more when they're up.
static func tuck_in(p: Base.Piece, row: Array, world: World) -> void:
	if not is_bed(p.kind) or p.node == null or unseen:
		return
	var there := [false, false]
	for i in 2:
		var who: Player = world.players.get(row[i])
		there[i] = who != null and who.asleep
	var on: bool = there[0] or there[1]
	if not p.parts.has("quilt"):
		if not on:
			return
		_lay_quilt(p)
	p.parts.quilt.mesh = quilt(for_two(p.kind), there[0], there[1])
	p.parts.quilt.visible = on or for_two(p.kind)
	p.parts.quilt.position.y = 0.006 * sin(Clock.now * 1.3) if on else 0.0        # they breathe
	if not p.parts.has("dream"):
		var node := Node3D.new()
		node.position = Vector3(0, 1.42, -0.62)
		p.node.add_child(node)
		p.parts["dream"] = node
	dream(p.parts.dream, 1.0 if on else 0.0)


static func _lay_quilt(p: Base.Piece) -> void:
	var mi := MeshInstance3D.new()
	mi.material_override = Critter.felt()
	p.node.add_child(mi)
	p.parts["quilt"] = mi


## The bed as it stands there, made.
static func dress(p: Base.Piece) -> void:
	if for_two(p.kind) and not Net.dedicated and not p.parts.has("quilt") and p.node != null:
		_lay_quilt(p)
		p.parts.quilt.mesh = quilt(true, false, false)


## A sleeper: the head in its pillow, turned to the other one, and the rest under the quilt, where
## nothing of it can be seen, so nothing of it is drawn.
static func lay_down(p: Player, piece: Base.Piece, side: int, row: Array) -> void:
	var c := Sweet.body_of(p)
	_night(p, c)
	for part: Node in c._body.get_children():
		(part as Node3D).visible = part == c.neck
	var x := Snug.BED_SIDE * (side * 2 - 1) if for_two(piece.kind) else 0.0
	var both: bool = for_two(piece.kind) and row[0] != 0 and row[1] != 0
	var toward := (1.0 if side == 0 else -1.0) if for_two(piece.kind) else 0.35
	c.global_transform = Transform3D(Basis(Vector3.UP, piece.yaw), piece.pos) * resting(c, x, toward * (ROLL if both else 0.38))
	c._body.rotation = Vector3.ZERO
	c._body.position = Vector3.ZERO
	c.head.rotation = Vector3.ZERO
	c.be_still()
	c.hold_head()
	ClosePose.shut_eyes(c, 1.0, true)
	# Long ears lie back instead of poking through the headboard.
	var room := (float(BOARD[piece.kind]) - 0.10 + HEAD.z) / Critter.SCALE
	for i in 2:
		var long := ClosePose.ear_top(c, i)
		var root := c._ears[i].position.y - Figure.HEAD.y
		c._ears[i].rotation = Vector3(acos(clampf((room - root) / maxf(long, 0.01), 0.0, 1.0)) if root + long > room else 0.0, 0, 0)


## The body's place in the bed's own space, so that the middle of the head comes to rest on the
## pillow at `x`: the top of it to the headboard, the face up and turned by `roll`.
static func resting(c: Critter, x: float, roll: float) -> Transform3D:
	var up := Vector3(0, sin(NOD), -cos(NOD))
	var back := Vector3(0, -cos(NOD), -sin(NOD))
	var turn := Basis(up, roll) * Basis(up.cross(back), up, back)
	var middle := Vector3(0, ClosePose.HEAD_AT + Figure.HEAD.y, 0) * Critter.SCALE
	return Transform3D(turn, Vector3(x, 0, 0) + HEAD - turn * middle)


## For the night a hat makes room for a soft cap, and glasses wait on the bedside.
static func _night(p: Player, c: Critter) -> void:
	var day := Net.character_of(Net.roster.get(p.id, {})) if not p.local else Save.look_of_me
	var night := day.duplicate(true)
	var hat: Array = night.wear.get("hat", [])
	night.wear.erase("hat")
	night.wear.erase("face")
	if c.look != Wardrobe.tidy(night):
		c.dress(night)
	var cap: MeshInstance3D = c.get_meta("nightcap") if c.has_meta("nightcap") else null
	if hat.is_empty():
		if cap != null:
			cap.hide()
		return
	if cap == null:
		cap = MeshInstance3D.new()
		cap.material_override = Critter.felt()
		c.head.add_child(cap)
		c.set_meta("nightcap", cap)
		if c.seen == Critter.Seen.SHADOW:
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var key := hash([hat, c.look])
	if cap.get_meta("key", 0) != key:
		cap.set_meta("key", key)
		var k := Soft.new()
		var tone := Wardrobe.color(int(hat[1]))
		Critter.cap(k, c.fig, func(_yaw: float) -> float: return 0.62, 0.035, tone, 5, 24, true)
		for i in 14:
			var a := TAU * i / 14.0
			k.ball(c.fig.head_at(wrapf(a, -PI, PI), 0.62, 0.045), Vector3.ONE * 0.052, LINEN, Basis.IDENTITY, 6)
		k.chain([Vector3(0, 0.70, 0.02), Vector3(0.10, 0.80, 0.08), Vector3(0.24, 0.79, 0.16), Vector3(0.34, 0.69, 0.22)], [0.17, 0.125, 0.085, 0.05], func(_i: int) -> Color: return tone)
		k.ball(Vector3(0.37, 0.64, 0.24), Vector3.ONE * 0.075, LINEN, Basis.IDENTITY, 7)
		cap.mesh = k.commit()
	cap.show()


## Up again: dressed for the day.
static func get_up(p: Player) -> void:
	var c := Sweet.body_of(p)
	if c.has_meta("nightcap"):
		(c.get_meta("nightcap") as Node3D).hide()
	c.dress(Net.character_of(Net.roster.get(p.id, {})) if not p.local else Save.look_of_me)


# ------------------------------------------------------------------ the blanket two people share

static func _front(c: Critter, y: float) -> float:
	return c.fig.girth(clampf(y / Critter.SCALE, 0.12, 0.73)).y * Critter.SCALE


## The held paws lie on the blanket, where it dips between the two.
static func on_wool(hold: Vector3, seat: Vector3) -> Vector3:
	return Vector3(hold.x, maxf(hold.y, seat.y + 0.43 + 0.105), hold.z)


## The other paw is tucked under it, flat on the belly.
static func under_wool(c: Critter, out: float) -> Vector3:
	return Vector3(0.12 * out, 0.33, -c.fig.girth(0.33).y + 0.065)


## From under their chins over two laps and down, in stripes of both their colours. The one on
## the left is `left`. It lies around the point between them, facing -Z. In a bubble window (`bowl`)
## there's glass in front, and a heap of cushions has no edge, so there it's tucked in round their feet.
static func blanket(left: Critter, right: Critter, apart: float, bowl := false) -> Node3D:
	var root := Node3D.new()
	var bodies := [[-apart * 0.5, left], [apart * 0.5, right]]
	var wide := apart * 0.5 + maxf(left.fig.round, right.fig.round) * Critter.SCALE + 0.12
	if bowl:
		wide = minf(wide, 1.04)
	var rows: Array = []
	for i in 15:
		var row: Array[Vector3] = []
		var t := i / 14.0 * 4.0
		for j in 43:
			var u := j / 42.0 * 2.0 - 1.0
			var x := u * wide
			var over := 0.0
			var belly := 0.30
			for body: Array in bodies:
				var c: Critter = body[1]
				var r := c.fig.round * Critter.SCALE + 0.07
				var d := (x - float(body[0])) / (r + 0.03)
				var e := pow(maxf(0.0, 1.0 - d * d), 0.55)
				if e > over:
					over = e
				belly = maxf(belly, _front(c, 0.42) * e)
			# Over a belly it stands out, between them it lies on the seat.
			var knots: Array[Vector2] = [      # height, and how far in front
				Vector2(lerpf(0.43, 0.60, over), lerpf(0.02, belly + 0.085, over)),
				Vector2(lerpf(0.43, 0.52, over), lerpf(0.26, belly + 0.13, over)),
				Vector2(lerpf(0.42, 0.43, over), lerpf(0.46, belly + 0.18, over)),
				Vector2(0.24, 0.62),
				Vector2(-0.22 + 0.02 * sin(x * 13.0), 0.63),
			]
			if bowl:
				knots[3] = Vector2(0.43, 0.60)
				knots[4] = Vector2(0.335 + 0.006 * sin(x * 13.0), 0.655)
			var n := mini(int(t), 3)
			var p := knots[n].cubic_interpolate(knots[mini(n + 1, 4)], knots[maxi(n - 1, 0)], knots[mini(n + 2, 4)], t - n)
			var ripple := 0.013 * sin(x * 21.0 + 1.0) * smoothstep(1.0, 4.0, t)
			if bowl:
				p.y = minf(p.y, ReefFittings.room_ahead(x) - 0.05)
				ripple *= 0.4
			row.append(Vector3(x, p.x, -p.y - ripple))
		rows.append(row)
	var k := Soft.new()
	var mine := _cloth(left)
	var yours := _cloth(right)
	k.sheet(rows, func(i: int, j: int) -> Color:
		var own := mine if j < 21 else yours
		var band := j % 6 in [2, 3]
		var line := i % 4 == 1
		if band and line:
			return own.darkened(0.12)
		return own if band else (own.lerp(LINEN, 0.5) if line else LINEN), Vector3(0, 0.1, 0.5), false)
	# Little tassels along the hem.
	for j in range(1, 42, 2):
		var at: Vector3 = rows[14][j]
		k.drop(at + Vector3(0, 0.01, 0), at + Vector3(0, -0.075, 0.004), 0.018, 0.018, mine if j < 21 else yours, true)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit()
	mi.material_override = Critter.felt()
	root.add_child(mi)
	var sleepy := Node3D.new()
	sleepy.position = Vector3(0, 1.62, 0)
	root.add_child(sleepy)
	return root


## Their fur, warm enough for wool.
static func _cloth(c: Critter) -> Color:
	var fur := Wardrobe.color(int(c.look.fur))
	return Color.from_hsv(fur.h, clampf(fur.s * 1.1 + 0.14, 0.18, 0.72), clampf(fur.v * 0.94, 0.45, 0.92))


# ------------------------------------------------------------------ fast asleep

static func zed() -> ArrayMesh:
	if _zed == null:
		var k := Soft.new()
		var c := MeshKit.glow(Color("fff3da"), 0.2)
		k.limb(Vector3(-0.05, 0.055, 0), Vector3(0.05, 0.055, 0), 0.016, 0.016, c, true, 8)
		k.limb(Vector3(0.05, 0.055, 0), Vector3(-0.05, -0.055, 0), 0.016, 0.016, c, true, 8)
		k.limb(Vector3(-0.05, -0.055, 0), Vector3(0.05, -0.055, 0), 0.016, 0.016, c, true, 8)
		_zed = k.commit()
	return _zed


## Three soft letters drift up from whoever dozes. They face whoever looks.
static func dream(at: Node3D, on: float) -> void:
	if on > 0.02 and at.get_child_count() == 0:
		for i in 3:
			var mi := MeshInstance3D.new()
			mi.mesh = zed()
			mi.material_override = Critter.felt()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			at.add_child(mi)
	var cam := at.get_viewport().get_camera_3d() if at.is_inside_tree() else null
	for i in at.get_child_count():
		var mi := at.get_child(i) as MeshInstance3D
		var t := fposmod(Clock.now * 0.28 + i / 3.0, 1.0)
		var size := on * smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.7, 1.0, t)) * (0.7 + 0.5 * t)
		mi.visible = size > 0.02
		if not mi.visible:
			continue
		mi.position = Vector3(0.10 * sin(t * 5.0 + i) + 0.10 * t, t * 0.62, 0.0)
		if cam != null:
			mi.global_basis = cam.global_basis.scaled(Vector3.ONE * size)
