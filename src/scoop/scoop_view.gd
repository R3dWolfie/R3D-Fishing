class_name ScoopView
extends Node3D
## Draws the ice cream counters and the swimmers on this computer: fruit in the press, juice in
## the jar, ice cream in the tubs, rings, drips, what everybody would like, and how they lick it.
## Counters are looked at four times a second and only changed when something in them did.

const NEAR := 60.0
const LOOK_EVERY := 0.25
const PULL := 0.62                  # seconds the press takes, down and up
const HELD_FOR := 11.0              # a cone lasts this long

var scoop: Scoop
var actors := {}                    # swimmer id -> their body
var _rings := {}                    # swimmer id -> MeshInstance3D
var _bubbles := {}                  # swimmer id -> {root, item}
var _treats := {}                   # swimmer id -> MeshInstance3D
var _drops := {}                    # swimmer id -> [MeshInstance3D]
var _wet_until := {}                # swimmer id -> Clock.now
var _under := {}                    # swimmer id -> how far they duck under a boat
var _made := {}                     # piece id -> {node, state, root, ...}
var _pulled := {}                   # piece id -> Clock.now
var _given := {}                    # spot of a neighbour or an islander -> {item, at, node}
var _pointed := []                  # [piece id, part, until]
var _splashed := {}
var _slow := 0.0


func _ready() -> void:
	process_priority = 63               # after the bodies have moved and after the music: paws come last


func reset() -> void:
	for list: Dictionary in [actors, _rings, _treats]:
		for n: Node in list.values():
			if is_instance_valid(n):
				n.queue_free()
		list.clear()
	for row: Dictionary in _bubbles.values() + _made.values():
		if is_instance_valid(row.get("root")):
			row.root.queue_free()
	for row: Dictionary in _given.values():
		if is_instance_valid(row.node):
			row.node.queue_free()
	for list: Dictionary in [_bubbles, _made, _given, _drops, _wet_until, _under, _pulled, _splashed]:
		list.clear()
	_pointed = []


