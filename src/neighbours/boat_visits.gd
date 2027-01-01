class_name BoatVisits
extends Node3D
## Somebody who doesn't live here rows over: alongside when you're out fishing, to the pier
## when you're at home. The host makes the plan, everybody plays it from the shared clock.

const STEP := 0.25
const GAP := Vector2(0.35, 0.75)        # days from one visit to the next
const DAYLIGHT := Vector2(0.06, 0.58)
const AFTER_DARK := 0.16                # and this much later once the bay is lit, with a lamp on the boat
const PACE := 3.0
const BESIDE := 3.7
const AWAY := 54.0                      # where the boat comes from, out of sight
const STILL := 9.0                      # seconds your boat lies still before anybody comes
const STAY := 80.0
const REACH := 6.4

const AT_SEA := ["Room for one more out here?", "I saw a line in the water and thought, that's a nice place to say nothing.",
	"Permission to float next to you.", "I rowed over. It took exactly as long as it looks.", "You found the good water. I'll only use the edge of it."]
const AFLOAT := ["You don't have to talk. The float's doing all the work.", "If yours bites first, I'll say I was looking the other way.",
	"I brought tea. Most of it is on my sleeve.", "I like it out here. Nobody asks what time it is."]
const ROW_HOME := ["That's me. Mind the big ones.", "I'll row home before the sun does.", "Good water, good company. No fish, but I wasn't asking."]
const LEFT_BEHIND := ["Off you go. I'll keep the place warm.", "Go on, I'll never catch up with that."]
const AT_HOME := ["I was passing. It's an island, so that took some doing.", "I came to see how you're getting on. Up, by the look of it.",
	"Don't tidy. I like to see a place in the middle of something.", "I tied up at your pier. I hope that side's for guests."]
const ASHORE := ["I could get used to the sound of your floorboards.", "I'd sit down, but then I'd stay.", "You can hear the whole bay from here."]
const A_MAT := "If there were a mat at your door I'd come by every day."
const A_HOUSE := ["I'm building a house on %s. The roof used to be my boat.", "My house on %s is done. Come and knock."]
const GOODBYE := ["I'd better go. The boat gets ideas when I leave it alone.", "Thank you for having me. You didn't know you were, but still.", "I'll come again. I know the way now."]
const PRESENT := ["I brought you something. It was this or an oar.", "Here. It was in my pocket, and now it's in yours."]
const FULL := "I brought you something, but your pack's as full as my boat. Ask me again."

var neighbours: Neighbours
var visit := {}                         # on the host: who, peer, phase, plan and what's been said
var actor: NeighbourActor
var next := -1.0                        # in days

var _tick := 0.0
var _quiet := {}                        # peer: how long their boat has been lying still
var _rates := {}
var _last := ""


func reset() -> void:
	visit = {}
	next = -1.0
	_quiet.clear()
	_rates.clear()
	_show({})


func send_to(peer: int) -> void:
	if not visit.is_empty():
		_show.rpc_id(peer, _view())


func _view() -> Dictionary:
	return {"who": visit.who, "plan": visit.plan}


@rpc("authority", "reliable", "call_local")
func _show(view: Dictionary) -> void:
	if actor != null and (view.is_empty() or actor.who != view.who):
		actor.queue_free()
		actor = null
	if view.is_empty() or Net.dedicated:
		return
	if actor == null:
		actor = NeighbourActor.new()
		actor.who = view.who
		actor.world = neighbours.world
		actor.plan = view.plan
		actor.luggage = false
		actor.position = NeighbourPose.read(view.plan).at
		add_child(actor)
	actor.plan = view.plan


@rpc("authority", "reliable", "call_local")
func _say(words: String) -> void:
	var me := neighbours.world.me
	if actor != null and me != null and me.global_position.distance_squared_to(actor.position) < 15.0 ** 2:
		actor.speak(words)


