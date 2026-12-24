class_name Pastimes
extends Node3D
## The ones who live here do these things too when nobody asked. On a fine afternoon one flies a
## kite at the beach and one skips stones, and in the evening somebody plays by their fire and is
## glad of company. Who does what follows from the day, so every computer sees the same.

const KITES := "kite"
const STONES := "skip"
const MUSIC := "flute"
const ISLE := -10                      # keys: islanders from here down, neighbours far below
const HOME := -1000
const THROW_EVERY := 8.5
const EVENING := [Tunes.SLOW, 0, Tunes.LULLABY, 1]
const SHORE := [Vector2(-4.5, -25.0), Vector2(5.5, -26.0), Vector2(-7.5, -25.5), Vector2(9.0, -25.0), Vector2(3.5, -23.5), Vector2(-12.0, -26.0)]
const WORDS := {
	KITES: ["The wind does all the work. I only hold on.", "You want one too? Two sheets of note paper, a stick and some string.", "If yours comes close to mine they'll play. Just wait."],
	STONES: ["Any flat stone will do. Look low over the water and wait for the ring.", "Seven is good. I had nine once, and nobody was looking.", "The sea keeps most of them. Now and then it throws one back."],
	MUSIC: ["Sit down. If you have something to play, join in, it fits by itself.", "A reed and three bits of fibre, that's all this is.", "I only know five songs. They're enough for an evening."],
}
const GLAD := ["Oh, there you are. That sounds much better.", "Now it's a song.", "I hoped somebody would."]
const DINERS := ["Music with supper. I may stay a while.", "My foot has started without me.", "Whoever that is, they can come every day."]

var play: Play
var _doing := {}                       # key -> what
var _tick := 0.0
var _slots := {}                       # key -> the last throw
var _said := {}                        # key and what -> day
var _glad := {}
var _turn := {}                        # key -> which way they look
var _dined := {}
var _wishes := {}                      # key -> [song, since] heard before we knew they play


func _ready() -> void:
	name = "Pastimes"
	Net.ended.connect(func(_why: String) -> void: reset())


func reset() -> void:
	for key: int in _doing.keys():
		_stop(key)
	_doing.clear()
	_slots.clear()
	_said.clear()
	_glad.clear()
	_turn.clear()
	_dined.clear()
	_wishes.clear()


# ------------------------------------------------------------------ who they are

func _site(key: int) -> IsleSite:
	return play.world.isles.sites.get(ISLE - key) if key > HOME and key <= ISLE else null


func body(key: int) -> Critter:
	var site := _site(key)
	if site != null:
		return site.actor.critter if site.actor != null else null
	var actor: NeighbourActor = play.world.neighbours.actors.get(HOME - key)
	return actor.critter if actor != null else null


func where(key: int) -> Vector3:
	var site := _site(key)
	if site != null:
		# Far away their body stands still. Their day goes on, and says where they are.
		return site.actor.position if site.actor.critter != null and site.actor.critter.visible else site.actor.schedule(Clock.now).at
	var record: Dictionary = play.world.neighbours.homes.get(HOME - key, {})
	return NeighbourPose.read(record.plan).at if not record.is_empty() else Vector3.INF


func plays(key: int) -> bool:
	return _doing.get(key, "") == MUSIC


## A body that's busy with one of these, so it doesn't dance as well.
func busy(c: Critter) -> bool:
	return _doing.keys().any(func(key: int) -> bool: return body(key) == c)


## Host: this neighbour is out with a kite or stones.
func at_play(id: int) -> bool:
	return _doing.has(HOME - id)


## What an islander does instead of what they usually do now. "" for nothing special.
func of_islander(index: int) -> String:
	return _doing.get(ISLE - index, "")


func of_neighbour(actor: NeighbourActor) -> String:
	for id: int in play.world.neighbours.actors:
		if play.world.neighbours.actors[id] == actor:
			return _doing.get(HOME - id, "")
	return ""


# ------------------------------------------------------------------ what there is to do today

static func fine(world: World) -> bool:
	return not world.weather.is_raining() and Clock.part() > 0.36 and Clock.part() < 0.53


## An islander's plan for this hour of this day.
func _isle_plan(site: IsleSite) -> String:
	if site.actor == null or site.actor.dining or site.actor.visiting.is_finite() or not site.actor.walk_plan.is_empty():
		return ""
	var pose_: Dictionary = site.actor.schedule(Clock.now)
	if not (pose_.move as Vector3).is_zero_approx():
		return ""
	var turn := posmod(Clock.day() + site.index * 2, 5)
	if pose_.job == 2 and fine(play.world):
		return KITES if turn == 0 else (STONES if turn == 3 else "")
	if pose_.job == 3:
		return MUSIC if turn in [1, 4] else ""
	return ""


