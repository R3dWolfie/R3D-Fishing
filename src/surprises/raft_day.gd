class_name RaftDay
extends Surprise
## A raft drifts past the end of the pier. On it: a bed, a table, a boiled egg, and Finch, asleep.
## He's Marm's brother, on his way to her, and never says where he is because he doesn't know.
## Have breakfast with him, or eat his egg and make it good. Left alone, a gull sits down to it, and
## he drifts off to the west and never knew.
##
##   state.off    how much further out it passes, when somebody has built at the end of the pier
##   state.egg    "whole", "shared", "eaten" (one of us), "gull"
##   state.up     the world time until which he's awake
##   state.woke   the world time when he woke up. It takes him a while, see _wake()
##   state.told   somebody has sat down with him already

## Where it is at which part of the day. It lies at the pier for a good while.
const WAY := [[0.0, Vector2(17.0, -73.0)], [0.10, Vector2(5.5, -65.6)], [0.40, Vector2(-3.4, -65.2)], [0.56, Vector2(-24.0, -72.0)], [0.80, Vector2(-92.0, -96.0)]]
const OFFS := [0.0, 5.0, 10.0, 17.0]
const GULL_COMES := 0.37
const GULL_EATS := 0.41
const WHO := "finch"
const CUP := "odd_eggcup"
const SAYS := 4.6                  # seconds after he woke up
const LOOKS := 6.2                 # by then he gets out of bed
const WALKS := 1.9
const LIES_DOWN := 3.4             # and back into it
const BEDSIDE := Vector3(-0.55, OddLooks.DECK, -0.02)
const REACH_IT := 3.6
const SPOKEN := ["WAKES", "AWAKE", "SHARE", "GONE", "GULL", "FED", "CUPS", "AGAIN"]

const WAKES := ["Is it Thursday?", "Mind the table. That's my breakfast.", "I went to bed on the beach. Who put the sea here?", "Five more minutes. I'm nearly at Marm's."]
const AWAKE := ["I'm going to see Marm. Or have I passed her?", "Can you smell soup? Then it's that way.", "There's one egg. We'll need a knife.", "Do I owe you anything for the water?", "I had a paddle. I've got the table instead."]
const SHARE := "Sit down, then. You have the end with the salt."
const GONE := ["Who's had my egg?", "There was an egg here. A brown one.", "I'd peeled it and everything."]
const GULL := ["That gull's on my chair. That's my spoon as well.", "I gave him the top. He took the bottom."]
const FED := ["That's not an egg. I'll have it.", "I had an egg this morning. This is bigger."]
const CUPS := "Here, I've got two egg cups. I'm out of eggs."
const AGAIN := ["You've got my cup. Don't tell Marm, it's hers.", "I'm going back to bed. Wake me at the warm island."]

var _looks := 0.0
var _raft: AnimatableBody3D
var _swing: Node3D
var _finch: Critter
var _quilt: MeshInstance3D
var _egg: MeshInstance3D
var _spoon: MeshInstance3D
var _gull: MeshInstance3D
var _sock: MeshInstance3D
var _light: OmniLight3D
var _float := SeaFloat.new()
var _word := ""                    # host: what he says when he has looked round


static func fits(in_world: World, _on: int) -> bool:
	return _room(in_world) >= 0.0


## The first way past the pier that nobody has built on, or -1.
static func _room(in_world: World) -> float:
	for off: float in OFFS:
		var free := true
		for i in 14:
			var spot := way(0.04 + 0.04 * i, off)
			if not Surprise.open_sea(in_world, Vector3(spot.x, 0, spot.y), 2.4):
				free = false
				break
		if free:
			return off
	return -1.0


static func way(part: float, off: float) -> Vector2:
	for i in range(1, WAY.size()):
		if part < float(WAY[i][0]) or i == WAY.size() - 1:
			var t := clampf(inverse_lerp(WAY[i - 1][0], WAY[i][0], part), 0.0, 1.0)
			# No corners: it comes in slowing down and goes off getting faster.
			t = [t, 1.0 - pow(1.0 - t, 1.7), t, pow(t, 1.7), t][i]
			var a: Vector2 = WAY[i - 1][1]
			return a.lerp(WAY[i][1], t) + Vector2(0, -off)
	return WAY[-1][1]


