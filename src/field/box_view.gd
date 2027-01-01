class_name BoxView
extends Node3D
## Draws the packing table on this computer: what lies in the box, the lid on its way, the cards, and whoever comes:
## somebody on foot who carries the box off, or a fat gull that takes it by the string.

const SEEN := 40.0
const ARRIVES := 1.7
const WALKS := 1.9
const FAR := 4.6

var boxes: FarmBoxes
var _ghost := MeshInstance3D.new()
var _ghost_at := -1
var _ghost_mat := StandardMaterial3D.new()
var _guest: Node3D


func _ready() -> void:
	name = "View"
	_ghost.visible = false
	_ghost.top_level = true
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost_mat.vertex_color_use_as_albedo = true
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.albedo_color = Color(1, 1, 1, 0.62)
	_ghost.material_override = _ghost_mat
	add_child(_ghost)


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, FieldLooks.cached("box_table", BoxLooks.table))
	var crate := base._mesh(root, FieldLooks.cached("box_crate", BoxLooks.crate))
	var lid := base._mesh(root, FieldLooks.cached("box_lid", BoxLooks.lid))
	lid.transform = BoxLooks.lid_pose(0.0)
	var things := Node3D.new()
	var cards := Node3D.new()
	var shut := Node3D.new()
	var coins := Node3D.new()
	for n: Node3D in [things, cards, shut, coins]:
		root.add_child(n)
	base._glow(root, BoxLooks.LAMP, Color("ffcf8f"), 4.5, 0.9)
	p.parts.merge({"crate": crate, "lid": lid, "things": things, "cards": cards, "shut_boxes": shut, "coins": coins, "closing": -9.0, "sent_at": -1.0})
	base._block(body, Vector3(0, BoxLooks.TOP * 0.5, 0), Vector3(2.26, BoxLooks.TOP, 0.98))
	base._block(body, Vector3(0, 1.10, -0.45), Vector3(2.16, 1.0, 0.08))
	base._block(body, BoxLooks.TIN + Vector3.UP * 0.12, Vector3(0.18, 0.26, 0.18))


static func item_node(item: String, wide: float) -> MeshInstance3D:
	var mesh := Items.mesh_of(item)
	if mesh == null:
		return null
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Scenery.material()
	CafeView._fit_mesh(m, wide)
	return m


static func _clear(root: Node3D) -> void:
	for old in root.get_children():
		root.remove_child(old)
		old.queue_free()


static func dress(p: Base.Piece) -> void:
	if not p.parts.has("things") or Net.dedicated:
		return
	var d := p.data
	var box: Array = d.get("box", [])
	var shut: Array = d.get("shut", [])
	if shut.size() > int(p.parts.get("shut_look", 99)):
		p.parts["closing"] = Clock.now
		Sfx.play_at("box_lid", p.pos + Vector3.UP, -7.0, 1.0, 20.0)
	elif Clock.now - float(p.parts.closing) > 1.3 or not box.is_empty():
		_things(p, box)
	var look := [d.get("cards", []), box.map(func(t: Dictionary) -> String: return t.i), d.get("note", {}).get("words", "")]
	if str(look) != p.parts.get("cards_look", ""):
		p.parts["cards_look"] = str(look)
		_cards(p, d.get("cards", []), box)
	if shut.size() != int(p.parts.get("shut_look", -1)):
		p.parts["shut_look"] = shut.size()
		_clear(p.parts.shut_boxes)
		for i in shut.size():
			var one := MeshInstance3D.new()
			one.mesh = FieldLooks.cached("box_packed", BoxLooks.packed)
			one.material_override = Scenery.material()
			one.scale = Vector3.ONE * 0.92
			one.position = BoxLooks.SHUT_AT + Vector3(0.01 * i, 0.30 * i, 0)
			one.rotation.y = 0.06 - 0.13 * i
			one.visible = i < shut.size() - 1 or Clock.now - float(p.parts.closing) > 1.2
			(p.parts.shut_boxes as Node3D).add_child(one)
	var sum := 0
	for key: String in d.get("tin", {}):
		sum += int(d.tin[key])
	var shine := clampi(ceili(sum / 30.0), 0, 7)
	if shine != int(p.parts.get("coin_look", -1)):
		p.parts["coin_look"] = shine
		_clear(p.parts.coins)
		for i in shine:
			var coin := MeshInstance3D.new()
			coin.mesh = FarmStandLooks._coin()
			coin.material_override = Scenery.material()
			coin.position = BoxLooks.TIN + Vector3(0.012 * sin(i * 2.0), 0.156 + 0.021 * i, 0.012 * cos(i * 2.0)) if i < 4 else BoxLooks.TIN + Vector3(0.02, 0.004 + 0.021 * (i - 4), 0.10)
			(p.parts.coins as Node3D).add_child(coin)
	_visit(p)