func _process(delta: float) -> void:
	if not Net.active:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = STEP
	if not neighbours.world.hosting:
		return
	_watch_boats()
	if visit.is_empty():
		_set_out()
	else:
		_carry_on()


func _watch_boats() -> void:
	var yard := neighbours.world.shipyard
	for peer: int in neighbours.world.players:
		var ship := yard.aboard(peer)
		var calm := ship != null and ship is not Crumpet and ship is not Balloon and ship.berth == Ship.Berth.FREE and ship.at_surface() and ship.motion.length_squared() < 1.4
		_quiet[peer] = float(_quiet.get(peer, 0.0)) + STEP if calm else 0.0


func _set_out() -> void:
	var day := Clock.now / Clock.DAY
	if next < 0.0:
		next = day + randf_range(0.10, 0.30)
	if day < next or Clock.part() < DAYLIGHT.x or Clock.part() > DAYLIGHT.y + (AFTER_DARK if neighbours.world.bay.step >= 5 else 0.0) or neighbours.world.weather.is_raining():
		return
	next = day + 0.02                   # nobody to visit: look again in a while
	var peers := neighbours.world.players.keys()
	peers.shuffle()
	for peer: int in peers:
		var p: Player = neighbours.world.players[peer]
		if p.frozen or p.asleep:
			continue
		if _to_sea(peer) or _to_pier(peer, p):
			next = day + randf_range(GAP.x, GAP.y)
			_thanks_reset()
			return


func _thanks_reset() -> void:
	neighbours.houses.meet(visit.who)
	visit.thanked = {}
	visit.turn = randi() % 64
	_last = visit.who
	_publish()


## Out on the water or at somebody's place, so not at home.
func away(who: String) -> bool:
	return actor != null and actor.who == who or not visit.is_empty() and visit.who == who


func _someone() -> String:
	var here := neighbours.homes.values().map(func(h: Dictionary) -> String: return h.who) + neighbours.world.bay.folk.out()
	var free := NeighbourPeople.PEOPLE.keys().filter(func(who: String) -> bool: return not who in here and who != _last)
	return free.pick_random() if not free.is_empty() else NeighbourPeople.PEOPLE.keys().pick_random()


## Out on the water: a place beside your boat, and a clear way there.
func _to_sea(peer: int) -> bool:
	if float(_quiet.get(peer, 0.0)) < STILL:
		return false
	var ship := neighbours.world.shipyard.aboard(peer)
	if neighbours.world.cafe.afloat.open_on(ship):
		return false                       # there's a restaurant on it: they come as guests
	for side: float in ([1.0, -1.0] if randf() < 0.5 else [-1.0, 1.0]):
		var out := ship.global_basis.x * side
		var to := ship.global_position + out * BESIDE
		var from := _clear_way(to, out, neighbours.world.players[peer])
		if from.is_finite():
			visit = {"who": _someone(), "peer": peer, "phase": "rowing", "ship": ship.id, "beside": ship.global_position}
			visit.plan = _row(from, to, -ship.global_basis.z * 0.55 - out)      # turned towards you
			return true
	return false


## The start of a straight row to `to`, best where nobody is looking.
func _clear_way(to: Vector3, side: Vector3, p: Player) -> Vector3:
	var ahead := -p.look_basis().z
	var ways: Array[Vector3] = []
	for i in 16:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
		if dir.dot(side) > -0.15:
			ways.append(dir)
	ways.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.dot(ahead) < b.dot(ahead))
	for dir in ways:
		if _open(to, to + dir * AWAY):
			return to + dir * AWAY
	return Vector3.INF


func _open(a: Vector3, b: Vector3) -> bool:
	var world := neighbours.world
	var steps := ceili(a.distance_to(b) / 2.4)
	for i in steps + 1:
		var at := a.lerp(b, float(i) / steps)
		if Vector2(at.x, at.z).length() > SeaMap.EDGE - 4.0 or world.terrain.height(at.x, at.z) > -0.7:
			return false
		if absf(at.x) < 3.4 and at.z < Scenery.PIER_START and at.z > Scenery.PIER_END - 2.0 or at.distance_squared_to(world.bay.moored_at()) < 16.0:
			return false
		var c := NeighbourRoom.cell_at(Vector3(at.x, 0.8, at.z))
		for side: Vector3i in [Vector3i.ZERO] + Pieces.DIRS:
			if world.base.slots.has(Base.key(c + side, 0)) or world.base.slots.has(Base.key(c + side, 1)):
				return false
	return true