func first() -> Dictionary:
	return {"off": maxf(_room(world), 0.0), "egg": "whole", "up": 0.0, "woke": -100.0, "told": 0, "busy": [WHO]}


func where(part := Clock.part()) -> Vector3:
	var spot := way(part, state.get("off", 0.0))
	return Vector3(spot.x, 0, spot.y)


func turned() -> float:
	return 0.30 * sin(Clock.now * 0.021) - 0.10


func awake() -> bool:
	return Clock.now < float(state.get("up", 0.0))


func until() -> float:
	return 0.78


# ------------------------------------------------------------------ the host

func tick(_delta: float) -> void:
	var part := Clock.part()
	if state.egg == "whole" and (part > GULL_EATS and not awake() or part > 0.60):
		all.share({"egg": "gull"})
		all.happen("munch")
	if _word and awake() and Clock.now > float(state.woke) + SAYS:
		say("finch", _word)
		_word = ""


func asked(peer: int, p: Player, what: String, _arg: Variant) -> void:
	if not close(p, where(), 6.5):
		return
	match what:
		"wake":
			if awake():
				all.share({"up": Clock.now + 45.0})
				if Clock.now > float(state.woke) + LOOKS:
					say("finch", _line(peer))
				return
			_wakes(50.0)
			_word = WAKES[posmod(_turn() + day, WAKES.size())]
		"share":
			if state.egg in ["eaten", "gull"] or all.own(peer).get("cup", false):
				return
			var many := world.players.values().filter(func(one: Player) -> bool: return close(one, where(), 7.0)).size()
			say("finch", CUPS if state.get("told", 0) else SHARE)
			all.share({"egg": "shared", "up": Clock.now + 70.0, "told": 1})
			all.happen("ate", peer)
			_thanks(peer, "Half an egg, and Finch has an egg cup to spare" if many < 2 else "A bit of egg each, and Finch has egg cups to spare")
		"eat":
			if state.egg != "whole":
				return
			all.share({"egg": "eaten"})
			all.happen("ate", peer)
			if awake():
				say("finch", GONE[posmod(day, GONE.size())])
			else:
				_wakes(90.0)
				_word = GONE[posmod(day, GONE.size())]


func paid(peer: int, p: Player, item: String, count: int, what: String, _arg: Variant) -> bool:
	if what != "feed" or count != 1 or not state.egg in ["eaten", "gull"] or not Items.LIST[item].has("food") or not close(p, where(), 6.5) or all.own(peer).get("cup", false):
		return false
	if awake():
		all.share({"up": Clock.now + 70.0})
		say("finch", FED[1 if item == "egg" else 0])
	else:
		_wakes(70.0)
		_word = FED[1 if item == "egg" else 0]
	_thanks(peer, "Finch takes it, and gives you his other egg cup")
	return true


## He doesn't say anything until he has had a look round.
func _wakes(seconds: float) -> void:
	all.share({"up": Clock.now + seconds, "woke": Clock.now})


func _thanks(peer: int, line: String) -> void:
	all.set_own(peer, "cup", true)
	all.give(peer, {CUP: 1}, line)


func _turn() -> int:
	_turns["finch"] = int(_turns.get("finch", -1)) + 1
	return _turns.finch


func _line(peer: int) -> String:
	var lines := AWAKE
	if all.own(peer).get("cup", false):
		lines = AGAIN
	elif state.egg == "eaten":
		lines = GONE
	elif state.egg == "gull":
		lines = GULL
	return lines[_turn() % lines.size()]


# ------------------------------------------------------------------ paws

