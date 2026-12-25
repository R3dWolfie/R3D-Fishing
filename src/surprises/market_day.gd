class_name MarketDay
extends Surprise
## Five boats tie up round a float at the end of the pier, like a flower. No money: everybody has one
## odd thing and wants another. The first of them only wants something ordinary, the next wants what
## the first one had, and so on. Stop when you like what you've got, or go on to the piano.
## In the afternoon they swap with each other, and in the evening nobody rows home in their own boat.
##
##   state.spot    the middle of it, state.plank: it reaches the pier
##   state.who     the five, from slot to slot. Barnaby has the one straight out and tows the float
##   state.wants   thing -> [what it costs, how many]
##   state.swaps   [how often they've swapped with each other, when that was last]

const THINGS := ["odd_jumper", "odd_fog", "odd_metre", "odd_clock", "odd_piano"]
const WHOSE := ["tufty", "skerry", "pudge", "mossel", "barnaby"]
const FIRST := [["fibre", 4], ["wood", 3], ["stone", 4], ["sand", 3]]
const SPOTS := [Vector3(0, 0, -65.9), Vector3(0, 0, -74.0), Vector3(15.0, 0, -63.0), Vector3(-16.0, 0, -66.0), Vector3(0, 0, -86.0)]
const SLOTS := [PI / 3.0, PI * 2.0 / 3.0, PI, PI * 4.0 / 3.0, PI * 5.0 / 3.0]
const OUT := MarketLooks.FLOAT_R + MarketLooks.LONG + 0.12
const COMES := Vector2(0.003, 0.040)   # parts of the day
const SWAPS := 0.42                    # from here on they swap with each other
const EACH := 0.034
const HOPS := 0.598                    # and then they all change boats
const LEAVES := 0.608
const FAR := 46.0
const SPOKEN := ["TALK", "TOOK", "AFTER", "HOME"]

const TALK := {
	"tufty": ["It's got three sleeves. I've got two arms.", "No money, please. It gets wet."],
	"skerry": ["It's fog. I caught it in May.", "Don't open it indoors."],
	"pudge": ["It's Tuck's metre. It's 94 centimetres.", "I held the ladder. He measured the ladder."],
	"mossel": ["Is it night?", "Put it there. Don't wake me."],
	"barnaby": ["It's a small one. I lifted it by myself.", "It has ten keys. The rest are at home."],
}
const TOOK := ["Good. What is it?", "I've wanted one of those since Tuesday.", "Is it meant to do that?", "That'll go with my curtains."]
const AFTER := ["I had that one this morning.", "I'll swap you. No, the other one.", "That's a good one. Where did I get it?"]
const HOME := "This isn't my boat."

var _float: AnimatableBody3D
var _raft: Node3D
var _plank: Node3D
var _boats: Array[AnimatableBody3D] = []
var _people: Array[Critter] = []
var _oars: Array = []
var _goods: Array[MeshInstance3D] = []
var _wires: Array[MeshInstance3D] = []


static func fits(in_world: World, on: int) -> bool:
	# Nobody rows to a pier with nothing on it.
	return on > 0 and (in_world.bay.step >= 2 or in_world.base.pieces.size() >= 25) and _spot(in_world) >= 0


static func _spot(in_world: World) -> int:
	for i in SPOTS.size():
		if Surprise.open_sea(in_world, SPOTS[i], 5.2 if i > 0 else 4.0, 2.0) and (i > 0 or in_world.bay.free_spot(Vector3(0, Scenery.DECK + 0.4, -60.2), 0.7)):
			return i
	return -1


func first() -> Dictionary:
	var n := maxi(_spot(world), 0)
	var order := [0, 1, 2, 3]
	for i in range(3, 0, -1):
		var j := int(Weather._roll(day, 1301 + i) * (i + 1))
		var was: int = order[i]
		order[i] = order[j]
		order[j] = was
	order.append(4)
	var wants := {THINGS[order[0]]: FIRST[int(Weather._roll(day, 1311) * FIRST.size())]}
	for i in range(1, 5):
		wants[THINGS[order[i]]] = [THINGS[order[i - 1]], 1]
	# Barnaby in the middle, the others as they come.
	return {"spot": SPOTS[n], "plank": n == 0, "who": [WHOSE[order[0]], WHOSE[order[1]], "barnaby", WHOSE[order[2]], WHOSE[order[3]]], "wants": wants, "swaps": [0, 0.0], "busy": WHOSE}


func until() -> float:
	return 0.70


