class_name TradeView
extends Node3D
## Draws what goes on at the machines on this computer: what's in the pot, the bubbles, the spoons and
## whose paws hold them, the jars on the steps and the label that lands on each. Machines are looked at
## four times a second and only what's close by moves.

const NEAR := 34.0                  # jars are seen from here
const LIVE := 13.0                  # and this close things move
const LOOK_EVERY := 0.25
const SIGN_NEAR := 60.0
const GROWN_NEAR := 110.0            # the workshop and the gate are seen from the far beach
const HELD_ON := 1.1                # seconds a spoon stays in paws that stopped stirring

var trade: Trade
var _made := {}                     # piece id -> {root, ...}
var _slow := 0.0
var _heard := {}                    # piece id -> the last bubble heard bursting
var _flying: Array = []             # little drops: [node, from, speed, born, lives]
var _reached := {}                  # peer -> {on, at, until}: a paw of theirs that's over a machine
var _label: MeshInstance3D          # the one in our own paw
static var _stew: ShaderMaterial
static var _wet: StandardMaterial3D


func _ready() -> void:
	process_priority = 64             # after bodies, paws come last


func reset() -> void:
	for row: Dictionary in _made.values():
		if is_instance_valid(row.root):
			row.root.queue_free()
	for one: Array in _flying:
		if is_instance_valid(one[0]):
			one[0].queue_free()
	_made.clear()
	_heard.clear()
	_flying.clear()