func hands(h: Hands, _delta: float) -> bool:
	if _finch == null or h.player.global_position.distance_squared_to(_raft.global_position) > 7.0 ** 2:
		return false
	var had: bool = all.mine.get("cup", false)
	if state.egg in ["whole", "shared"] and not had:
		var together_: bool = awake() or state.egg == "shared"
		if offer(h, _swing.to_global(OddLooks.EGG + Vector3(0, 0.08, 0)), "E  Have breakfast with him" if together_ else "E  Eat his egg", REACH_IT, 0.955):
			if Controls.tapped("interact"):
				if together_ and not Save.room_for({CUP: 1}):
					h._say("Your pack is full")
				else:
					h.player.swing()
					all.ask("share" if together_ else "eat")
			return true
	var item := h.player.held_item if h.player.held == "item" else ""
	var hungry: bool = state.egg in ["eaten", "gull"] and not had
	var feeds: bool = hungry and Items.LIST.get(item, {}).has("food")
	var line := "E  %s" % ("Talk to Finch" if awake() else "Wake him up")
	if feeds:
		line += "    LMB  Give him the %s" % Items.name_of(item).to_lower()
	elif hungry and awake():
		line += "\nHe'd eat something else, too"
	if offer(h, _finch.head.global_position + Vector3.UP * 0.1, line, REACH_IT, 0.90):
		if Controls.tapped("interact"):
			all.ask("wake")
		elif feeds and Controls.tapped("reel"):
			if Save.room_for({CUP: 1}):
				h.player.swing()
				all.pay(item, 1, "feed")
			else:
				h._say("Your pack is full")
		return true
	return false


# ------------------------------------------------------------------ what it looks like

func _ready() -> void:
	_raft = AnimatableBody3D.new()
	_raft.sync_to_physics = false
	_raft.collision_layer = 1
	_raft.collision_mask = 0
	_raft.position = where()
	add_child(_raft)
	for part: Array in [[Vector3(0, 0.07, 0), Vector3(3.9, 0.50, 2.9)], [OddLooks.BED + Vector3(0, 0.17, 0), Vector3(1.95, 0.36, 0.92)], [OddLooks.TABLE + Vector3(0, 0.3, 0), Vector3(0.55, 0.62, 0.55)]]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part[1]
		shape.shape = box
		shape.position = part[0]
		_raft.add_child(shape)
	_swing = Node3D.new()
	_raft.add_child(_swing)
	if Net.dedicated:
		return
	mesh(_swing, OddLooks.raft(), Vector3.ZERO, 220.0)
	_quilt = mesh(_swing, OddLooks.quilt(), OddLooks.BED + Vector3(0.02, 0, 0), 120.0)
	_egg = mesh(_swing, OddLooks.egg(), OddLooks.EGG, 60.0)
	_spoon = mesh(_swing, OddLooks.spoon(), OddLooks.EGG + Vector3(0.12, 0, 0), 40.0)
	_sock = mesh(_swing, OddLooks.sock(), OddLooks.POLE + Vector3(0.03, 1.64, 0), 120.0)
	_gull = mesh(_swing, OddLooks.gull(0), OddLooks.YOURS + Vector3(0, 0.36, 0), 90.0)
	_gull.hide()
	var look := CafePeople.look(WHO)
	look.wear.erase("hat")
	look.wear.erase("neck")
	look.wear["top"] = ["striped_shirt", 24]
	_finch = body("finch", look, _swing)
	OddLooks.nightcap(_finch, OddLooks.BLUE)
	_light = OmniLight3D.new()
	_light.light_color = Color("ffc585")
	_light.omni_range = 4.5
	_light.position = OddLooks.POLE + Vector3(-0.29, 1.2, 0.05)
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 40.0
	_swing.add_child(_light)


func changed(keys: Array) -> void:
	super.changed(keys)
	if _egg != null:
		_egg.mesh = OddLooks.egg() if state.get("egg", "whole") == "whole" else OddLooks.egg_shells()


func happened(what: String, arg: Variant) -> void:
	if what == "ate" and arg is int and arg == Net.my_id():
		Save.food = minf(100.0, Save.food + 14.0)
	Surprises.sound("eat", _raft.global_position + Vector3.UP, -8.0, 1.4 if what == "munch" else 1.0)


