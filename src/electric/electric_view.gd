class_name ElectricView
extends Node3D
## Keeps the electric kitchen moving on this computer: poses every machine close by each frame, lets
## them be heard, draws the picture you're making in a cup big in front of you, and the cups that
## stand before guests.

const NEAR := 18.0
const CLOSE_UP := 0.62             # how big the cup is while you draw on it

var kitchen: Kitchen
var _next := {}                    # piece id -> when it's heard again
var _gold := {}                    # piece id -> true once it said that it's ready
var _big: Node3D
var _drawn := -1
var _cups := {}                    # visit id -> {root, item}
var _asks := {}                    # visit id -> {root, kind}


func _process(delta: float) -> void:
	if Net.dedicated or not Net.active or kitchen.base.world == null or kitchen.base.world.me == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for id: int in kitchen.electric:
		var p: Base.Piece = kitchen.electric[id]
		if p.node == null or not p.node.is_inside_tree():
			continue
		var gap := p.pos.distance_to(cam.global_position)
		if gap > NEAR and p.parts.has("posed"):
			continue
		p.parts.posed = true
		ElectricLooks.move(kitchen.base, p, delta)
		if gap < 12.0:
			_hear(p)
	_close_up(cam)
	_guests(cam)


func _hear(p: Base.Piece) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var now := Time.get_ticks_msec() * 0.001
	var lit := KitchenRules.lit(p)
	var wait := 0.0
	match p.kind:
		ElectricData.FRYER:
			var age := Electric.fry_age(p)
			var golden := age >= ElectricData.FRY_GOLD and age < ElectricData.FRY_DARK
			if lit and golden and not _gold.get(p.id, false):
				_gold[p.id] = true
				Sfx.play_at("clink", p.pos + Vector3.UP, -15.0, 1.7, 12.0)
			elif age < 1.0:
				_gold.erase(p.id)
			if lit and now >= float(_next.get(p.id, 0.0)):
				# Loud and low while it's wet, light and high when it's crisp.
				Sfx.play_at("kitchen_sizzle", p.pos + Vector3.UP, -9.0 - 5.0 * smoothstep(3.0, ElectricData.FRY_GOLD, age), 0.82 + 0.55 * smoothstep(2.0, ElectricData.FRY_GOLD, age), 14.0)
				wait = 1.05
		ElectricData.IRON:
			if lit and Electric.side_age(p) < ElectricData.STEAM - 0.4 and now >= float(_next.get(p.id, 0.0)):
				Sfx.play_at("sauna_hiss", p.pos + Vector3.UP * 0.2, -21.0, 1.5, 11.0)
				wait = 1.5
		ElectricData.COFFEE:
			var c := Electric.cup(p)
			if BarLooks.grinds(c) and now >= float(_next.get(p.id, 0.0)):
				Sfx.play_at("coffee_grind", p.pos + Vector3.UP * 0.3, -15.0, 1.0, 13.0)
				wait = Barista.GRINDS
			elif float(c.get("from", 0.0)) > 0.0 and now >= float(_next.get(p.id, 0.0)):
				Sfx.play_at("pour", p.pos + Vector3.UP * 0.2, -13.0, 0.9 + 0.7 * Electric.fill(c), 10.0)      # it rises as the cup fills
				wait = 0.42
	if wait > 0.0:
		_next[p.id] = now + wait


# ------------------------------------------------------------------ drawing in the foam

func _close_up(cam: Camera3D) -> void:
	var paws := kitchen.base.world.me.hands.cooking.baking.electric
	var p := kitchen.base.piece_of(paws.drawing) if paws.drawing != 0 else null
	if p == null:
		if _big != null:
			_big.queue_free()
			_big = null
		_drawn = -1
		return
	var c := Electric.cup(p)
	if _big == null:
		_big = Node3D.new()
		add_child(_big)
		kitchen.base._mesh(_big, DrinkLooks._cup_mesh(c.kind))
		var full := kitchen.base._mesh(_big, null)
		full.name = "Full"
		full.scale = Vector3.ONE * DrinkLooks.radius(1.0)
		full.position.y = DrinkLooks.level(0.97)
	# Tipped towards you, a little above the counter.
	var look := cam.global_transform.basis.orthonormalized()
	_big.global_transform = Transform3D(Basis(look.x, look.z, -look.y) * Basis(Vector3.RIGHT, 0.38), cam.global_position - look.z * 0.62 + look.y * 0.07).scaled_local(Vector3.ONE * CLOSE_UP)
	var line := paws.line.duplicate()
	line.append(paws._pen)
	if _drawn != line.size():
		_drawn = line.size()
		var k := MeshKit.new()
		var bare := DrinkLooks.top(c.kind, "", true).surface_get_arrays(0)
		k.verts.append_array(bare[Mesh.ARRAY_VERTEX])
		k.norms.append_array(bare[Mesh.ARRAY_NORMAL])
		k.cols.append_array(bare[Mesh.ARRAY_COLOR])
		DrinkLooks.draw(k, line, DrinkLooks.FOAM if c.kind == "milk" else DrinkLooks.CREMA_LINE)
		(_big.get_node("Full") as MeshInstance3D).mesh = k.commit()


