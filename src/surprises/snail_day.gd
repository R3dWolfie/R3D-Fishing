class_name SnailDay
extends Surprise
## A snail as big as a dog comes up the pier with a parcel on its back. Somebody waits for it at the
## far end. It gets there in the evening by itself, and then it's too late: the other one is tired
## of waiting at noon and sets off to meet it, and they go right past each other. Grass, vegetables
## and a can of water in front of it make it faster, and one can always turn one of them round.
##
##   state.lane    points up the pier, on the right. The other one's way is the same on the left
##   state.go      [metres done, since when, metres a second], the same for the other in state.back
##   state.met     the world time when they saw each other, 0 until then
##   state.spot    where on the way that was, and state.past: they had gone past each other

const SIDE := 0.72
const FROM_Z := -26.4
const TO_Z := -60.6
const BY := 0.64                   # part of the day when it gets there by itself
const LEAVES := 0.34               # the other one has waited long enough
const FAST := 0.34                 # metres a second after something to eat, and on a wet pier
const WET := 0.85
const RAIN := 1.7                  # so much faster when it rains
const EATS := 34.0                 # seconds
const GLIDES := 16.0
const NEAR := 12.0                 # so close one can turn one round
const SHORTEST := 10               # metres
const APART := 0.70                # from the middle when they stand head to head
const TURNS := 4.0                 # seconds to get there, and more from further off
const HOUSE := "odd_house"
const GREENS := ["fibre", "weed", "kale", "radish", "carrot", "pea", "kelp", "noodle_kelp", "sea_grapes", "potato", "tomato", "pumpkin", "sweetcorn", "glowcap"]
const WHO := ["minnow", "tilly", "rolo"]
const SPOKEN := ["WAITS", "CROSSING", "PASSED", "MET"]

const WAITS := ["It's one of Dew's. It does the post.", "It had my bun. It was faster after that.", "When it rained it nearly ran.", "The one at the end is Dew's, too. It's been there since six.", "I've bet two buns on it. Against Oskar."]
const CROSSING := ["The other one's coming this way now. Do they know?", "Somebody should turn one of them round.", "I'd do it, but I've bet on both."]
const PASSED := ["They went past each other. I said hello to both.", "Are you quick? You could still catch one."]
const MET := ["They've met. I had eleven o'clock. What time is it?", "It's a parcel full of houses. Have you got one?"]

var _bodies: Array[Node3D] = []
var _feelers: Array = [[], []]
var _coats: Array[MeshInstance3D] = []
var _parcel: MeshInstance3D
var _trails: Array[MeshInstance3D] = []
var _heart: MeshInstance3D
var _shy := [-10.0, -10.0]         # when somebody last touched it
var _munch := -10.0
var _quick := 0.0                  # host: until when it's had something to eat, and it's wet
var _glide := 0.0
var _follow := 0.0
var _long := 0.0


static func fits(in_world: World, on: int) -> bool:
	return Seasons.of(on) in Surprises.SEASONS.snail and not _lane(in_world).is_empty()


## Up the pier on the right, or as much of it as nobody has built on, or nothing.
static func _lane(in_world: World) -> PackedVector3Array:
	var out := lane(in_world, [SIDE, -SIDE], FROM_Z, TO_Z, 0.75)      # it goes over small things, not over a wall
	return out if out.size() > SHORTEST * 2 else PackedVector3Array()


func first() -> Dictionary:
	var lane := _lane(world)
	_measure(lane)
	return {"lane": lane, "go": [0.0, at(0.0), _long / (BY * Clock.DAY)], "back": [0.0, 0.0, 0.0], "met": 0.0, "spot": 0.0, "past": false, "takes": TURNS}


func _measure(lane: PackedVector3Array) -> void:
	_long = 0.0
	for i in range(1, lane.size()):
		_long += lane[i].distance_to(lane[i - 1])


func until() -> float:
	return 0.79


# ------------------------------------------------------------------ where they are

func _done(row: Array) -> float:
	return clampf(float(row[0]) + maxf(0.0, Clock.now - float(row[1])) * float(row[2]), 0.0, _long)


## They're together, and the parcel is open.
func _there() -> bool:
	return state.met > 0.0 and Clock.now > float(state.met) + float(state.takes)


func left_() -> bool:
	return float(state.back[2]) > 0.0


## How far from the shore along the pier: 0 the one with the parcel, 1 the other.
func along(who: int) -> float:
	return _done(state.go) if who == 0 else _long - _done(state.back)


