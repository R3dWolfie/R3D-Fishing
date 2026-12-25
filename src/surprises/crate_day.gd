class_name CrateDay
extends Surprise
## A crate stands on the pier and ticks. It's full of tin penguins, and when it opens they march out,
## down the pier and into the sea. Pick them up and carry them back, up to four at a time. Left alone
## it goes off by itself at noon, and in the evening they swim off in a line, the wrong way.
##
##   state.z       where on the pier it stands
##   state.open    the world time when the lid went up, 0 while it still ticks
##   state.pen     one row each: [0, where from, when it set off] walking or in the water,
##                 [1, whose arms], [2] back in the crate

const PLACES := [-33.5, -37.5, -41.5, -45.5, -49.5, -53.5]
const NOON := 0.34
const AWAY := 0.60
const PACE := 0.62
const FIRST := 1.3                 # seconds after the lid
const GAP := 1.15
const END_Z := Scenery.PIER_END - 0.25
const POND := Vector2(0.0, -67.0)
const ARMS := 4
const KEEP := "odd_penguin"
const SPOKEN := ["WAITS", "OUT", "SOME", "DONE", "GONE"]

const WAITS := ["It's for a Mister Post. It's been ticking since Tuesday.", "It says this way up. It's been both ways up.", "Is it yours? Say yes. It's heavy.", "I had my ear on it. Something coughed."]
const OUT := ["They're tin. Can tin swim?", "Can you get the one in front? The rest go after it.", "It says one clock on the list. That one's got a beak."]
const SOME := ["There's room for more in there. They like to lie sideways.", "That one bit me. It's got a tin beak."]
const DONE := ["That's all of them, and one more. The list was wrong.", "Take one. He only ordered a clock."]
const GONE := ["They've gone south. South's over there, isn't it?", "I'll write that it rained."]

var _crate: Node3D
var _lid: MeshInstance3D
var _bodies: MultiMeshInstance3D
var _keys: MultiMeshInstance3D
var _solid: StaticBody3D
var _wet := {}
var _tock := 0


static func fits(in_world: World, _on: int) -> bool:
	return _place(in_world) < 0.0 and Surprise.open_sea(in_world, Vector3(0, 0, -65.5), 1.6)


## Where on the pier there's room for it, and bare boards from there to the end, or 0.
static func _place(in_world: World) -> float:
	for z: float in PLACES:
		if in_world.bay.free_spot(Vector3(-0.75, Scenery.DECK + 0.4, z), 0.8) and clear(in_world, Vector3(-0.75, Scenery.DECK + 0.62, z), 0.5):
			var way := lane(in_world, [0.2, 0.42, 0.64], z + 0.5, END_Z, 0.1)
			if way.size() > (z - END_Z) * 2.0 and absf(way[0].y - Scenery.DECK) < 0.1:
				return z
	return 0.0


func first() -> Dictionary:
	return {"z": minf(_place(world), PLACES[0]), "open": 0.0, "pen": []}


func until() -> float:
	return 0.78


func box() -> Vector3:
	return Vector3(-0.78, Scenery.DECK, state.z)


func many() -> int:
	return state.pen.size()


func inside() -> int:
	return state.pen.filter(func(one: Array) -> bool: return one[0] == 2).size()


func in_arms(peer: int) -> int:
	return state.pen.filter(func(one: Array) -> bool: return one[0] == 1 and one[1] == peer).size()


## One may take one: when all are back, or in the evening when some have been saved.
func one_over() -> bool:
	return many() > 0 and (inside() == many() or Clock.part() > AWAY and inside() > 0)


# ------------------------------------------------------------------ the host

func tick(_delta: float) -> void:
	if not state.has("folk") and Clock.part() < 0.6:
		stand("by", somebody(["pip", "juno", "birdie"]), box() + Vector3(1.25, 0, 0.75), Vector3(-1, 0, -0.5))
	if Clock.part() > 0.66:
		go_home("by")
	tidy_folk()
	if state.open == 0.0 and Clock.part() > NOON:
		_open()
	# Whoever goes to bed or away lets go of them.
	var pen: Array = state.pen
	var changed_ := false
	for i in pen.size():
		if pen[i][0] == 1:
			var p: Player = world.players.get(pen[i][1])
			if p == null or p.asleep or p.frozen:
				var at_ := world.isles.player_pos(p) if p != null else box() + Vector3(1.0, 0, -1.0)
				pen[i] = [0, Vector3(clampf(at_.x, -1.2, 1.2), Scenery.DECK, clampf(at_.z, END_Z, state.z)), Clock.now]
				changed_ = true
	if changed_:
		all.share({"pen": pen})