func _row(from: Vector3, to: Vector3, face: Vector3) -> Dictionary:
	return NeighbourPose.make({"points": PackedVector3Array([from, to]), "doors": {}}, NeighbourPose.BOAT, 0, face, PACE)


## At home: tie up at the pier and walk over to you.
func _to_pier(peer: int, p: Player) -> bool:
	if p.swimming or neighbours.world.shipyard.aboard(peer) != null or neighbours.world.base.is_wet(p.eye()):
		return false
	var goal := _next_to(p)
	if not goal.is_finite():
		return false
	var berth := neighbours._berth(goal)
	if berth.is_empty():
		return false
	var dock: Vector3 = berth.dock
	var from: Vector3 = berth.sea
	var far := from + (from - dock).normalized() * (AWAY - 14.0)
	if _open(from, far):
		from = far
	visit = {"who": _someone(), "peer": peer, "phase": "landing", "pier": berth.pier, "dock": dock, "sea": from}
	visit.plan = _row(from, dock, Vector3.FORWARD)
	return true


func _next_to(p: Player) -> Vector3:
	var at := neighbours.world.isles.player_pos(p)
	var c := NeighbourRoom.cell_at(at + Vector3.UP * 0.2)
	var best := Vector3.INF
	for dir: Vector3i in [Vector3i.ZERO] + Pieces.DIRS:
		var spot := neighbours.walk.stand(c + dir)
		if spot.is_finite() and spot.distance_to(at) > 0.9 and spot.distance_to(at) < 4.2 and (not best.is_finite() or spot.distance_to(at) < best.distance_to(at)):
			best = spot
	return best


func _carry_on() -> void:
	var plan: Dictionary = visit.plan
	var done := NeighbourPose.finished(plan)
	var at: Vector3 = NeighbourPose.read(plan).at
	var p: Player = neighbours.world.players.get(visit.peer)
	match String(visit.phase):
		"rowing", "beside":
			var ship: Ship = neighbours.world.shipyard.ships.get(visit.ship)
			if ship == null or p == null or ship.global_position.distance_to(visit.beside) > 12.0 or ship.rider(visit.peer) < 0:
				_say.rpc(_pick(LEFT_BEHIND))
				_head_home(at)
			elif visit.phase == "rowing" and done:
				_stay("beside", NeighbourPose.still(at, NeighbourPose.AFLOAT, 0, plan.face), AT_SEA)
			elif visit.phase == "beside":
				_chatter(AFLOAT)
				if Clock.now > visit.until:
					_say.rpc(_pick(ROW_HOME))
					_head_home(at)
		"landing":
			if done:
				var trail := _toward(visit.pier, p)
				if trail.is_empty():
					trail = {"points": PackedVector3Array([visit.pier]), "doors": {}}
				_walk(trail, p)
				visit.phase = "walking"
				visit.planned = Clock.now
				_publish()
		"walking":
			neighbours._plan_doors(plan, at)
			# You've moved on since they tied up: they come to where you are now.
			var points: PackedVector3Array = plan.points
			if p != null and Clock.now - float(visit.get("planned", 0.0)) > 1.2 \
				and neighbours.world.isles.player_pos(p).distance_to(points[-1]) > 3.5:
				var trail := _toward(at, p)
				if not trail.is_empty():
					_walk(trail, p)
					_publish()
				visit.planned = Clock.now
			elif done or p != null and neighbours.world.isles.player_pos(p).distance_to(at) < NeighbourLead.GAP + 1.2:
				_stay("ashore", plan, AT_HOME)
		"ashore":
			_chatter(_about_home(p))
			_keep_near(p, at, plan)
			if Clock.now > visit.until or p == null or float(visit.get("lost", 0.0)) > 20.0:
				_say.rpc(_pick(GOODBYE))
				var trail := neighbours.walk.route(at, visit.pier)
				if trail.is_empty():
					trail = {"points": PackedVector3Array([at, visit.pier]), "doors": {}}
				_walk(trail, null)
				visit.phase = "back"
				_publish()
		"back":
			neighbours._plan_doors(plan, at)
			if done:
				visit.phase = "leaving"
				visit.plan = _row(visit.dock, visit.sea, Vector3.FORWARD)
				_publish()
		"leaving":
			if done:
				visit = {}
				_show.rpc({})


