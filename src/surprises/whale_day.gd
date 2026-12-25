class_name WhaleDay
extends Surprise
## The big whale that goes its round far out has a small one, and this morning it's at our pier. It
## swims after whoever has a lamp or plays something, on foot, in the water or aboard. Its mother
## waits outside, one sees her breathe. Bring it to her. Left alone, she comes in herself at noon.
## She's much too big: she bumps into the end of the pier, and takes it home on her nose.
##
##   state.calf     [where, how fast, when], from the host four times a second
##   state.met      the world time when they had each other again, 0 until then
##   state.fetches  the world time when she set off to get it herself, 0 when she didn't have to

const HOME := Vector3(0, 0, -73.0)
const OUT := Vector3(-20.0, 0, -152.0)     # where she waits
const EARS := 26.0                         # so far off it notices a lamp or a tune
const PACE := 3.5
const BEHIND := 3.4
const TOGETHER := 13.0
const NOON := 0.42
const COMES_IN := 34.0                     # seconds to the pier
const NOSE := -63.6                        # where hers stops
const HALF := 12.3                         # from her middle to her nose
const LOW := -1.9                          # her middle, when her back is out
const SCENE := 13.0                        # seconds until the two of them set off
const WAITS := Vector3(6.2, 0, -65.8)
const HOPS := Vector2(2.2, 4.0)            # seconds, up onto her head
const DROPS := 60
const KEEP := "odd_duck"
const SPOKEN := ["SEES", "FOLLOWS", "GONE"]

const SEES := ["It goes round the pier. It thinks that's its mum.", "Eh? No, that's not my horn.", "It took a wrong turn at the post boat.", "I blew my horn and it came. Now it won't go."]
const FOLLOWS := ["It goes after a lamp. Have you got one?", "See that puff out there? That's hers."]
const GONE := ["She knocked on the pier. I heard that one.", "Who's going to pay for that post?"]

var _calf: Node3D
var _tail: MeshInstance3D
var _fins: Array[MeshInstance3D] = []
var _mother: MeshInstance3D
var _puffs: Array[MultiMeshInstance3D] = []
var _duck: MeshInstance3D
var _at := Vector3.INF               # where the small one is drawn
var _yaw := 0.0
var _wild: Array = []                # the big one's usual self, put away for today
var _blown := [-99.0, -99.0]
var _bumped := false
var _hopped := false


static func fits(in_world: World, _on: int) -> bool:
	for z: float in [-70.0, -78.0, -88.0, -100.0]:
		if not Surprise.open_sea(in_world, Vector3(0, 0, z), 4.5, 5.0):
			return false
	return Surprise.open_sea(in_world, OUT, 6.0, 9.0) and _side(in_world) != 0


## Beside the end of the pier, where nothing is built: there it waits when she comes. 1, -1, or 0.
static func _side(in_world: World) -> int:
	for side: int in [-1, 1]:
		if Surprise.open_sea(in_world, WAITS * Vector3(side, 1, 1), 1.5, 2.5):
			return side
	return 0


func first() -> Dictionary:
	return {"side": _side(world), "calf": [HOME, Vector3.ZERO, Clock.now], "met": 0.0, "fetches": 0.0}


func until() -> float:
	return 0.66


# ------------------------------------------------------------------ where they are

## The small one as everybody knows it, a moment further on.
func calf_at() -> Vector3:
	var row: Array = state.calf
	return (row[0] as Vector3) + (row[1] as Vector3) * clampf(Clock.now - float(row[2]), 0.0, 0.6)


static func _round(t: float) -> Vector3:
	return OUT + Vector3(sin(t * 0.05) * 7.0, 0, cos(t * 0.05) * 7.0)