## Which thing stands on whose boat after so many swaps.
func goods(n := int(state.swaps[0])) -> Array:
	var out: Array = state.who.map(func(who: String) -> String: return THINGS[WHOSE.find(who)])
	for i in n:
		var a := i % 5
		var was: String = out[a]
		out[a] = out[(a + 1) % 5]
		out[(a + 1) % 5] = was
	return out


func there() -> bool:
	return Clock.part() > COMES.y and Clock.part() < HOPS


# ------------------------------------------------------------------ where everything is

func middle() -> Vector3:
	var comes := 1.0 - smoothstep(COMES.x, COMES.y, Clock.part())
	var goes := maxf(0.0, Clock.now - at(LEAVES) - 4.0)
	var spot: Vector3 = state.spot
	return Vector3(spot.x, 0, spot.z - FAR * comes - 1.1 * goes)


func boat_pose(i: int) -> Transform3D:
	var out := Vector3(sin(SLOTS[i]), 0, cos(SLOTS[i]))
	var turn := Basis.looking_at(-out, Vector3.UP)
	var far := OUT
	var from := middle() if i == 2 else state.spot as Vector3
	if i != 2:
		far += FAR * 0.9 * (1.0 - smoothstep(COMES.x + 0.002 * i, COMES.y, Clock.part()))
	var goes := Clock.now - at(LEAVES) - 0.5 * i
	if goes > 0.0:
		# Back a little, round, and off.
		turn = turn * Basis(Vector3.UP, PI * smoothstep(0.0, 3.5, goes))
		if i != 2:
			far += 0.8 * smoothstep(0.0, 3.0, goes) + 1.5 * maxf(0.0, goes - 3.0)
	var at_ := from + out * far
	at_.y = Ocean.height(at_.x, at_.z) * 0.8
	return Transform3D(turn * Basis(Vector3.BACK, 0.035 * sin(Clock.now * 1.7 + i * 1.3)) * Basis(Vector3.RIGHT, 0.025 * sin(Clock.now * 1.3 + i)), at_)


func _physics_process(_delta: float) -> void:
	if _float == null:
		return
	var at_ := middle()
	at_.y = Ocean.height(at_.x, at_.z) * 0.7
	_float.global_transform = Transform3D(Basis.IDENTITY, at_)
	for i in 5:
		_boats[i].global_transform = boat_pose(i)
	var down := smoothstep(COMES.y, COMES.y + 0.004, Clock.part()) * (1.0 - smoothstep(HOPS, LEAVES, Clock.part()))
	# Its far end rests on the last board, whatever the waves do to this one.
	var up := Scenery.DECK + 0.045 - _plank.global_position.y
	_plank.rotation.x = lerpf(-1.35, -atan2(up, maxf(_plank.global_position.z * -1.0 + Scenery.PIER_END, 1.0)), down)


# ------------------------------------------------------------------ the host

func tick(_delta: float) -> void:
	var n := clampi(floori((Clock.part() - SWAPS) / EACH) + 1, 0, 5)
	if n > int(state.swaps[0]):
		all.share({"swaps": [n, Clock.now]})
		all.happen("swap", n)
	if Clock.part() > LEAVES + 0.012 and not state.get("off", false):
		state["off"] = true
		say("who%d" % (day % 5), HOME)


func asked(_peer: int, p: Player, what: String, arg: Variant) -> void:
	if what == "talk" and arg is int and arg >= 0 and arg < 5 and there() and close(p, boat_pose(arg).origin, REACH + 3.0):
		var slot := "who%d" % arg
		var turn := int(_turns.get(slot, 0))
		_turns[slot] = turn + 1
		var lines: Array = AFTER if int(state.swaps[0]) > arg and turn % 2 == 0 else TALK[state.who[arg]]
		say(slot, lines[turn % lines.size()])


func paid(peer: int, p: Player, item: String, count: int, what: String, arg: Variant) -> bool:
	if what != "swap" or arg is not String or not there() or not THINGS.has(arg):
		return false
	var i := goods().find(arg)
	var price: Array = state.wants[arg]
	var had: Array = all.own(peer).get("got", [])
	if i < 0 or item != price[0] or count != int(price[1]) or arg in had or not close(p, boat_pose(i).origin, REACH + 3.0):
		return false
	had = had.duplicate()
	had.append(arg)
	all.set_own(peer, "got", had)
	all.give(peer, {arg: 1})
	all.happen("sold", i)
	say("who%d" % i, TOOK[posmod(day + i + had.size(), TOOK.size())])
	return true


# ------------------------------------------------------------------ paws

