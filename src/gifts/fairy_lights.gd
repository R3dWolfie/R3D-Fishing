class_name FairyLights
## Warm little lights on a string from one point to another: a wall, a post, a ceiling, a tree.
## Two clicks hang it, R picks round bulbs, stars or fish before the second. When what it hangs
## from is taken down the string comes down too, back into the pack of whoever did that.

const KIND := CosyCorner.LIGHTS
const LONGEST := 9.0
const SHORTEST := 0.7
const GAP := 0.36                       # between two bulbs
const SHAPES := ["round bulbs", "stars", "little fish"]
const TONES := [Color("ffd48a"), Color("ffb48c"), Color("fff0c6"), Color("ffd2c4")]
const FISH := [Color("ffb27e"), Color("ffd48a"), Color("a8dccb"), Color("f7b6b0")]
const WIRE := Color("5d6b52")

static var from := {}                   # the end we've picked: {at, piece}
static var shape := 0
static var _wait := 0.0


static func ends(data: Dictionary) -> Array:
	return [int(data.get("a", 0)), int(data.get("b", 0))]


static func reach(data: Dictionary) -> Vector3:
	var to: Variant = data.get("to")
	return to if to is Vector3 and to.is_finite() else Vector3(1.4, 0, 0)


## Half way it hangs this far down.
static func slack(to: Vector3) -> float:
	return 0.07 + 0.085 * to.length()


static func point(to: Vector3, t: float) -> Vector3:
	return to * t - Vector3.UP * slack(to) * 4.0 * t * (1.0 - t)


# ------------------------------------------------------------------ the look

static func wire(s: Soft, to: Vector3) -> void:
	var steps := clampi(ceili(to.length() * 5.0), 6, 40)
	for i in steps:
		s.limb(point(to, i / float(steps)), point(to, (i + 1.0) / steps), 0.0075, 0.0075, WIRE, false, 6)
	for end: Vector3 in [Vector3.ZERO, to]:
		s.ball(end, Vector3.ONE * 0.026, Color("e2b45f"), Basis.IDENTITY, 6)
	for i in bulbs(to):
		var at := point(to, (i + 0.5) / bulbs(to))
		s.limb(at, at - Vector3.UP * 0.034, 0.013, 0.015, WIRE.darkened(0.15), true, 7)


static func bulbs(to: Vector3) -> int:
	return clampi(roundi(to.length() / GAP), 2, 26)


static func lights(s: Soft, to: Vector3, kind: int) -> void:
	var along := atan2(-to.z, to.x) if Vector2(to.x, to.z).length() > 0.05 else 0.0
	for i in bulbs(to):
		bulb(s, point(to, (i + 0.5) / bulbs(to)) - Vector3.UP * 0.034, along, i, kind)


## One of them, hanging from `at`. `out` for a mesh that knows nothing about light.
static func bulb(s: Soft, at: Vector3, along: float, i: int, kind: int, out := false) -> void:
	var c: Color = (FISH if kind == 2 else TONES)[i % 4]
	if out:
		c = c.lerp(Color("cfc7b4"), 0.45)
	else:
		c.a = fposmod(i * 0.618, 1.0)
	var turn := Basis(Vector3.UP, along + 0.16 * sin(i * 2.3))
	match kind:
		1:
			for side: float in [-1.0, 1.0]:
				s.star(at + Vector3(0, -0.052, 0) + turn.z * side * 0.004, 0.052, c, turn * Basis(Vector3.UP, 0.0 if side < 0.0 else PI))
		2:
			var nose := 1.0 if i % 2 else -1.0
			s.ball(at + Vector3(0, -0.042, 0), Vector3(0.050, 0.036, 0.026), c, turn, 7)
			for up: float in [-1.0, 1.0]:
				s.drop(at + Vector3(0, -0.042, 0) + turn * Vector3(-nose * 0.078, up * 0.024, 0), at + Vector3(0, -0.042, 0) + turn * Vector3(-nose * 0.036, 0, 0), 0.019, 0.011, c, false, turn.z)
		_:
			s.ball(at + Vector3(0, -0.032, 0), Vector3(0.032, 0.037, 0.032), c, Basis.IDENTITY, 7)


## For the picture in the build menu.
static func sample(s: Soft) -> void:
	var to := Vector3(1.40, 0, 0)
	var part := Soft.new()
	wire(part, to)
	lights(part, to, 0)
	for v in part.verts:
		s.verts.append(v - Vector3(0.70, -0.36, 0))
	s.norms.append_array(part.norms)
	for c in part.cols:
		s.cols.append(Color(c, 0.35) if c.a < 0.999 or c in TONES else c)