## Her middle and which way she looks.
func mother_pose() -> Transform3D:
	var met := Clock.now - float(state.met) if state.met > 0.0 else -1.0
	var fetch := Clock.now - float(state.fetches) if state.fetches > 0.0 else -1.0
	var here := _round(Clock.now)
	var ahead := Vector3(cos(Clock.now * 0.05), 0, -sin(Clock.now * 0.05))
	var pier := Vector3(0, 0, NOSE - HALF)
	if fetch >= 0.0:
		var from := _round(float(state.fetches))
		var k := clampf(fetch / COMES_IN, 0.0, 1.0)
		here = from.lerp(pier, smoothstep(0.0, 1.0, k))
		ahead = (pier - from).normalized().lerp(Vector3.BACK, smoothstep(0.55, 0.95, k)).normalized()
	if met >= 0.0:
		here = state.spot
		ahead = state.way
		var goes := met - SCENE
		if goes > 0.0:
			# Backwards first, she can't turn round in here. Then out and down.
			here -= ahead * 9.0 * smoothstep(0.0, 7.0, goes)
			ahead = ahead.rotated(Vector3.UP, PI * smoothstep(3.0, 14.0, goes))
			here += ahead * maxf(0.0, goes - 8.0) * 2.6
	# With it she has her head out: on the end of the pier, or in the air.
	var up := smoothstep(0.5, 3.6, met)
	if fetch >= 0.0:
		up = smoothstep(COMES_IN - 2.5, COMES_IN + 2.0, fetch)
	up *= 1.0 - smoothstep(SCENE - 1.5, SCENE + 2.0, met)
	here.y = LOW + 0.12 * sin(Clock.now * 0.5) - maxf(0.0, met - SCENE - 24.0) * 0.6 + 2.5 * up
	return Transform3D(Basis.looking_at(ahead, Vector3.UP) * Basis(Vector3.RIGHT, 0.13 * up), here)


## On her brow, where a small one fits.
func nose_at(up := 0.0) -> Vector3:
	return mother_pose() * Vector3(0, 2.36 + up, -HALF + 2.9)


func gone() -> bool:
	return state.met > 0.0 and Clock.now > float(state.met) + SCENE + 40.0


## Where the bath duck floats, or stands when she came to the pier.
func duck_at() -> Vector3:
	if state.fetches > 0.0:
		return Vector3(0.45, Scenery.DECK, -59.6)
	var on := (state.spot as Vector3) + (state.way as Vector3) * (HALF + 5.0)
	return Vector3(on.x, Ocean.height(on.x, on.z) - 0.03, on.z)


# ------------------------------------------------------------------ the host

func tick(delta: float) -> void:
	if not state.has("folk") and Clock.part() > 0.01 and Clock.part() < 0.6:
		stand("by", somebody(["gus", "cosmo", "oskar"]), Vector3(0.75, Scenery.DECK, -58.2), Vector3(-0.2, 0, -1))
	if Clock.part() > 0.60 or world.weather.is_raining():
		go_home("by")
	tidy_folk()
	if state.met > 0.0:
		return
	if state.fetches == 0.0 and Clock.part() > NOON:
		all.share({"fetches": Clock.now})
		all.happen("sings")
	var here := calf_at()
	var mother := mother_pose()
	var nose := mother * Vector3(0, 0, -HALF)
	if Vector2(here.x - nose.x, here.z - nose.z).length() < TOGETHER and (state.fetches == 0.0 or Clock.now > float(state.fetches) + COMES_IN + 3.0):
		all.share({"met": Clock.now, "spot": mother.origin * Vector3(1, 0, 1), "way": (-mother.basis.z * Vector3(1, 0, 1)).normalized()})
		all.happen("met")
		return
	var gap := (_wants(here) - here) * Vector3(1, 0, 1)
	var want := gap.limit_length(PACE) if gap.length() > 0.6 else Vector3.ZERO
	var fast: Vector3 = (state.calf[1] as Vector3).lerp(want, 1.0 - exp(-2.2 * delta))
	var next := here + fast * delta
	if not _swims(next):
		fast = Vector3.ZERO
		next = here
	all.share({"calf": [next, fast, Clock.now]})


## Water deep enough for it, and not under the pier.
func _swims(spot: Vector3) -> bool:
	return world.terrain.height(spot.x, spot.z) < -2.2 and not (absf(spot.x) < 2.8 and spot.z > Scenery.PIER_END - 1.6)


## Who has a lamp on or plays something near it: that's where it wants to be. Else round and round
## before the pier.
func _wants(here: Vector3) -> Vector3:
	if state.fetches > 0.0:
		return WAITS * Vector3(-1.0 if int(state.get("side", -1)) < 0 else 1.0, 1, 1)
	var best := EARS
	var to := Vector3.INF
	for p: Player in world.players.values():
		var ship := world.shipyard.aboard(p.id)
		var there := world.isles.player_pos(p)
		var far := Vector2(there.x - here.x, there.z - here.z).length()
		if (p.lamp or world.play.band.playing(p.id) or ship != null and ship.lamp) and far < best and not p.asleep:
			best = far
			to = there + ((here - there) * Vector3(1, 0, 1)).normalized() * (BEHIND + (1.8 if ship != null else 0.0))
	if to.is_finite():
		return to
	var home := HOME + Vector3(11.0 * sin(Clock.now * 0.13), 0, 4.5 * sin(Clock.now * 0.21))
	# Nobody leads it any more: slowly back.
	return home if here.distance_to(HOME) < 16.0 else here + (home - here).normalized() * 0.9


