class_name CafeView
extends Node3D
## Draws a restaurant on this computer: the guests and what they do at the table, the words on
## the sign, the chalk on the board, plates on the pass, order cards over the stove, a small menu
## on every table, and aprons on whoever works here. Slow things are looked at four times a
## second and only built again when they changed; only people move every frame.

const NEAR := 56.0
const LOOK_EVERY := 0.25
const PLATE := 0.42
const INK := Color("5b4636")

var cafe: Cafe
var afloat := AfloatView.new()      # boats, the awning and the lamps of a place on the Willow
var naming := 0                     # the chalk line that is getting a name
var actors := {}                    # visit id -> their body, for guests from outside
var trays := {}                     # peer -> what stands on their tray
var _residents := {}                # visit id -> home id, for neighbours who came to eat
var _table := {}                    # visit id -> {root, food, item}
var _bubbles := {}                  # visit id -> {root, dish}
var _left := {}                     # left id -> Node3D
var _boats := {}                    # boat id -> Node3D
var _gear := {}                     # home id -> {root, state}
var _aprons := {}                   # home id -> true
var _made := {}                     # piece id -> {node, state, root}
var _menus := {}                    # "table id" -> Node3D
var _cards: Array = []              # {visit, at, place, stove}
var _card_roots := {}               # stove id -> {root, state}
var _tray_nodes := {}               # peer -> {root, state}
var _slow := 0.0
var _pointed := {}                  # board id: [line, until]
var _rung := {}                     # piece id: Clock.now
var _ready_pans := {}               # "stove lane" -> true while a finished dish sits in it


func _ready() -> void:
	process_priority = 10              # after the walking, before the bodies move
	afloat.view = self
	var line := CafeLine.new()
	line.name = "Line"
	line.cafe = cafe
	add_child(line)


## What a place's people and plates stand on: this, or the deck of the ship it's on.
func ground(place: int) -> Node3D:
	var ship := cafe.afloat.ship_of(place)
	return self if ship == null else afloat.deck_of(ship)


func reset() -> void:
	afloat.reset()
	for list: Dictionary in [actors, _left, _boats, _menus]:
		for n: Node in list.values():
			if is_instance_valid(n):
				n.queue_free()
		list.clear()
	for list: Dictionary in [_table, _bubbles, _gear, _made, _card_roots, _tray_nodes]:
		for row: Dictionary in list.values():
			if is_instance_valid(row.get("root")):
				row.root.queue_free()
		list.clear()
	_aprons.clear()
	_residents.clear()
	_cards.clear()
	trays.clear()
	_pointed.clear()
	_rung.clear()


func _drawn(parent: Node3D, mesh: Mesh, mat: Material = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat if mat != null else Scenery.material()
	Settings.draw_until(m, 60.0)
	parent.add_child(m)
	return m


func _label(parent: Node3D, words: String, size: int, pixel: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = words
	l.font = UiKit.FONT
	l.font_size = size
	l.pixel_size = pixel
	l.modulate = col
	l.outline_size = 0
	l.double_sided = false
	l.visibility_range_end = 26.0
	parent.add_child(l)
	return l


## The biggest letters that fit a space of `wide` by `high` metres.
static func _fit(words: String, wide: float, high: float, pixel: float, most: int, least: int, lines := 2) -> int:
	var size := most
	while size > least:
		var box := UiKit.FONT.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, wide / pixel, size, lines)
		var one := UiKit.FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, -1, size).x
		if box.y * pixel <= high and (lines > 1 and _longest(words, size) * pixel <= wide or one * pixel <= wide):
			break
		size -= 4
	return size