func _physics_process(delta: float) -> void:
	var spot := where()
	spot.y = Ocean.height(spot.x, spot.z) * 0.8
	_raft.global_transform = Transform3D(Basis(Vector3.UP, turned()), spot)
	_let_go(delta)


## It drifts where it likes, also into a boat that lies there. Then the boat has to get out again, so
## for that long it isn't solid, unless somebody stands on it.
func _let_go(delta: float) -> void:
	_looks -= delta
	if _looks > 0.0:
		return
	_looks = 0.3
	var here := _raft.global_position
	var beside := world.shipyard.ships.values().filter(func(ship: Ship) -> bool: return ship.berth != Ship.Berth.HELD and ship.global_position.distance_to(here) < (9.0 if _raft.collision_layer else 7.0))
	var stuck: bool = not beside.is_empty() if _raft.collision_layer == 0 else beside.any(func(ship: Ship) -> bool: return not ship.fits(ship.global_position))
	var ridden := world.players.values().any(func(p: Player) -> bool: return world.isles.player_pos(p).distance_to(here) < 3.2 and world.shipyard.aboard(p.id) == null)
	# And nobody loses a race to it.
	_raft.collision_layer = int(ridden or not stuck and world.racing.sessions.is_empty())


func draw(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(_raft.global_position) > 130.0 ** 2:
		return
	_float.step(_raft.global_position, _raft.global_basis, 1.9, 1.4, 2.4, 0.5, delta)
	_swing.basis = Basis.from_euler(Vector3(_float.lean.x, 0, _float.lean.y) * 0.5)
	_finch_now(delta)
	_sock.rotation = Vector3(0, sin(Clock.now * 1.7) * 0.35 + 0.5, -0.12 + sin(Clock.now * 3.1) * 0.12)
	_light.light_energy = 0.9 * (1.0 - smoothstep(-0.02, 0.12, Clock.sun()))
	_gull_now()


## Asleep, or waking up: the blanket stirs, he sits up, looks at whoever that was, at the sea, and at
## them again. Then he gets out of bed and sits down at the table. And back again when he's tired.
func _finch_now(delta: float) -> void:
	var slow := 1.0 - exp(-6.0 * delta)
	var t := Clock.now - float(state.get("woke", -100.0))
	var tired := Clock.now - float(state.get("up", 0.0))           # since he had enough of it
	var in_bed := OddLooks.BED + Vector3(-0.28, 0.075, 0)
	var lying := OddLooks.BED + Vector3(0.42, 0.53, 0)
	var asleep := true
	var sitting := false
	var walk := 0.0
	var here := lying
	var face_ := -PI * 0.5
	var looks := 0.0                                               # how far the head is turned
	var quilt := Vector3.ONE                                       # x: pushed down to his lap, y: how high
	var away := 0.0
	if awake():
		asleep = t < 0.9
		if t < 0.9:
			# Something stirs under there.
			quilt.y = 1.0 + 0.10 * sin(t * 13.0) * (0.4 + t)
			here.z += 0.02 * sin(t * 17.0)
		elif t < LOOKS:
			sitting = true
			here = in_bed
			var at_us := _towards_me()
			looks = lerpf(0.0, at_us, smoothstep(1.3, 1.7, t)) if t < 2.7 else (lerpf(at_us, 1.15, smoothstep(2.7, 3.1, t)) if t < 3.9 else lerpf(1.15, at_us, smoothstep(3.9, 4.2, t)))
			quilt = Vector3(0.78, 0.70, 1)
			away = 0.24
		else:
			var w := t - LOOKS
			quilt = Vector3(0.80, 0.40, 1)
			away = 0.22
			here = _walk(in_bed, OddLooks.HIS + Vector3(0, 0.09, 0), w / WALKS)
			sitting = w >= WALKS
			walk = 3.4 * float(w > 0.15 and w < WALKS)
			if w < WALKS:
				face_ = _way(in_bed, OddLooks.HIS + Vector3(0, 0.09, 0), w / WALKS)
	elif tired < LIES_DOWN and state.get("up", 0.0) > 0.0:
		quilt = Vector3(0.80, 0.40, 1)
		away = 0.22
		if tired < WALKS:
			asleep = false
			here = _walk(OddLooks.HIS + Vector3(0, 0.09, 0), in_bed, tired / WALKS)
			walk = 3.4
			face_ = _way(OddLooks.HIS + Vector3(0, 0.09, 0), in_bed, tired / WALKS)
		else:
			asleep = tired > LIES_DOWN - 0.9
			sitting = not asleep
			here = in_bed if sitting else lying
			var over := smoothstep(LIES_DOWN - 0.8, LIES_DOWN, tired)
			quilt = Vector3(0.80, 0.40, 1).lerp(Vector3.ONE, over)
			away = 0.22 * (1.0 - over)
	else:
		quilt.y = 1.0 + 0.035 * sin(Clock.now * 1.3)
	_finch.asleep = asleep
	_finch.sitting = sitting
	_finch.pace = walk
	# Between lying and sitting he slides, he doesn't jump.
	var gap := _finch.position.distance_to(here)
	_finch.position = here if walk > 0.0 or gap > 2.5 else _finch.position.lerp(here, 1.0 - exp(-11.0 * delta))
	_finch.rotation.y = lerp_angle(_finch.rotation.y, face_, slow)
	if not sitting or t > LOOKS:
		looks = clampf(_towards_me(), -1.0, 1.0) * float(not asleep and walk == 0.0)
	_finch.head.rotation.y = lerp_angle(_finch.head.rotation.y, clampf(looks, -1.25, 1.25), 1.0 - exp(-9.0 * delta))
	_quilt.scale = _quilt.scale.lerp(quilt, slow)
	_quilt.position = _quilt.position.lerp(OddLooks.BED + Vector3(0.02 + away, 0.345 * (1.0 - _quilt.scale.y), 0), slow)


## How far he has to turn his head to whoever is nearest.
func _towards_me() -> float:
	var best := 9.0 ** 2
	var to := Vector3.INF
	for p: Player in world.players.values():
		var there := world.isles.player_pos(p) + Vector3.UP * Player.EYE
		var gap := there.distance_squared_to(_raft.global_position)
		if gap < best:
			best = gap
			to = there
	var cam := get_viewport().get_camera_3d()
	if not to.is_finite() and cam != null:
		to = cam.global_position
	var way := _swing.to_local(to) - _finch.position
	return wrapf(atan2(-way.x, -way.z) - _finch.rotation.y, -PI, PI)


## Over the side of the bed and across the logs.
func _walk(from: Vector3, to: Vector3, k: float) -> Vector3:
	k = clampf(k, 0.0, 1.0)
	var first_ := from.distance_to(BEDSIDE)
	var share := first_ / (first_ + BEDSIDE.distance_to(to))
	var at_ := from.lerp(BEDSIDE, k / share) if k < share else BEDSIDE.lerp(to, (k - share) / (1.0 - share))
	return at_


func _way(from: Vector3, to: Vector3, k: float) -> float:
	var way := _walk(from, to, k + 0.08) - _walk(from, to, k - 0.08)
	return atan2(-way.x, -way.z)


## It comes in over the water when nobody has had the egg yet, and stays for the ride.
func _gull_now() -> void:
	var t := (Clock.part() - GULL_COMES) * Clock.DAY
	_gull.visible = state.egg == "gull" or state.egg == "whole" and not awake() and t > 0.0
	if not _gull.visible:
		return
	var seat := OddLooks.YOURS + Vector3(0, 0.36, 0)
	_gull.position = (seat + Vector3(3.4, 2.6, -1.2)).lerp(seat, smoothstep(0.0, 3.0, t) if state.egg == "whole" else 1.0)
	var pecks := maxf(0.0, sin(Clock.now * 2.3)) if state.egg == "gull" and Clock.part() < GULL_EATS + 0.05 else 0.0
	_gull.rotation = Vector3(-0.5 * pecks, PI * 0.5, 0)
	_spoon.position = OddLooks.EGG + (Vector3(0.12, 0, 0) if state.egg == "whole" else Vector3(0.24, 0.0, 0.04))