func words(_slot: String, turn: int, _peer: int) -> String:
	var lines: Array = SEES + FOLLOWS
	if state.met > 0.0:
		lines = GONE if state.fetches > 0.0 else [FOLLOWS[1]]
	return lines[turn % lines.size()]


func asked(peer: int, p: Player, what: String, arg: Variant) -> void:
	match what:
		"talk": answer(peer, p, arg)
		"stroke":
			if state.met == 0.0 and close(p, calf_at(), REACH + 3.4):
				all.happen("stroke")
		"duck":
			if state.met > 0.0 and Clock.now > float(state.met) + 7.5 and close(p, duck_at(), REACH + 3.0) and not all.own(peer).get("duck", false):
				all.set_own(peer, "duck", true)
				all.give(peer, {KEEP: 1}, "Somebody's bath duck. It's been in a whale")


# ------------------------------------------------------------------ paws

func hands(h: Hands, _delta: float) -> bool:
	if _calf == null:
		return false
	if state.met == 0.0 and offer(h, _calf.global_position + Vector3.UP * 0.25, "E  Stroke it\n%s" % ("Its mother is out there" if h.player.lamp or world.play.band.playing(h.player.id) else "It goes after a lamp or a tune"), REACH + 1.4, 0.88):
		if Controls.tapped("interact"):
			h.player.swing()
			all.ask("stroke")
		return true
	if state.met > 0.0 and Clock.now > float(state.met) + 8.0 and not all.mine.get("duck", false) and offer(h, duck_at() + Vector3.UP * 0.12, "E  Take the bath duck", REACH + 0.8, 0.92):
		if Controls.tapped("interact"):
			if Save.room_for({KEEP: 1}):
				h.player.swing()
				all.ask("duck")
			else:
				h._say("Your pack is full")
		return true
	return talk(h)


# ------------------------------------------------------------------ what it looks like

func _ready() -> void:
	if Net.dedicated:
		return
	for b in world.sealife.beasts:
		if b.kind == "whale":
			_wild.append(b)
	_calf = Node3D.new()
	add_child(_calf)
	mesh(_calf, WhaleLooks.calf(), Vector3.ZERO, 170.0)
	_tail = mesh(_calf, WhaleLooks.fluke(), WhaleLooks.TAIL, 120.0)
	for side: float in [-1.0, 1.0]:
		var one := mesh(_calf, WhaleLooks.fin(), Vector3(0.50 * side, -0.22, -0.18), 90.0)
		one.scale.x = side
		_fins.append(one)
	_mother = MeshInstance3D.new()
	_mother.mesh = Sealife.mesh_of("whale")
	_mother.material_override = Sealife.skin()
	_mother.set_instance_shader_parameter("flap", 0.06)
	_mother.set_instance_shader_parameter("wave", 0.09)
	_mother.extra_cull_margin = 4.0
	add_child(_mother)
	for i in 2:
		var puff := MultiMeshInstance3D.new()
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = WhaleLooks.breath()
		many.instance_count = DROPS
		puff.multimesh = many
		puff.material_override = WhaleLooks.mist()
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.custom_aabb = AABB(Vector3(-300, -10, -300), Vector3(600, 60, 600))
		puff.hide()
		add_child(puff)
		_puffs.append(puff)
	_duck = mesh(self, OddThings.shape(KEEP), Vector3.ZERO, 70.0)
	_duck.hide()


func leave() -> void:
	for b in _wild:
		if is_instance_valid(b.node):
			b.node.visible = true


static func _call(what: String, from: Vector3, db: float, reach: float) -> void:
	if not Sfx._streams.has(what):
		Sfx._streams[what] = load("res://assets/sounds/%s.wav" % what)
	if Settings.now.captions:
		Sfx.captioned.emit("a small whale calls" if what == "odd_calf" else "a whale calls")
	Sfx.play_at(what, from, db, randf_range(0.94, 1.06), reach)