static func _longest(words: String, size: int) -> float:
	var most := 0.0
	for word: String in words.split(" "):
		most = maxf(most, UiKit.FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	return most


# ------------------------------------------------------------------ news from the host

func place_changed(_id: int) -> void:
	_slow = 0.0


func _body(v: Dictionary) -> NeighbourActor:
	if int(v.get("home", 0)) > 0:
		return cafe.world.neighbours.actors.get(v.home)
	return actors.get(v.id)


func visit_changed(id: int, row: Dictionary) -> void:
	if Net.dedicated:
		return
	if row.is_empty():
		if actors.has(id):
			actors[id].queue_free()
			actors.erase(id)
		elif _residents.has(id):
			# One of yours gets up from dinner: sit straight again.
			var body: NeighbourActor = cafe.world.neighbours.actors.get(_residents[id])
			if body != null and body.critter != null:
				body.critter.rotation.z = 0.0
				body.critter.head.rotation.x = 0.0
		_residents.erase(id)
		_forget_props(id)
		return
	if int(row.home) > 0:
		_residents[id] = row.home
	if int(row.home) == 0:
		var actor: NeighbourActor = actors.get(id)
		if actor == null:
			actor = NeighbourActor.new()
			actor.who = row.who
			actor.look = cafe.party.look_of(row)
			actor.world = cafe.world
			actor.luggage = false
			actor.plan = row.plan
			actor.position = NeighbourPose.read(row.plan).at
			add_child(actor)
			actors[id] = actor
		actor.plan = row.plan
		if row.has("on"):
			afloat.stand(actor, row)
	_dress_visit(row)


func _forget_props(id: int) -> void:
	for list: Dictionary in [_table, _bubbles]:
		if list.has(id):
			list[id].root.queue_free()
			list.erase(id)
	cafe.regulars.forget(id)
	cafe.party.forget(id)


func _dress_visit(v: Dictionary) -> void:
	cafe.regulars.dress(v)
	cafe.party.dress(v)
	# The order over their head.
	var wants: bool = v.phase == "waiting" and CafeMenu.exists(v.dish)
	var had: Dictionary = _bubbles.get(v.id, {})
	if not had.is_empty() and (not wants or had.dish != v.dish):
		had.root.queue_free()
		_bubbles.erase(v.id)
		had = {}
	if wants and had.is_empty():
		var root := Node3D.new()
		add_child(root)
		_drawn(root, CafeLooks.bubble()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var dish := _drawn(root, Items.mesh_of(CafeMenu.sample(v.dish)))
		dish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fit_mesh(dish, 0.40)
		root.scale = Vector3.ONE * 0.01
		root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		root.set_meta("dish", dish)
		_bubbles[v.id] = {"root": root, "dish": v.dish}
	# The plate in front of them.
	var eats: bool = v.phase in ["eating", "enjoying", "listening"] and not String(v.plate).is_empty()
	if not eats:
		if _table.has(v.id):
			_table[v.id].root.queue_free()
			_table.erase(v.id)
	elif not _table.has(v.id):
		var s := cafe.site(v.place)
		var row := s.place(v.key) if s != null else {}
		if not row.is_empty():
			var root := Node3D.new()
			root.position = row.plate
			root.rotation.y = atan2(row.face.x, row.face.z)
			ground(v.place).add_child(root)
			_table[v.id] = {"root": root, "food": _set_plate(root, v.plate, v.trim)}
			if not String(v.get("fresh", "")).is_empty():
				CafeFresh.dress(root)
			Sfx.play_at("clink", cafe.out(v.place, row.plate), -13.0, 1.25, 16.0)
	if v.phase == "enjoying" and not v.has("cheered"):
		v["cheered"] = true
		burst(cafe.guests.head_of(v) + Vector3.UP * 0.2, int(v.hearts))


## A plate with its food on it. Returns the part that gets eaten.
func _set_plate(root: Node3D, item: String, trim: String) -> Node3D:
	var food := CafeLooks.food(item)
	var out := Node3D.new()
	if Drinks.is_cup(item):                       # stands on its own saucer
		_drawn(out, DrinkLooks.mesh(Items.LIST[item].dish)).scale = Vector3.ONE * PLATE
		root.add_child(out)
		return out
	if food != null:
		_drawn(root, CafeLooks.plate(CafeLooks.soup(item))).scale = Vector3.ONE * PLATE
		_drawn(out, food).scale = Vector3.ONE * PLATE
	else:
		_drawn(root, CafeLooks.plate(false)).scale = Vector3.ONE * PLATE
		var m := _drawn(out, KitchenLooks.plate_mesh(item) if Items.LIST[item].has("dish") else Items.mesh_of(item))
		_fit_mesh(m, 0.30)
		m.position.y += 0.045
	root.add_child(out)
	_garnish(out, trim)
	return out


func _garnish(root: Node3D, trim: String) -> void:
	if trim.is_empty():
		return
	if trim == StockData.SPICE:
		_drawn(root, StockLooks.pinch())
		return
	var m := _drawn(root, KitchenLooks.ingredient_mesh(trim) if Cookbook.fresh(trim) else Items.mesh_of(trim))
	_fit_mesh(m, 0.13)
	m.position += Vector3(0.085, 0.075, 0.055)
	m.rotation = Vector3(0.5, 0.7, 0.3)


## Any mesh, centred on its node and about `size` across.
static func _fit_mesh(m: MeshInstance3D, size: float) -> void:
	if m.mesh == null:
		return
	var box := m.mesh.get_aabb()
	var k := size / maxf(box.get_longest_axis_size(), 0.01)
	m.scale = Vector3.ONE * k
	m.position = -box.get_center() * k


func left_changed(id: int, row: Dictionary) -> void:
	if Net.dedicated:
		return
	if _left.has(id):
		_left[id].queue_free()
		_left.erase(id)
	if row.is_empty():
		return
	var root := Node3D.new()
	root.position = row.at
	ground(row.place).add_child(root)
	_left[id] = root
	if int(row.pay) > 0:
		_drawn(root, CafeLooks.crumbs() if String(row.get("plate", "x")) else DrinkLooks.empty()).scale = Vector3.ONE * PLATE
		var n := clampi(1 + (int(row.pay) + int(row.tip)) / 12, 1, 7)
		for i in n:
			# Two little piles and one that rolled away.
			var c := _drawn(root, CafeLooks.coin())
			c.scale = Vector3.ONE * 0.8
			var pile := Vector3(0.25, 0.002, -0.02) if i % 3 == 0 else (Vector3(0.30, 0.002, 0.07) if i % 3 == 1 else Vector3(0.21, 0.002, 0.11 + 0.02 * i))
			c.position = pile + Vector3(0.006 * (i % 2), 0.0165 * (i / 3), 0.0)
	if not String(row.get("gift", "")).is_empty():
		var gift := _drawn(root, CafeRegulars.parcel(row.gift))
		gift.position = Vector3(-0.22, 0, 0.02)
		if Present.is_one(row.gift):
			gift.scale = Vector3.ONE * 0.62
			gift.position = Vector3(-0.31, 0, 0.03)
		gift.rotation.y = 0.5


func boat_changed(id: int, row: Dictionary) -> void:
	if Net.dedicated:
		return
	if row.is_empty():
		if _boats.has(id):
			_boats[id].queue_free()
			_boats.erase(id)
		afloat.forget(id)
		return
	if row.has("on"):
		_boats[id] = afloat.boat(id, row, _boats.get(id))
		return
	if not _boats.has(id):
		var root := Node3D.new()
		add_child(root)
		_drawn(root, cafe.party.boat_mesh(row))
		_boats[id] = root


func crew_changed(home: int, row: Dictionary) -> void:
	if Net.dedicated:
		return
	if row.is_empty() and _gear.has(home):
		if is_instance_valid(_gear[home].root):
			_gear[home].root.queue_free()
		_gear.erase(home)


# ------------------------------------------------------------------ little moments

func opened(id: int, open: bool) -> void:
	var p := cafe.world.base.piece_of(id)
	if p == null or Net.dedicated:
		return
	Sfx.play_at("knock" if not open else "shell_chime", p.pos + Vector3.UP, -8.0, 1.0, 26.0)


func chalked(id: int) -> void:
	var s := cafe.site(id)
	if s != null and s.board != null and not Net.dedicated:
		Sfx.play_at("brush", s.out(s.board.pos + Vector3.UP), -8.0, 1.7, 18.0)


func rang(id: int, piece: int) -> void:
	if Net.dedicated:
		return
	var p := cafe.world.base.piece_of(piece if piece != 0 else id)
	if p == null:
		return
	_rung[p.id] = Clock.now
	Sfx.play_at("cafe_bell", p.pos + Vector3.UP, -5.0, 1.0 if piece != 0 else 0.84, 34.0)


func wiped(at: Vector3) -> void:
	if Net.dedicated:
		return
	Sfx.play_at("brush", at, -10.0, 1.1, 16.0)
	Sfx.play_at("coin", at, -12.0, 1.1, 16.0)
	_sparkle(at)


func says(visit: int, home: int, words: String) -> void:
	if Net.dedicated or cafe.world.me == null or words.is_empty():
		return
	var actor: NeighbourActor = cafe.world.neighbours.actors.get(home) if home > 0 else actors.get(visit)
	if actor != null and cafe.world.me.global_position.distance_squared_to(actor.global_position) < 13.0 ** 2:
		actor.speak(words)


func step_up(id: int, shell: int) -> void:
	var p := cafe.world.base.piece_of(id)
	if p == null or Net.dedicated or cafe.world.me == null:
		return
	var rec: Dictionary = cafe.places.get(id, {})
	var mine: bool = rec.get("share", {}).has(Cafe.my_key()) or rec.get("owner", "") == Cafe.my_key()
	if not mine and cafe.world.me.global_position.distance_to(p.pos) > 34.0:
		return
	Sfx.play("jingle", -5.0)
	cafe.told.emit("%s\n%s" % ["Your first shell" if shell == 1 else "%s has %d shells" % [Cafe.title(rec), shell], CafeData.STEP_WORDS[shell]])
	cafe.earned_pieces.emit(CafeData.EARNED.keys().filter(func(kind: String) -> bool: return CafeData.EARNED[kind] == shell))
	_shells(p.pos + Vector3(0, 1.5, 0))


func burst(at: Vector3, n: int) -> void:
	var cols := [Color("ff7f9a"), Color("ffb0a0"), Color("ff97b8")]
	for i in clampi(n, 0, 6):
		var h := _drawn(self, CafeLooks.heart(cols[i % 3]))
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := i * 2.4
		h.position = at + Vector3(cos(a) * 0.12, 0.0, sin(a) * 0.12)
		h.scale = Vector3.ONE * 0.2
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			h.rotation.y = atan2(cam.global_position.x - at.x, cam.global_position.z - at.z)
		var t := h.create_tween().set_parallel()
		t.tween_property(h, "scale", Vector3.ONE * (1.0 + 0.12 * (i % 3)), 0.4).set_delay(i * 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(h, "position", h.position + Vector3(cos(a) * 0.26, 0.75 + 0.1 * (i % 3), sin(a) * 0.26), 1.9).set_delay(i * 0.16)
		t.tween_property(h, "scale", Vector3.ZERO, 0.35).set_delay(1.6 + i * 0.16)
		t.chain().tween_callback(h.queue_free)


func _sparkle(at: Vector3) -> void:
	for i in 6:
		var m := _drawn(self, CafeLooks.coin())
		var a := i * TAU / 6.0
		m.position = at + Vector3.UP * 0.03
		m.scale = Vector3.ONE * 0.34
		var t := m.create_tween()
		t.tween_property(m, "position", at + Vector3(cos(a) * 0.2, 0.28, sin(a) * 0.2), 0.22).set_ease(Tween.EASE_OUT)
		t.tween_property(m, "position", at + Vector3(cos(a) * 0.3, 0.0, sin(a) * 0.3), 0.22).set_ease(Tween.EASE_IN)
		t.tween_property(m, "scale", Vector3.ZERO, 0.12)
		t.tween_callback(m.queue_free)


func _shells(at: Vector3) -> void:
	for i in 12:
		var m := _drawn(self, CafeLooks.shell_badge(true))
		var a := i * TAU / 12.0
		m.position = at
		m.scale = Vector3.ONE * 1.5
		var t := m.create_tween()
		t.tween_property(m, "position", at + Vector3(cos(a) * 0.9, 0.9 + 0.2 * (i % 3), sin(a) * 0.9), 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.parallel().tween_property(m, "rotation", Vector3(0, 4.0 + i, 2.0), 1.3)
		t.tween_property(m, "position", at + Vector3(cos(a) * 1.3, -1.2, sin(a) * 1.3), 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_property(m, "scale", Vector3.ZERO, 0.2)
		t.tween_callback(m.queue_free)


# ------------------------------------------------------------------ every frame: people

func _process(delta: float) -> void:
	if Net.dedicated or not Net.active or cafe.world.me == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_slow -= delta
	if _slow <= 0.0:
		_slow = LOOK_EVERY
		_look_around(cam.global_position)
	for id: int in _boats:
		if not cafe.boats.get(id, {}).has("on"):
			_float_boat(id)
	afloat.run(cam, delta)
	for v: Dictionary in cafe.visits.values():
		var actor := _body(v)
		if actor != null and actor.critter != null and actor.visible:
			_perform(actor, v, cam, delta)
	for home: int in cafe.staff.crew:
		var actor: NeighbourActor = cafe.world.neighbours.actors.get(home)
		if actor != null and actor.critter != null and actor.visible:
			_at_work(actor, cafe.staff.crew[home], delta)
	for id: int in _pointed.keys():
		if Time.get_ticks_msec() > int(_pointed[id][1]):
			_pointed.erase(id)
			var row: Dictionary = _made.get(id, {})
			if row.has("mark") and is_instance_valid(row.mark):
				row.mark.hide()


func _perform(actor: NeighbourActor, v: Dictionary, cam: Camera3D, delta: float) -> void:
	var c := actor.critter
	var t := Clock.now + float(int(v.id) % 17) * 1.31
	match String(v.phase):
		"aboard", "homeward":
			if _boats.has(v.boat):
				if v.has("on"):
					afloat.ride(actor, v)
				else:
					_ride(actor, v)
		"eating":
			# One paw after the other, chewing in between.
			var on := CafeRegulars._reach(c, _table[v.id].root.global_position.y if _table.has(v.id) else INF)
			CafeRegulars._paws(c, on.x + 0.62 * maxf(0.0, sin(t * 3.4)), on.y + 0.62 * maxf(0.0, sin(t * 3.4 + PI)), 0.22)
			c.head.rotation.x = lerpf(c.head.rotation.x, -0.10 + 0.10 * absf(sin(t * 3.4)), 0.2)
			c.talking = 0.42 * maxf(0.0, sin(t * 6.8))
			if _table.has(v.id):
				var eaten := clampf((Clock.now - float(v.plate_at)) / CafeGuests.EAT, 0.0, 1.0)
				_table[v.id].food.scale = Vector3.ONE * maxf(0.12, 1.0 - 0.86 * eaten)
		"enjoying":
			# A wiggle, bigger the better it was.
			var joy := float(v.hearts) / 5.0
			c.rotation.z = sin(t * 9.0) * 0.13 * joy
			c.position.y += absf(sin(t * 9.0)) * 0.05 * joy
			CafeRegulars._paws(c, 2.55 * joy, 2.35 * joy, 0.30 + 0.20 * sin(t * 9.0))
			c.head.rotation.x = -0.12
			if _table.has(v.id):
				_table[v.id].food.scale = Vector3.ONE * 0.12
		"waiting":
			c.head.rotation.x = 0.0
			c.rotation.z = 0.0
			cafe.belt.watch(actor, v)
			if int(v.get("mood", 0)) > 0:
				# Now and then a yawn with a paw up.
				var y := fposmod(t, 9.0)
				if y < 1.8:
					var up := sin(y / 1.8 * PI)
					c.talking = up * 0.9
					c.wave = Vector2(-1.32 * up, -0.35 * up)
					c.head.rotation.x = 0.22 * up
		"riding", "sipping":
			# Looking out over the water, and about.
			c.head.rotation.y = sin(t * 0.37) * 0.7
			c.head.rotation.x = 0.05 * sin(t * 0.9)
			c.rotation.z = 0.0
		"reading":
			c.head.rotation.y = sin(t * 0.9) * 0.22
			c.head.rotation.x = 0.06 + 0.10 * sin(t * 1.3)
		_:
			c.rotation.z = 0.0
			if not v.phase in ["walking", "seating", "going"]:
				c.head.rotation.x = 0.0
	cafe.regulars.perform(actor, v)
	cafe.party.perform(actor, v)
	if v.has("on"):
		afloat.climbing(actor, v)
	else:
		_swim_down(actor, v)
	if _bubbles.has(v.id):
		var root: Node3D = _bubbles[v.id].root
		root.position = c.head.global_position + Vector3(0, (1.34 if CafePeople.look(v.who).get("animal", "") == "rabbit" else 1.10) + 0.02 * sin(t * 1.7), 0)      # over long ears too
		var to := cam.global_position - root.position
		root.rotation.y = atan2(to.x, to.z)
		root.visible = to.length_squared() < 24.0 ** 2 and not Controls.clean and not (actor.speech != null and actor.speech.bubble != null and actor.speech.bubble.visible and actor.speech.voicing())
		var dish: MeshInstance3D = root.get_meta("dish")
		var box := dish.mesh.get_aabb()
		var k := 0.36 / maxf(box.get_longest_axis_size(), 0.01)
		var turn := Basis(Vector3.RIGHT, 0.92) * Basis(Vector3.UP, t * 0.5)
		dish.transform = Transform3D(turn.scaled(Vector3.ONE * k), Vector3(0, 0.0, 0.10) - turn * box.get_center() * k)


## Down to a place under the sea they put on a round helmet and swim.
func _swim_down(actor: NeighbourActor, v: Dictionary) -> void:
	if int(v.get("home", 0)) > 0:
		return
	var wet: bool = v.phase in ["walking", "seating", "going"] and cafe.world.base.is_wet(actor.position + Vector3.UP * 0.55) and actor.position.y < 0.2
	if wet != actor.critter.swimming:
		actor.critter.swimming = wet
		var look := cafe.party.look_of(v)
		if wet:
			look.wear["hat"] = ["diving_helmet", 11]
		actor.critter.dress(look)
		if v.phase != "going" or wet:
			Sfx.play_at("splash" if wet else "plop", actor.position, -12.0, 1.3, 18.0)


func _float_boat(id: int) -> void:
	var row: Dictionary = cafe.boats.get(id, {})
	var root: Node3D = _boats[id]
	if row.is_empty():
		return
	var pose := NeighbourPose.read(row.plan)
	var at: Vector3 = pose.at
	var face: Vector3 = pose.face if pose.moving else (row.way.sea - row.way.dock) as Vector3
	root.position = Vector3(at.x, Ocean.rides(at.x, at.z) + 0.16, at.z)
	root.rotation = Vector3(sin(Clock.now * 1.3) * 0.03, lerp_angle(root.rotation.y, atan2(-face.x, -face.z), 0.08), sin(Clock.now * 1.7) * 0.045)


func _ride(actor: NeighbourActor, v: Dictionary) -> void:
	var root: Node3D = _boats[v.boat]
	var seat := cafe.party.boat_seat(cafe.boats.get(v.boat, {}), int(v.seat_no))
	actor.global_transform = root.global_transform * Transform3D(Basis(Vector3.UP, 0.0 if seat.z > 0.0 else PI), seat)
	actor._shown = actor.position
	actor._boat.hide()
	var c := actor.critter
	c.sitting = true
	c.pace = 0.0
	c.position.y = 0.0
	c.working = -0.1
	c.wave = Vector2(-1.5 - 0.1 * sin(Clock.now * 5.0), 0.25 + 0.2 * sin(Clock.now * 8.0)) if int(v.seat_no) % 4 == int(Clock.now / 5.0) % 4 else Vector2.ZERO


func _at_work(actor: NeighbourActor, crew: Dictionary, _delta: float) -> void:
	var c := actor.critter
	var row: Dictionary = _gear.get(crew.home, {})
	if row.is_empty() or not is_instance_valid(row.root):
		row = {"root": Node3D.new(), "state": ""}
		c.sway.add_child(row.root)            # a tray goes along when the body turns or leans
		_gear[crew.home] = row
	if not _aprons.has(crew.home):
		_aprons[crew.home] = true
		c.dress(CafePeople.apron(crew.who, crew.job))
	var state := "%s %s %s" % [crew.job, crew.act, crew.carry]
	if row.state != state:
		row.state = state
		_dress_worker(row.root, crew)
	var t := Clock.now
	c.wave = c.wave
	match String(crew.act):
		"carry":
			c.working = 0.95
			c.wave = Vector2(0.56, 0.0)
		"wash", "wipe":
			c.working = 0.95 + 0.18 * sin(t * 9.0)
			c.wave = Vector2(0.52 + 0.1 * cos(t * 9.0), 0.0)
			row.root.position.x = 0.10 * sin(t * 9.0)
		"chop":
			c.working = 0.8 + 0.4 * absf(sin(t * 7.5))
			c.wave = Vector2(0.46, -0.1)
		"fry":
			c.working = 0.9 + 0.12 * sin(t * 5.0)
			c.wave = Vector2(0.3, 0.0)
		"stir":
			c.working = 1.0 + 0.14 * sin(t * 4.0)
			c.wave = Vector2(0.2, 0.0)
		"ring":
			c.working = 1.7 + 0.35 * sin(t * 16.0)
		_:
			if crew.job == "serve":
				c.working = 0.95
				c.wave = Vector2(0.56, 0.0)
	if crew.job == Barista.JOB:
		BarLooks.pose(c, crew, row.root)


func _dress_worker(root: Node3D, crew: Dictionary) -> void:
	for n: Node in root.get_children():
		n.queue_free()
	root.position = Vector3(0, 0.62, -0.46)
	root.rotation = Vector3.ZERO
	var carry: Array = crew.carry
	match "clear" if carry.has("empty") or crew.act == "wipe" else String(crew.job):
		"serve":
			_drawn(root, CafeLooks.tray()).scale = Vector3.ONE * 0.52
			for i in carry.size():
				var plate := Node3D.new()
				plate.position = Vector3(0.10 * (2 * i - carry.size() + 1), -0.012, 0)
				plate.scale = Vector3.ONE * 0.92
				root.add_child(plate)
				_set_plate(plate, carry[i], "")
		"clear":
			if carry.is_empty():
				var rag := _drawn(root, CafeLooks.cloth())
				rag.scale = Vector3.ONE * 0.34
				rag.position = Vector3(0.05, -0.02, 0.02)
			for i in mini(carry.size(), 4):
				var m := _drawn(root, CafeLooks.crumbs() if i == mini(carry.size(), 4) - 1 else CafeLooks.plate(false))
				m.scale = Vector3.ONE * PLATE
				m.position = Vector3(0, i * 0.035, 0)
		"greet":
			var bell := _drawn(root, CafeLooks.hand_bell())
			bell.position = Vector3(0.24, -0.04, 0.12)
		Barista.JOB:
			BarLooks.hold(self, root, crew)
		"cook":
			if crew.act == "fry" or crew.act == "" or crew.act == "stir":
				var pan := _drawn(root, CafeLooks.hand_pan())
				pan.position = Vector3(0.22, -0.03, 0.08)
				pan.scale = Vector3.ONE * 0.9
			for i in carry.size():
				if CafeMenu.key_of(carry[i]) != "":
					_set_plate(root, carry[i], "")
				else:
					var m := _drawn(root, Items.mesh_of(carry[i]))
					_fit_mesh(m, 0.20)
					m.position += Vector3((i - (carry.size() - 1) * 0.5) * 0.17, 0.0, 0.0)


# ------------------------------------------------------------------ four times a second: things

func _look_around(eye: Vector3) -> void:
	for id: int in actors:
		var a: NeighbourActor = actors[id]
		if cafe.visits.get(id, {}).has("on"):
			afloat.stand(a, cafe.visits[id])
			a.show_near(cafe.guests.head_of(cafe.visits[id]).distance_squared_to(eye) < NEAR * NEAR)
		else:
			a.show_near(NeighbourPose.read(a.plan).at.distance_squared_to(eye) < NEAR * NEAR)
	for home: int in _aprons.keys():
		if not cafe.staff.crew.has(home):
			_aprons.erase(home)
			var actor: NeighbourActor = cafe.world.neighbours.actors.get(home)
			if actor != null and actor.critter != null:
				actor.critter.dress(NeighbourPeople.outfit(actor.who))
	_trays()
	if cafe.places.is_empty() and _made.is_empty() and _menus.is_empty():
		return
	cafe.signs()
	var kinds := cafe.world.neighbours.rooms.kinds
	var seen := {}
	for kind: String in [CafeData.SIGN, CafeData.BOARD, CafeData.PASS, CafeData.TANK] + CafeBelt.KINDS:
		for p: Base.Piece in kinds.get(kind, []):
			seen[p.id] = true
			if p.pos.distance_squared_to(eye) < 40.0 ** 2:
				_dress_piece(p)
	for id: int in cafe.places:
		if id < 0:
			for p: Base.Piece in afloat.pieces(id):
				seen[p.id] = true
				if p.pos.distance_squared_to(eye) < 40.0 ** 2:
					_dress_piece(p)
	for id: int in _made.keys():
		if not seen.has(id):
			_made.erase(id)
	_menus_and_cards(eye)


func _row(p: Base.Piece) -> Dictionary:
	var row: Dictionary = _made.get(p.id, {})
	if row.is_empty() or row.node != p.node:
		row = {"node": p.node, "state": "", "root": Node3D.new()}
		p.node.add_child(row.root)
		_made[p.id] = row
	return row


func _clear(root: Node3D) -> void:
	for n: Node in root.get_children():
		root.remove_child(n)
		n.queue_free()


func _dress_piece(p: Base.Piece) -> void:
	var row := _row(p)
	match p.kind:
		CafeData.SIGN: _dress_sign(p, row)
		CafeData.BOARD: _dress_board(p, row)
		CafeData.PASS: _dress_pass(p, row)
		CafeData.TANK: _dress_tank(p, row)
		CafeBelt.KIND, CafeBelt.LONG: cafe.belt.dress(p, row)


func _dress_sign(p: Base.Piece, row: Dictionary) -> void:
	var rec: Dictionary = cafe.places.get(p.id, {})
	var shells := Cafe.shells(rec)
	var state := "%s %d %s %s" % [rec.get("name", ""), shells, CafeDays.title(shells) if rec.get("open", false) else "", cafe.party.sign_state(p.id)]
	if row.state != state:
		row.state = state
		if row.has("paddle"):
			row.erase("paddle")
		_clear(row.root)
		var words: String = rec.get("name", "")
		if words.is_empty():
			words = "Restaurant"
		var size := _fit(words, 0.88, 0.32, 0.0021, 96, 40)
		for s: float in [1.0, -1.0]:
			var l := _label(row.root, words, size, 0.0021, INK)
			l.width = 0.90 / 0.0021
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.position = CafeLooks.SIGN_FACE + Vector3(0, 0.03, 0.004 if s > 0.0 else -0.175)
			l.rotation.y = 0.0 if s > 0.0 else PI
			for i in 5:
				var badge := _drawn(row.root, CafeLooks.shell_badge(i < shells))
				badge.position = CafeLooks.SIGN_FACE + Vector3((-0.30 + 0.15 * i) * s, -0.205, 0.004 if s > 0.0 else -0.175)
				badge.rotation.y = 0.0 if s > 0.0 else PI
		if not CafeDays.title(shells).is_empty() and rec.get("open", false):
			_drawn(row.root, CafeLooks.evening_board()).position = Vector3(0.06, 0.655, 0.02)
			for s: float in [1.0, -1.0]:
				var l := _label(row.root, CafeDays.title(shells), 44, 0.0021, Color("ffe3a1"))
				l.outline_size = 10
				l.outline_modulate = Color("5b4a63")
				l.position = Vector3(0.06, 0.66, 0.02 + 0.027 * s)
				l.rotation.y = 0.0 if s > 0.0 else PI
		cafe.party.dress_sign(p.id, row.root)
		var paddle := Node3D.new()
		paddle.position = CafeLooks.PADDLE
		row.root.add_child(paddle)
		row["paddle"] = paddle
		row["says"] = rec.get("open", false)
		_say_open(paddle, row.says)
	if row.has("paddle") and row.says != rec.get("open", false):
		row["says"] = rec.get("open", false)
		var turned: Node3D = row.paddle
		var now: bool = row.says
		turned.rotation.y = 0.0
		var t := turned.create_tween()
		t.tween_property(turned, "rotation:y", PI * 0.5, 0.16).set_ease(Tween.EASE_IN)
		t.tween_callback(func() -> void: _say_open(turned, now))
		t.tween_property(turned, "rotation:y", PI, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _say_open(paddle: Node3D, open: bool) -> void:
	_clear(paddle)
	_drawn(paddle, CafeLooks.paddle(open))
	for s: float in [1.0, -1.0]:
		var l := _label(paddle, "Open" if open else "Closed", 58, 0.0021, CafeLooks.CREAM)
		l.position.z = 0.037 * s
		l.rotation.y = 0.0 if s > 0.0 else PI


func point_line(id: int, line: int) -> void:
	_pointed[id] = [line, Time.get_ticks_msec() + 130]
	var row: Dictionary = _made.get(id, {})
	if row.has("mark") and is_instance_valid(row.mark):
		row.mark.visible = not Controls.clean
		row.mark.position = _on_slate(0.0, CafeLooks.LINE_TOP - CafeLooks.LINE_STEP * (line + 0.46), 0.004)


## A point on the slate, `y` as high as it is on the piece.
static func _on_slate(x: float, y: float, out: float) -> Vector3:
	var turn := Basis(Vector3.RIGHT, CafeLooks.LEAN)
	return Vector3(0, 0.80, 0.05) + turn * Vector3(x, (y - 0.80) / cos(CafeLooks.LEAN), 0.048 + out)


func _dress_board(p: Base.Piece, row: Dictionary) -> void:
	var rec: Dictionary = cafe.places.get(cafe.place_of(p), {})
	var room: int = CafeData.LINES[Cafe.shells(rec)]
	var state := "%s %s %s %d %d" % [rec.get("name", ""), rec.get("menu", []), cafe.caught.board_state(rec.get("menu", [])), room, ShopDay.wanted(cafe.world)]
	if row.state == state:
		return
	row.state = state
	_clear(row.root)
	var lean := Vector3(CafeLooks.LEAN, 0, 0)
	var head := _label(row.root, rec.get("name", "") if not String(rec.get("name", "")).is_empty() else "Menu", 50, 0.002, Color("ffe9b8"))
	head.font_size = _fit(head.text, 0.86, 0.12, 0.002, 54, 26, 1)
	head.position = _on_slate(0, 1.392, 0.002)
	head.rotation = lean
	var menu: Array = rec.get("menu", [])
	for i in room:
		var y := CafeLooks.LINE_TOP - CafeLooks.LINE_STEP * i
		if i >= menu.size():
			if i == menu.size():
				var hint := _label(row.root, "hold a dish up here" if menu.is_empty() else "room for one more", 30, 0.002, Color(0.97, 0.94, 0.88, 0.34))
				hint.position = _on_slate(0.03, y, 0.002)
				hint.rotation = lean
			break
		var line: Dictionary = menu[i]
		var special := i == 0 and menu.size() > 1
		var wanted := CafeMenu.wanted(line.dish, cafe.world)         # today's fish is in it: it gets its star by itself
		var pic := _drawn(row.root, Items.mesh_of(CafeMenu.sample(line.dish)))
		var box := pic.mesh.get_aabb()
		var k := 0.128 / maxf(box.get_longest_axis_size(), 0.01)
		var turn := Basis.from_euler(lean) * Basis(Vector3.RIGHT, 1.12)
		pic.transform = Transform3D(turn.scaled(Vector3.ONE * k), _on_slate(-0.40, y, 0.035) - turn * box.get_center() * k)
		pic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var words := Cafe.dish_name(rec, line.dish)
		var name_ := _label(row.root, words, _fit(words, 0.565, 0.12, 0.002, 44, 18, 1), 0.002, Color("ffe49a") if special or wanted else CafeLooks.CHALK)
		name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_.position = _on_slate(-0.312, y, 0.002)
		name_.rotation = lean
		var cost := _label(row.root, "$%d" % CafeMenu.price(line.dish, line.price, 3, Cafe.shells(rec)), 40, 0.002, [Color("bfe8c6"), CafeLooks.CHALK, Color("ffc7cf")][int(line.price)])
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cost.position = _on_slate(0.450, y, 0.002)
		cost.rotation = lean
		if cafe.caught.left(line.dish) > 0:
			var hook := _drawn(row.root, CafeFresh.chalk_hook())
			hook.position = _on_slate(0.296, y, 0.006)
			hook.rotation = lean
		if special or wanted:
			var star := _label(row.root, "%s today's fish" % CafeHands.STARS if wanted else "today's special", 20, 0.002, Color("ffe49a"))
			star.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			star.position = _on_slate(-0.312, y - 0.054, 0.002)
			star.rotation = lean
	var mark := MeshInstance3D.new()
	var bar := QuadMesh.new()
	bar.size = Vector2(0.88, 0.008)
	mark.mesh = bar
	var chalk := StandardMaterial3D.new()
	chalk.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	chalk.albedo_color = Color("ffe49a")
	mark.material_override = chalk
	mark.rotation = lean
	mark.hide()
	row.root.add_child(mark)
	row["mark"] = mark


func _dress_pass(p: Base.Piece, row: Dictionary) -> void:
	var sum := Cafe.in_till(cafe.places.get(cafe.place_of(p), {"share": {}}))
	var coins := mini(ceili(sum / 20.0), 15)
	var today := cafe.caught.on_pass(p)
	var state := "%s %s %d %s" % [p.data.get("hot", []), p.data.get("cold", []), coins, today]
	if row.state == state:
		return
	row.state = state
	_clear(row.root)
	var any := false
	var list: Array = p.data.get("hot", [])
	for i in mini(list.size(), CafeData.PLATES):
		var stack: Dictionary = list[i]
		for j in mini(int(stack.get("n", 0)), 3):
			any = true
			var plate := Node3D.new()
			plate.position = CafePass.SPOTS[i] + Vector3(0.012 * j, 0.052 * j, -0.008 * j)
			plate.rotation.y = i * 1.3 + j * 0.8
			plate.scale = Vector3.ONE * 0.90
			row.root.add_child(plate)
			_set_plate(plate, stack.item, stack.get("trim", "") if j == mini(int(stack.n), 3) - 1 else "")
			if j == mini(int(stack.n), 3) - 1 and not String(today[i]).is_empty():
				CafeFresh.dress(plate)
	if any:
		_drawn(row.root, CafeLooks.warmth()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light := OmniLight3D.new()
		light.light_color = Color("ffbe78")
		light.omni_range = 2.4
		light.light_energy = 0.75
		light.position = Vector3(-0.2, 1.36, 0.05)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 18.0
		light.distance_fade_length = 6.0
		row.root.add_child(light)
	# What's in the till piles up in front of it, so a glance is enough.
	for i in coins:
		var c := _drawn(row.root, CafeLooks.coin())
		c.scale = Vector3.ONE * 0.8
		c.position = CafePass.TILL + Vector3(-0.12 + 0.12 * (i % 3) + 0.007 * (i % 2), -0.169 + 0.0165 * (i / 3), 0.265 + 0.006 * (i % 4))
	var cold: Array = p.data.get("cold", [])
	for i in cold.size():
		var m := _drawn(row.root, Items.mesh_of(cold[i].id))
		_fit_mesh(m, 0.17)
		m.position += CafePass.ICE + Vector3(0.03 * (i % 2) - 0.015, 0.075, -0.19 + i * 0.125)


func _dress_tank(p: Base.Piece, row: Dictionary) -> void:
	if row.state.is_empty():
		row.state = "made"
		row["pets"] = []
		for i in 3:
			row.pets.append(_drawn(row.root, CafeLooks.resident(i)))
	# Slow enough that four times a second is plenty, with a tween in between.
	for i in 3:
		var m: MeshInstance3D = row.pets[i]
		var t := Clock.now * (0.045 + 0.012 * i) + i * 2.1
		var to := Vector3(sin(t) * 0.52, 0.94, 0.19 + 0.05 * sin(t * 2.3)) if i < 2 else Vector3(-0.42 + 0.12 * sin(t), 0.94, 0.02 + 0.04 * cos(t))
		var ahead := cos(t)
		m.create_tween().tween_property(m, "position", to, LOOK_EVERY)
		m.rotation.y = (PI * 0.5 if ahead > 0.0 else -PI * 0.5) if i < 2 else 0.0


## A small menu on every table, and the orders over the stove.
func _menus_and_cards(eye: Vector3) -> void:
	var tables := {}
	var stoves := {}
	_cards.clear()
	for id: int in cafe.places:
		var rec: Dictionary = cafe.places[id]
		var s := cafe.site(id)
		if s == null or s.out(s.sign_piece.pos).distance_squared_to(eye) > 34.0 ** 2:
			continue
		if not rec.menu.is_empty():
			for table: Base.Piece in s.tables:
				tables[table.id] = [table, id]
		if rec.open and not s.stoves.is_empty():
			var ready := {}
			for v: Dictionary in _in_order(id):
				if not ready.has(v.dish):
					ready[v.dish] = CafePass.count(s.counter, v.dish)
				if ready[v.dish] > 0:
					ready[v.dish] -= 1
					continue
				var stove: Base.Piece = s.stoves[int(v.id) % s.stoves.size()]
				stoves.get_or_add(stove.id, [stove, id, []])[2].append(v)
			for stove: Base.Piece in s.stoves:
				_pan_done(stove, id)
				if not stoves.has(stove.id):
					stoves[stove.id] = [stove, id, []]
	for id: int in _menus.keys():
		if not tables.has(id) or not is_instance_valid(_menus[id]):
			if is_instance_valid(_menus[id]):
				_menus[id].queue_free()
			_menus.erase(id)
	for id: int in tables:
		var table: Base.Piece = tables[id][0]
		var top := Vector3(table.pos.x, Base.top_of(table) + 0.012, table.pos.z)
		# A vase or a candle in the middle of the table stays there, the menu makes room.
		if (_small_near(top) if id > 0 else afloat.small_near(tables[id][1], top)) or Pieces.LIST[table.kind].has("seat") or CafeBelt.is_one(table) or table.kind in LivelyData.RAILS:
			if _menus.has(id):
				_menus[id].queue_free()
				_menus.erase(id)
			continue
		if _menus.has(id):
			continue
		var card := Node3D.new()
		card.position = top
		card.rotation.y = table.yaw + 0.5
		ground(tables[id][1]).add_child(card)
		_drawn(card, CafeLooks.table_card()).scale = Vector3.ONE * 1.25
		_menus[id] = card
	for id: int in _card_roots.keys():
		if not stoves.has(id):
			_card_roots[id].root.queue_free()
			_card_roots.erase(id)
	for id: int in stoves:
		_dress_cards(stoves[id][0], stoves[id][2], stoves[id][1])


## A soft ding when something on a restaurant's stove is done.
func _pan_done(stove: Base.Piece, place: int) -> void:
	for lane: String in KitchenRules.lanes(stove.kind):
		var key := "%d%s" % [stove.id, lane]
		var done := not KitchenRules.output(stove, lane).is_empty()
		if done and not _ready_pans.has(key):
			_ready_pans[key] = true
			Sfx.play_at("cafe_bell", cafe.out(place, stove.pos + Vector3.UP), -13.0, 1.5, 16.0)
		elif not done:
			_ready_pans.erase(key)


func _in_order(id: int) -> Array:
	var list: Array = cafe.of_place(id).filter(func(v: Dictionary) -> bool: return v.phase == "waiting" and CafeMenu.exists(v.dish))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
	return list


func _small_near(at: Vector3) -> bool:
	for p: Base.Piece in cafe.world.neighbours.rooms.free.get(NeighbourRoom.cell_at(at), []) + cafe.world.neighbours.rooms.free.get(NeighbourRoom.cell_at(at - Vector3.UP * 0.8), []):
		if Pieces.LIST[p.kind].get("small", false) and p.pos.distance_squared_to(at) < 0.24 ** 2:
			return true
	return false


func _dress_cards(stove: Base.Piece, orders: Array, place: int) -> void:
	var state := ""
	for v: Dictionary in orders:
		state += "%d %s %s;" % [v.id, v.dish, v.get("cook", "")]
	var row: Dictionary = _card_roots.get(stove.id, {})
	if row.is_empty():
		row = {"root": Node3D.new(), "state": "-"}
		ground(place).add_child(row.root)
		_card_roots[stove.id] = row
	row.root.transform = Transform3D(Basis(Vector3.UP, stove.yaw), stove.pos)
	var long := stove.kind == KitchenRules.LONG
	var half := 1.36 if long else 0.92
	var n := mini(orders.size(), 6 if long else 4)
	var first := 0.29 - half
	for i in n:
		_cards.append({"visit": orders[i].id, "stove": stove.id, "place": place, "at": row.root.transform * Vector3(first + 0.42 * i, 1.64, -0.50)})
	if row.state == state:
		return
	row.state = state
	_clear(row.root)
	_drawn(row.root, CafeLooks.order_line(half))
	for i in n:
		var v: Dictionary = orders[i]
		var card := Node3D.new()
		var x := first + 0.42 * i
		card.position = Vector3(x, 1.86 - sin(PI * (x + half) / (2.0 * half)) * 0.05, -0.50)
		card.rotation = Vector3(-0.05, 0.0, 0.05 * (1 if i % 2 else -1))
		row.root.add_child(card)
		_drawn(card, CafeLooks.order_card(not String(v.get("cook", "")).is_empty()))
		_flat_picture(card, Items.mesh_of(CafeMenu.sample(v.dish)), 0.20, Vector3(0, -0.125, 0.030))
		var needs := CafeMenu.needs(v.dish)
		for j in needs.size():
			var id: String = needs[j]
			var pic := KitchenLooks.ingredient_mesh(id) if Cookbook.fresh(id) else (Items.mesh_of("fish:any") if id in [Baking.ANY_FISH, "fish:any"] else Items.mesh_of(CafeMenu.sample("bake:bread_loaf") if id == "bake:bread_loaf" else (Cookbook.meal("corn_chowder", 3) if id == "soup" else id)))
			_flat_picture(card, pic, 0.072, Vector3((j - (needs.size() - 1) * 0.5) * 0.080, -0.272, 0.022))
		var cook: String = v.get("cook", "")
		if not cook.is_empty():
			var l := _label(card, cook, 24, 0.002, Color("3f7a5b"))
			l.position = Vector3(0, -0.357, 0.012)


func _flat_picture(parent: Node3D, mesh: Mesh, size: float, at: Vector3) -> void:
	if mesh == null:
		return
	var m := _drawn(parent, mesh)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := mesh.get_aabb()
	var k := size / maxf(box.get_longest_axis_size(), 0.01)
	var turn := Basis(Vector3.RIGHT, 1.0)
	m.transform = Transform3D(turn.scaled(Vector3.ONE * k), at - turn * box.get_center() * k)


## The order card a player looks at, as the guest it's for. 0 for none.
func card_at(p: Player) -> int:
	var best := 0.972
	var out := 0
	for row: Dictionary in _cards:
		var d := cafe.hands._look(p, cafe.out(row.place, row.at), 3.3)
		if d > best:
			best = d
			out = row.visit
	return out


func card_stove(visit: int) -> Base.Piece:
	for row: Dictionary in _cards:
		if row.visit == visit:
			return cafe.world.base.piece_of(row.stove)
	return null


# ------------------------------------------------------------------ plates on a player's tray

func tray_seen(peer: int, list: Array) -> void:
	var clean: Array = []
	for item: Variant in list.slice(0, CafeHands.TRAY_MOST):
		if item is String and item.length() <= 64 and Present.known(item):
			clean.append(item)
	trays[peer] = clean


func send_trays(peer: int) -> void:
	if not cafe.hands.on_tray().is_empty() and Net.my_id() != peer:
		cafe._tray.rpc_id(peer, Save.cafe_tray)


func _trays() -> void:
	for peer: int in cafe.world.players:
		var p: Player = cafe.world.players[peer]
		var list: Array = (cafe.hands.on_tray() if p.local else trays.get(peer, [])) if p.held_item == CafeData.TRAY else []
		var row: Dictionary = _tray_nodes.get(peer, {})
		if list.is_empty():
			if not row.is_empty():
				if is_instance_valid(row.root):
					row.root.queue_free()
				_tray_nodes.erase(peer)
			continue
		var tool: MeshInstance3D = p._view_tool if p.local else p._tool
		if row.is_empty() or not is_instance_valid(row.root):
			row = {"root": Node3D.new(), "state": ""}
			tool.add_child(row.root)
			_tray_nodes[peer] = row
		if row.state != str(list):
			row.state = str(list)
			_clear(row.root)
			for i in list.size():
				var plate := Node3D.new()
				plate.position = Vector3([0.0, -0.24, 0.24][i] if list.size() != 2 else (-0.21 if i == 0 else 0.21), -0.035, 0.0 if list.size() == 1 else [0.12, -0.10, -0.10][i]) if list.size() < 4 else Vector3(0.20 * (2 * (i % 2) - 1), -0.035, 0.15 * (2 * (i / 2) - 1))
				plate.scale = Vector3.ONE * 0.98
				row.root.add_child(plate)
				_set_plate(plate, list[i], "")
			for m: Node in row.root.find_children("*", "MeshInstance3D", true, false):
				m.layers = tool.layers
				m.material_override = tool.material_override
	for peer: int in _tray_nodes.keys():
		if not cafe.world.players.has(peer):
			_tray_nodes.erase(peer)
