class_name SnowFolk
extends Node3D
## The ones who live here, when there's snow. They get hit, say something, and now and then one of
## them throws one back. Neighbours have numbers below HOME, islanders from ISLE down, as in Pastimes.

const BACK := 0.45                   # how often somebody who was hit throws one back
const START := 0.16                  # and starts it, when you walk past with snow in your paws
const AIMS := 0.62                   # how often they hit
const FAR := 15.0
const EVERY := 11.0                  # seconds until the same one throws again
const LOOKS := 7.0                   # how near an animal of snow has to be for a word about it
const HIT := ["Oi. That went down my neck.", "I had just got dry.", "My tea was in that hand.", "Who was that? Was that you?", "Right. Where's my bucket?", "There's snow in my ear."]
const THROWS := ["Mine's bigger.", "That's for Tuesday.", "Hold still.", "I've been saving this one.", "Duck."]
const ANIMAL := ["Is that one meant to be me? The ears are wrong.", "I gave it a biscuit. It didn't want it.", "That %s has got a better hat than I have.", "I said good morning to that %s. Twice.", "I made one of those once. It fell on my foot."]
const MELTS := ["Your %s is leaning. Can I have my broom back?", "There's a carrot by your %s. Is that anybody's?"]

var snow: Snow
var _back: Array = []                # host: [when, who, at whom]
var _threw := {}                     # host: who -> when
var _said := {}
var _tick := 0.0


func reset() -> void:
	_back.clear()
	_threw.clear()
	_said.clear()


## Everybody who lives here and is out and about near a place: [[who, where]].
func around(at: Vector3, far: float) -> Array:
	var out: Array = []
	for id: int in snow.world.neighbours.homes:
		var plan: Dictionary = snow.world.neighbours.homes[id].plan
		var pose_ := NeighbourPose.read(plan)
		if pose_.job not in [NeighbourPose.SLEEP, NeighbourPose.BOAT, NeighbourPose.AFLOAT] and (pose_.at as Vector3).distance_to(at) < far:
			out.append([Pastimes.HOME - id, pose_.at])
	for site: IsleSite in snow.world.isles.sites.values():
		if site.actor == null or site.actor.dining or site.actor.visiting.is_finite():
			continue
		var there: Vector3 = snow.world.play.pastimes.where(Pastimes.ISLE - site.index)
		if there.distance_to(at) < far:
			out.append([Pastimes.ISLE - site.index, there])
	return out


func body(who: int) -> Critter:
	return snow.world.play.pastimes.body(who)


func where(who: int) -> Vector3:
	return snow.world.play.pastimes.where(who) if who > Pastimes.HOME or snow.world.neighbours.homes.has(Pastimes.HOME - who) else Vector3.INF


## Host: this one was hit. By whom, and in how many seconds.
func hit(who: int, by: int, soon: float) -> void:
	_words.rpc(who, 0, randi() % HIT.size(), soon + 0.35)
	if by > 0 and randf() < BACK and Clock.now > float(_threw.get(who, -99.0)) + EVERY * 0.4:
		_back.append([Clock.now + soon + randf_range(1.3, 2.4), who, by])


func _physics_process(delta: float) -> void:
	if not Net.active:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.4
	if snow.world.hosting:
		_begin()
		for row: Array in _back.duplicate():
			if Clock.now >= float(row[0]) or Clock.now < float(row[0]) - 10.0:
				_back.erase(row)
				_throw(row[1], row[2])
	if not Net.dedicated:
		_talk()


## Somebody walks past with snow in their paws, and one of them can't resist.
func _begin() -> void:
	for peer: int in snow.paws:
		var p: Player = snow.world.players.get(peer)
		if p == null or not snow.may(-1, peer) or randf() > START * 0.4:
			continue
		for row: Array in around(Together.where(p), 9.0):
			if Clock.now > float(_threw.get(row[0], -99.0)) + EVERY * 2.0 and snow.lies(row[1]):
				_back.append([Clock.now + 0.2, row[0], peer])
				break


func _throw(who: int, at_whom: int) -> void:
	var p: Player = snow.world.players.get(at_whom)
	var from := where(who)
	if p == null or not from.is_finite() or p.asleep or p.frozen or p.swimming or not snow.may(-1, at_whom):
		return
	var to := Together.where(p)
	if from.distance_to(to) > FAR or from.distance_to(to) < 1.6:
		return
	_threw[who] = Clock.now
	var goal := to + Vector3.UP * randf_range(0.6, 1.1)
	if randf() > AIMS:
		goal += Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)).normalized() * randf_range(0.9, 1.6)
	var way := (to - from).slide(Vector3.UP).normalized()
	var paw := from + Vector3.UP * 1.05 + way * 0.45
	snow.throw(who, paw, Snow.aimed(paw, goal))
	if randf() < 0.5:
		_words.rpc(who, 1, randi() % THROWS.size(), 0.5)


@rpc("authority", "reliable", "call_local")
func _words(who: int, what: int, n: int, soon: float) -> void:
	if Net.dedicated or snow.world.me == null:
		return
	var key := "%d %d" % [who, what]
	if Clock.now < float(_said.get(key, -99.0)) + 6.0:
		return
	_said[key] = Clock.now
	await get_tree().create_timer(soon, false).timeout
	if not Net.active or snow.world.me == null:
		return
	var lines: Array = HIT if what == 0 else THROWS
	say(who, lines[posmod(n, lines.size())])


func say(who: int, line: String) -> void:
	var at := where(who)
	if at.is_finite() and at.distance_to(snow.world.me.global_position) < 24.0:
		snow.world.play.pastimes._say(who, line)


## Once a day somebody near one of the animals has a word about it, for whoever is close enough to hear.
func _talk() -> void:
	var me := snow.world.me
	if me == null or snow.balls.is_empty():
		return
	for row: Dictionary in snow.balls.values():
		if not SnowAnimal.built(row) or (row.at as Vector3).distance_to(me.global_position) > 9.0:
			continue
		for near: Array in around(row.at, LOOKS):
			var key := "%d about" % near[0]
			if int(_said.get(key, 0)) == Clock.day() or (near[1] as Vector3).distance_to(me.global_position) > 7.0:
				continue
			_said[key] = Clock.day()
			var much := Snow.melting()
			if much > SnowAnimal.FLAT:
				continue
			var lines: Array = MELTS if much > SnowAnimal.LEANS else ANIMAL
			var line: String = lines[posmod(Clock.day() + absi(near[0]) + int(row.id), lines.size())]
			if "hat" in line and (row.hat as Array).is_empty():
				line = ANIMAL[1]
			say(near[0], line % SnowLooks.title(row) if "%s" in line else line)
			return


## They draw an arm back and let go, the same moment on every computer.
func pose(_delta: float) -> void:
	for who: Variant in snow._swing:
		if who is int and who < 0:
			var t := Clock.now - float(snow._swing[who])
			var c := body(who) if t < 0.55 and t >= 0.0 else null
			if c != null and c.is_visible_in_tree():
				var s := sin(clampf(t / 0.55, 0.0, 1.0) * PI)
				ClosePose.arm_to(c, 1, c._body.global_transform * Vector3(c.fig.shoulders[1].x + 0.02, 0.86, -0.42), s)
