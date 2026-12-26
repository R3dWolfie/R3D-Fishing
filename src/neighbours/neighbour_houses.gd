class_name NeighbourHouses
extends Node3D
## Where the neighbours live: each in a house of their own, on one of the islands. They start building
## it on the day you meet them, see BoatHouse. Whoever isn't out visiting is at home and can be talked to.
## The host says who was met when, everybody works out the rest from the shared clock.

const SPOTS := {                           # x, z and which way the door looks
	"vesper": [-286.0, -42.0, 0.0], "wisp": [-279.0, -7.0, 0.0], "brisk": [-310.0, -12.0, -0.6],
	"stamp": [-323.0, -31.0, -1.6], "nell": [-256.0, -25.0, 1.5], "fig": [-256.0, -53.0, 1.9],
	"mica": [-280.0, -72.0, 3.0], "brine": [-306.0, -63.0, -2.4], "tansy": [-140.0, 47.0, 0.9],
	"sol": [-69.0, 139.0, 0.0], "reed": [22.0, 280.0, -0.5], "kip": [29.0, 250.0, 3.0],
	"dew": [337.0, -67.0, 2.4], "briar": [150.0, -118.0, 0.8], "dune": [118.0, 92.0, 0.0],
	"pike": [205.0, 150.0, 0.0]}
const SPARE := [[-292.0, -70.0, 3.0], [-313.0, -53.0, -2.0], [-253.0, -42.0, 1.6], [-264.0, -17.0, 0.7], [-60.0, 131.0, 1.2]]
const AT := {"thread": "Threadwind", "kettle": "Kettle Bank", "wick": "Wickwater", "velvet": "Velvet Brim",
	"bobbin": "Bobbin Hill", "light": "Lighthouse Isle", "small": "a very small island"}
const ROOM := 3.5                          # nobody builds closer than this
const SEEN := 230.0
const CLOSE := 58.0
const REACH := 4.6
const GONE := -1000                        # met so long ago that the house is done
const BUILDING := [["The boat's the roof. I sleep under it already.", "I've got the floor. It's a good floor. It's the ground."],
	["It's on posts now. It's the first time the boat's been dry.", "I measured twice. The second time I got something else."],
	["The walls come up to here. I can see everybody over them.", "I've got one board left over. I don't like that."]]
const HOME := ["Come in. Well, there's one chair. Come and look through the window.", "You've found it. It's the one with the boat on it.",
	"I was going to row over tomorrow. Now I don't know."]

var neighbours: Neighbours
var met := {}                              # who: [day they were met, spot]
var _houses := {}                          # who: {"root", "stage", "lit", "light"}
var _actors := {}
var _tick := 0.0
var _rates := {}
var _turn := 0


func reset() -> void:
	met = {}
	_clear()


func _clear() -> void:
	for row: Dictionary in _houses.values():
		row.root.queue_free()
	for actor: NeighbourActor in _actors.values():
		actor.queue_free()
	_houses.clear()
	_actors.clear()


func load_state(data: Dictionary) -> void:
	met = {}
	for who: String in data:
		var row: Variant = data[who]
		if NeighbourPeople.PEOPLE.has(who) and row is Array and row.size() == 2 and row[0] is int and row[1] is int:
			met[who] = [row[0], clampi(row[1], -1, SPARE.size() - 1)]
	_sync(met)


func send_to(peer: int) -> void:
	_sync.rpc_id(peer, met)


## Host: somebody has met them, so they look for a place of their own.
func meet(who: String) -> void:
	if met.has(who) or not NeighbourPeople.PEOPLE.has(who):
		return
	var spot := -1
	if not _open_ground(_place(who, -1)):
		for i in SPARE.size():
			if not met.values().any(func(row: Array) -> bool: return row[1] == i) and _open_ground(_place(who, i)):
				spot = i
				break
	met[who] = [Clock.day(), spot]
	_sync.rpc(met)


## What a player has built stays. Then they take another place.
func _open_ground(at: Vector3) -> bool:
	for p: Base.Piece in neighbours.world.base.pieces.values():
		if p.at().distance_squared_to(at) < (ROOM + 1.0) ** 2:
			return false
	return true


@rpc("authority", "reliable", "call_local")
func _sync(rows: Dictionary) -> void:
	met = rows
	for who: String in _houses.keys():
		if not met.has(who):
			_drop(who)
	neighbours.world.harvest.cover_by_houses(met.keys().map(func(who: String) -> Vector3: return place(who)), ROOM + 1.7)
	_tick = 0.0