## A way from `from` to beside the player, or {}.
func _toward(from: Vector3, p: Player) -> Dictionary:
	if p == null:
		return {}
	var lead := neighbours.company.lead
	var foot := lead.footing(p)
	var trail := neighbours.walk.route(from, foot) if foot.is_finite() else {}
	if trail.is_empty():
		var goal := _next_to(p) if not p.swimming else Vector3.INF
		trail = neighbours.walk.route(from, goal) if goal.is_finite() else {}
		return trail
	return NeighbourLead.short_of(trail, NeighbourLead.GAP)


## Ashore they keep you company, a step behind, the way residents do on a walk.
func _keep_near(p: Player, at: Vector3, plan: Dictionary) -> void:
	if p == null or Clock.now < float(visit.get("errand", 0.0)):      # buying something at the stand
		return
	var lead := neighbours.company.lead
	lead.track(p)
	if not lead.footing(p).is_finite() or neighbours.world.isles.player_pos(p).distance_to(at) > 30.0:
		visit.lost = float(visit.get("lost", 0.0)) + STEP
		return
	visit.lost = 0.0
	if lead.making_way(plan, at, p):
		return
	# Until you've said hello you may walk up to them as close as you like.
	var next := lead.give_way(p, at, visit, NeighbourPose.VISIT) if visit.thanked.has(p.id) else {}
	if next.is_empty() and not NeighbourPose.finished(plan) and absf(Clock.now - float(visit.get("planned", 0.0))) < 0.45:
		return
	neighbours._plan_doors(plan, at)
	var current: Dictionary = plan if int(plan.get("lead", 0)) == p.id else {}
	if next.is_empty():
		next = lead.follow(p, at, neighbours.company.with(p.id).size(), current, NeighbourPose.VISIT)
	if next.is_empty():
		return
	next.lead = p.id
	next.moored = visit.dock
	visit.plan = next
	visit.planned = Clock.now
	_publish()


## The boat stays tied up while they walk.
func _walk(trail: Dictionary, p: Player) -> void:
	var points: PackedVector3Array = trail.points
	var face := (neighbours.world.isles.player_pos(p) - points[-1]).slide(Vector3.UP) if p != null else Vector3.BACK
	visit.plan = NeighbourPose.make(trail, NeighbourPose.VISIT, 0, face)
	visit.plan.moored = visit.dock


func _stay(phase: String, plan: Dictionary, hello: Array) -> void:
	visit.phase = phase
	visit.plan = plan
	visit.until = Clock.now + STAY
	visit.more = Clock.now + randf_range(22.0, 34.0)
	_publish()
	_say.rpc(_pick(hello))


func _chatter(lines: Array) -> void:
	if Clock.now < visit.more:
		return
	visit.more = Clock.now + randf_range(24.0, 38.0)
	_say.rpc(_pick(lines))


func _pick(lines: Array) -> String:
	visit.turn += 1
	return lines[posmod(visit.turn, lines.size())]