func happened(what: String, _arg: Variant) -> void:
	if _calf == null:
		return
	if what == "stroke":
		_blown[0] = Clock.now
		_call("odd_calf", _calf.global_position, -6.0, 60.0)
	else:
		_call("odd_mother", mother_pose().origin, 2.0, 260.0)


func draw(delta: float) -> void:
	if _calf == null or get_viewport().get_camera_3d() == null:
		return
	for b in _wild:
		if is_instance_valid(b.node):
			b.node.visible = false
	_draw_mother()
	_draw_calf(delta)
	_draw_puffs()
	_draw_duck()


func _draw_mother() -> void:
	var on := mother_pose()
	_mother.visible = not gone()
	var met := Clock.now - float(state.met) if state.met > 0.0 else -1.0
	var fetch := Clock.now - float(state.fetches) if state.fetches > 0.0 else -1.0
	_mother.global_transform = Transform3D(on.basis.scaled(Vector3.ONE * float(Sealife.KINDS.whale[1])), on.origin)
	_mother.set_instance_shader_parameter("swim_phase", Clock.now * 1.5)
	_mother.set_instance_shader_parameter("swim_amount", 0.0)               # only up and down, not like a fish
	if met >= 0.0:
		if met > 6.0 and _blown[1] < float(state.met):
			_blown[1] = Clock.now
	elif fposmod(Clock.now, 15.0) < 0.1 and Clock.now - float(_blown[1]) > 2.0:
		_blown[1] = Clock.now
	# The bump, felt on the boards.
	if not _bumped and fetch > COMES_IN - 0.6 and fetch < COMES_IN + 6.0:
		_bumped = true
		var end := Vector3(0, Scenery.DECK, Scenery.PIER_END)
		Surprises.sound("knock", end, 4.0, 0.45, 90.0)
		Surprises.sound("walnut_wood", end, 2.0, 0.7, 90.0)
		look_there(end, 4.0, 20.0)
		if world.me != null and world.me.global_position.distance_to(end) < 34.0 and not world.me.swimming:
			world.me.shake = maxf(world.me.shake, 0.8)


func _draw_calf(delta: float) -> void:
	var to := calf_at()
	var met := Clock.now - float(state.met) if state.met > 0.0 else -1.0
	_calf.visible = not gone()
	var pitch := 0.0
	to.y = Ocean.height(to.x, to.z) + 0.15 + 0.07 * sin(Clock.now * 1.6)
	if met < 0.0:
		# Now and then it ducks under, and comes up to breathe.
		var dive := smoothstep(0.55, 1.0, sin(Clock.now * 0.30))
		to.y -= 0.95 * dive
		pitch = -0.34 * cos(Clock.now * 0.30) * smoothstep(0.0, 0.3, dive)
	else:
		# Up on her nose, off again, and out beside her.
		var k := clampf((met - HOPS.x) / (HOPS.y - HOPS.x), 0.0, 1.0)
		to.y -= 0.7 * sin(PI * clampf((met - HOPS.x + 1.0) / 1.0, 0.0, 1.0))
		to = to.lerp(nose_at(0.25), smoothstep(0.0, 1.0, k))
		to.y += 2.3 * sin(PI * k)
		pitch = 0.75 * cos(PI * k) * float(k > 0.0 and k < 1.0)
		if k > 0.0 and k < 0.5 and not _hopped:
			_hopped = true
			WaterLooks.splash(self, Vector3(_at.x, Ocean.height(_at.x, _at.z), _at.z), 1.0)
			Surprises.sound("splash", _at, -4.0, 1.1, 60.0)
		var off := clampf((met - 9.5) / 2.0, 0.0, 1.0)
		to = to.lerp(mother_pose() * Vector3(5.4, 1.7, -4.0), smoothstep(0.0, 1.0, off)) + Vector3.UP * 1.9 * sin(PI * off)
	if not _at.is_finite() or _at.distance_to(to) > 12.0:
		_at = to
	var was := _at
	_at = _at.lerp(to, 1.0 - exp(-(5.0 if met < HOPS.x - 0.5 or met > 12.5 else 16.0) * delta))
	var way := (_at - was) / maxf(delta, 0.001)
	var speed := Vector2(way.x, way.z).length()
	var face_ := _yaw
	var near := _nearest()
	if met > HOPS.y and met < 9.5:
		face_ = mother_pose().basis.get_euler().y + PI                   # it looks at her
	elif speed > 0.25:
		face_ = atan2(-way.x, -way.z)
	elif near.is_finite():
		face_ = atan2(_at.x - near.x, _at.z - near.z)
	_yaw = lerp_angle(_yaw, face_, 1.0 - exp(-2.6 * delta))
	_calf.global_transform = Transform3D(Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, 0.10 * sin(Clock.now * 1.1)), _at)
	var beat := Clock.now * (2.4 + minf(speed, 4.0) * 0.6)
	_tail.rotation.x = 0.42 * sin(beat) * clampf(0.35 + speed * 0.3, 0.0, 1.0)
	for i in 2:
		var side := i * 2.0 - 1.0
		_fins[i].rotation.z = side * (0.18 * sin(beat * 0.6 + 0.8) + (0.5 * maxf(0.0, sin(Clock.now * 9.0)) if met > 4.5 and met < 8.0 else 0.0))
	if met < 0.0 and fposmod(Clock.now + 4.0, 8.0) < 0.1 and Clock.now - float(_blown[0]) > 2.0 or met > 6.2 and _blown[0] < float(state.met):
		_blown[0] = Clock.now
		if met >= 0.0 or fposmod(Clock.now + 4.0, 24.0) < 8.0:
			_call("odd_calf", _at, -9.0, 60.0)