func _place(who: String, spot: int) -> Vector3:
	var row: Array = SPOTS[who] if spot < 0 else SPARE[spot]
	return Vector3(row[0], neighbours.world.terrain.height(row[0], row[1]), row[1])


func place(who: String) -> Vector3:
	return _place(who, met[who][1] if met.has(who) else -1)


func yaw(who: String) -> float:
	var spot: int = met[who][1] if met.has(who) else -1
	return (SPOTS[who] if spot < 0 else SPARE[spot])[2]


func stage(who: String) -> int:
	return clampi(Clock.day() - int(met[who][0]), 0, BoatHouse.DAYS) if met.has(who) else 0


func done(who: String) -> bool:
	return met.has(who) and stage(who) == BoatHouse.DAYS


## The island they live on, in words.
func island(who: String) -> String:
	var at := place(who)
	for row: Array in [["thread", -150, 40], ["kettle", -65, 130], ["wick", 30, 268], ["velvet", 330, -60], ["bobbin", 140, -125], ["light", -286, -37]]:
		if Vector2(at.x - row[1], at.z - row[2]).length() < (60.0 if row[0] == "light" else 30.0):
			return AT[row[0]]
	return AT.small


## In front of the door, where they stand about.
func step(who: String) -> Vector3:
	var at := place(who) + BoatHouse.STEP.rotated(Vector3.UP, yaw(who))
	at.y = neighbours.world.terrain.height(at.x, at.z)
	return at


func blocks(at: Vector3) -> bool:
	for who: String in met:
		var here := place(who)
		if absf(here.y - at.y) < 6.0 and Vector2(here.x - at.x, here.z - at.z).length() < ROOM + 1.2:
			return true
	return false


## Not out on a visit, neither with their mat nor in passing.
func at_home(who: String) -> bool:
	if not met.has(who) or neighbours.visits.away(who) or who in neighbours.world.bay.folk.out():
		return false
	for record: Dictionary in neighbours.homes.values():
		if record.who == who:
			return record.get("out", false)
	return true


static func asleep() -> bool:
	return Clock.part() >= Neighbours.DUSK or Clock.part() < Neighbours.DAWN


func plan_of(who: String) -> Dictionary:
	var out := Vector3.BACK.rotated(Vector3.UP, yaw(who))
	var job := NeighbourPose.WAIT
	var at := step(who)
	if neighbours.world.weather.is_raining():
		job = NeighbourPose.RAIN
		at -= out * 0.72
	elif stage(who) < BoatHouse.DAYS:
		job = NeighbourPose.BUILD
		out = (place(who) - at).slide(Vector3.UP).normalized()
	else:
		var names := NeighbourPeople.PEOPLE.keys()
		job = [NeighbourPose.STRETCH, NeighbourPose.SWEEP, NeighbourPose.WAIT][(floori(Clock.part() * 14.0) + names.find(who)) % 3]
	at.y = neighbours.world.terrain.height(at.x, at.z)
	return NeighbourPose.still(at, job, 0, out)


func _process(delta: float) -> void:
	if not Net.active or met.is_empty():
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	var camera := get_viewport().get_camera_3d() if not Net.dedicated else null
	for who: String in met:
		var at := place(who)
		var gap := camera.global_position.distance_to(at) if camera != null else INF
		var people_near := gap < SEEN or neighbours.world.hosting and neighbours.world.players.values().any(func(p: Player) -> bool: return p.global_position.distance_to(at) < 90.0)
		if not people_near:
			_drop(who)
			continue
		_house(who, at)
		_somebody(who, gap)


func _drop(who: String) -> void:
	if _houses.has(who):
		_houses[who].root.queue_free()
		_houses.erase(who)
	if _actors.has(who):
		_actors[who].queue_free()
		_actors.erase(who)


func _house(who: String, at: Vector3) -> void:
	var now := stage(who)
	var row: Dictionary = _houses.get(who, {})
	if row.is_empty() or row.stage != now:
		if not row.is_empty():
			row.root.queue_free()
		var root := Node3D.new()
		root.position = at
		root.rotation.y = yaw(who)
		add_child(root)
		root.add_child(BoatHouse.body(now))
		row = {"root": root, "stage": now}
		if not Net.dedicated:
			root.add_child(_drawn(BoatHouse.mesh(who, now)))
			if now == BoatHouse.DAYS:
				row.lit = _drawn(BoatHouse.lit(who))
				root.add_child(row.lit)
				row.light = OmniLight3D.new()
				row.light.light_color = Color("ffcf87")
				row.light.omni_range = 5.5
				row.light.light_energy = 0.9
				row.light.distance_fade_enabled = true
				row.light.distance_fade_begin = 45.0
				row.light.distance_fade_length = 20.0
				row.light.position = BoatHouse.lantern(who)
				root.add_child(row.light)
				var own := Pieces.sample(NeighbourPeople.PLAN + who)
				if own != null:
					var thing := _drawn(own)
					thing.position = BoatHouse.beside(who)
					thing.position.y = neighbours.world.terrain.height(at.x + thing.position.rotated(Vector3.UP, root.rotation.y).x, at.z + thing.position.rotated(Vector3.UP, root.rotation.y).z) - at.y
					thing.rotation.y = 0.2
					thing.scale = Vector3.ONE * 1.25
					root.add_child(thing)
		_houses[who] = row
	if row.has("lit"):
		var evening := Clock.part() > 0.47 and Clock.part() < 0.80
		var on := evening and (at_home(who) or Clock.part() >= Neighbours.DUSK)
		row.lit.visible = on
		row.light.visible = on