## Its place on the pier and which way it looks. They come over to each other when they've met.
func place(who: int) -> Transform3D:
	var here := along(who)
	var on := _point(here, SIDE if who == 0 else -SIDE)
	var ahead := 1.0 if who == 0 else -1.0
	var way := _point(here + 0.5 * ahead, SIDE if who == 0 else -SIDE) - _point(here - 0.5 * ahead, SIDE if who == 0 else -SIDE)
	if who == 1 and not left_() and state.met == 0.0:
		way = Vector3(-0.35, 0, 1)                       # it waits, and looks up the pier
	var stands := Basis.looking_at(way.normalized(), Vector3.UP)
	if state.met > 0.0:
		var t := smoothstep(0.0, float(state.takes), Clock.now - float(state.met))
		var turn := -1.0 if state.past else 1.0
		var to := _point(float(state.spot) - APART * ahead * turn, 0.0)
		var facing := _point(float(state.spot), 0.0) - to
		on = on.lerp(to, t)
		stands = Basis(stands.get_rotation_quaternion().slerp(Basis.looking_at(facing.normalized(), Vector3.UP).get_rotation_quaternion(), t))
	return Transform3D(stands, on)


func _point(metres: float, side: float) -> Vector3:
	var lane: PackedVector3Array = state.lane
	var f := clampf(metres / _long, 0.0, 1.0) * (lane.size() - 1)
	var i := mini(int(f), lane.size() - 2)
	var here := lane[i].lerp(lane[i + 1], f - i)
	return Vector3(side, here.y, here.z)


# ------------------------------------------------------------------ the host

func tick(delta: float) -> void:
	if _long <= 0.0:
		_measure(state.lane)
	if state.met == 0.0:
		var pace := _long / (BY * Clock.DAY)
		if Clock.now < _quick:
			pace = FAST
		if Clock.now < _glide:
			pace = WET
		if world.weather.is_raining():
			pace *= RAIN
		if absf(pace - float(state.go[2])) > 0.001:
			all.share({"go": [_done(state.go), Clock.now, pace]})
		if not left_():
			if along(0) >= _long - 2.0 * APART:
				_meets(_long - APART, false)
			elif Clock.part() > LEAVES:
				all.share({"back": [0.0, Clock.now, _long / ((BY - LEAVES) * Clock.DAY)]})
	_somebody(delta)


func _meets(spot: float, past: bool) -> void:
	all.share({"go": [_done(state.go), Clock.now, 0.0], "back": [_done(state.back), Clock.now, 0.0], "met": Clock.now, "spot": clampf(spot, APART, _long - APART), "past": past, "takes": maxf(TURNS, absf(along(0) - along(1)) * 1.3)})
	all.happen("met")
	if state.get("folk", {}).has("by"):
		say("by", MET[0])


## Whoever has bet on it goes along.
func _somebody(delta: float) -> void:
	_follow -= delta
	if _follow > 0.0:
		return
	_follow = 6.0
	var folk: Dictionary = state.get("folk", {})
	if Clock.part() > 0.67 or world.weather.is_raining():
		go_home("by")
		tidy_folk()
		return
	var snail := place(0).origin
	# A step behind it, and to the side when they stand there head to head.
	var spot := _point(maxf(along(0) - 2.0, 0.3), 0.50)
	if state.met > 0.0:
		# On whichever side he is already: there's no way past the two of them.
		var stands: float = NeighbourPose.read(folk.by.plan).at.z if folk.has("by") else INF
		var side := 1.0 if stands < _point(float(state.spot), 0.0).z else -1.0
		spot = _point(clampf(float(state.spot) + 1.9 * side, 0.3, _long), 0.95)
		snail = _point(float(state.spot), 0.0)
	if folk.is_empty():
		if Clock.part() > 0.012 and Clock.part() < 0.6:
			stand("by", somebody(WHO), spot, snail - spot)
	elif not folk.by.get("going", false) and NeighbourPose.finished(folk.by.plan):
		var gap: float = NeighbourPose.read(folk.by.plan).at.distance_to(snail)
		if absf(gap - 2.1) > 0.5 if state.met > 0.0 else gap > 3.4 or gap < 1.2:
			walk("by", spot, snail - spot)


func words(_slot: String, turn: int, _peer: int) -> String:
	var lines := WAITS
	if state.met > 0.0:
		lines = MET
	elif left_():
		lines = PASSED if along(1) < along(0) else CROSSING
	return lines[turn % lines.size()]


func asked(peer: int, p: Player, what: String, arg: Variant) -> void:
	match what:
		"talk": answer(peer, p, arg)
		"pet":
			if arg is int and arg in [0, 1] and close(p, place(arg).origin):
				all.happen("pet", arg)
		"wet":
			if state.met == 0.0 and close(p, place(0).origin) and p.held == "can" and p.can_water > 0 and not p.can_salt:
				p.can_water -= 1
				world.base.water._can.rpc_id(peer, p.can_water, false)
				_glide = Clock.now + GLIDES
				all.happen("wet")
		"turn":
			if state.met == 0.0 and left_() and arg is int and arg in [0, 1] and close(p, place(arg).origin) and absf(along(0) - along(1)) < NEAR:
				_meets((along(0) + along(1)) * 0.5, along(1) < along(0))
		"house":
			if _there() and close(p, _box_at()) and not all.own(peer).get("house", false):
				all.set_own(peer, "house", true)
				all.give(peer, {HOUSE: 1}, "A spare house. There are more of them in there")