## Neighbours: what their plan says, and in the evening one of those by a fire takes out a flute.
func _home_plan(id: int) -> String:
	var village := play.world.neighbours
	var pose_ := NeighbourPose.read(village.homes[id].plan)
	if pose_.moving or village.homes[id].get("leaving", false):
		return ""
	if pose_.job in [KITES, STONES]:
		return pose_.job
	if pose_.job == NeighbourPose.FIRE and Clock.part() > 0.57:
		var ids := village.homes.keys()
		ids.sort()
		return MUSIC if ids[posmod(Clock.day() + 1, ids.size())] == id else ""
	return ""


## Host, from Neighbours._choose: an errand for a fine afternoon, {at, job, face} or {}.
func errand(id: int, stage: String) -> Dictionary:
	if stage != "visit" and (stage != "tank" or play.world.neighbours.homes.size() < 3) or not fine(play.world):
		return {}
	var village := play.world.neighbours
	var ids := village.homes.keys()
	ids.sort()
	var mine := posmod(ids.find(id) + Clock.day(), maxi(2, ids.size()))        # alone it's one today and the other tomorrow
	var job := KITES if mine == 0 else (STONES if mine == 1 else "")
	if job.is_empty():
		return {}
	var record: Dictionary = village.homes[id]
	var from: Vector3 = NeighbourPose.read(record.plan).at
	if NeighbourPose.read(record.plan).job == job:
		return {"at": from, "job": job, "face": record.plan.face}
	var spots: Array[Vector3] = []
	for i in 24:
		var a := TAU * (i % 12) / 12.0 + 0.2
		var near := (record.at as Vector3) + Vector3(cos(a), 0, sin(a)) * (9.0 if i < 12 else 16.0)
		spots.append(near)
	for at: Vector2 in SHORE:
		spots.append(Vector3(at.x, 0, at.y))
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
	var tries := 0
	for spot: Vector3 in spots:
		var high := play.world.terrain.height(spot.x, spot.z)
		if high < 0.42 or high > 1.5 or spot.distance_to(from) > 60.0:
			continue
		var stand := village.walk.stand(NeighbourRoom.cell_at(Vector3(spot.x, high + 0.1, spot.z)))
		if not stand.is_finite():
			continue
		var sea := sea_way(stand)
		if sea == Vector3.ZERO or village.homes.keys().any(func(o: int) -> bool: return o != id and (village.homes[o].plan.points[-1] as Vector3).distance_to(stand) < 2.5):
			continue
		tries += 1
		if tries > 4:
			break
		if not village.walk.route(from, stand).is_empty():
			return {"at": stand, "job": job, "face": sea}
	return {}


## Which way the open water is from here, or ZERO when it's too far for a stone.
func sea_way(at: Vector3) -> Vector3:
	var sum := Vector3.ZERO
	for i in 16:
		var dir := Vector3(sin(TAU * i / 16.0), 0, cos(TAU * i / 16.0))
		var open := true
		for far: float in [7.0, 10.0, 15.0]:
			var q := at + dir * far
			open = open and play.world.terrain.height(q.x, q.z) < -0.4 and play.world.base.is_wet(Vector3(q.x, -0.4, q.z))
		if open:
			sum += dir
	return sum.normalized() if sum.length() > 0.5 else Vector3.ZERO


# ------------------------------------------------------------------ every half second

func _physics_process(delta: float) -> void:
	if not Net.active:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	for site: IsleSite in play.world.isles.sites.values():
		_does(ISLE - site.index, _isle_plan(site))
	for id: int in play.world.neighbours.homes:
		_does(HOME - id, _home_plan(id))
	for key: int in _doing.keys():
		if key <= HOME and not play.world.neighbours.homes.has(HOME - key):
			_stop(key)
	if not Net.dedicated:
		_talk()


func _does(key: int, what: String) -> void:
	if what != _doing.get(key, ""):
		_stop(key)
		if what:
			_doing[key] = what
	var turn := absi(key) + Clock.day()
	match what:
		MUSIC:
			var song: int = EVENING[turn % EVENING.size()]
			# All evening the same song from the same moment, whoever looks at it and whenever.
			var since := Tunes.start(song, (floorf(Clock.now / Clock.DAY) + 0.54) * Clock.DAY)
			play.band.neighbour(key, PlayThings.FLUTE, song, since, body(key))
			if _wishes.has(key):
				play.band.on[key].song = _wishes[key][0]
				play.band.on[key].since = _wishes[key][1]
				_wishes.erase(key)
		KITES:
			play.kites.neighbour(key, turn % KiteLooks.NAMES.size(), (turn * 5 + 1) % KiteLooks.COLOURS.size(), Clock.now)


## Somebody in their song took another one, and we hadn't noticed yet that they play.
func wish(key: int, song: int, since: float) -> void:
	_wishes[key] = [song, since]