func _nearest() -> Vector3:
	var best := 14.0
	var out := Vector3.INF
	for p: Player in world.players.values():
		var there := world.isles.player_pos(p)
		if there.distance_to(_at) < best:
			best = there.distance_to(_at)
			out = there
	return out


## Out it comes, up, wider and wider, and drifts off with the wind.
func _draw_puffs() -> void:
	var wind_ := world.wind.air
	for i in 2:
		var long := 1.6 if i == 0 else 3.4
		var t := Clock.now - float(_blown[i])
		_puffs[i].visible = t >= 0.0 and t < long
		if not _puffs[i].visible:
			continue
		var from := _calf.global_transform * Vector3(0, 0.50, -0.28) if i == 0 else _mother.global_transform * Vector3(0, 0.118, -0.33)
		var tall := 0.95 if i == 0 else 7.0
		for n in DROPS:
			var r := Vector3(Weather._roll(n, 81), Weather._roll(n, 82), Weather._roll(n, 83))
			var born := 0.45 * r.x * (0.7 if i == 0 else 1.5)
			var age := clampf((t - born) / (long - born), 0.0, 1.0)
			var up := (0.04 + 0.96 * r.y) * (1.0 - pow(1.0 - minf(age * 1.9, 1.0), 2.4))
			var a := TAU * r.z
			var out := (0.05 + 0.30 * up * up) * (0.6 + age)
			var here := from + Vector3(cos(a) * out, up - 0.22 * age * age, sin(a) * out) * tall + Vector3(wind_.x, 0, wind_.y) * age * age * tall * 0.35
			var big := tall * (0.06 + 0.22 * age) * (0.7 + 0.6 * r.y) * (1.0 - smoothstep(0.5, 1.0, age)) * float(t > born)
			_puffs[i].multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * maxf(big, 0.0001)), here))


## With the big breath something yellow comes out, in a high arc.
func _draw_duck() -> void:
	var met := Clock.now - float(state.met) if state.met > 0.0 else -1.0
	_duck.visible = met > 6.4 and not all.mine.get("duck", false)
	if not _duck.visible:
		return
	var k := clampf((met - 6.4) / 1.5, 0.0, 1.0)
	var to := duck_at()
	var here := nose_at(0.6).lerp(to, k) + Vector3.UP * 3.4 * sin(PI * k)
	var rocks := 0.10 * sin(Clock.now * 2.1) if state.fetches == 0.0 else 0.0
	_duck.global_transform = Transform3D(Basis(Vector3.UP, 0.6 + (1.0 - k) * 9.0) * Basis(Vector3.RIGHT, (1.0 - k) * 7.0) * Basis(Vector3.BACK, rocks) * Basis.from_scale(Vector3.ONE * 1.1), here)
	if k >= 1.0 and not _duck.has_meta("down"):
		_duck.set_meta("down", true)
		if met < 12.0:
			Surprises.sound("squeak", to, -4.0, 1.5, 40.0)
			if state.fetches == 0.0:
				WaterLooks.splash(self, to, 0.5)