func _open() -> void:
	var pen: Array = []
	for i in mini(12 + 3 * (crowd() - 1), 30):
		pen.append([0, box() + Vector3(0, 0.55, 0), Clock.now + FIRST + i * GAP])
	all.share({"open": Clock.now, "pen": pen})
	all.happen("open")


func words(_slot: String, turn: int, _peer: int) -> String:
	var lines := WAITS
	if one_over():
		lines = DONE
	elif Clock.part() > AWAY:
		lines = GONE
	elif inside() > 0:
		lines = SOME
	elif state.open > 0.0:
		lines = OUT
	return lines[turn % lines.size()]


func asked(peer: int, p: Player, what: String, arg: Variant) -> void:
	match what:
		"talk": answer(peer, p, arg)
		"listen":
			if state.open == 0.0 and close(p, box()):
				all.happen("cough")
		"open":
			if state.open == 0.0 and close(p, box()):
				_open()
		"take":
			if arg is int and arg >= 0 and arg < many() and state.pen[arg][0] == 0 and out_there(arg) and in_arms(peer) < ARMS and close(p, where(arg)[0], REACH + 2.2):
				state.pen[arg] = [1, peer]
				all.share({"pen": state.pen})
				all.happen("took", arg)
		"back":
			if in_arms(peer) > 0 and close(p, box()):
				for i in many():
					if state.pen[i][0] == 1 and state.pen[i][1] == peer:
						state.pen[i] = [2]
				all.share({"pen": state.pen})
				all.happen("back")
				if inside() == many():
					say("by", DONE[0])
		"keep":
			if one_over() and close(p, box()) and not all.own(peer).get("tin", false):
				all.set_own(peer, "tin", true)
				all.give(peer, {KEEP: 1}, "A tin penguin. The list said one less")


# ------------------------------------------------------------------ where they are

func out_there(i: int) -> bool:
	return state.pen[i][0] == 0 and Clock.now > float(state.pen[i][2]) + 0.6 and Clock.part() < 0.70


## [place, which way it goes, how: "hop", "walk", "fall", "swim"]
func where(i: int) -> Array:
	var from: Vector3 = state.pen[i][1]
	var t := Clock.now - float(state.pen[i][2])
	var lane := 0.42 + 0.22 * sin(i * 1.9)
	var foot := Vector3(lane, Scenery.DECK, from.z - 0.7)
	if from.y > Scenery.DECK + 0.2:
		if t < 0.75:
			var k := clampf(t / 0.75, 0.0, 1.0)
			return [from.lerp(foot, k) + Vector3.UP * 0.55 * sin(PI * k), foot - from, "hop"]
		t -= 0.75
	else:
		foot = from
	var straight := clampf(t * PACE, 0.0, maxf(0.0, foot.z - END_Z))
	var x := lerpf(foot.x, lane, clampf(straight * 0.6, 0.0, 1.0))
	if straight < foot.z - END_Z - 0.001:
		return [Vector3(x, Scenery.DECK, foot.z - straight), Vector3(0.10 * sin(t * 0.7 + i), 0, -1), "walk"]
	t -= (foot.z - END_Z) / PACE
	var edge := Vector3(x, Scenery.DECK, END_Z)
	var splash := edge + Vector3(0, -1.35, -0.9)
	if t < 0.62:
		var k := t / 0.62
		return [Vector3(edge.x, lerpf(edge.y, splash.y, k * k) + 0.35 * sin(PI * k), lerpf(edge.z, splash.z, k)), Vector3(0, 0, -1), "fall"]
	t -= 0.62
	# Round and round, and in the evening off in a line.
	var a := i * TAU / maxf(many(), 1.0) + t * 0.22
	var r := 2.6 + 0.35 * sin(i * 2.7)
	var spot := Vector3(POND.x + cos(a) * r, 0, POND.y + sin(a) * r)
	var way := Vector3(-sin(a), 0, cos(a))
	spot = Vector3(splash.x, 0, splash.z).lerp(spot, smoothstep(0.0, 4.0, t))
	var gone := Clock.now - at(AWAY) - i * 1.6
	if gone > 0.0:
		way = Vector3(0.25, 0, -1).normalized()
		spot = spot.lerp(Vector3(POND.x, 0, POND.y - 3.0), smoothstep(0.0, 5.0, gone)) + way * maxf(0.0, gone - 2.0) * 0.9
	return [Vector3(spot.x, Ocean.height(spot.x, spot.z) - 0.17, spot.z), way, "swim"]


# ------------------------------------------------------------------ paws