func paid(_peer: int, p: Player, item: String, count: int, what: String, _arg: Variant) -> bool:
	if what != "feed" or count != 1 or not item in GREENS or state.met > 0.0 or not close(p, place(0).origin):
		return false
	_quick = maxf(_quick, Clock.now) + EATS
	all.happen("fed")
	return true


# ------------------------------------------------------------------ paws

func _box_at() -> Vector3:
	return place(0) * Vector3(0, 0.86, 0.13)


func hands(h: Hands, _delta: float) -> bool:
	if _bodies.is_empty():
		return false
	var p := h.player
	var met: bool = state.met > 0.0
	if _there() and not all.mine.get("house", false):
		if offer(h, _box_at() + Vector3.UP * 0.12, "E  Look in the parcel", REACH, 0.93):
			if Controls.tapped("interact"):
				if Save.room_for({HOUSE: 1}):
					all.ask("house")
				else:
					h._say("Your pack is full")
			return true
	for who in 2:
		var turns: bool = not met and left_() and absf(along(0) - along(1)) < NEAR
		var line := "E  Turn it round" if turns else "E  Pet it"
		var greens: bool = who == 0 and not met and p.held == "item" and p.held_item in GREENS
		var pours: bool = who == 0 and not met and p.held == "can" and p.can_water > 0
		if greens:
			line += "    LMB  Give it the %s" % Items.name_of(p.held_item).to_lower()
		elif pours and not p.can_salt:
			line += "    LMB  Pour water in front of it"
		line += "\n" + _about(who, pours and p.can_salt)
		var at_ := place(who)
		if not offer(h, at_ * Vector3(0, 0.45, -0.1), line, REACH, 0.88):
			continue
		if Controls.tapped("interact"):
			p.swing()
			all.ask("turn" if turns else "pet", who)
		elif greens and Controls.tapped("reel"):
			p.swing()
			all.pay(p.held_item, 1, "feed")
		elif pours and Controls.tapped("reel"):
			if p.can_salt:
				h._say("Snails don't like salt water")
			else:
				p.swing()
				all.ask("wet")
		return true
	return talk(h)


func _about(who: int, salt: bool) -> String:
	if state.met > 0.0:
		return "They've met"
	if salt:
		return "It wants fresh water, not salt"
	if who == 1:
		return "It got tired of waiting" if left_() else "It's waiting for somebody"
	if left_() and along(1) < along(0):
		return "It went past the other one and didn't see it"
	var end: bool = absf((state.lane as PackedVector3Array)[-1].z - TO_Z) < 1.0
	return "A parcel for %s, %d m to go" % ["the end of the pier" if end else "the one over there", maxi(1, roundi(_long - along(0)))]


# ------------------------------------------------------------------ what it looks like

func changed(keys: Array) -> void:
	super.changed(keys)
	if "lane" in keys:
		_measure(state.lane)
		if not Net.dedicated and _bodies.is_empty():
			_make()


func _make() -> void:
	for who in 2:
		var one := Node3D.new()
		add_child(one)
		one.scale = Vector3.ONE * (1.0 if who == 0 else 0.84)
		_bodies.append(one)
		var parts := SnailLooks.snail(one, SnailLooks.SKINS[who], SnailLooks.COILS[who])
		_coats.append(parts.shell)
		_feelers[who] = parts.feelers
		var trail := MeshInstance3D.new()
		trail.mesh = _ribbon(SIDE if who == 0 else -SIDE, who == 1)
		trail.material_override = ShaderMaterial.new()
		(trail.material_override as ShaderMaterial).shader = preload("res://shaders/odd_trail.gdshader")
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Settings.draw_until(trail, 60.0)
		add_child(trail)
		_trails.append(trail)
	_parcel = mesh(_coats[0], SnailLooks.parcel(), Vector3(0, 0.742, 0.13), 90.0)
	mesh(_coats[0], SnailLooks.string(), Vector3.ZERO, 60.0)
	mesh(_coats[1], SnailLooks.bow(), Vector3(0, 0.765, 0.10), 60.0)
	_heart = mesh(self, SnailLooks.heart(), Vector3.ZERO, 40.0)
	_heart.hide()