func _stop(key: int) -> void:
	match _doing.get(key, ""):
		MUSIC: play.band.neighbour_stops(key)
		KITES: play.kites.neighbour_stops(key)
	_doing.erase(key)
	_slots.erase(key)
	_turn.erase(key)


## A word about it for whoever comes close, once a day. And they're glad when you join in.
func _talk() -> void:
	var me := play.world.me
	if me == null:
		return
	for key: int in _doing:
		var c := body(key)
		if c == null or not c.is_visible_in_tree():
			continue
		var what: String = _doing[key]
		var far := where(key).distance_to(me.global_position)
		var tag := "%d%s" % [key, what]
		if far < 5.0 and int(_said.get(tag, 0)) != Clock.day():
			_said[tag] = Clock.day()
			_say(key, WORDS[what][posmod(Clock.day() + absi(key), WORDS[what].size())])
		elif what == MUSIC and far < 7.0 and play.band.playing(me.id) and int(_glad.get(key, 0)) != Clock.day() and Clock.now - play.band.on[me.id].began > 5.0:
			_glad[key] = Clock.day()
			_say(key, GLAD[posmod(Clock.day() + absi(key), GLAD.size())])
	for id: int in play.world.cafe.view.actors:
		var guest: NeighbourActor = play.world.cafe.view.actors[id]
		if not _dined.has(id) and guest.visible and not guest.plan.is_empty() and guest.plan.job == NeighbourPose.SIT and guest.critter != null and guest.critter.sitting:
			var it := play.band.music_at(guest.position, Listeners.REACH)
			if it != null and Clock.now - it.began > 6.0 and it.key > 0:
				_dined[id] = true
				guest.speak(DINERS[posmod(id, DINERS.size())])


func _say(key: int, line: String) -> void:
	var site := _site(key)
	if site != null:
		site.actor.say(line)
	elif play.world.neighbours.actors.has(HOME - key):
		play.world.neighbours.actors[HOME - key].speak(line)


# ------------------------------------------------------------------ how it looks

func pose(delta: float) -> void:
	for key: int in _doing:
		var c := body(key)
		if c == null or not c.is_visible_in_tree():
			continue
		match _doing[key]:
			KITES:
				var f: Kites.Flight = play.kites.up.get(key)
				if f != null and f.ready:
					var way := (f.at - f.from) * Vector3(1, 0, 1)
					_face(key, atan2(-way.x, -way.z), delta)
					c.head.rotation.x = 0.40
			STONES:
				_skip(key, c, delta)


## They look at what they do, unless somebody stands right beside them.
func _face(key: int, turn: float, delta: float) -> void:
	var owner_: Node3D = _site(key).actor if _site(key) != null else play.world.neighbours.actors.get(HOME - key)
	var me := play.world.me
	if owner_ == null or me != null and me.global_position.distance_to(owner_.global_position) < 2.6:
		_turn.erase(key)
		return
	_turn[key] = lerp_angle(float(_turn.get(key, owner_.rotation.y)), turn, 1.0 - exp(-4.0 * delta))
	owner_.rotation.y = _turn[key]


## One stone after another, all from the world's time.
func _skip(key: int, c: Critter, delta: float) -> void:
	var at := where(key)
	var t := Clock.now + absi(key) * 1.7
	var slot := floori(t / THROW_EVERY)
	var part := t - slot * THROW_EVERY
	if not _slots.has(key):
		_slots[key] = [slot, sea_way(at)]
	var sea: Vector3 = _slots[key][1]
	if sea == Vector3.ZERO:
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([slot, key])
	var yaw := atan2(-sea.x, -sea.z) + dice.randf_range(-0.25, 0.25)
	_face(key, yaw - 0.35, delta)
	# Draws back, throws low from the side, and watches it go.
	var back := smoothstep(0.3, 1.1, part) * (1.0 - smoothstep(1.35, 1.5, part))
	var out := smoothstep(1.35, 1.5, part) * (1.0 - smoothstep(1.9, 2.5, part))
	var side := c.fig.shoulders[1].x
	if back + out > 0.01:
		var paw := Vector3(side + 0.24, 0.44, 0.16).lerp(Vector3(side - 0.10, 0.46, -0.52), out / (back + out))
		ClosePose.arm_to(c, 1, c._body.global_transform * paw, minf(1.0, back + out))
		c._body.rotation.y = -0.45 * back + 0.35 * out
	elif part < 2.7:
		PlayPose.let_go(c)
	if part >= 1.42 and _slots[key][0] != slot:
		_slots[key][0] = slot
		var points := play.stones.throw(at + Vector3.UP * 1.25, yaw, -0.10, dice.randf_range(0.55, 0.97), dice.randf(), key)
		if part < 2.0 and not points.is_empty():
			play.stones.show_throw(key, points, Stones.End.SINKS, Clock.now)