func hands(h: Hands, _delta: float) -> bool:
	if _crate == null:
		return false
	var p := h.player
	var mine := in_arms(p.id)
	if state.open > 0.0 and mine < ARMS and Clock.part() < 0.70:
		var eye := p.eye()
		var look := -p.look_basis().z
		var best := 0.965
		var found := -1
		for i in many():
			if not out_there(i):
				continue
			var to: Vector3 = (where(i)[0] as Vector3) + Vector3.UP * 0.22 - eye
			if to.length() < REACH + 0.6 and look.dot(to.normalized()) > best:
				best = look.dot(to.normalized())
				found = i
		if found >= 0:
			h.keys = ""
			h.prompt = "E  Pick it up" + ("\nYou've got %d, there's room for %d" % [mine, ARMS] if mine > 0 else "")
			if Controls.tapped("interact"):
				p.swing()
				all.ask("take", found)
			return true
	var words_ := ""
	var what := ""
	if state.open == 0.0:
		words_ = "E  Open it\nIt ticks"
		what = "open"
	elif mine > 0:
		words_ = "E  Put %s back in\n%d of %d are in" % ["it" if mine == 1 else "all %d" % mine, inside(), many()]
		what = "back"
	elif one_over() and not all.mine.get("tin", false):
		words_ = "E  Take one for yourself\nThe list says there's one too many"
		what = "keep"
	elif many() > 0:
		words_ = "%d of %d are in" % [inside(), many()]
	if offer(h, box() + Vector3(0, 0.55, 0), words_, REACH, 0.88):
		if what and Controls.tapped("interact"):
			if what == "keep" and not Save.room_for({KEEP: 1}):
				h._say("Your pack is full")
			else:
				p.swing()
				all.ask(what)
		return true
	return talk(h)


# ------------------------------------------------------------------ what it looks like

func changed(keys: Array) -> void:
	super.changed(keys)
	if "z" in keys and _solid == null:
		_make()
	if _bodies != null and "pen" in keys and _bodies.multimesh.instance_count != many():
		_bodies.multimesh.instance_count = many()
		_keys.multimesh.instance_count = many()


func _make() -> void:
	_solid = StaticBody3D.new()
	_solid.collision_layer = 1
	var shape := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = Vector3(1.12, 0.72, 0.92)
	shape.shape = block
	shape.position = Vector3(0, 0.36, 0)
	_solid.add_child(shape)
	add_child(_solid)
	_solid.position = box()
	_solid.rotation.y = 0.12
	if Net.dedicated:
		return
	_crate = Node3D.new()
	_solid.add_child(_crate)
	mesh(_crate, CrateLooks.crate(), Vector3.ZERO, 120.0)
	_lid = mesh(_crate, CrateLooks.lid(), Vector3(0, 0.695, -0.48), 120.0)
	_lid.rotation.y = PI                       # it opens away from the beach
	var words_ := Label3D.new()
	words_.text = "THIS WAY UP"
	words_.font = UiKit.FONT
	words_.font_size = 52
	words_.pixel_size = 0.0022
	words_.outline_size = 0
	words_.modulate = OddLooks.RED
	words_.visibility_range_end = 26.0
	words_.position = Vector3(0.12, 0.37, 0.475)
	words_.rotation.z = PI
	_crate.add_child(words_)
	for pair: Array in [["_bodies", CrateLooks.penguin()], ["_keys", CrateLooks.key()]]:
		var node := MultiMeshInstance3D.new()
		var some := MultiMesh.new()
		some.transform_format = MultiMesh.TRANSFORM_3D
		some.mesh = pair[1]
		node.multimesh = some
		node.material_override = Critter.felt()
		node.custom_aabb = AABB(Vector3(-60, -3, -190), Vector3(120, 12, 170))
		add_child(node)
		set(pair[0], node)


func happened(what: String, arg: Variant) -> void:
	if _crate == null:
		return
	var here := box() + Vector3.UP * 0.6
	match what:
		"open":
			look_there(here, 4.0)
			Surprises.sound("deed_crack", here, -6.0, 0.8, 40.0)
			Surprises.sound("wind_key", here, -8.0, 1.0, 30.0)
		"took":
			Surprises.sound("squeak", (where(arg)[0] if arg is int and arg < many() and state.pen[arg][0] == 0 else here), -10.0, 1.6, 20.0)
		"back":
			Surprises.sound("clink", here, -8.0, 0.8, 24.0)