func _drawn(parent: Node3D, mesh: Mesh, mat: Material = null, shadow := true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat if mat != null else Scenery.material()
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(m, 60.0)
	parent.add_child(m)
	return m


# ------------------------------------------------------------------ news from the host

func changed(id: int, row: Dictionary) -> void:
	if Net.dedicated:
		return
	if row.is_empty():
		if actors.has(id):
			actors[id].queue_free()
		if _bubbles.has(id):
			_bubbles[id].root.queue_free()
		for list: Dictionary in [actors, _rings, _bubbles, _treats, _drops, _wet_until, _under, _splashed]:
			list.erase(id)
		return
	var actor: NeighbourActor = actors.get(id)
	if actor == null:
		actor = NeighbourActor.new()
		actor.who = row.who
		actor.look = ScoopPeople.look(row.who)
		actor.world = scoop.world
		actor.luggage = false
		actor.plan = row.plan
		actor.position = NeighbourPose.read(row.plan).at
		add_child(actor)
		actors[id] = actor
		var ring := MeshInstance3D.new()
		ring.mesh = ScoopLooks.ring(ScoopPeople.SWIMMERS[row.who].ring, actor.critter.fig.round)
		ring.material_override = Critter.felt()
		ring.position = Vector3(0, ScoopLooks.WAIST, 0)
		Settings.draw_until(ring, 60.0)
		actor.critter._body.add_child(ring)
		_rings[id] = ring
		_wet_until[id] = Clock.now + 9999.0
	actor.plan = row.plan
	_dress(id, row)


func _dress(id: int, v: Dictionary) -> void:
	var wants: bool = v.phase == "queue" and not String(v.want).is_empty()
	var had: Dictionary = _bubbles.get(id, {})
	if not had.is_empty() and (not wants or had.item != v.want):
		had.root.queue_free()
		_bubbles.erase(id)
		had = {}
	if wants and had.is_empty():
		var root := Node3D.new()
		add_child(root)
		_drawn(root, CafeLooks.bubble(), null, false)
		var pic := _drawn(root, ScoopLooks.treat(v.want), null, false)
		var box := pic.mesh.get_aabb()
		var k := 0.335 / maxf(box.get_longest_axis_size(), 0.01)
		pic.scale = Vector3(k, k, k * 0.35)            # nearly flat, it's a picture
		pic.position = Vector3(0, 0, 0.055) - box.get_center() * pic.scale
		root.scale = Vector3.ONE * 0.01
		root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		root.set_meta("pic", pic)
		_bubbles[id] = {"root": root, "item": v.want}
	if not String(v.got).is_empty() and not _treats.has(id) and actors.has(id):
		var node := _drawn(actors[id], ScoopLooks.treat(v.got))
		_treats[id] = node


func says(id: int, words: String) -> void:
	var actor: NeighbourActor = actors.get(id)
	if actor != null and scoop.world.me != null and not Net.dedicated and scoop.world.me.global_position.distance_squared_to(actor.global_position) < 13.0 ** 2:
		actor.speak(words)


func served(id: int, _item: String, price: int) -> void:
	if Net.dedicated or not actors.has(id):
		return
	scoop.world.cafe.view.burst(actors[id].position + Vector3.UP * 1.25, 3 if price >= 7 else 2)


func squished(id: int) -> void:
	var p := scoop.world.base.pieces.get(id) as Base.Piece
	if p == null or Net.dedicated:
		return
	_pulled[id] = Clock.now
	Sfx.play_at("scoop_press", p.pos + Vector3.UP * 1.3, -7.0, randf_range(0.94, 1.08), 18.0)


## A neighbour or an islander got one: they hold it up and eat it there and then.
func took(spot: int, item: String, words: String) -> void:
	if Net.dedicated:
		return
	var c := _taker(spot)
	if c == null:
		return
	if spot > 0:
		scoop.world.neighbours.actors[spot].speak(words)
	else:
		scoop.world.isles.sites[-1 - spot].actor.say(words)
	if item.is_empty():
		return
	if _given.has(spot) and is_instance_valid(_given[spot].node):
		_given[spot].node.queue_free()
	_given[spot] = {"item": item, "at": Clock.now, "node": _drawn(self, ScoopLooks.treat(item))}
	scoop.world.cafe.view.burst(c.global_position + Vector3.UP * 1.25, 2)


func _taker(spot: int) -> Critter:
	if spot > 0:
		var actor: NeighbourActor = scoop.world.neighbours.actors.get(spot)
		return actor.critter if actor != null else null
	var site: IsleSite = scoop.world.isles.sites.get(-1 - spot)
	return site.actor.critter if site != null and site.actor != null else null


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if Net.dedicated or not Net.active or scoop.world.me == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_slow -= delta
	if _slow <= 0.0:
		_slow = LOOK_EVERY
		_look_around(cam.global_position)
	for id: int in actors:
		var actor: NeighbourActor = actors[id]
		if actor.visible and actor.critter != null and scoop.swimmers.has(id):
			_swim(id, actor, scoop.swimmers[id], cam, delta)
	for spot: int in _given.keys():
		_enjoy(spot)
	for id: int in _pulled.keys():
		_pull(id)
	if not _pointed.is_empty() and Time.get_ticks_msec() > int(_pointed[2]):
		_unpoint()


func _look_around(eye: Vector3) -> void:
	for id: int in actors:
		actors[id].show_near(NeighbourPose.read(actors[id].plan).at.distance_squared_to(eye) < NEAR * NEAR)
	var seen := {}
	for p: Base.Piece in scoop.bars():
		seen[p.id] = true
		if p.pos.distance_squared_to(eye) < 45.0 ** 2:
			_dress_bar(p)
	for id: int in _made.keys():
		if not seen.has(id):
			_made.erase(id)


## Everything about a swimmer that the walking doesn't do: how deep they sit in the water, the jump
## over the edge, paws on the ring, drips, licking.
func _swim(id: int, actor: NeighbourActor, v: Dictionary, cam: Camera3D, delta: float) -> void:
	var c := actor.critter
	var plan: Dictionary = v.plan
	var t := NeighbourPose.elapsed(plan)
	var wet: Vector2 = plan.wet
	var hop: Vector2 = plan.hop
	var at := actor.position
	var float_y := Ocean.height(at.x, at.z) - ScoopWay.AFLOAT
	var swims := t >= wet.x and t <= wet.y
	if swims:
		var ground := scoop.world.terrain.height(at.x, at.z)
		at.y = maxf(ground, float_y)
		var duck := _duck(id, at, delta)
		# They come up out of the sea far out, and go under there too.
		var all: float = plan.times[-1]
		var far := smoothstep(0.0, 1.4, t) if v.phase == "coming" else smoothstep(0.0, 1.4, all - t)
		at.y -= 1.35 * (1.0 - far) + 1.5 * duck
		swims = ground < float_y + 0.02
	elif hop.x >= 0.0 and t > hop.x and t < hop.y:
		var part := (t - hop.x) / (hop.y - hop.x)
		at.y = _arc(plan, part, float_y, v.phase == "coming")
		c.rotation.x = (0.5 - part) * 0.5
		_splash(id, "hop", at if v.phase == "coming" else at - Vector3.UP * 0.6)
	if not (hop.x >= 0.0 and t > hop.x and t < hop.y):
		c.rotation.x = 0.0
	actor.position = at
	c.swimming = false
	if swims:
		_wet_until[id] = Clock.now + 16.0
		c.rotation.z = 0.05 * sin(Clock.now * 1.9 + id)
		if _in_reach(at, cam, 20.0) and _splashed.get("%d wade" % id, 0.0) < Clock.now:
			_splashed["%d wade" % id] = Clock.now + randf_range(1.6, 2.6)
			Sfx.play_at("splash", at, -24.0, randf_range(1.5, 1.8), 14.0)
	else:
		c.rotation.z = 0.0
	_drip(id, actor, swims)
	var licks := not String(v.got).is_empty()
	# Paws on the ring, as you do. One of them has better things to hold later on.
	var body := c._body.global_transform
	var r: float = c.fig.round + ScoopLooks.TUBE * 0.70
	var bob := 0.008 * sin(Clock.now * 2.3 + id)
	if c.wave == Vector2.ZERO:
		ClosePose.arm_to(c, 0, body * Vector3(-0.78 * r, ScoopLooks.ON_RING + bob, -0.60 * r), 1.0)
	if not licks:
		ClosePose.arm_to(c, 1, body * Vector3(0.78 * r, ScoopLooks.ON_RING - bob, -0.60 * r), 1.0)
	elif _treats.has(id):
		if Clock.now - float(v.at) < HELD_FOR:
			_lick(c, _treats[id], v.got, Clock.now - float(v.at), id)
			_treats[id].show()
		else:
			_treats[id].hide()
			c.head.rotation.x = 0.0
			ClosePose.arm_to(c, 1, body * Vector3(0.78 * r, ScoopLooks.ON_RING, -0.60 * r), 1.0)
	if _bubbles.has(id):
		var root: Node3D = _bubbles[id].root
		var tall := 1.36 if ScoopPeople.SWIMMERS[v.who].animal == "rabbit" else (1.22 if ScoopPeople.SWIMMERS[v.who].wear.has("hat") else 1.12)
		root.position = c.head.global_position + Vector3(0, tall + 0.02 * sin(Clock.now * 1.7 + id), 0)
		var to := cam.global_position - root.position
		root.rotation.y = atan2(to.x, to.z)
		root.visible = to.length_squared() < 26.0 ** 2 and not Controls.clean and not (actor.speech != null and actor.speech.bubble != null and actor.speech.bubble.visible and actor.speech.voicing())
		(root.get_meta("pic") as Node3D).rotation.z = 0.10 * sin(Clock.now * 1.9 + id)


## Over the edge: up out of the water in a bow, or down with a plop.
static func _arc(plan: Dictionary, part: float, water: float, up: bool) -> float:
	var hop: Vector2 = plan.hop
	var i := 0
	while i < plan.times.size() - 1 and plan.times[i + 1] <= hop.x + 0.001:
		i += 1
	var dry: float = plan.points[mini(i + 1, plan.points.size() - 1)].y if up else plan.points[i].y
	return lerpf(water, dry, part if up else 1.0 - part) + 0.62 * sin(PI * part)


func _in_reach(at: Vector3, cam: Camera3D, far: float) -> bool:
	return cam.global_position.distance_squared_to(at) < far * far


func _splash(id: int, what: String, at: Vector3) -> void:
	var key := "%d %s" % [id, what]
	if float(_splashed.get(key, -99.0)) > Clock.now - 3.0:
		return
	_splashed[key] = Clock.now
	Sfx.play_at("splash", at, -12.0, 1.35, 22.0)
	for i in 8:
		var m := _drawn(self, ScoopLooks.drop(), null, false)
		var a := TAU * i / 8.0 + id
		var from := Vector3(at.x, Ocean.height(at.x, at.z), at.z)
		m.position = from
		m.scale = Vector3.ONE * randf_range(2.2, 4.0)
		var out := Vector3(cos(a), 0, sin(a)) * randf_range(0.35, 0.8)
		var tw := m.create_tween()
		tw.tween_property(m, "position", from + out * 0.6 + Vector3.UP * randf_range(0.5, 0.9), 0.26).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(m, "position", from + out - Vector3.UP * 0.2, 0.34).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(m.queue_free)


## With a boat in the way they hold their breath and go under it.
func _duck(id: int, at: Vector3, delta: float) -> float:
	var under := false
	for ship: Ship in scoop.world.shipyard.ships.values():
		var gap := Vector2(ship.global_position.x - at.x, ship.global_position.z - at.z).length()
		if ship.global_position.y > -3.0 and ship.global_position.y < 3.0 and gap < (5.6 if ship.has_room() or ship.kind == Ship.WILLOW else 2.9):
			under = true
	for v: Dictionary in scoop.world.cafe.visits.values():
		var moored: Vector3 = v.plan.get("moored", Vector3.INF)
		if v.phase in ["rowing", "out"]:
			moored = NeighbourPose.read(v.plan).at
		if moored.is_finite() and Vector2(moored.x - at.x, moored.z - at.z).length() < 1.7:
			under = true
	_under[id] = move_toward(float(_under.get(id, 0.0)), 1.0 if under else 0.0, delta * 1.6)
	return smoothstep(0.0, 1.0, _under[id])


## Wet fur drips for a while, less and less.
func _drip(id: int, actor: NeighbourActor, swims: bool) -> void:
	var left := float(_wet_until.get(id, 0.0)) - Clock.now
	var list: Array = _drops.get_or_add(id, [])
	if left <= 0.0 or swims:
		for m: MeshInstance3D in list:
			m.hide()
		return
	while list.size() < 5:
		list.append(_drawn(actor, ScoopLooks.drop(), null, false))
	var r: float = actor.critter.fig.round * 0.95 + 0.14
	for i in list.size():
		var m: MeshInstance3D = list[i]
		var every := 0.75 + 0.22 * i
		var t := fposmod(Clock.now + i * 0.37 + id, every) / every
		var turn := floorf((Clock.now + i * 0.37 + id) / every) * 2.4 + i * 1.9
		m.visible = i < ceili(left / 3.2) and t < 0.62
		var fall := t / 0.62
		m.position = Vector3(cos(turn) * r, 0.27 * (1.0 - fall * fall) + 0.01, sin(turn) * r)
		m.scale = Vector3.ONE * (0.6 + 0.7 * minf(1.0, fall * 3.0))


## A cone before the mouth, a glass at the lip. It gets smaller, and the head goes to it.
static func _lick(c: Critter, node: Node3D, item: String, t: float, who: int) -> void:
	var cone := ScoopData.kind_of(item) == "cone"
	var two := cone and ScoopData.parts(item).size() == 2
	var up := smoothstep(0.35, 0.95, t)
	var beat := t * 2.4 + who
	var lick := maxf(0.0, sin(beat)) * up
	var mouth := PlayPose.mouth(c)
	var part := clampf(t / HELD_FOR, 0.0, 1.0)
	var size := 0.40 if cone else 0.36
	var eaten := part if cone else 0.0
	# In head space, straight in front of the snout and a little lower, so it never goes into a cheek.
	var top := (0.37 if two else 0.13) * size if cone else 0.31 * size
	var gap := (0.115 if cone else 0.075) + 0.03 * (1.0 - lick)
	var spot := mouth + Vector3(0.0, -top - 0.02, -gap - (0.0 if cone else 0.25 * size))
	var turn := Basis(Vector3.RIGHT, 0.10 if cone else -0.42 * lick)
	var at := c.head.global_transform * Transform3D(turn.scaled(Vector3.ONE * size), spot)
	var low := c._body.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(0.30, 0.62, -(c.fig.round + 0.20)))
	node.global_transform = low.interpolate_with(at, up)
	if cone:
		node.scale *= Vector3(1.0, 1.0 - 0.42 * eaten, 1.0)
	c.head.rotation.x = (-0.05 - 0.09 * lick) * up if cone else 0.16 * lick * up
	c.talking = 0.35 * lick if cone else 0.0
	var grip := node.global_transform * (Vector3(0.05, -0.30, 0.10) if cone else Vector3(0.21, -0.10, 0.10))
	ClosePose.arm_to(c, 1, grip, 1.0)