func _drawn(mesh: Mesh) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.material_override = Scenery.material()
	return out


func _somebody(who: String, gap: float) -> void:
	var actor: NeighbourActor = _actors.get(who)
	if gap > CLOSE or Net.dedicated or asleep() or not at_home(who):
		if actor != null:
			actor.queue_free()
			_actors.erase(who)
		return
	var plan := plan_of(who)
	if actor == null:
		actor = NeighbourActor.new()
		actor.who = who
		actor.world = neighbours.world
		actor.luggage = false
		actor.plan = plan
		actor.position = plan.points[0]
		add_child(actor)
		_actors[who] = actor
	elif actor.plan.job != plan.job or (actor.plan.points[0] as Vector3).distance_squared_to(plan.points[0]) > 0.01:
		actor.plan = plan


# ------------------------------------------------------------------ talking at their door

func hands(p: Player) -> String:
	if p.swimming:
		return ""
	for who: String in _houses:
		var at := place(who)
		if at.distance_squared_to(p.global_position) > 8.0 ** 2:
			continue
		var row: Dictionary = NeighbourPeople.PEOPLE[who]
		var actor: NeighbourActor = _actors.get(who)
		if actor != null and neighbours.world.isles.looks_at(p, actor.position, 1.2, REACH, NeighbourLead.aim(actor.plan, p.id)):
			if Controls.tapped("interact"):
				var fish := "" if Save.bag.is_empty() else str(FishDB.get_species(int(Save.bag[-1].species)).get("id", ""))
				_call.rpc_id(1, who, fish)
			return "E  Talk to %s" % row.name
		if done(who) and neighbours.world.isles.aimed(p, at + (BoatHouse.DOOR + Vector3(0, 0.95, 0.35)).rotated(Vector3.UP, yaw(who)), REACH, 0.86, false):
			if actor != null:
				return "%s's house" % row.name
			if asleep():
				return "%s's house\nAsleep" % row.name
			return "%s's house\nOut visiting" % row.name
	return ""


@rpc("any_peer", "reliable", "call_local")
func _call(who: String, fish: String) -> void:
	if not multiplayer.is_server() or not met.has(who) or fish.length() > 50:
		return
	var peer := Net.sender()
	var p: Player = neighbours.world.players.get(peer)
	var now := Time.get_ticks_msec()
	if p == null or p.frozen or p.asleep or now < int(_rates.get(peer, 0)) or asleep() or not at_home(who) \
		or neighbours.world.isles.player_pos(p).distance_to(step(who)) > REACH + 1.5:
		return
	_rates[peer] = now + 700
	neighbours.talk.friend_today(peer, who)
	_turn += 1
	var words := ""
	if stage(who) < BoatHouse.DAYS and _turn % 2 == 1:
		words = BUILDING[stage(who)][posmod(_turn / 2 + who.hash(), 2)]
	elif _turn % 5 == 1:
		words = HOME[posmod(_turn / 5 + who.hash(), HOME.size())]
	else:
		var cues: Array = ["intro", "idle", "work", "evening" if Clock.part() > 0.42 else "day"]
		var species := FishDB.ids().find(fish)
		if species >= 0:
			cues.append("fish")
		var cue: String = cues[posmod(_turn, cues.size())]
		words = NeighbourWords.line(who, cue, FishDB.get_species(species).name if cue == "fish" else "", _turn)
	_say.rpc(who, words)


@rpc("authority", "reliable", "call_local")
func _say(who: String, words: String) -> void:
	var actor: NeighbourActor = _actors.get(who)
	if actor != null and neighbours.world.me != null and neighbours.world.me.global_position.distance_squared_to(actor.position) < 15.0 ** 2:
		actor.speak(words)