func draw(_delta: float) -> void:
	if _crate == null:
		return
	var up := Clock.now - float(state.open)
	var beat := fposmod(Clock.now, 1.0)
	if state.open == 0.0:
		# A small jump with every tick, a bigger one every ninth.
		var big := 1.0 if int(Clock.now) % 9 else 3.0
		var jump := maxf(0.0, sin(beat * PI * 3.0)) * float(beat < 0.33) * 0.012 * big
		_crate.position.y = jump
		_crate.rotation.z = jump * (1.6 if int(Clock.now) % 2 else -1.6)
		_lid.rotation.x = -jump * 3.0
		if int(Clock.now) != _tock:
			_tock = int(Clock.now)
			Surprises.sound("tick", box() + Vector3.UP * 0.5, -13.0 + (4.0 if big > 1.0 else 0.0), 0.8, 18.0)
	else:
		_crate.position.y = 0.0
		_crate.rotation.z = 0.0
		var flies := clampf(up / 0.35, 0.0, 1.0)
		_lid.rotation.x = lerpf(0.0, 2.05, flies) + 0.22 * sin(up * 12.0) * exp(-up * 3.0)
	for i in many():
		var to := _pose(i)
		_bodies.multimesh.set_instance_transform(i, to)
		_keys.multimesh.set_instance_transform(i, to * Transform3D(Basis(Vector3.BACK, Clock.now * (4.0 if state.pen[i][0] == 0 else 1.0) + i), CrateLooks.KEY))


func _pose(i: int) -> Transform3D:
	var one: Array = state.pen[i]
	if one[0] == 2:
		# Packed like spoons.
		var n: int = state.pen.slice(0, i).filter(func(other: Array) -> bool: return other[0] == 2).size()
		var turn := Basis(Vector3.UP, 0.12)
		return Transform3D(turn * Basis(Vector3.UP, n * 1.1) * Basis(Vector3.RIGHT, 0.10 * sin(n * 2.0)), box() + turn * Vector3(-0.36 + 0.24 * (n % 4), 0.09 + 0.17 * (n / 12), -0.26 + 0.26 * ((n / 4) % 3)))
	if one[0] == 1:
		return _carried(i, one[1])
	var t := Clock.now - float(one[2])
	if t < 0.0:
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), box())
	var spot := where(i)
	var way: Vector3 = spot[1]
	var turn := Basis(Vector3.UP, atan2(-way.x, -way.z))
	match String(spot[2]):
		"walk":
			_wet.erase(i)
			var waddle := sin(Clock.now * 8.5 + i)
			return Transform3D(turn * Basis(Vector3.BACK, waddle * 0.20) * Basis(Vector3.UP, waddle * 0.14), (spot[0] as Vector3) + Vector3.UP * absf(waddle) * 0.018)
		"hop": return Transform3D(turn, spot[0])
		"fall": return Transform3D(turn * Basis(Vector3.RIGHT, -0.9 * clampf((Scenery.DECK - (spot[0] as Vector3).y) + 0.2, 0.0, 1.0)), spot[0])
	if not _wet.has(i):
		_wet[i] = true
		if t < 90.0:
			WaterLooks.splash(self, spot[0] + Vector3.UP * 0.1, 0.35)
			Surprises.sound("plop", spot[0], -9.0, 1.2, 34.0)
	return Transform3D(turn * Basis(Vector3.BACK, sin(Clock.now * 5.0 + i) * 0.12) * Basis(Vector3.RIGHT, -0.12), spot[0])


## In somebody's arms: two, and two on top of them, still walking.
func _carried(i: int, peer: int) -> Transform3D:
	var p: Player = world.players.get(peer)
	if p == null:
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), box())
	var n: int = state.pen.slice(0, i).filter(func(other: Array) -> bool: return other[0] == 1 and other[1] == peer).size()
	var wriggle := Basis(Vector3.BACK, sin(Clock.now * 9.0 + i) * 0.16)
	if p.local and get_viewport().get_camera_3d() == p.camera:
		var side := -0.30 if n % 2 == 0 else 0.30
		return p.camera.global_transform * Transform3D(Basis(Vector3.UP, PI + side * 0.8) * wriggle * Basis.from_scale(Vector3.ONE * 0.72), Vector3(side, -0.50 + 0.17 * (n / 2), -0.74 - 0.05 * (n / 2)))
	var body_ := Sweet.body_of(p)
	var on := bearer(body_).global_transform.orthonormalized() if body_ != null else Transform3D(Basis(Vector3.UP, p.yaw), world.isles.player_pos(p))
	return on * Transform3D(wriggle * Basis.from_scale(Vector3.ONE * 0.8), Vector3(-0.14 + 0.28 * (n % 2), 0.52 + 0.30 * (n / 2), -0.52))