## Something about what stands around you, in their own words if they have any.
func _about_home(p: Player) -> Array:
	var lines := ASHORE.duplicate()
	if neighbours.homes.size() < Neighbours.LIMIT:
		lines.append(A_MAT)
	lines.append(A_HOUSE[int(neighbours.houses.done(visit.who))] % neighbours.houses.island(visit.who))
	if p != null:
		var mine: Dictionary = NeighbourWords.LINES[visit.who]
		for piece: Base.Piece in neighbours.world.base.pieces.values():
			if mine.has(piece.kind) and piece.pos.distance_squared_to(p.global_position) < 18.0 ** 2:
				lines.append(NeighbourWords.line(visit.who, piece.kind, "", visit.turn))
				break
	return lines


func _head_home(at: Vector3) -> void:
	var out: Vector3 = (at - Vector3(visit.beside)).slide(Vector3.UP).normalized()
	var to := at + out * AWAY
	for i in 12:
		var dir := out.rotated(Vector3.UP, TAU * i / 12.0)
		if _open(at, at + dir * AWAY):
			to = at + dir * AWAY
			break
	visit.phase = "leaving"
	visit.plan = _row(at, to, out)
	_publish()


func _publish() -> void:
	_show.rpc(_view())


# ------------------------------------------------------------------ talking

## What the hands say when we look at them. From a boat too.
func hands(p: Player) -> String:
	if actor == null or actor.critter == null or p.swimming or actor.position.distance_squared_to(p.global_position) > (REACH + 2.0) ** 2:
		return ""
	var pose := NeighbourPose.read(actor.plan)
	var wide := 1.6 if pose.job == NeighbourPose.AFLOAT else NeighbourLead.aim(actor.plan, p.id)
	if pose.job == NeighbourPose.BOAT or not neighbours.world.isles.looks_at(p, pose.at, 1.3, REACH, wide, false):
		return ""
	if Controls.tapped("interact"):
		var gift: String = NeighbourPeople.PEOPLE[actor.who].parcel
		var fish := "" if Save.bag.is_empty() else str(FishDB.get_species(int(Save.bag[-1].species)).get("id", ""))
		_hello.rpc_id(1, fish, Save.room_for({gift: 1}))
	return "E  Talk to %s" % NeighbourPeople.PEOPLE[actor.who].name


@rpc("any_peer", "reliable", "call_local")
func _hello(fish: String, room: bool) -> void:
	if not multiplayer.is_server() or visit.is_empty():
		return
	var peer := Net.sender()
	var p: Player = neighbours.world.players.get(peer)
	var now := Time.get_ticks_msec()
	if p == null or p.frozen or p.asleep or now < int(_rates.get(peer, 0)):
		return
	_rates[peer] = now + 700
	var pose := NeighbourPose.read(visit.plan)
	if pose.job == NeighbourPose.BOAT or neighbours.world.isles.player_pos(p).distance_to(pose.at) > REACH + 1.5:
		return
	if visit.has("until"):
		visit.until = minf(maxf(visit.until, Clock.now + 22.0), visit.get_or_add("latest", Clock.now + STAY * 2.0))
		visit.more = Clock.now + 26.0
	visit.nose = -5.0                   # and they don't step aside in the middle of it
	if not visit.thanked.has(peer):
		if not room:
			_say.rpc(FULL)
			return
		visit.thanked[peer] = true
		neighbours.world.base._give.rpc_id(peer, {NeighbourPeople.PEOPLE[visit.who].parcel: 1})
		neighbours.talk.friend(peer, visit.who)
		_say.rpc(_pick(PRESENT))
		return
	var cues: Array = ["intro", "idle", "work", "evening" if Clock.part() > 0.42 else "day"]
	var known := FishDB.LIST.filter(func(f: Dictionary) -> bool: return not fish.is_empty() and f.get("id", "") == fish)
	if not known.is_empty():
		cues.append("fish")
	visit.turn += 1
	var cue: String = cues[posmod(visit.turn, cues.size())]
	_say.rpc(NeighbourWords.line(visit.who, cue, str(known[0].name).to_lower() if cue == "fish" else "", visit.turn))