func _drawn(parent: Node3D, mesh: Mesh, mat: Material = null, shadow := true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat if mat != null else Scenery.material()
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(m, NEAR + 6.0)
	parent.add_child(m)
	return m


static func stew() -> ShaderMaterial:
	if _stew == null:
		_stew = ShaderMaterial.new()
		_stew.shader = preload("res://shaders/goods_surface.gdshader")
	return _stew


## Shiny and of any colour: bubbles and drops.
static func wet(c: Color) -> StandardMaterial3D:
	if _wet == null:
		_wet = StandardMaterial3D.new()
		_wet.roughness = 0.24
		_wet.metallic_specular = 0.55
	var m := _wet.duplicate() as StandardMaterial3D
	m.albedo_color = c
	return m


# ------------------------------------------------------------------ looking round

func _process(delta: float) -> void:
	if Net.dedicated or not Net.active or trade.world.me == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	KitchenLooks.time()
	_slow -= delta
	if _slow <= 0.0:
		_slow = LOOK_EVERY
		_look_around(cam.global_position)
	for id: int in _made:
		var row: Dictionary = _made[id]
		if row.live:
			_live(id, row, delta)
	_drops(delta)
	if _label != null and is_instance_valid(_label) and not trade.hands.labelling():
		_label.hide()


func _look_around(eye: Vector3) -> void:
	trade.world.neighbours.rooms.index()
	var seen := {}
	for kind: String in Goods.MACHINES:
		for p: Base.Piece in trade.world.neighbours.rooms.kinds.get(kind, []):
			if p.pos.distance_squared_to(eye) > NEAR * NEAR or p.node == null:
				continue
			seen[p.id] = true
			var row := _row(p)
			row.live = p.pos.distance_squared_to(eye) < LIVE * LIVE
			_jars(p, row)
	for p: Base.Piece in trade.world.neighbours.rooms.kinds.get(Goods.SIGN, []):
		if p.pos.distance_squared_to(eye) < SIGN_NEAR * SIGN_NEAR and p.node != null:
			seen[p.id] = true
			_sign(p, _row(p))
	for kind: String in Goods.GROWS:
		for p: Base.Piece in trade.world.neighbours.rooms.kinds.get(kind, []):
			if p.pos.distance_squared_to(eye) < GROWN_NEAR * GROWN_NEAR and p.node != null:
				seen[p.id] = true
				CompanyLooks.dress(self, p, _row(p))
	for id: int in _made.keys():
		if not seen.has(id):
			if is_instance_valid(_made[id].root):
				_made[id].root.queue_free()
			_made.erase(id)


func _row(p: Base.Piece) -> Dictionary:
	var row: Dictionary = _made.get(p.id, {})
	if row.is_empty() or not is_instance_valid(row.root) or not p.node.is_ancestor_of(row.root):
		var root := Node3D.new()
		root.name = "Goods"
		p.node.add_child(root)
		row = {"root": root, "live": false, "jars": [null, null, null, null, null, null], "ids": ["", "", "", "", "", ""], "first": true, "spoons": {}, "fruit": []}
		_made[p.id] = row
	return row


## Something changed on this machine: no need to wait for the next look round.
func changed(p: Base.Piece) -> void:
	if _made.has(p.id) and is_instance_valid(_made[p.id].root):
		_jars(p, _made[p.id])


## What stands on the steps. New ones hop in, one that gets its label is squashed for a moment.
func _jars(p: Base.Piece, row: Dictionary) -> void:
	var b := GoodsWork.bench(p)
	var hop := 0
	for i in b.size():
		var id: String = b[i]
		if row.ids[i] == id:
			continue
		var was: String = row.ids[i]
		row.ids[i] = id
		var m: MeshInstance3D = row.jars[i]
		if id.is_empty():
			if m != null:
				m.queue_free()
				row.jars[i] = null
			continue
		var mesh := GoodsLooks.bare(id.trim_prefix("?")) if id.begins_with("?") else Items.mesh_of(id)
		if m == null:
			m = _drawn(row.root, mesh)
			row.jars[i] = m
		m.mesh = mesh
		var box := mesh.get_aabb()
		var k := GoodsLooks.tall(id.trim_prefix("?")) / maxf(box.size.y, 0.01)
		var at := GoodsLooks.place(p.kind, i) - Vector3(0, box.position.y * k, 0)
		m.position = at
		m.scale = Vector3.ONE * k
		m.rotation.y = _front(p, at) + 0.06 * sin(i * 2.4)
		if row.first:
			continue
		if was.is_empty():
			if p.kind == Goods.BARREL:         # the lid goes on where it stands, one after the other
				var lid := m.create_tween()
				lid.tween_interval(0.13 * hop)
				lid.tween_callback(Sfx.play_at.bind("fit_click", p.pos + Vector3.UP, -8.0, 0.9 + 0.05 * i, 14.0))
				_squash(lid, m, k, 0.20)
				hop += 1
				continue
			m.scale = Vector3.ONE * 0.001
			var from := GoodsLooks.POT_AT + Vector3(0.2, GoodsLooks.RIM + 0.15, 0)
			var tw := m.create_tween()
			tw.tween_interval(0.19 * hop)
			tw.tween_callback(func() -> void: m.position = from)
			tw.tween_method(func(t: float) -> void:
				m.position = from.lerp(at, t) + Vector3.UP * 0.26 * sin(PI * t)
				m.scale = Vector3.ONE * k * minf(1.0, 0.3 + t * 1.4), 0.0, 1.0, 0.34)
			_squash(tw, m, k, 0.24)
			hop += 1
		elif was.begins_with("?"):
			_plomp(p, row, i, m, k)
	if hop > 0 and p.kind == Goods.POT:
		Sfx.play_at("goods_in" if row.get("tool", "") == "rake" else "goods_pour", p.pos + Vector3.UP, -5.0, 1.0, 16.0)
	row.first = false


## Which way a jar looks: to whoever stands in front, and in the ring to whoever's paw is there.
func _front(p: Base.Piece, at: Vector3) -> float:
	var to := Vector3(-0.05, 0, 1.45)
	var cam := get_viewport().get_camera_3d()
	if p.kind == Goods.BARREL and cam != null:
		to = p.node.to_local(cam.global_position)
		return atan2(to.x - at.x, to.z - at.z)
	return atan2(to.x - at.x, to.z - at.z) * 0.85


static func _squash(tw: Tween, m: Node3D, k: float, much: float) -> void:
	tw.tween_property(m, "scale", Vector3(1.0 + much * 0.6, 1.0 - much, 1.0 + much * 0.6) * k, 0.055).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "scale", Vector3(1.0 - much * 0.25, 1.0 + much * 0.35, 1.0 - much * 0.25) * k, 0.09)
	tw.tween_property(m, "scale", Vector3.ONE * k, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _plomp(p: Base.Piece, row: Dictionary, i: int, m: MeshInstance3D, k: float) -> void:
	_squash(m.create_tween(), m, k, 0.30)
	Sfx.play_at("goods_plomp", p.pos + Vector3.UP * 0.6, -3.0, 0.94 + 0.03 * i, 18.0)
	# A ring of air where it landed.
	var air := StandardMaterial3D.new()
	air.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	air.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	air.albedo_color = Color("fff3cf")
	var ring := _drawn(row.root, _ring(), air, false)
	ring.position = GoodsLooks.place(p.kind, i) + Vector3(0, GoodsLooks.JAR * 0.42, 0) + Vector3(sin(m.rotation.y), 0, cos(m.rotation.y)) * GoodsLooks.JAR * 0.46
	var cam := get_viewport().get_camera_3d()
	if cam != null and cam.global_position.distance_to(ring.global_position) > 0.2:
		ring.look_at(cam.global_position)
	var turn := ring.basis
	ring.create_tween().tween_method(func(t: float) -> void:
		ring.basis = turn.scaled(Vector3.ONE * lerpf(0.06, 0.20, 1.0 - (1.0 - t) * (1.0 - t)))
		air.albedo_color.a = 1.0 - smoothstep(0.35, 1.0, t), 0.0, 1.0, 0.26)
	get_tree().create_timer(0.27).timeout.connect(ring.queue_free)


static func _ring() -> ArrayMesh:
	return GoodsLooks._cached("ring", func(k: MeshKit) -> void: Homely._hoop(k, Vector3.ZERO, 1.0, 0.055, Color("fff3cf"), Basis(Vector3.RIGHT, PI / 2), 28))


# ------------------------------------------------------------------ the sign

## Name and label on the cardboard, and an envelope on the table while somebody waits for an answer.
func _sign(p: Base.Piece, row: Dictionary) -> void:
	var code: String = p.data.get("company", "")
	var r := Companies.row(code)
	var state := "%s %d %s" % [code, int(r.get("version", 0)), Companies.shows(code)]
	if row.get("sign", "?") != state:
		var first: bool = not row.has("sign")
		row["sign"] = state
		if not row.has("label"):
			row["label"] = _drawn(row.root, null, null, false)
			var words := Label3D.new()
			words.font = UiKit.FONT
			words.pixel_size = 0.0024
			words.modulate = Color("4a3428")
			words.outline_size = 0
			words.width = 400
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.line_spacing = -8
			words.position = GoodsLooks.BOARD_AT + Basis(Vector3.RIGHT, GoodsLooks.LEAN) * Vector3(0, -0.245, 0.026)
			words.rotation.x = GoodsLooks.LEAN
			row.root.add_child(words)
			row["words"] = words
			row["mail"] = _drawn(row.root, GoodsLooks.envelope())
			row.mail.position = Vector3(-0.18, 0.572, 0.17)
			if p.parts.has("wobbles"):
				row.root.reparent(p.parts.wobbles, false)
				row["home"] = p.parts.wobbles
		row.label.mesh = GoodsLooks.board_label(Companies.dots(code))
		var name_ := Companies.title(code) if not r.is_empty() else "Whose is this?"
		row.words.text = name_
		row.words.font_size = 62 if name_.length() <= 10 else (50 if name_.length() <= 14 else 40)
		if not first:
			wobble(p)
			if not r.is_empty():
				Sfx.play_at("goods_plomp", p.pos + Vector3.UP, -1.0, 0.85, 22.0)
	if row.get("falls", false):
		return
	row.mail.visible = not code.is_empty() and code == Companies.mine() and not OrderMail.next(trade).is_empty()


## It never stood quite still.
func wobble(p: Base.Piece) -> void:
	var n: Node3D = p.parts.get("wobbles")
	if n == null:
		return
	var tw := n.create_tween()
	for i in 6:
		tw.tween_property(n, "rotation:z", 0.055 * pow(0.62, i) * (1.0 if i % 2 else -1.0), 0.09 + 0.012 * i).set_trans(Tween.TRANS_SINE)
	tw.tween_property(n, "rotation:z", 0.0, 0.1)


func company_changed(_code: String) -> void:
	_slow = 0.0


func look_soon() -> void:
	_slow = 0.0


## The post gull circles once over the sign. The letter's in the book, and on the table.
func gull(id: int) -> void:
	var p: Base.Piece = trade.base.pieces.get(id)
	if p == null or Net.dedicated:
		return
	var round_ := Node3D.new()                  # its nearest point is behind the sign, where one sees it
	add_child(round_)
	round_.position = p.pos - Vector3.UP * 0.5
	round_.rotation.y = p.yaw + PI
	var bird := IslePost.new()
	bird.set_meta("dock", Vector3.ZERO)
	round_.add_child(bird)
	bird.tree_exited.connect(round_.queue_free)
	_letter_falls(p)
	Sfx.play_at("needle", p.pos + Vector3.UP, -8.0, 1.2, 24.0)


## The letter comes down from where the gull lets go of it, like a leaf.
func _letter_falls(p: Base.Piece) -> void:
	var row: Dictionary = _made.get(p.id, {})
	if not row.has("mail") or p.data.get("company", "") != Companies.mine():
		return
	var mail: Node3D = row.mail
	row["falls"] = true
	mail.hide()
	await get_tree().create_timer(2.5).timeout
	if not is_instance_valid(mail):
		return
	var to := Vector3(-0.18, 0.572, 0.17)
	var from := Vector3(-0.10, 2.05, 0.42)          # in front of the cardboard, not through it
	mail.visible = true
	var tw := mail.create_tween()
	tw.tween_method(func(t: float) -> void:
		mail.position = from.lerp(to, t) + Vector3(0.22 * sin(t * 9.0), 0, 0.06 * sin(t * 7.0)) * (1.0 - t)
		mail.rotation = Vector3(0.5 * cos(t * 9.0), t * 5.0, 0.7 * sin(t * 9.0)) * (1.0 - t), 0.0, 1.0, 1.25)
	tw.tween_callback(func() -> void:
		row["falls"] = false
		Sfx.play_at("pin", p.pos + Vector3.UP * 0.6, -12.0, 1.3, 12.0))


# ------------------------------------------------------------------ the pot, every frame

func _live(id: int, row: Dictionary, delta: float) -> void:
	var p: Base.Piece = trade.base.pieces.get(id)
	if p == null or not is_instance_valid(row.root):
		return
	match p.kind:
		Goods.POT:
			_pot(p, row, delta)
		Goods.BARREL:
			Pickles.live(self, p, row, delta)
	_reach_out(p, delta)


func _pot(p: Base.Piece, row: Dictionary, delta: float) -> void:
	var w := GoodsWork.work(p)
	var root: Node3D = row.root
	if not row.has("top"):
		row["top"] = _drawn(root, GoodsLooks.surface(), stew(), false)
		row["bubble"] = _drawn(root, GoodsLooks.ball(), wet(Color.WHITE), false)
		row["drips"] = _drawn(root, GoodsLooks.drips(), wet(Color.WHITE))
		row.drips.position = GoodsLooks.POT_AT
		row["fire"] = _drawn(root, KitchenLooks._cached("fire", KitchenLooks._flames), KitchenLooks.move(), false)
		row.fire.position = GoodsLooks.POT_AT + Vector3(0, 0.085, 0.60)
		row.fire.scale = Vector3(0.80, 0.80, 0.8)
		row["level"] = GoodsLooks.LOW - 0.12
		row["heat"] = 0.0
		row["turned"] = 0.0
		var steam := _drawn(root, KitchenLooks._cached("goods_steam", KitchenLooks._vapour.bind(false)), KitchenLooks.steam_mat(), false)
		steam.position = GoodsLooks.POT_AT + Vector3(0, GoodsLooks.RIM - 0.05, -0.20)        # low and at the back, not in the cook's face
		steam.scale = Vector3(1.25, 0.62, 1.0)
		steam.set_instance_shader_parameter("steam_strength", 0.60)
		row["steam"] = steam
	var top: MeshInstance3D = row.top
	var there := not w.is_empty()
	var c := Goods.color_of(str(w.get("raw", ""))) if there else Color(row.get("was", Color("c02442")))
	row["was"] = c
	var far := GoodsWork.done(p)
	var want := lerpf(GoodsLooks.LOW, GoodsLooks.FULL, (float(w.get("n", 0)) - 1.0) / float(Goods.MOST - 1)) if there else GoodsLooks.LOW - 0.12
	row.level = lerpf(row.level, want, 1.0 - exp(-4.0 * delta))
	row.heat = move_toward(row.heat, 1.0 if there and far > 0.0 else (0.35 if there else 0.0), delta * 0.8)
	top.visible = there or row.level > GoodsLooks.LOW - 0.10
	top.position = GoodsLooks.POT_AT + Vector3(0, row.level, 0)
	var r := _wide(row.level)
	top.scale = Vector3(r, 1.0, r)
	# Pale at first, and deeper the longer it's stirred.
	var now := c.lerp(Color("fbe3c0"), 0.16 * (1.0 - far)) if far < 1.0 else c
	row.top.set_instance_shader_parameter("stew", Color(now.r, now.g, now.b, row.heat))
	row.drips.visible = there and row.level > GoodsLooks.FULL - 0.03
	(row.drips.material_override as StandardMaterial3D).albedo_color = now
	row.fire.visible = row.heat > 0.05
	row.fire.set_instance_shader_parameter("cooking", Vector4(1, 0, 0, Clock.now + 9.0))
	row.steam.set_instance_shader_parameter("steam_pose", Vector4(0.3, 9.0, Clock.now - 9.0, Clock.now + 9.0 if row.heat > 0.2 else Clock.now - 5.0))
	_fruit(p, row, w, far, r)
	var tool: String = ("rake" if GoodsWork.good(p) == "candle" else "spoon") if there else row.get("tool", "spoon")
	if row.get("tool", tool) != tool:
		for m: MeshInstance3D in row.spoons.values():
			if m.has_meta("hang"):
				m.get_meta("hang").queue_free()
			m.queue_free()
		row.spoons.clear()
		row.erase("leaned")
	row["tool"] = tool
	if tool == "rake":
		Candles.live(self, p, row, delta)
		_paws(p, row)
	else:
		_spoons(p, row, r, delta)
	_bubble(p, row, now, r)


## How wide the kettle is at a height.
static func _wide(y: float) -> float:
	return lerpf(0.40, 0.492, clampf((y - 0.42) / 0.20, 0.0, 1.0)) - 0.024 * smoothstep(0.66, 0.76, y)


## Round bits of what went in bob about in it and get smaller as they melt.
func _fruit(_p: Base.Piece, row: Dictionary, w: Dictionary, far: float, r: float) -> void:
	var n := int(w.get("n", 0))
	var key := "%s %d" % [w.get("raw", ""), n]
	if row.get("fruit_key", "") != key:
		row["fruit_key"] = key
		for m: MeshInstance3D in row.fruit:
			m.queue_free()
		row.fruit = []
		var c := Goods.color_of(str(w.get("raw", "")))
		for i in n * 5:
			row.fruit.append(_drawn(row.root, GoodsLooks.ball(), wet(c.darkened(0.10) if i % 3 else c.lightened(0.10)), false))
	var left := 1.0 - smoothstep(0.0, 0.80, far)
	for i: int in row.fruit.size():
		var m: MeshInstance3D = row.fruit[i]
		m.visible = left > 0.02
		if not m.visible:
			continue
		var a: float = i * 2.4 + row.turned * (0.7 + 0.03 * i)
		var out := (r - 0.08) * sqrt(fposmod(0.21 + i * 0.618, 1.0))
		var t := Clock.now * 1.7 + i * 1.3
		var big := (0.062 + 0.016 * sin(i * 5.1)) * (0.35 + 0.65 * left)
		m.scale = Vector3(big, big * 0.9, big)
		m.position = GoodsLooks.POT_AT + Vector3(cos(a) * out, row.level + big * 0.30 + 0.010 * sin(t * 1.4) - 0.05 * (1.0 - left), sin(a) * out)


## One spoon for everybody who stirs, or one that leans in the pot.
func _spoons(p: Base.Piece, row: Dictionary, r: float, delta: float) -> void:
	var said: Dictionary = p.data.get("spoons", {})
	var me := trade.world.me.id
	var busy := {}
	for peer: int in said:
		if Clock.now - float(said[peer][1]) < HELD_ON and Clock.now >= float(said[peer][1]) - 1.0:
			busy[peer] = [float(said[peer][0]), Clock.now - float(said[peer][1])]
	var mine: Array = trade.hands.stirring(p.id)          # our own paw doesn't wait for the host
	if not mine.is_empty():
		busy[me] = mine
	elif busy.has(me) and float(busy[me][1]) > 0.35:
		busy.erase(me)
	if busy.is_empty():
		busy[0] = [-0.9, 9.0]
	for peer: int in row.spoons.keys():
		if not busy.has(peer):
			row.spoons[peer].queue_free()
			row.spoons.erase(peer)
	var lead := Vector4(9, 9, 9, row.turned)
	for peer: int in busy:
		var m: MeshInstance3D = row.spoons.get(peer)
		if m == null:
			m = _drawn(row.root, GoodsLooks.spoon())
			row.spoons[peer] = m
			m.set_meta("phase", busy[peer][0])
		var was: float = m.get_meta("phase")
		var phase := lerp_angle(was, busy[peer][0], 1.0 - exp(-(30.0 if peer == me else 14.0) * delta))
		m.set_meta("phase", phase)
		row.turned += wrapf(phase - was, -PI, PI) * 0.55 if peer != 0 else 0.0
		var foot := Vector3(cos(phase), 0, sin(phase)) * r * 0.60
		var deep := maxf(row.level - 0.10, 0.42)
		m.position = GoodsLooks.POT_AT + Vector3(foot.x, deep + 0.04, foot.z)
		# It leans towards whoever holds it, so that their paw reaches the handle. Left alone it leans on the lip.
		var up := Vector3(-0.42, 0.80, -0.22).normalized()
		var held := _held_at(peer, row.root.global_basis * Vector3(cos(phase), 0.0, sin(phase)) * 0.07)
		var long := 1.0                      # its handle ends just behind the paw
		m.set_meta("grip", 0.62)
		if held.is_finite():
			up = row.root.global_transform.affine_inverse() * held - m.position
			m.set_meta("grip", clampf(up.length(), 0.35, 1.2))
			long = (float(m.get_meta("grip")) + 0.075) / GoodsLooks.SPOON
			m.set_meta("grip", float(m.get_meta("grip")) / long)
			up = up.normalized()
		# From where it leaned into the paw and back again, never in one jump.
		var part := 1.0 - exp(-16.0 * delta)
		if m.has_meta("up"):
			up = (m.get_meta("up") as Vector3).lerp(up, part if peer == 0 or float(m.get_meta("held", 0.0)) < 0.3 else 1.0).normalized()
			long = lerpf(m.get_meta("long"), long, part)
		elif row.has("leaned"):
			up = row.leaned
			long = row.long
		m.set_meta("held", float(m.get_meta("held", 0.0)) + delta)
		m.set_meta("up", up)
		m.set_meta("long", long)
		row["leaned"] = up
		row["long"] = long
		var side := up.cross(Vector3(cos(phase), 0, sin(phase))).normalized()
		m.basis = Basis(side, up * long, side.cross(up))
		if peer != 0 and float(busy[peer][1]) < float(lead.z):
			lead = Vector4(foot.x / r, foot.z / r, busy[peer][1], row.turned)
	lead.w = row.turned
	row.top.set_instance_shader_parameter("spoon_at", lead)
	_paws(p, row)


## Where whoever it is holds a spoon. We see our own in front of us; others hold theirs beside their head, or
## the paw and the handle would be in their face. `moves` goes along with what the spoon does.
func _held_at(peer: int, moves := Vector3.ZERO) -> Vector3:
	var who: Player = trade.world.players.get(peer)
	if peer == 0 or who == null:
		return Vector3.INF
	if who.local:
		return who.camera.global_transform * Vector3(0.24, -0.21, -0.62)
	return beside(who._critter, 1, 1.0, -0.40) + moves if who._critter != null else Vector3.INF


## A place beside somebody's head, right (1) or left (0).
static func beside(c: Critter, side: int, y: float, z: float) -> Vector3:
	return c._body.global_transform * Vector3((c.fig.skull.x * 1.085 + 0.14) * (1.0 if side == 1 else -1.0), y, z)


## Whoever stirs has a paw on the spoon.
func _paws(p: Base.Piece, row: Dictionary) -> void:
	for peer: int in row.spoons:
		var who: Player = trade.world.players.get(peer)
		if peer == 0 or who == null or who.local or who._critter == null:
			continue
		ClosePose.arm_to(who._critter, 1, grip(p, peer), 1.0)


## Somebody else's paw on the jar they've just pushed or stuck their label on. It stays up beside their head for
## a moment, or it would go down through all the jars between two pushes.
func _reach_out(p: Base.Piece, delta: float) -> void:
	for what: String in ["push", "plomp"]:
		var last: Variant = p.data.get(what)
		if last is not Array or last.size() < 3:
			continue
		var peer := int(last[2])
		var since := Clock.now - float(last[1])
		var who: Player = trade.world.players.get(peer)
		if since < 0.0 or since > 1.3 or who == null or who.local or who._critter == null:
			continue
		var arm: Dictionary = _reached.get(peer, {})
		if arm.is_empty() or Clock.now > float(arm.until):
			arm = {"on": [0.0, 0.0], "at": [Vector3.INF, Vector3.INF]}
		arm["until"] = Clock.now + 0.3
		var jar := p.node.to_global(GoodsLooks.place(p.kind, int(last[0])) + Vector3.UP * (0.27 if what == "push" else GoodsLooks.JAR * 0.5))
		# The paw on that side does it, and waits beside the head for the next one.
		var side := 1 if (who._critter._body.global_transform.affine_inverse() * jar).x >= 0.0 else 0
		var down := sin(PI * clampf(since / 0.30, 0.0, 1.0))
		for i in 2:
			var to := beside(who._critter, i, 1.0, -0.30)
			if i == side:
				to = to.lerp(jar, down)
			var mine: bool = i == side and since < 1.0
			arm.on[i] = move_toward(arm.on[i], 1.0 if mine else 0.0, delta * (12.0 if mine else 4.0))
			arm.at[i] = (arm.at[i] as Vector3).lerp(to, 1.0 - exp(-28.0 * delta)) if (arm.at[i] as Vector3).is_finite() else to
			ClosePose.arm_to(who._critter, i, arm.at[i], arm.on[i])
		_reached[peer] = arm


## Our paw over the tub: ready, and down on a jar with every click.
func push_paw(who: Player, p: Base.Piece) -> Vector3:
	var rest := Vector3(0.27, -0.25, -0.58)
	if p == null:
		return rest
	var how: Array = trade.hands.shove()
	var arm: Vector3 = Paws.SHOULDERS[1]
	var jar := who._paws.to_local(p.node.to_global(Pickles.place(how[1]) + Vector3(0, 0.275, 0)))
	return rest.lerp(arm + (jar - arm).limit_length(1.6), float(how[0]))


## Our paw with the next label in it: held ready, and out to the jar and back with every click. Gives the
## paw's place in our own view.
func label_paw(who: Player, p: Base.Piece) -> Vector3:
	var rest := Vector3(0.27, -0.27, -0.56)
	if p == null:
		return rest
	var how: Array = trade.hands.slap()
	var jar := p.node.to_global(GoodsLooks.place(p.kind, how[1]) + Vector3(0, GoodsLooks.JAR * 0.42, GoodsLooks.JAR * 0.5))
	var arm: Vector3 = Paws.SHOULDERS[1]
	var to := arm + (who._paws.to_local(jar) - arm).limit_length(1.5)
	var at := rest.lerp(to, float(how[0]))
	if _label == null or not is_instance_valid(_label):
		_label = _drawn(self, null, null, false)
		_label.layers = RodModel.HELD_LAYER
	var code := Companies.mine()
	if _label.get_meta("of", "?") != code + str(Companies.row(code).get("version", 0)):
		_label.set_meta("of", code + str(Companies.row(code).get("version", 0)))
		_label.mesh = GoodsLooks.loose_label(Companies.dots(code))
	var gone := Clock.now - trade.hands._label_at            # it stays on the jar, the paw comes back for the next
	_label.visible = gone < 0.11 or gone > 0.17 and GoodsWork.bare(p) > 0
	_label.global_transform = who._paws.global_transform * Transform3D(Basis.from_euler(Vector3(-0.25, -0.35, 0.05)).scaled(Vector3.ONE * 0.085), at + Vector3(-0.035, 0.075, -0.045))
	return at


## Somebody whose paws are at a machine, so the rod in them isn't drawn.
func busy(peer: int) -> bool:
	return Clock.now < float(_reached.get(peer, {}).get("until", -9.0)) or _made.values().any(func(row: Dictionary) -> bool: return row.spoons.has(peer))


func grip_of(p: Base.Piece, peer: int) -> Vector3:
	return grip(p, peer) if p != null else Vector3.INF


func grip(p: Base.Piece, peer: int) -> Vector3:
	var row: Dictionary = _made.get(p.id, {})
	var m: MeshInstance3D = row.get("spoons", {}).get(peer)
	return m.global_transform * Vector3(0, float(m.get_meta("grip", 0.6)), 0) if m != null else Vector3.INF


## The fat one that wants popping: it swells, trembles, and bursts by itself when nobody comes.
func _bubble(p: Base.Piece, row: Dictionary, c: Color, r: float) -> void:
	var m: MeshInstance3D = row.bubble
	var k := GoodsWork.bubble_now()
	var age := Clock.now - k * GoodsWork.BUBBLE
	var w := GoodsWork.work(p)
	var on: bool = not w.is_empty() and GoodsWork.good(p) == "jam" and GoodsWork.done(p) > 0.0 and GoodsWork.done(p) < 1.0
	var popped := int(w.get("popped", -1)) >= k or trade.hands.popped(p.id) >= k
	var at := GoodsLooks.POT_AT + Vector3(0, row.level, 0) + Vector3(cos(GoodsWork.bubble_angle(p, k)), 0, sin(GoodsWork.bubble_angle(p, k))) * r * 0.60
	if on and (popped or age > GoodsWork.BUBBLE_LIVES) and int(_heard.get(p.id, -1)) < k:
		_heard[p.id] = k
		splat(p.node.to_global(at), c, popped)
	m.visible = on and not popped and age < GoodsWork.BUBBLE_LIVES
	if not m.visible:
		return
	var big := 0.135 * smoothstep(0.0, 0.62, age) * (1.0 + 0.06 * sin(age * 34.0) * smoothstep(0.55, 1.1, age))
	m.position = at
	m.scale = Vector3(big, big * 0.80, big)
	(m.material_override as StandardMaterial3D).albedo_color = c.lightened(0.13)


## Popped by a spoon it goes PLOP and jumps up, left alone it only sighs.
func splat(at: Vector3, c: Color, well: bool) -> void:
	Sfx.play_at("goods_plop", at, -4.0 if well else -15.0, randf_range(0.88, 1.16) if well else 0.72, 16.0)
	drops(at, c.lightened(0.1), 9 if well else 3, 1.0 if well else 0.55)


## `much`: how big they are and how high they fly.
func drops(at: Vector3, c: Color, n: int, much := 1.0) -> void:
	for i in n:
		var m := _drawn(self, GoodsLooks.ball(), wet(c), false)
		var a := TAU * i / 9.0 + randf()
		var size := randf_range(0.012, 0.026) * much
		m.scale = Vector3.ONE * size
		m.position = at
		_flying.append([m, at, Vector3(cos(a) * randf_range(0.25, 0.6), randf_range(1.5, 2.4) * lerpf(0.3, 1.0, much), sin(a) * randf_range(0.25, 0.6)), Clock.now, size])


func _drops(_delta: float) -> void:
	for i in range(_flying.size() - 1, -1, -1):
		var one: Array = _flying[i]
		var t: float = Clock.now - float(one[3])
		if t > 0.62 or t < 0.0 or not is_instance_valid(one[0]):
			if is_instance_valid(one[0]):
				one[0].queue_free()
			_flying.remove_at(i)
			continue
		one[0].position = (one[1] as Vector3) + (one[2] as Vector3) * t + Vector3.DOWN * 4.6 * t * t
		one[0].scale = Vector3.ONE * float(one[4]) * (1.0 - smoothstep(0.42, 0.62, t))