static func _some(item: String, count: int) -> String:
	var name_ := Items.name_of(item)
	return "%d %s" % [count, name_.to_lower()] if count > 1 else name_.left(1).to_lower() + name_.substr(1)


func hands(h: Hands, _delta: float) -> bool:
	if _people.is_empty() or not there() or h.player.global_position.distance_squared_to(state.spot) > 12.0 ** 2:
		return false
	var now_ := goods()
	for i in 5:
		var thing: String = now_[i]
		var price: Array = state.wants[thing]
		var had: bool = thing in all.mine.get("got", [])
		var can: bool = not had and Save.count(price[0]) >= int(price[1])
		var who: String = CafePeople.name_of(state.who[i])
		var line := "E  Swap %s for the %s" % [_some(price[0], price[1]), _some(thing, 1)] if can else ("E  Talk to %s\nYou've got %s" % [who, _some(thing, 1)] if had else "E  Talk to %s\nThe %s for %s" % [who, _some(thing, 1), _some(price[0], price[1])])
		var boat := _boats[i].global_transform
		if offer(h, boat * (MarketLooks.SHELF + Vector3(0, 0.15, 0)), line, REACH, 0.93) or offer(h, _people[i].head.global_position + Vector3.UP * 0.1, line, REACH + 0.6, 0.94):
			if Controls.tapped("interact"):
				h.player.swing()
				if can:
					all.pay(price[0], int(price[1]), "swap", thing)
				else:
					all.ask("talk", i)
			return true
	return false


# ------------------------------------------------------------------ what it looks like

func changed(keys: Array) -> void:
	super.changed(keys)
	if "spot" in keys and _float == null:
		_make()


func _body(shape: Shape3D, at_: Vector3) -> AnimatableBody3D:
	var one := AnimatableBody3D.new()
	one.sync_to_physics = false
	one.collision_layer = 1
	_block(one, shape, at_)
	add_child(one)
	return one


func _block(on: Node3D, shape: Shape3D, at_: Vector3) -> void:
	var one := CollisionShape3D.new()
	one.shape = shape
	one.position = at_
	on.add_child(one)


func _make() -> void:
	var disc := CylinderShape3D.new()
	disc.radius = MarketLooks.FLOAT_R
	disc.height = 0.5
	_float = _body(disc, Vector3(0, MarketLooks.FLOAT_Y - 0.25, 0))
	_plank = Node3D.new()
	_plank.position = Vector3(0, MarketLooks.FLOAT_Y + 0.03, MarketLooks.FLOAT_R - 0.05)
	_float.add_child(_plank)
	if state.plank:
		# It's its own body: it lies on the pier while the float goes up and down.
		var board := AnimatableBody3D.new()
		board.sync_to_physics = false
		board.collision_layer = 1
		var box := BoxShape3D.new()
		box.size = Vector3(0.82, 0.08, 3.2)
		_block(board, box, Vector3(0, 0, 1.55))
		_plank.add_child(board)
	for i in 5:
		var box := BoxShape3D.new()
		box.size = Vector3(1.35, 0.60, 2.75)
		_boats.append(_body(box, Vector3(0, 0.12, 0)))
	_physics_process(0.0)
	if Net.dedicated:
		return
	_raft = Node3D.new()
	_float.add_child(_raft)
	mesh(_raft, MarketLooks.float_(), Vector3.ZERO, 220.0)
	if state.plank:
		mesh(_plank, MarketLooks.plank(), Vector3.ZERO, 120.0)
	for i in 5:
		var hull := mesh(_boats[i], MarketLooks.boat(WHOSE.find(state.who[i])), Vector3.ZERO, 220.0)
		Scenery.keep_dry(hull, MarketLooks.rim())
		var one := body("who%d" % i, CafePeople.look(state.who[i]), self)
		_people.append(one)
		var pair: Array = []
		for side: float in [-1.0, 1.0]:
			var oar := NeighbourLooks.prop("oar")
			_boats[i].add_child(oar)
			pair.append(oar)
		_oars.append(pair)
	for thing: String in THINGS:
		var one := mesh(self, OddThings.shape(thing), Vector3.ZERO, 60.0)
		one.scale = Vector3.ONE * 1.15
		_goods.append(one)
	# Bulbs from the pole to every boat, once they lie still.
	var rows: Array = []
	for i in 5:
		var out := Vector3(sin(SLOTS[i]), 0, cos(SLOTS[i]))
		rows.append([Vector3(0, MarketLooks.POLE, 0), out * (OUT - 0.05) + Vector3(0, 1.82, 0), 0.16])
	for part: ArrayMesh in BayLooks.strings(rows):
		var glow := _wires.size() == 1
		var mat: Material = Scenery.material()
		if glow:
			mat = ShaderMaterial.new()
			(mat as ShaderMaterial).shader = preload("res://shaders/gift_lights.gdshader")
		_wires.append(mesh(_raft, part, Vector3.ZERO, 120.0, mat))