func _enjoy(spot: int) -> void:
	var row: Dictionary = _given[spot]
	var c := _taker(spot)
	var t := Clock.now - float(row.at)
	if c == null or not is_instance_valid(row.node) or t > HELD_FOR or t < -1.0:
		if is_instance_valid(row.node):
			row.node.queue_free()
		if c != null:
			c.head.rotation.x = 0.0
		_given.erase(spot)
		return
	row.node.visible = c.is_visible_in_tree()
	if row.node.visible:
		_lick(c, row.node, row.item, t, spot)


# ------------------------------------------------------------------ the counter

func _row(p: Base.Piece) -> Dictionary:
	var row: Dictionary = _made.get(p.id, {})
	if row.is_empty() or row.node != p.node:
		row = {"node": p.node, "state": "", "root": Node3D.new(), "plunger": null, "mill": null}
		p.node.add_child(row.root)
		row.plunger = _drawn(p.node, ScoopLooks.plunger())
		row.plunger.position = ScoopLooks.PRESS
		_made[p.id] = row
	return row


func _dress_bar(p: Base.Piece) -> void:
	var row := _row(p)
	var pr := ScoopData.press(p)
	var tubs := ScoopData.tubs(p)
	var winter := Scoop.cold_out()
	var state := "%s %d %d %s %d %s %d %s" % [pr.fruit, pr.whole, pr.glasses, tubs[0].id, tubs[0].n, tubs[1].id, tubs[1].n, winter]
	if row.state == state:
		if is_instance_valid(row.mill):
			row.mill.rotation.z = fposmod(row.mill.rotation.z, TAU)
		return
	var was: String = row.state
	row.state = state
	for n: Node in row.root.get_children():
		row.root.remove_child(n)
		n.queue_free()
	var at: Vector3 = ScoopLooks.PRESS
	if int(pr.glasses) > 0:
		var full := float(pr.glasses) / ScoopData.JAR
		var m := _drawn(row.root, ScoopLooks.juice(pr.fruit, full), null, false)
		m.position = Vector3(at.x, ScoopLooks.JAR_LOW, at.z)
		if was and int(row.get("glasses", 0)) != int(pr.glasses):
			m.scale.y = clampf(float(row.get("glasses", 0)) / float(pr.glasses), 0.05, 4.0)
			m.create_tween().tween_property(m, "scale:y", 1.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	row["glasses"] = int(pr.glasses)
	for i in int(pr.whole):
		var m := _drawn(row.root, KitchenLooks.ingredient_mesh(pr.fruit) if Cookbook.fresh(pr.fruit) else Items.mesh_of(pr.fruit))
		CafeView._fit_mesh(m, 0.165)
		var spot: Vector3 = [Vector3(-0.055, 0.075, 0.045), Vector3(0.065, 0.080, 0.010), Vector3(-0.010, 0.095, -0.070)][i]
		m.position += Vector3(at.x, ScoopLooks.CUP, at.z) + spot
		if was and i == int(pr.whole) - 1 and int(pr.whole) > int(row.get("whole", 0)):
			_drop_in(m)
	row["whole"] = int(pr.whole)
	for i in ScoopData.TUBS:
		if int(tubs[i].n) <= 0:
			continue
		var m := _drawn(row.root, ScoopLooks.heap(tubs[i].id, tubs[i].n))
		m.position = ScoopLooks.TUB_AT[i] + Vector3.UP * 0.012
		if was and int(tubs[i].n) != int(row.get("tub%d" % i, 0)):
			m.scale = Vector3(1.06, 0.55, 1.06)
			m.create_tween().tween_property(m, "scale", Vector3.ONE, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	for i in ScoopData.TUBS:
		if was and int(tubs[i].n) != int(row.get("tub%d" % i, 0)):
			Sfx.play_at("scoop_scoop" if int(tubs[i].n) < int(row.get("tub%d" % i, 0)) else "scoop_churn", p.pos + Vector3.UP, -8.0, randf_range(0.95, 1.08), 16.0)
		row["tub%d" % i] = int(tubs[i].n)
	row.mill = null
	if winter:
		_drawn(row.root, ScoopLooks.warmer()).position = ScoopLooks.PLATE
	else:
		_drawn(row.root, ScoopLooks.windmill_foot()).position = ScoopLooks.PLATE
		var mill := _drawn(row.root, ScoopLooks.windmill(), Scenery.moving(Scenery.Motion.ROTOR))
		mill.position = ScoopLooks.PLATE + Vector3(0, 0.375, 0.02)
		scoop.world.base._wind_mesh(p, mill)
		row.mill = mill
	if was and String(was).get_slice(" ", 2).to_int() > int(pr.glasses):
		Sfx.play_at("pour", p.pos + Vector3.UP, -12.0, 1.5, 14.0)


func _drop_in(m: MeshInstance3D) -> void:
	var to := m.position
	m.position = to + Vector3.UP * 0.32
	var tw := m.create_tween()
	tw.tween_property(m, "position", to, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	Sfx.play_at("plop", m.global_position, -14.0, 1.5, 12.0)


func _pull(id: int) -> void:
	var t := (Clock.now - float(_pulled[id])) / PULL
	var row: Dictionary = _made.get(id, {})
	if row.is_empty() or not is_instance_valid(row.plunger) or t > 1.0 or t < 0.0:
		_pulled.erase(id)
		if not row.is_empty() and is_instance_valid(row.plunger):
			row.plunger.position = ScoopLooks.PRESS
			row.plunger.rotation.y = 0.0
		return
	var down := sin(PI * pow(t, 0.75))
	row.plunger.position = ScoopLooks.PRESS - Vector3.UP * ScoopLooks.PLUNGE * down
	row.plunger.rotation.y = down * 2.6


func point(id: int, part: int) -> void:
	if _pointed.is_empty() or _pointed[0] != id or _pointed[1] != part:
		_unpoint()
		var row: Dictionary = _made.get(id, {})
		if row.is_empty() or Controls.clean:
			return
		var mark := _drawn(row.node, ScoopLooks.mark([0.228, 0.262, 0.262, 0.175][part]), null, false)
		mark.position = [ScoopLooks.PRESS, ScoopLooks.TUB_AT[0], ScoopLooks.TUB_AT[1], ScoopLooks.PLATE][part] + Vector3.UP * 0.012
		_pointed = [id, part, 0, mark]
	_pointed[2] = Time.get_ticks_msec() + 130


func _unpoint() -> void:
	if _pointed.size() > 3 and is_instance_valid(_pointed[3]):
		_pointed[3].queue_free()
	_pointed = []