# ------------------------------------------------------------------ guests with a cup

func _guests(cam: Camera3D) -> void:
	var cafe := kitchen.base.world.cafe
	for id: int in _cups.keys():
		var v: Dictionary = cafe.visits.get(id, {})
		if v.is_empty() or v.get("cup", "") != _cups[id].item or v.phase in ["going", "out", "homeward"]:
			if is_instance_valid(_cups[id].root):
				_cups[id].root.queue_free()
			_cups.erase(id)
	for id: int in _asks.keys():
		var v: Dictionary = cafe.visits.get(id, {})
		if v.is_empty() or not ElectricCafe.wants(v) or v.drink != _asks[id].kind:
			if is_instance_valid(_asks[id].root):
				_asks[id].root.queue_free()
			_asks.erase(id)
	for v: Dictionary in cafe.visits.values():
		if v.has("cup"):
			_sip(cafe, v)
		elif ElectricCafe.wants(v):
			_ask(cafe, v, cam)


## A small cup beside the dish they think of, or a bubble of its own once the plate is there.
func _ask(cafe: Cafe, v: Dictionary, cam: Camera3D) -> void:
	var actor := cafe.view._body(v)
	if actor == null or actor.critter == null or not actor.visible:
		return
	var row: Dictionary = _asks.get(v.id, {})
	if row.is_empty() or not is_instance_valid(row.root):
		var root := Node3D.new()
		add_child(root)
		cafe.view._drawn(root, CafeLooks.bubble()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cup := cafe.view._drawn(root, DrinkLooks.mesh("cup:%s:" % v.drink))
		cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		row = {"root": root, "cup": cup, "kind": v.drink}
		_asks[v.id] = row
	var root: Node3D = row.root
	var big: Dictionary = cafe.view._bubbles.get(v.id, {})
	var beside: bool = not big.is_empty() and is_instance_valid(big.root)
	var t := Clock.now + float(int(v.id) % 17)
	var at: Vector3 = big.root.position if beside else actor.critter.head.global_position + Vector3(0, 1.02 + 0.02 * sin(t * 1.7), 0)
	var to := cam.global_position - at
	var turn := atan2(to.x, to.z)
	root.position = at + (Vector3(0.36, -0.05 + 0.012 * sin(t * 2.1), 0.02).rotated(Vector3.UP, turn) if beside else Vector3.ZERO)
	root.rotation.y = turn
	root.scale = Vector3.ONE * (0.56 if beside else 0.72)
	root.visible = big.root.visible if beside else to.length_squared() < 24.0 ** 2 and not Controls.clean and not (actor.speech != null and actor.speech.bubble != null and actor.speech.bubble.visible)
	var tilt := Basis(Vector3.RIGHT, 0.62) * Basis(Vector3.UP, 0.5 + 0.25 * sin(t * 0.9))
	(row.cup as Node3D).transform = Transform3D(tilt.scaled(Vector3.ONE * 0.46), Vector3(0, -0.055, 0.10))


## It stands beside the plate, and every few seconds they take a sip.
func _sip(cafe: Cafe, v: Dictionary) -> void:
	var s := cafe.site(v.place)
	var spot := s.place(v.key) if s != null else {}
	if spot.is_empty() or v.phase in ["going", "out", "homeward"]:
		return
	var row: Dictionary = _cups.get(v.id, {})
	if row.is_empty() or not is_instance_valid(row.root):
		if not Drinks.is_cup(v.cup):
			return
		var root := Node3D.new()
		add_child(root)
		cafe.view._drawn(root, DrinkLooks.mesh(Items.LIST[v.cup].dish)).scale = Vector3.ONE * 0.36
		row = {"root": root, "item": v.cup}
		_cups[v.id] = row
		Sfx.play_at("clink", cafe.out(v.place, spot.plate), -13.0, 1.5, 16.0)
	var face: Vector3 = spot.face
	var side := face.cross(Vector3.UP).normalized()
	var alone: bool = v.has("dish") and String(v.dish).is_empty()      # a coffee and no plate
	var stands: Vector3 = cafe.out(v.place, spot.plate + (Vector3.ZERO if alone else side * 0.275 + face * 0.06))
	var root: Node3D = row.root
	root.position = stands
	root.rotation = Vector3(0, atan2(face.x, face.z), 0)
	var actor := cafe.view._body(v)
	if actor == null or actor.critter == null or not actor.visible or not v.phase in ["eating", "waiting", "listening", "enjoying", "sipping"]:
		return
	var t := fposmod(Clock.now + float(int(v.id) % 7), 6.5)
	if t < 2.2:
		var up := smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(1.6, 2.2, t))
		var mouth := actor.critter.head.global_position + face * 0.66 + Vector3.UP * 0.13
		root.position = stands.lerp(mouth, up) + Vector3.UP * 0.08 * sin(up * PI)
		root.rotation.x = 0.0
		root.rotate_object_local(Vector3.RIGHT, -0.55 * smoothstep(0.75, 1.0, up))