func happened(what: String, arg: Variant) -> void:
	if _people.is_empty() or arg is not int:
		return
	var i := clampi(arg, 0, 5) % 5
	Surprises.sound("wrap" if what == "swap" else "coin", _boats[i].global_position + Vector3.UP, -10.0, 1.1, 26.0)


func draw(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if _people.is_empty() or cam == null or cam.global_position.distance_squared_to(state.spot) > 160.0 ** 2:
		return
	var hop := Clock.now - at(HOPS)
	var calm := there()
	for part in _wires:
		part.visible = calm
	for i in 5:
		_sit(i, hop, delta)
		var rows: bool = Clock.part() < COMES.y - 0.002 or Clock.part() > LEAVES
		for k in 2:
			var oar: MeshInstance3D = _oars[i][k]
			var side := k * 2.0 - 1.0
			var beat := Clock.now * 3.0 + i
			oar.position = Vector3(0.74 * side, 0.52, 0.10) if rows else Vector3(0.50 * side, 0.12, -0.60)
			oar.rotation = Vector3(0.22 + cos(beat) * 0.24, side * (1.35 + sin(beat) * 0.42), 0) if rows else Vector3(0, side * 0.05, 0)
	_things()


## On their own bench, and in the evening over into the next boat.
func _sit(i: int, hop: float, delta: float) -> void:
	var c := _people[i]
	var seat := func(b: int) -> Transform3D: return _boats[b].global_transform * Transform3D(Basis.IDENTITY, MarketLooks.BENCH + Vector3(0, -0.27, 0))
	var here: Transform3D = seat.call(i)
	var next: Transform3D = seat.call((i + 1) % 5)
	var k := clampf((hop - 0.25 * i) / 1.3, 0.0, 1.0)
	var on := here.interpolate_with(next, k)
	on.origin.y += 0.95 * sin(PI * k)
	c.global_transform = Transform3D(on.basis.orthonormalized().scaled(Vector3.ONE * 0.83), on.origin)
	c.sitting = k <= 0.0 or k >= 1.0
	var rows: bool = Clock.part() < COMES.y - 0.002 or Clock.part() > LEAVES
	c.dozing = state.who[i] == "mossel" and there()
	c.working = -0.35 + 0.40 * sin(Clock.now * 3.0 + i) if rows else 0.0
	c.wave = Vector2(0.35 - 0.40 * sin(Clock.now * 3.0 + i), -0.1) if rows else Vector2.ZERO
	# They look at whoever stands there, or at each other's things.
	var look := 0.5 * sin(Clock.now * 0.31 + i * 2.0)
	var best := 6.0 ** 2
	for p: Player in world.players.values():
		var to := world.isles.player_pos(p) - c.global_position
		if to.length_squared() < best and there():
			best = to.length_squared()
			var local := c.global_basis.orthonormalized().inverse() * to
			look = clampf(atan2(-local.x, -local.z), -1.2, 1.2)
	c.head.rotation.y = lerp_angle(c.head.rotation.y, look if not c.dozing else 0.0, 1.0 - exp(-5.0 * delta))
	c.head.rotation.x = lerpf(c.head.rotation.x, -0.30 if c.dozing else 0.0, 1.0 - exp(-3.0 * delta))


## Every thing on its shelf. While two swap theirs, both fly over in a small arc.
func _things() -> void:
	var n := int(state.swaps[0])
	var now_ := goods(n)
	var was := goods(maxi(n - 1, 0))
	var k := smoothstep(0.0, 1.4, Clock.now - float(state.swaps[1])) if n > 0 else 1.0
	for t in THINGS.size():
		var to := _boats[now_.find(THINGS[t])].global_transform * Transform3D(Basis(Vector3.UP, PI), MarketLooks.SHELF)
		var from := _boats[was.find(THINGS[t])].global_transform * Transform3D(Basis(Vector3.UP, PI), MarketLooks.SHELF)
		var on := from.interpolate_with(to, k)
		if from.origin.distance_squared_to(to.origin) > 0.01:
			on.origin.y += 1.1 * sin(PI * k)
		_goods[t].global_transform = Transform3D(on.basis.orthonormalized().scaled(Vector3.ONE * 1.15), on.origin)