static func furnish(base: Base, p: Base.Piece, root: Node3D) -> void:
	var to := reach(p.data)
	var s := Soft.new()
	wire(s, to)
	base._mesh(root, s.commit())
	s = Soft.new()
	lights(s, to, clampi(int(p.data.get("shape", 0)), 0, 2))
	var glow := base._mesh(root, s.commit(), GiftThings.glow_skin())
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.set_meta("keep_color", true)
	p.parts["glow"] = glow
	var lamp := base._glow(root, point(to, 0.5) - Vector3.UP * 0.12, Color("ffcf90"), clampf(2.4 + to.length() * 0.42, 3.0, 5.6), 0.0)
	p.parts["lamp"] = lamp
	GiftThings.lit(p, 0.95)
	# Thin, and only for looking at: nobody bumps into it.
	var pick := Area3D.new()
	pick.collision_layer = Trees.PICK_LAYER
	pick.collision_mask = 0
	pick.monitoring = false
	pick.set_meta("piece", p.id)
	root.add_child(pick)
	var parts := clampi(ceili(to.length() * 1.3), 2, 9)
	for i in parts:
		var a := point(to, i / float(parts)) - Vector3.UP * 0.03
		var b := point(to, (i + 1.0) / parts) - Vector3.UP * 0.03
		var box := BoxShape3D.new()
		box.size = Vector3(0.13, 0.13, a.distance_to(b) + 0.04)
		var col := CollisionShape3D.new()
		col.shape = box
		var way := (b - a).normalized()
		col.transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT), (a + b) * 0.5)
		pick.add_child(col)


static func dress(p: Base.Piece) -> void:
	var glow: MeshInstance3D = p.parts.get("glow")
	if glow != null:
		glow.set_instance_shader_parameter("lamp", Vector4(float(p.data.get("on", true)), p.id % 89, 0.7 if p.pos.y < -2.5 else 0.0, 0.0))


# ------------------------------------------------------------------ hanging it

## Hands: the hammer is set to fairy lights.
static func hands(h: Hands) -> void:
	var p := h.player
	if from.has("ship"):
		from = {}                              # that end was on board, see ShipLights
	h.builder._ghost.visible = false
	var delta := p.get_physics_process_delta_time()
	_wait -= delta
	if Controls.tapped("pick_piece"):
		from = {}
		h.wants_panel.emit("build", 0)
		return
	var aimed := h.aimed_piece(6.0)
	if Controls.tapped("take_down"):
		if not from.is_empty():
			from = {}
		elif aimed == null:
			h._say("Look at the piece you want gone")
		else:
			var no := p.world.base.take_down(aimed.id)
			if no:
				h._say(no)
			else:
				p.swing()
		return
	if Controls.tapped("turn"):
		shape = (shape + 1) % SHAPES.size()
		Sfx.play("click", -12.0, 1.2)
	var gifts := p.world.together.gifts
	var hit := h._piece_hit
	var why := "" if not hit.is_empty() and holds(p.world, hit) else "Aim at a wall, a post, a ceiling or a tree"
	if from.is_empty():
		h.prompt = why if why else "LMB  Hang one end here"
		h.keys = "LMB  One end    R  %s    RMB  Pieces    X  Take away" % (SHAPES[shape] as String).capitalize()
		gifts.string_ghost(Vector3.INF, Vector3.INF, shape)
		if Controls.tapped("reel"):
			if why:
				h._say(why)
			else:
				from = {"at": hit.position + hit.normal * 0.03}
				Sfx.play("click", -6.0)
		return
	var to: Vector3 = hit.position + hit.normal * 0.03 if not hit.is_empty() else p.eye() + p.look_basis() * Vector3.FORWARD * 4.0
	var far: float = to.distance_to(from.at)
	if why.is_empty() and far > LONGEST:
		why = "The string is too short for that"
	elif why.is_empty() and far < SHORTEST:
		why = "A little further apart"
	h.prompt = why if why else "LMB  Hang the other end here"
	h.keys = "LMB  The other end    R  %s    X  Let go" % (SHAPES[shape] as String).capitalize()
	gifts.string_ghost(from.at, to, shape, why.is_empty())
	if Controls.tapped("reel") and _wait <= 0.0:
		_wait = 0.3
		if why.is_empty():
			why = PieceItems.pay_with(KIND, gifts.hang.bind(from.at, to, shape))
		if why:
			h._say(why)
			Sfx.play("tick", -4.0, 0.6)
		else:
			p.swing()
			Sfx.play("build", -7.0)
			from = {}


## Something that stays where it is: anything built, or the pier.
static func holds(world: World, hit: Dictionary) -> bool:
	var body: Object = hit.collider
	if body.has_meta("piece"):
		var p: Base.Piece = world.base.pieces.get(body.get_meta("piece"))
		return p != null and p.kind not in [KIND, Present.KIND, "door"] and not Trees.SECONDS.has(p.kind)
	return body is Node and world.scenery.is_ancestor_of(body)


## The piece at one end, 0 for the pier, -1 when nothing is there.
static func anchor(world: World, at: Vector3) -> int:
	var ball := SphereShape3D.new()
	ball.radius = 0.10
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = at
	query.collision_mask = World.SOLID
	var best := -1
	for hit: Dictionary in world.get_world_3d().direct_space_state.intersect_shape(query, 8):
		if not holds(world, hit):
			continue
		best = hit.collider.get_meta("piece") if hit.collider.has_meta("piece") else maxi(best, 0)
		if best > 0:
			break
	return best


static func use(h: Hands, p: Base.Piece, go: bool) -> bool:
	h.prompt = "E  Put them out" if p.data.get("on", true) else "E  Light them"
	if go:
		h.player.world.together.gifts.ask(p, "gift_lights", 0, "")
		Sfx.play("click", -9.0, 1.1)
	return not h.player.building() or go