static func _things(p: Base.Piece, box: Array) -> void:
	var key := str(box)
	if p.parts.get("box_look", "") == key:
		return
	var fell: bool = box.size() == int(p.parts.get("box_n", 0)) + 1
	p.parts["box_look"] = key
	p.parts["box_n"] = box.size()
	var root: Node3D = p.parts.things
	_clear(root)
	for i in box.size():
		var t: Dictionary = box[i]
		var m := item_node(t.i, BoxData.wide(t.i))
		if m == null:
			continue
		var holder := Node3D.new()
		holder.position = BoxLooks.BOX + Vector3(t.x, BoxLooks.FLOOR + t.y, t.z)
		holder.rotation.y = t.r
		root.add_child(holder)
		holder.add_child(m)
		m.position.y = -m.mesh.get_aabb().position.y * m.scale.y
		Settings.draw_until(m, 22.0)
		if t.get("f", false):                     # a green leaf: picked today
			var leaf := MeshInstance3D.new()
			leaf.mesh = FieldLooks.cached("box_leaf", func(k: MeshKit) -> void:
				k.blob(Vector3(0.016, 0, 0), Vector3(0.026, 0.007, 0.014), FieldLooks.LEAF, 5, 9)
				k.blob(Vector3(-0.014, 0.003, 0.006), Vector3(0.020, 0.006, 0.011), FieldLooks.LEAF.lightened(0.15), 5, 9))
			leaf.material_override = Scenery.material()
			leaf.position = Vector3(0, m.mesh.get_aabb().size.y * m.scale.y + 0.004, 0)
			holder.add_child(leaf)
		if fell and i == box.size() - 1:
			holder.scale = Vector3(0.8, 1.25, 0.8)
			holder.position.y += 0.10
			var tw := holder.create_tween().set_parallel(true)
			tw.tween_property(holder, "position:y", BoxLooks.BOX.y + BoxLooks.FLOOR + t.y, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(holder, "scale", Vector3.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## What a wish looks like on a card.
static func _sample(what: String) -> String:
	return {"fruit": "apple", "jar": Goods.id("jam", "cherry", 3), "flower": "poppy", "green": "pea"}.get(what, what)


static func _cards(p: Base.Piece, cards: Array, box: Array) -> void:
	var root: Node3D = p.parts.cards
	_clear(root)
	var note: Dictionary = p.data.get("note", {})
	for i in BoxData.CARDS:
		if i >= cards.size() and (note.is_empty() or i != cards.size()):
			continue
		var paper := MeshInstance3D.new()
		paper.mesh = FieldLooks.cached("box_card", BoxLooks.card)
		paper.material_override = Scenery.material()
		paper.position = BoxLooks.card_at(i)
		paper.rotation.z = [0.02, -0.03, 0.035][i]
		root.add_child(paper)
		if i >= cards.size():                       # what the last one wrote back
			paper.scale = Vector3.ONE * 0.86
			_word(paper, "“%s”" % note.words, Vector3(0, -0.005, 0.014), 25, 290.0)
			continue
		var card: Dictionary = cards[i]
		if i == 0:
			paper.scale = Vector3.ONE * 1.08
		_word(paper, CafePeople.name_of(card.who), Vector3(0, 0.098, 0.014), 46)
		var left := BoxData.missing(card, box) if i == 0 else []
		for n in card.asks.size():
			var ask: Array = card.asks[n]
			var at := Vector3((n - (card.asks.size() - 1) * 0.5) * 0.15, -0.035, 0.020)
			var item := _sample(ask[0])
			Goods.learn(item)
			var m := item_node(item, 0.105)
			if m != null:
				m.scale *= Vector3(1, 1, 0.35)
				m.position = at - m.scale * m.mesh.get_aabb().get_center()
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				Settings.draw_until(m, 16.0)
				paper.add_child(m)
			var open := left.any(func(l: Array) -> bool: return l[0] == ask[0])
			if i == 0 and not box.is_empty() and not open:
				_word(paper, "✓", at + Vector3(0, -0.090, 0.0), 42, 0.0, Color("4f9a4a"))
			elif int(ask[1]) > 1:
				_word(paper, "x%d" % ask[1], at + Vector3(0, -0.090, 0.0), 34)


static func _word(on: Node3D, words: String, at: Vector3, size: int, wide := 0.0, ink := Color("5d4440")) -> void:
	var l := Label3D.new()
	l.text = words
	l.font = UiKit.FONT
	l.font_size = size * 2
	l.pixel_size = 0.00075
	l.outline_size = 0
	l.modulate = ink
	l.position = at
	l.double_sided = false
	if wide > 0.0:
		l.width = wide * 2.0
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Settings.draw_until(l, 14.0)
	on.add_child(l)


## Where what we hold would come to lie. Called each step we look.
func ghost(p: Base.Piece, item: String, at: Vector3, r: float, good: bool) -> void:
	_ghost_at = Engine.get_process_frames()
	if _ghost.get_meta("item", "") != item:
		_ghost.set_meta("item", item)
		_ghost.mesh = Items.mesh_of(item)
		_ghost.scale = Vector3.ONE
		if _ghost.mesh != null:
			CafeView._fit_mesh(_ghost, BoxData.wide(item))
			_ghost.set_meta("size", _ghost.scale.x)
	if _ghost.mesh == null:
		return
	var size: float = _ghost.get_meta("size", 1.0)
	_ghost_mat.albedo_color = Color(1, 1, 1, 0.62) if good else Color(1.0, 0.62, 0.55, 0.45)
	_ghost.global_transform = p.node.global_transform * Transform3D(Basis(Vector3.UP, r) * Basis.from_scale(Vector3.ONE * size), BoxLooks.BOX + at + Vector3.UP * (BoxLooks.FLOOR - _ghost.mesh.get_aabb().position.y * size + 0.012))


func step(p: Base.Piece, _delta: float) -> void:
	_ghost.visible = Engine.get_process_frames() - _ghost_at < 4 and not Controls.clean
	if p.node == null or not p.parts.has("lid") or p.pos.distance_squared_to(boxes.world.me.eye()) > SEEN * SEEN:
		return
	# The lid hops on, the box is tied up and moves over, and a new one stands there.
	var t := Clock.now - float(p.parts.closing)
	var lid: MeshInstance3D = p.parts.lid
	if t >= 0.0 and t < 1.3:
		var away := smoothstep(0.75, 1.2, t)
		lid.transform = BoxLooks.lid_pose(clampf(t / 0.42, 0.0, 1.0))
		var aside := (BoxLooks.SHUT_AT - BoxLooks.BOX) * away + Vector3.UP * (0.30 * sin(PI * away) + 0.30 * away * maxi(0, p.data.get("shut", []).size() - 1))
		lid.position += aside
		(p.parts.crate as Node3D).position = aside
		(p.parts.things as Node3D).position = aside
		p.parts["was_closing"] = true
		if t > 0.5 and not p.parts.get("tied", false):
			p.parts["tied"] = true
			Sfx.play_at("box_tie", p.pos + Vector3.UP, -12.0, 1.0, 14.0)
	elif p.parts.get("was_closing", false):
		p.parts["was_closing"] = false
		p.parts["tied"] = false
		lid.transform = BoxLooks.lid_pose(0.0)
		for part: String in ["crate", "things"]:
			(p.parts[part] as Node3D).position = Vector3.ZERO
		_things(p, p.data.get("box", []))
		for one: Node3D in (p.parts.shut_boxes as Node3D).get_children():
			one.visible = true


# ------------------------------------------------------------------ whoever comes for it

## A free way to walk up to the table from the front, in the table's own space. INF when there's none.
static func way_in(world: World, p: Base.Piece) -> Vector3:
	var space := world.get_world_3d().direct_space_state
	var to := Transform3D(Basis(Vector3.UP, p.yaw), p.pos)
	for x: float in [1.6, -1.2, 3.2, 0.2, -2.8]:
		var from := Vector3(x, 0, FAR)
		var stand := Vector3(BoxLooks.SHUT_AT.x, 0, 0.98)
		var a := to * (from + Vector3.UP * 0.9)
		var b := to * (stand + Vector3.UP * 0.9)
		var ray := PhysicsRayQueryParameters3D.create(a, b, World.SOLID)
		if space.intersect_ray(ray).is_empty() and absf(world.base._surface_under(a) - p.pos.y) < 0.9 and absf(world.base._surface_under(b) - p.pos.y) < 0.4:
			return from
	return Vector3.INF


static func _visit(p: Base.Piece) -> void:
	var sent: Array = p.data.get("sent", [])
	if sent.size() != 4:
		return
	if float(p.parts.sent_at) < 0.0 and Clock.now - float(sent[0]) > 1.5 or is_equal_approx(float(p.parts.sent_at), float(sent[0])):
		p.parts["sent_at"] = float(sent[0])
		return
	p.parts["sent_at"] = float(sent[0])
	var eye := p.node.get_viewport().get_camera_3d() if p.node.is_inside_tree() else null
	if eye == null or absf(Clock.now - float(sent[0])) > 4.0 or eye.global_position.distance_squared_to(p.pos) > SEEN * SEEN:
		return
	var box := MeshInstance3D.new()
	box.mesh = FieldLooks.cached("box_packed", BoxLooks.packed)
	box.material_override = Scenery.material()
	box.scale = Vector3.ONE * 0.92
	box.position = BoxLooks.SHUT_AT
	box.rotation.y = 0.06
	p.node.add_child(box)
	if sent[2] == "walk":
		_walk(p, box, str(sent[1]))
	else:
		_fly(p, box)


static func _on_ground(p: Base.Piece, at: Vector3, world: World) -> Vector3:
	var there := p.node.to_global(at)
	return Vector3(at.x, clampf(world.base._surface_under(there) - p.pos.y, -1.0, 1.0), at.z)


static func _walk(p: Base.Piece, box: MeshInstance3D, who: String) -> void:
	var world: World = p.node.get_parent().world
	var from := way_in(world, p)
	if not from.is_finite():
		from = Vector3(1.6, 0, FAR)
	from = _on_ground(p, from, world)
	var stand := _on_ground(p, Vector3(BoxLooks.SHUT_AT.x, 0, 0.98), world)
	var guest := Critter.new()
	guest.look = CafePeople.look(who)
	p.node.add_child(guest)
	guest.scale = Vector3.ONE * 0.01
	guest.position = from
	guest.rotation.y = atan2(from.x - stand.x, from.z - stand.z)
	guest.pace = 2.3
	var t := guest.create_tween()
	t.tween_property(guest, "scale", Vector3.ONE * 0.84, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(guest, "position", stand, ARRIVES)
	t.tween_callback(func() -> void:
		guest.pace = 0.0
		guest.rotation.y = 0.0
		guest.wave = Vector2(0.6, 0.3))
	t.tween_interval(0.8)
	t.tween_callback(func() -> void:
		guest.wave = Vector2.ZERO
		Sfx.play_at("coin", p.pos + Vector3.UP, -10.0, 1.1, 14.0))
	t.tween_property(box, "position", stand + Vector3(0, 0.45, -0.42), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		box.reparent(guest)
		box.position = Vector3(0, 0.62, -0.50)
		box.rotation = Vector3.ZERO
		guest.load = 1.0
		guest.pace = 2.0
		guest.rotation.y = atan2(stand.x - from.x, stand.z - from.z))
	t.tween_property(guest, "position", from, WALKS)
	t.tween_property(guest, "scale", Vector3.ONE * 0.01, 0.22)
	t.tween_callback(guest.queue_free)


## Down in a curve, the string in its feet, and off over the roofs, rather low at first.
static func _fly(p: Base.Piece, box: MeshInstance3D) -> void:
	var gull := Node3D.new()
	p.node.add_child(gull)
	var body := MeshInstance3D.new()
	body.mesh = FieldLooks.cached("post_gull", _gull)
	body.material_override = Scenery.material()
	gull.add_child(body)
	var wings: Array = []
	for side: float in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		w.mesh = FieldLooks.cached("post_wing", _wing)
		w.material_override = Scenery.material()
		w.scale.x = side
		w.position = Vector3(side * 0.13, 0.09, 0.0)
		gull.add_child(w)
		wings.append(w)
	var grab := BoxLooks.SHUT_AT + Vector3(0, 0.52, 0)
	var down := Vector3(5.0, 6.5, 7.0)
	var off := Vector3(-9.0, 11.0, 12.0)
	var beat := [0.0]
	var fly := func(t: float) -> void:
		if not is_instance_valid(gull):
			return
		var k: float
		var at: Vector3
		var held := t >= 1.9
		if t < 1.5:
			k = smoothstep(0.0, 1.0, t / 1.5)
			at = down.lerp(grab, k) - Vector3.UP * 1.2 * sin(PI * k)
		elif t < 1.9:
			at = grab + Vector3.UP * 0.03 * sin(t * 14.0)
		else:
			k = (t - 1.9) / 2.6
			at = grab.lerp(off, k * k) + Vector3.UP * (0.25 * sin(k * 20.0) * (1.0 - k))      # it's heavier than it thought
		var go := at - gull.position
		gull.position = at
		if Vector2(go.x, go.z).length() > 0.002 and not (t >= 1.5 and t < 1.9):
			gull.rotation.y = lerp_angle(gull.rotation.y, atan2(-go.x, -go.z), 0.2)
		beat[0] = t * (15.0 if held or t > 1.2 else 8.0)
		for i in 2:
			(wings[i] as Node3D).rotation.z = (1.0 if i == 1 else -1.0) * (0.15 + 0.75 * sin(beat[0]))
		if held and is_instance_valid(box):
			box.position = at - Vector3.UP * 0.52 + Vector3(0.03 * sin(t * 7.0), 0, 0)
			box.rotation = Vector3(0.10 * sin(t * 6.0), gull.rotation.y, 0.12 * sin(t * 7.3))
	gull.position = down
	var tw := gull.create_tween()
	tw.tween_method(fly, 0.0, 4.5, 4.5)
	tw.tween_callback(func() -> void:
		if is_instance_valid(box):
			box.queue_free()
		gull.queue_free())
	Sfx.play_at("post_gull", p.pos + Vector3.UP * 3.0, -12.0, 1.0, 34.0)
	var coin := gull.create_tween()
	coin.tween_interval(1.7)
	coin.tween_callback(func() -> void: Sfx.play_at("coin", p.pos + Vector3.UP, -10.0, 1.1, 14.0))


## A round postal gull with a cap and a bag. Beak to -Z.
static func _gull(k: MeshKit) -> void:
	var s := Soft.new()
	var white := Color("fbf7ee")
	s.ball(Vector3(0, 0.05, 0.02), Vector3(0.17, 0.16, 0.24), white, Basis.IDENTITY, 10)
	s.ball(Vector3(0, 0.20, -0.17), Vector3(0.115, 0.11, 0.11), white, Basis.IDENTITY, 9)
	s.drop(Vector3(0, 0.07, 0.20), Vector3(0, 0.10, 0.42), 0.09, 0.03, Color("aab7c2"), true, Vector3.UP)
	s.limb(Vector3(0, 0.185, -0.26), Vector3(0, 0.165, -0.35), 0.032, 0.014, Color("f2b04c"), true, 8)
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(side * 0.065, 0.225, -0.255), Vector3.ONE * 0.017, FieldLooks.INK, Basis.IDENTITY, 6)
		s.limb(Vector3(side * 0.06, -0.08, 0.06), Vector3(side * 0.05, -0.19, 0.03), 0.014, 0.012, Color("f2b04c"), true, 6)
		s.ball(Vector3(side * 0.05, -0.20, 0.01), Vector3(0.035, 0.012, 0.05), Color("f2b04c"), Basis.IDENTITY, 6)
	s.ball(Vector3(0, 0.295, -0.155), Vector3(0.095, 0.045, 0.095), Color("4f86b0"), Basis.IDENTITY, 9)
	s.ball(Vector3(0, 0.275, -0.245), Vector3(0.060, 0.010, 0.045), Color("3c6a8e"), Basis.IDENTITY, 7)
	s.ball(Vector3(0, 0.305, -0.243), Vector3(0.018, 0.018, 0.010), FieldLooks.BRASS, Basis.IDENTITY, 5)
	DeepLooks.join(k, s)


static func _wing(k: MeshKit) -> void:
	var s := Soft.new()
	s.ball(Vector3(0.20, 0, 0.0), Vector3(0.23, 0.030, 0.105), Color("fbf7ee"), Basis.IDENTITY, 9)
	s.ball(Vector3(0.42, 0.0, 0.035), Vector3(0.16, 0.022, 0.070), Color("aab7c2"), Basis(Vector3.UP, -0.25), 8)
	s.ball(Vector3(0.54, 0.0, 0.065), Vector3(0.060, 0.016, 0.042), FieldLooks.INK, Basis(Vector3.UP, -0.35), 7)
	DeepLooks.join(k, s)