## Where it goes, flat on the boards.
func _ribbon(side: float, back: bool) -> ArrayMesh:
	var lane: PackedVector3Array = state.lane
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	var gone := 0.0
	for i in lane.size():
		if i > 0:
			gone += lane[i].distance_to(lane[i - 1])
		for edge: float in [-1.0, 1.0]:
			verts.append(Vector3(side + 0.19 * edge, lane[i].y + 0.012, lane[i].z))
			norms.append(Vector3.UP)
			uvs.append(Vector2(_long - gone if back else gone, edge * 0.5 + 0.5))
		if i > 0:
			var n := i * 2
			index.append_array([n - 2, n - 1, n, n - 1, n + 1, n])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func happened(what: String, arg: Variant) -> void:
	if _bodies.is_empty():
		return
	match what:
		"pet":
			if arg is int and arg in [0, 1]:
				_shy[arg] = Clock.now
				Surprises.sound("squeak", _bodies[arg].position + Vector3.UP * 0.5, -16.0, 0.8, 16.0)
		"fed":
			_munch = Clock.now
			Surprises.sound("crumpet_chew", _bodies[0].position + Vector3.UP * 0.4, -10.0, 1.6, 20.0)
		"wet":
			WaterLooks.splash(self, _bodies[0].to_global(Vector3(0, 0.05, -0.85)), 0.5)
			Surprises.sound("pour", _bodies[0].position, -8.0, 1.1, 20.0)
		"met":
			Surprises.sound("jingle", _bodies[0].position, -10.0, 0.9, 40.0)


func draw(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if _bodies.is_empty() or cam == null:
		return
	for who in 2:
		var at_ := place(who)
		_bodies[who].transform = Transform3D(at_.basis.scaled(Vector3.ONE * (1.0 if who == 0 else 0.84)), at_.origin)
		var far := _bodies[who].position.distance_squared_to(cam.global_position) > 60.0 ** 2
		_trails[who].set_instance_shader_parameter("so_far", _done(state.go if who == 0 else state.back) + 0.2 if state.met == 0.0 or who == 0 or left_() else 0.0)
		if far:
			continue
		var pace: float = float((state.go if who == 0 else state.back)[2])
		# It draws itself long and short again, more when it hurries. The shell comes a little late.
		var beat := Clock.now * clampf(2.2 + pace * 7.0, 2.2, 8.0) + who * 1.7
		var much := 0.035 + 0.05 * clampf(pace * 2.0, 0.0, 1.0) if pace > 0.0 and state.met == 0.0 else 0.008
		_bodies[who].scale *= Vector3(1.0 - much * 0.4 * sin(beat), 1.0 - much * 0.5 * sin(beat), 1.0 + much * sin(beat))
		_coats[who].position = Vector3(0, 0.004 * sin(beat * 2.0), much * 0.5 * sin(beat - 0.9))
		_coats[who].rotation = Vector3(0.05 * much * 10.0 * sin(beat - 0.9), 0, 0.02 * sin(Clock.now * 1.1 + who))
		_feel(who)
	var open: bool = _there()
	_parcel.mesh = SnailLooks.opened() if open else SnailLooks.parcel()
	_parcel.rotation = Vector3(0, 0.12, 0.03 * sin(Clock.now * 1.7))
	_love()


## Feelers look about, pull in when touched, and bend over to each other.
func _feel(who: int) -> void:
	var shy: float = 1.0 - smoothstep(0.0, 0.18, Clock.now - float(_shy[who])) + smoothstep(0.9, 1.8, Clock.now - float(_shy[who]))
	var met: bool = state.met > 0.0
	var lost: bool = not met and left_() and _done(state.go if who == 0 else state.back) >= _long - 0.01
	for i in 2:
		var f: MeshInstance3D = _feelers[who][i]
		var side := i * 2.0 - 1.0
		f.scale = Vector3(1, clampf(shy, 0.12, 1.0), 1)
		var about := sin(Clock.now * (0.7 if not lost else 1.5) + who * 2.0 + i * 0.6) * (0.16 if not lost else 0.5)
		var nod := 0.10 * sin(Clock.now * 7.0) if Clock.now - _munch < 3.0 and who == 0 else 0.0
		f.rotation = Vector3(-0.18 + 0.10 * sin(Clock.now * 0.9 + i) + nod - (0.42 if met else 0.0), about, -side * (0.30 if not met else 0.12) + about * 0.2)


func _love() -> void:
	var t := fposmod(Clock.now - float(state.met) - float(state.takes), 5.0)
	_heart.visible = _there() and t < 2.6
	if _heart.visible:
		var mid := (_bodies[0].position + _bodies[1].position) * 0.5
		_heart.position = mid + Vector3(0.05 * sin(t * 3.0), 0.60 + t * 0.17, 0)
		_heart.scale = Vector3.ONE * 0.8 * (smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(1.9, 2.6, t)) + 0.001)
		_heart.rotation.y = PI * 0.5 + 0.4 * sin(t * 2.0)
