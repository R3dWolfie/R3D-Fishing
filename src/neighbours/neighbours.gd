class_name Neighbours
extends Node3D
## The neighbours who come by every day, one for each welcome mat. In the morning they row over from
## their own house (NeighbourHouses), spend the day with you and row home when it gets dark.

signal notice(text: String)
signal plans_changed

const LIMIT := 8
const STEP := 0.12
const NEAR := 4.6
const CHAT_SECONDS := 13.0
const PIER := Vector3(0, Pieces.DATUM, -45)
const BEACH := Vector3(0, 0.8, -25)
const DAWN := 0.035               # they row over from here on
const LATE := 0.46                # and not anymore after this
const DUSK := 0.70                # when they go home
const PIER_SPOTS := [-15, -16, -14, -17, -13, -18, -12, -19, -11, -20, -10]

var world: World
var rooms := NeighbourRoom.new()
var walk := NeighbourWalk.new()
var talk := NeighbourTalk.new()
var visits := BoatVisits.new()
var company := NeighbourCompany.new()
var houses := NeighbourHouses.new()
var homes: Dictionary = {}
var invitations: Dictionary = {}
var known: Dictionary = {}
var actors: Dictionary = {}
var checks: Dictionary = {}

var _check_queue: Array[int] = []
var _check_at := 0
var _index_dirty := true
var _layout := 0
var _tick := 0.0
var _round := 0
var _doors: Dictionary = {}
var _parcels: Dictionary = {}
var _built: Dictionary = {}
var _visit_pick := 0


func _ready() -> void:
	rooms.base = world.base
	walk.room = rooms
	talk.neighbours = self
	talk.name = "Talk"
	add_child(talk)
	visits.neighbours = self
	visits.name = "Visits"
	add_child(visits)
	company.setup(self)
	houses.neighbours = self
	houses.name = "Houses"
	add_child(houses)
	Net.left.connect(func(peer: int, _who: String) -> void: company.forget(peer))


func reset() -> void:
	talk.reset()
	visits.reset()
	company.reset()
	houses.reset()
	for actor: NeighbourActor in actors.values():
		actor.queue_free()
	for parcel: Node3D in _parcels.values():
		parcel.queue_free()
	actors.clear()
	_parcels.clear()
	homes.clear()
	known.clear()
	checks.clear()
	invitations.clear()
	_doors.clear()
	_built.clear()
	_round = 0
	layout_changed()


func layout_changed() -> void:
	_layout += 1
	rooms.dirty = true
	_index_dirty = true
	walk.clear()
	checks.clear()


func save_state() -> Dictionary:
	return {"homes": homes, "invitations": invitations, "plans": known.keys(), "journal": talk.journal, "doors": _doors, "houses": houses.met}


func load_state(data: Dictionary) -> void:
	invitations = data.get("invitations", {})
	talk.journal = data.get("journal", {})
	_doors = data.get("doors", {})
	_learned(data.get("plans", []))
	var old: Dictionary = data.get("homes", {})
	for id: int in old:
		var record: Dictionary = old[id]
		if homes.size() == LIMIT:
			break
		if NeighbourPeople.PEOPLE.has(record.get("who", "")) and not record.get("plan", {}).is_empty():
			_receive(id, record)
	houses.load_state(data.get("houses", {}))
	# Whoever lived in a room of yours before there were houses starts on one now.
	for record: Dictionary in homes.values():
		if not record.leaving:
			houses.meet(record.who)
	layout_changed()


func send_to(peer: int, raw: Dictionary) -> void:
	for id: int in homes:
		_receive.rpc_id(peer, id, public(homes[id]))
	_learned.rpc_id(peer, known.keys())
	houses.send_to(peer)
	visits.send_to(peer)
	talk.join(peer, raw)


func knows(kind: String) -> bool:
	return not NeighbourPeople.reward_piece(kind) or known.has(kind)


func learn(kind: String) -> void:
	if not known.has(kind):
		_learned.rpc(known.keys() + [kind])


@rpc("authority", "reliable", "call_local")
func _learned(plans: Array) -> void:
	known.clear()
	for kind: String in plans:
		if NeighbourPeople.reward_piece(kind) and Pieces.LIST.has(kind):
			known[kind] = true
	plans_changed.emit()


func public(record: Dictionary) -> Dictionary:
	return {"who": record.who, "mat": record.mat, "at": record.at, "plan": record.plan,
		"welcome": record.get("welcome", ""), "parcel": record.get("parcel", ""), "leaving": record.get("leaving", false), "out": record.get("out", false)}


@rpc("authority", "reliable", "call_local")
func _receive(id: int, view: Dictionary) -> void:
	if view.is_empty():
		homes.erase(id)
		if actors.has(id):
			actors[id].queue_free()
			actors.erase(id)
		_set_parcel(id, "", Vector3.ZERO)
		return
	if not world.hosting or not homes.has(id):
		homes[id] = view
	if not Net.dedicated:
		var actor: NeighbourActor = actors.get(id)
		if actor == null:
			actor = NeighbourActor.new()
			actor.who = view.who
			actor.world = world
			actor.luggage = false
			actor.plan = view.plan
			actor.position = NeighbourPose.read(view.plan).at
			add_child(actor)
			actors[id] = actor
		else:
			actor.plan = view.plan
		_set_parcel(id, view.get("parcel", "") if view.mat > 0 else "", view.at)


func _set_parcel(id: int, item: String, at: Vector3) -> void:
	var parcel: Node3D = _parcels.get(id)
	if item.is_empty():
		if parcel != null:
			parcel.queue_free()
			_parcels.erase(id)
		return
	if parcel == null:
		parcel = NeighbourLooks.prop("parcel")
		add_child(parcel)
		_parcels[id] = parcel
	parcel.position = at + Vector3(0.08, 0.24, 0.0)
	parcel.rotation.y = float(id % 7) * 0.3
	parcel.scale = Vector3.ONE * 0.69


func publish(id: int) -> void:
	# Their boat stays tied up for as long as they're here.
	if homes.has(id) and homes[id].has("dock") and not homes[id].get("out", false) and not homes[id].plan.job in [NeighbourPose.BOAT, NeighbourPose.AFLOAT]:
		homes[id].plan["moored"] = homes[id].dock
	_receive.rpc(id, public(homes[id]) if homes.has(id) else {})


func _process(delta: float) -> void:
	if not Net.active:
		return
	_tick -= delta
	if _tick > 0:
		return
	_tick = STEP
	if not Net.dedicated and _round % 3 == 0:
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			for actor: NeighbourActor in actors.values():
				var pose := NeighbourPose.read(actor.plan)
				var at: Vector3 = pose.at
				actor.show_near(camera.global_position.distance_squared_to(at) < 58.0 ** 2 and not actor.plan.get("away", false))
	_round += 1
	if not world.hosting:
		return
	_service_doors()
	company.tick(STEP)
	world.base.stand.buyers.tick()
	if _index_dirty:
		rooms.index()
		_check_queue.clear()
		for p: Base.Piece in rooms.kinds.get(NeighbourPeople.MAT, []):
			_check_queue.append(p.id)
		_check_queue.sort()
		_check_at = 0
		for mat: int in invitations.keys():
			if not world.base.pieces.has(mat):
				invitations.erase(mat)
		_rehome()
		_index_dirty = false
	for i in 2:
		if _check_at >= _check_queue.size():
			break
		var mat := _check_queue[_check_at]
		_check_at += 1
		check_room(mat)
	if not homes.is_empty():
		var ids := homes.keys()
		_step(ids[_round % ids.size()])
	if _round % 3 == 0 and homes.size() < LIMIT:
		_admit()


func home_at(mat: int) -> int:
	for id: int in homes:
		if int(homes[id].mat) == mat:
			return id
	return 0


func check_room(mat: int) -> Dictionary:
	var p: Base.Piece = world.base.pieces.get(mat)
	if p == null or p.kind != NeighbourPeople.MAT:
		return {"why": "The mat is gone"}
	if not checks.has(mat):
		checks[mat] = _around(p)
	return checks[mat]


## What's behind the mat: a room if there is one. If not, the place where it lies will do.
func _around(mat: Base.Piece, fresh := false) -> Dictionary:
	var room := rooms.inspect(mat, fresh)
	if room.why.is_empty():
		return room
	return {"why": "", "yard": true, "score": 0, "entry_cell": NeighbourRoom.cell_at(mat.pos), "entry": mat.pos, "cells": {}, "bed": 0,
		"light": 0, "seat": 0, "lights": [], "plants": false, "windows": 0, "paint": false, "stairs": false, "pod": false, "cave": false, "high": false, "view": false}


func home_room(record: Dictionary) -> Dictionary:
	return check_room(record.mat)


func _rehome() -> void:
	for id: int in homes:
		var record: Dictionary = homes[id]
		if record.leaving or world.base.pieces.has(record.mat):
			continue
		var before: int = record.mat
		record.mat = 0
		var nearest := 8.0
		for mat: int in _check_queue:
			var p: Base.Piece = world.base.pieces[mat]
			var gap: float = record.at.distance_squared_to(p.pos)
			if gap < nearest and home_at(mat) == 0:
				nearest = gap
				record.mat = mat
		if record.mat != before:
			if record.mat > 0:
				record.at = world.base.pieces[record.mat].pos
			publish(id)


func _open_homes(for_mat: int) -> Array[String]:
	var open: Array[String] = []
	for who: String in NeighbourPeople.PEOPLE:
		var free := true
		for record: Dictionary in homes.values():
			if record.who == who:
				free = false
				break
		if not free:
			continue
		for mat: int in invitations:
			if mat != for_mat and invitations[mat].get("who") == who and world.base.pieces.has(mat):
				free = false
				break
		if free:
			open.append(who)
	return open


func offers(mat: int) -> Array[String]:
	var free := _open_homes(mat)
	var picks: Array[String] = []
	if free.is_empty():
		return picks
	var start := posmod(mat * 3 + Clock.day() / 3, free.size())
	for i in mini(3, free.size()):
		picks.append(free[(i + start) % free.size()])
	return picks


func invite(mat: int, who: String) -> bool:
	if not who in offers(mat) or home_at(mat) > 0 or homes.size() >= LIMIT:
		return false
	var invite_row: Dictionary = invitations.get_or_add(mat, {"day": Clock.day() + 1})
	invite_row.who = who
	return true


func _admit() -> void:
	if _check_queue.is_empty() or homes.size() >= LIMIT:
		return
	# Start the first inspection day as pieces come together, even if nobody looks.
	for mat: int in _check_queue:
		if home_at(mat) > 0 or not checks.has(mat) or checks[mat].why:
			invitations.erase(mat)
			continue
		var pending: Dictionary = invitations.get_or_add(mat, {"day": Clock.day() + 1, "who": ""})
		if Clock.day() < int(pending.day) or Clock.part() < Clock.MORNING or Clock.part() > 0.29:
			continue
		var open := _open_homes(mat)
		var who: String = pending.get("who", "")
		if not who in open:
			var picks := offers(mat)
			if picks.is_empty():
				return
			who = picks[0]
		invitations.erase(mat)
		_arrive(mat, who, _around(world.base.pieces[mat], true))
		return


func _arrive(id: int, who: String, room: Dictionary) -> void:
	var mat: Base.Piece = world.base.pieces[id]
	houses.meet(who)
	_come_over(id, mat, room, {"who": who, "mat": id, "day": Clock.day(), "watered": [], "lights": [], "leaving": false,
		"parcel": "", "welcome": NeighbourWords.greeting(room)})


## The way here, from the water or along the beach.
func _come_over(id: int, mat: Base.Piece, room: Dictionary, record: Dictionary) -> void:
	var goal := _arrival_spot(room, mat.pos)
	var berth := _berth(goal)
	var arrival: Dictionary
	var phase := "arriving"
	if not berth.is_empty():
		var dock: Vector3 = berth.dock
		var sea: Vector3 = berth.sea
		var water := {"points": PackedVector3Array([sea, sea.lerp(dock, 0.81) + Vector3(0, 0, -0.62), dock]), "doors": {}}
		arrival = NeighbourPose.make(water, NeighbourPose.BOAT, 0, (berth.pier - dock), 2.72)
		phase = "rowing"
	else:
		var trail := walk.route(_beach(), goal)
		if trail.is_empty():
			trail = _shore_walk(mat, goal)
		if trail.is_empty():
			trail = _last_steps(mat, goal)
		arrival = NeighbourPose.make(trail, NeighbourPose.ARRIVE, 0, Vector3.FORWARD, 1.24)
	record.erase("dock")
	if not berth.is_empty():
		record.dock = berth.dock
		record.sea = berth.sea
	record.merge({"plan": arrival, "phase": phase, "landing": berth.get("pier", PIER), "layout": _layout, "out": false, "at": mat.pos}, true)
	homes[id] = record
	publish(id)


## In the evening: back to the boat and home. Without a boat they walk off along the beach.
func _go_home(id: int, at: Vector3) -> void:
	var record: Dictionary = homes[id]
	_light_at_night(record, [])
	record.erase("visit_to")
	if not record.has("dock"):
		var berth := _berth(record.at)                 # they walked here once, or lived here
		if not berth.is_empty():
			record.dock = berth.dock
			record.sea = berth.sea
			record.landing = berth.pier
	var to: Vector3 = record.landing if record.has("dock") else _beach()
	var trail := walk.route(at, to)
	if trail.is_empty():
		if _unseen(at) or Clock.part() > DUSK + 0.06 or Clock.part() < DAWN:
			_is_home(id)
		elif record.plan.job != NeighbourPose.WAIT:
			_set_plan(id, NeighbourPose.still(at, NeighbourPose.WAIT))
		return
	if record.has("dock"):
		trail.points.append(record.dock)
	record.phase = "to_boat"
	_set_plan(id, NeighbourPose.make(trail, NeighbourPose.VISIT, 0, Vector3.FORWARD))


func _is_home(id: int) -> void:
	var record: Dictionary = homes[id]
	if record.leaving:
		homes.erase(id)
		publish(id)
		return
	record.out = true
	record.phase = "home"
	var plan := NeighbourPose.still(houses.step(record.who), NeighbourPose.SLEEP)
	plan.away = true
	_set_plan(id, plan)


## They come as far as the mat.
func _arrival_spot(room: Dictionary, mat: Vector3) -> Vector3:
	var at := walk.stand(NeighbourRoom.cell_at(mat))
	if at.is_finite():
		return at
	var door := walk.stand(room.entry_cell)
	return door if door.is_finite() else room.entry


func _berth(goal: Vector3) -> Dictionary:
	if goal.distance_squared_to(PIER) > 83.0 ** 2:
		return {}
	for z: int in PIER_SPOTS:
		var pier := Pieces.center(Vector3i(0, 0, z))
		for side: float in [1.0, -1.0]:
			var water := pier + Vector3(side * 2.36, -1.02, 0)
			var from := water + Vector3(side * 11.6, 0, -9.3)
			var clear := true
			for i in 8:
				var pt := water.lerp(from, i / 7.0)
				var c := NeighbourRoom.cell_at(pt + Vector3.UP * 1.0)
				if world.terrain.height(pt.x, pt.z) > -0.38 or world.base.slots.has(Base.key(c, 0)) \
					or world.base.is_pod(c - Vector3i.UP):
					clear = false
					break
			if clear and _boat_fits(water) and world.cafe.guests._berth_free(water) and not walk.route(pier, goal).is_empty():
				return {"pier": pier, "dock": water, "sea": from}
	return {}


## Nobody else has tied up here.
func _boat_fits(water: Vector3) -> bool:
	for record: Dictionary in homes.values():
		if record.has("dock") and not record.get("out", false) and (record.dock as Vector3).distance_squared_to(water) < 2.8 ** 2:
			return false
	return not visits.visit.has("dock") or (visits.visit.dock as Vector3).distance_squared_to(water) >= 2.8 ** 2


func _shore_walk(mat: Base.Piece, goal: Vector3) -> Dictionary:
	var c := NeighbourRoom.cell_at(mat.pos)
	for d in 4:
		for distance in range(2, 9):
			var around := c + Pieces.DIRS[d] * distance
			var beach := walk.stand(around)
			if beach.is_finite() and beach.y > 0.35 and beach.y < 1.60 and rooms.sea_facing(around, d):
				var trail := walk.route(beach, goal)
				if not trail.is_empty():
					return trail
	return {}


func _last_steps(mat: Base.Piece, goal: Vector3) -> Dictionary:
	var below := NeighbourRoom.cell_at(mat.pos) - Vector3i.UP
	if world.base.is_room(below) and world.base.has_hatch(below + Vector3i.UP):
		var low := Pieces.center(below)
		return {"points": PackedVector3Array([low + Vector3.UP * 2.2, low, goal]), "doors": {}}
	var trail := walk.route(mat.pos, goal)
	if not trail.is_empty():
		return trail
	return {"points": PackedVector3Array([goal]), "doors": {}}


func _beach() -> Vector3:
	var at := BEACH
	at.y = world.ground_at(at + Vector3.UP)
	return at if at.y >= 0.4 else PIER


func _step(id: int) -> void:
	var record: Dictionary = homes[id]
	var plan: Dictionary = record.plan
	var pose := NeighbourPose.read(plan)
	var at: Vector3 = pose.at
	_plan_doors(plan, at)
	var room := home_room(record)
	var done := NeighbourPose.finished(plan)
	if record.leaving and record.phase not in ["to_boat", "rowing_home"]:
		_go_home(id, at)
		return
	if record.get("out", false):
		var mat: Base.Piece = world.base.pieces.get(record.mat)
		if mat != null and Clock.part() >= DAWN and Clock.part() < LATE and (not world.weather.is_raining() or world.cafe.staff.place_of(id) > 0 or world.hired.chest_of(id) > 0):
			record.day = Clock.day()
			record.watered = []
			_come_over(id, mat, _around(mat, true), record)
		return
	if company.busy(id) or world.outings.keeps(id):
		return
	if record.phase in ["to_boat", "rowing_home"]:
		if done and record.phase == "to_boat" and record.has("dock"):
			record.phase = "rowing_home"
			_set_plan(id, NeighbourPose.make({"points": PackedVector3Array([record.dock, record.sea, record.sea + (record.sea - record.dock).normalized() * 16.0]), "doors": {}}, NeighbourPose.BOAT, 0, Vector3.FORWARD, 2.72))
		elif done and (record.phase == "rowing_home" or _unseen(at) or NeighbourPose.elapsed(plan) > float(plan.times[-1]) + 30.0):
			_is_home(id)
		return
	if record.phase == "rowing" and done:
		_finish_row(id, room, at)
		return
	if not done and record.phase in ["rowing", "arriving"] and room.why.is_empty():
		return
	if record.phase == "arriving" and done:
		record.phase = ""
		if not room.why and record.welcome:
			_greet.rpc(id, record.welcome)
	if record.day != Clock.day():
		record.day = Clock.day()
		record.watered = []
		record.phase = ""
	var schedule := _stage(room)
	var path_changed := not done and int(record.get("layout", _layout)) != _layout
	if path_changed:
		record.layout = _layout
	if schedule not in ["waiting", "rain", "sleep"] and Clock.now / Clock.DAY < float(record.get("chat_until", 0.0)):
		return
	if record.phase == schedule and not path_changed and _plan_valid(plan, room):
		if done:
			_settled(id, record, plan, at, room)
		return
	if not done and not path_changed and _plan_valid(plan, room) and schedule not in ["rain", "sleep", "waiting"]:
		return
	if schedule == "sleep":
		if not world.hired.tuck_in(id, record, at):
			_go_home(id, at)
		return
	record.phase = schedule
	_choose(id, record, room, schedule, at)


func chat_pause(id: int, peer: Player) -> void:
	if world.cafe.staff.busy(id):
		world.cafe.staff.pause(id, world.isles.player_pos(peer))      # they put the plates down for a moment
		return
	if world.hired.busy(id):
		world.hired.pause(id, world.isles.player_pos(peer))
		return
	if world.print_shop.holds(id):                 # they're buying something
		return
	var record: Dictionary = homes[id]
	var plan: Dictionary = record.plan
	var pose := NeighbourPose.read(plan)
	var job: String = pose.job
	if job in [NeighbourPose.ARRIVE, NeighbourPose.BOAT, NeighbourPose.LEAVE, NeighbourPose.SLEEP]:
		return
	record.chat_until = Clock.now / Clock.DAY + CHAT_SECONDS / Clock.DAY
	company.greeting.erase(id)
	if job in [NeighbourPose.SIT, NeighbourPose.FISH, NeighbourPose.RAIN] or record.phase == "waiting":
		return
	var at: Vector3 = pose.at
	var face := world.isles.player_pos(peer) - at
	record.phase = ""
	_set_plan(id, NeighbourPose.still(at, NeighbourPose.VISIT, 0, face))


func _plan_valid(plan: Dictionary, room: Dictionary) -> bool:
	var target: int = plan.target
	if target > 0 and not world.base.pieces.has(target):
		return false
	if plan.job == NeighbourPose.SLEEP and not room.get("why", "").is_empty():
		return false
	return true


func _finish_row(id: int, room: Dictionary, at: Vector3) -> void:
	var record: Dictionary = homes[id]
	var goal: Vector3 = _arrival_spot(room, record.at) if room.has("entry_cell") else record.at
	var landing: Vector3 = record.get("landing", PIER)
	var trail := walk.route(landing, goal) if goal.is_finite() else {}
	if trail.is_empty():
		trail = {"points": PackedVector3Array([landing]), "doors": {}}
	trail.points.insert(0, at)
	var shifted := {}
	for point: int in trail.doors:
		shifted[point + 1] = trail.doors[point]
	trail.doors = shifted
	record.phase = "arriving"
	record.plan = NeighbourPose.make(trail, NeighbourPose.ARRIVE, 0, Vector3.FORWARD, 1.5)
	# The boat stays tied up while they carry the suitcase up the pier.
	record.plan.moored = at
	publish(id)


func _stage(room: Dictionary) -> String:
	if room.why:
		return "waiting"
	var sun := Clock.part()
	if sun >= DUSK or sun < DAWN:
		return "sleep"
	if world.weather.is_raining():
		return "rain"
	if sun < 0.12:
		return "stretch"
	if sun < 0.19:
		return "work_one"
	if sun < 0.28:
		return "work_two"
	if sun < 0.37:
		return "seat"
	if sun < 0.46:
		return "tank"
	if sun < 0.56:
		return "visit"
	return "fire"


func _choose(id: int, record: Dictionary, room: Dictionary, stage: String, at: Vector3) -> void:
	var goal := Vector3.INF
	var target: Base.Piece
	var job := NeighbourPose.WAIT
	var face := Vector3.FORWARD
	var near: Vector3 = record.at
	record.erase("visit_to")
	var fun := world.play.pastimes.errand(id, stage)          # a kite or stones on a fine afternoon
	if not fun.is_empty() and _travel(id, at, fun.at, fun.job, 0, fun.face):
		return
	if world.outings.invite(id, stage, at):                   # a warm sauna with room in it
		return
	# At the door they look out of it, not at whatever wall is north. Mornings are on the porch by the mat.
	var door := walk.stand(room.entry_cell) if room.has("entry_cell") else Vector3.INF
	var out: Vector3 = (room.entry - door).slide(Vector3.UP) if door.is_finite() and room.has("entry") else Vector3.ZERO
	var door_face := out if out.length_squared() > 0.04 else Vector3.FORWARD
	var porch := walk.stand(NeighbourRoom.cell_at(near)) if record.mat > 0 else Vector3.INF
	if not porch.is_finite() or porch.distance_squared_to(near) > 2.4 ** 2 or room.has("cells") and room.cells.has(NeighbourRoom.cell_at(porch)):
		porch = door
	var porch_face: Vector3 = (porch - room.entry).slide(Vector3.UP) if porch != door and room.has("entry") else door_face
	match stage:
		"waiting", "fire":
			target = _closest(["campfire", "fireplace"], near, 44.0, true)
			job = NeighbourPose.FIRE
			if target == null and stage == "waiting":
				goal = walk.stand(NeighbourRoom.cell_at(near))
				job = NeighbourPose.WAIT
		"stretch":
			goal = porch
			job = NeighbourPose.STRETCH
			face = porch_face
		"work_one", "work_two":
			target = _dry_bed(near, record.watered)
			if target != null:
				job = NeighbourPose.WATER
			elif record.who in ["reed", "brine", "pike"] or (id + Clock.day()) % 3 == 0:
				goal = _pier_seat(id)
				job = NeighbourPose.FISH
				face = Vector3.RIGHT
			else:
				goal = porch
				job = NeighbourPose.SWEEP
				face = porch_face
		"seat", "rain":
			target = _seat(record, room, stage == "rain")
			job = NeighbourPose.SIT if target != null else NeighbourPose.RAIN
			if target == null:
				goal = door
				face = door_face
		"tank":
			target = _closest(["aquarium", "tank"], near, 40.0)
			job = NeighbourPose.TANK
		"visit":
			# Somebody already on their way here: stay put and turn to them.
			var guest := _guest_of(id)
			var other := at if guest >= 0 else _visit_point(id, near)
			goal = other if other.is_finite() else door
			job = NeighbourPose.VISIT
			face = other - at if other.is_finite() and other.distance_squared_to(at) > 0.1 else door_face
			if guest >= 0:
				var points: PackedVector3Array = homes[guest].plan.points
				face = (points[-1] - at).slide(Vector3.UP)
			elif other.is_finite():
				record.visit_to = _visit_pick
	if target != null:
		var taken: Array = []
		for other: int in homes:
			if other != id and not homes[other].get("out", false):
				taken.append((homes[other].plan.points as PackedVector3Array)[-1])
		goal = walk.near_piece(target, at, taken)
		if goal.is_finite():
			face = target.at() - goal
	elif job != NeighbourPose.FISH:
		goal = walk.aside(goal, at, stage == "rain")
	if _travel(id, at, goal, job, target.id if target != null else 0, face):
		return
	if stage in ["rain", "waiting"] and _unseen(at) and _unseen(goal):
		if goal.is_finite():
			_set_plan(id, NeighbourPose.still(goal, job, target.id if target != null else 0, face))
			return
	if stage != "waiting" and not room.why:
		if _travel(id, at, walk.aside(door, at, stage == "rain"), NeighbourPose.RAIN if stage == "rain" else NeighbourPose.WAIT, 0, door_face):
			return
	_set_plan(id, NeighbourPose.still(at, NeighbourPose.WAIT))
	record["retry"] = Clock.now / Clock.DAY + 5.0 / Clock.DAY


func _travel(id: int, from: Vector3, to: Vector3, job: String, target: int, face: Vector3) -> bool:
	var rope := world.outings.shortcut(from, to, job, target, face)      # a zip line on their way
	if not rope.is_empty():
		_set_plan(id, rope)
		return true
	var trail := walk.route(from, to)
	if trail.is_empty():
		return false
	_set_plan(id, NeighbourPose.make(trail, job, target, face))
	return true


func _set_plan(id: int, plan: Dictionary) -> void:
	var record: Dictionary = homes[id]
	record.erase("retry")
	record.layout = _layout
	record.plan = plan
	publish(id)


func _settled(id: int, record: Dictionary, plan: Dictionary, at: Vector3, room: Dictionary) -> void:
	if record.has("retry") and Clock.now / Clock.DAY >= float(record.retry):
		record.phase = ""
		return
	match String(plan.job):
		NeighbourPose.WATER:
			var p: Base.Piece = world.base.pieces.get(plan.target)
			if p != null and p.id not in record.watered and record.watered.size() < 2:
				record.watered.append(p.id)
				if Garden.wants_water(p):
					Garden.sprinkle(p)
					world.base._tell(p)
		NeighbourPose.STRETCH:
			if record.parcel.is_empty() and record.get("parcel_day", 0) < Clock.day():
				var row: Dictionary = NeighbourPeople.PEOPLE[record.who]
				record.parcel = PetCatalogue.parcel(row.parcel, id, int(record.get("parcel_day", 0)))
				record.parcel_day = Clock.day()
				publish(id)
	# Keep repairing the plan if a floor vanished under a waiting neighbour.
	if String(plan.job) == NeighbourPose.WAIT and not walk.surface(NeighbourRoom.cell_at(at)).is_finite():
		record.phase = ""


func _closest(kinds: Array, near: Vector3, reach: float, prefer_lit := false) -> Base.Piece:
	var best: Base.Piece
	var distance := reach * reach
	for kind: String in kinds:
		for p: Base.Piece in rooms.kinds.get(kind, []):
			var gap := p.at().distance_squared_to(near)
			if gap > reach ** 2:
				continue
			if prefer_lit and not p.data.get("on", kind == "campfire"):
				gap += 400.0
			if gap < distance:
				distance = gap
				best = p
	return best


func _dry_bed(near: Vector3, done: Array) -> Base.Piece:
	if done.size() >= 2:
		return null
	var best: Base.Piece
	var distance := 32.0 ** 2
	for p: Base.Piece in rooms.kinds.get("planter", []):
		var gap := p.pos.distance_squared_to(near)
		if gap < distance and p.id not in done and Garden.wants_water(p) and not world.base.is_wet(p.pos + Garden.WET_OFFSET):
			distance = gap
			best = p
	return best


func _seat(record: Dictionary, room: Dictionary, inside: bool) -> Base.Piece:
	var best: Base.Piece = world.base.pieces.get(room.seat)
	if inside:
		return best if _seat_free(best, record) else null
	var near: Vector3 = record.at
	var seats: Array[Base.Piece] = []
	for kind: String in ["chair", "bench", "sofa", "porch_swing", "deck_chair", "rocking_chair", "stool", "cove_chair", "cove_stool"]:
		for p: Base.Piece in rooms.kinds.get(kind, []):
			if p.pos.distance_squared_to(near) < 25.0 ** 2 and _seat_free(p, record):
				seats.append(p)
	if not seats.is_empty():
		return seats[posmod(Clock.day() + int(record.mat), seats.size())]
	return best if _seat_free(best, record) else null


func _seat_free(seat: Base.Piece, record: Dictionary) -> bool:
	if seat == null or world.cafe.keeps(seat.id):
		return false
	for player: Player in world.players.values():
		if player.sitting and world.isles.player_pos(player).distance_squared_to(seat.pos) < 1.0:
			return false
	for other: Dictionary in homes.values():
		if other.who != record.who and other.plan.job == NeighbourPose.SIT and other.plan.target == seat.id:
			return false
	return true


func _visit_point(id: int, near: Vector3) -> Vector3:
	var best := Vector3.INF
	var distance := 35.0 ** 2
	_visit_pick = 0
	for other: int in homes:
		if other == id or homes[other].leaving or homes[other].has("visit_to") or company.busy(other):
			continue
		var pose := NeighbourPose.read(homes[other].plan)
		if pose.job in [NeighbourPose.BOAT, NeighbourPose.SLEEP, NeighbourPose.FOLLOW] or pose.moving:
			continue
		var at := NeighbourPose.rest_at(pose, world)
		var way := (near - at).slide(Vector3.UP)
		var beside := at + (way.normalized() if way.length_squared() > 0.01 else Vector3.RIGHT) * 1.22
		var spot := walk.stand(NeighbourRoom.cell_at(beside))
		var gap := at.distance_squared_to(near)
		if gap < distance and spot.is_finite() and spot.distance_squared_to(at) < 3.5 ** 2:
			best = spot
			distance = gap
			_visit_pick = other
	return best


## The neighbour on their way over to this one, or -1.
func _guest_of(id: int) -> int:
	for other: int in homes:
		if other != id and int(homes[other].get("visit_to", 0)) == id and homes[other].plan.job == NeighbourPose.VISIT:
			return other
	return -1


## A place on the pier edge nobody else is fishing from.
func _pier_seat(id: int) -> Vector3:
	for k in 6:
		var spot := PIER + Vector3(0.95, 0, -3 + posmod(id + k, 6))
		var free := true
		for other: int in homes:
			var plan: Dictionary = homes[other].plan
			var points: PackedVector3Array = plan.points
			if other != id and plan.job == NeighbourPose.FISH and points[-1].distance_squared_to(spot) < 0.6:
				free = false
				break
		if free:
			return spot
	return PIER + Vector3(0.95, 0, -3 + id % 6)


func _unseen(at: Vector3) -> bool:
	if not at.is_finite():
		return true
	for p: Player in world.players.values():
		var eye := world.isles.player_pos(p) + Vector3.UP * Player.EYE
		var diff := at + Vector3.UP * 0.6 - eye
		if diff.length_squared() < 4.0 or diff.length_squared() < 30.0 ** 2 and (-p.look_basis().z).dot(diff.normalized()) > 0.48 			and world.isles.open_view(eye, at + Vector3.UP * 0.65):
			return false
	return true


func _light_at_night(record: Dictionary, lamps: Array) -> void:
	var last: Array = record.get("lights", [])
	if last == lamps:
		return
	for id: int in last:
		var p: Base.Piece = world.base.pieces.get(id)
		if p != null and id not in lamps:
			p.data.erase("neighbour_dark")
			world.base._tell(p)
	for id: int in lamps:
		var p: Base.Piece = world.base.pieces.get(id)
		if p != null and id not in last:
			p.data["neighbour_dark"] = true
			world.base._tell(p)
	record.lights = lamps


func door_used(id: int) -> void:
	_doors.erase(id)


func built(p: Base.Piece) -> void:
	if _built.size() >= 16:
		_built.erase(_built.keys()[0])
	_built[p.id] = [p.at(), Clock.now / Clock.DAY]


func recent_build(at: Vector3) -> bool:
	for built_at: Array in _built.values():
		if Clock.now / Clock.DAY - float(built_at[1]) < 1.05 and at.distance_squared_to(built_at[0]) < 40.0 ** 2:
			return true
	return false


func _plan_doors(plan: Dictionary, at: Vector3) -> void:
	var elapsed := NeighbourPose.elapsed(plan)
	for id: int in plan.doors:
		var when: float = plan.doors[id]
		if elapsed < when - 1.85 or elapsed > when + 1.1:
			continue
		var p: Base.Piece = world.base.pieces.get(id)
		if p == null or p.kind not in NeighbourRoom.DOORS or p.data.get("open", false) and not _doors.has(id):
			continue
		_doors[id] = Clock.now / Clock.DAY + maxf(0.5, when - elapsed + 1.25) / Clock.DAY
		if p.data.get("open", false):
			continue
		p.data.open = true
		p.data.swing_side = -1.0 if p.node.to_local(at).z < 0.0 else 1.0
		if p.kind == "gate":
			p.data.swing_at = Clock.now
		world.base._tell(p)


func _service_doors() -> void:
	for id: int in _doors.keys():
		if Clock.now / Clock.DAY < float(_doors[id]):
			continue
		var p: Base.Piece = world.base.pieces.get(id)
		if p == null or not p.data.get("open", false):
			_doors.erase(id)
			continue
		var blocked := false
		var at: Vector3 = p.node.position
		for person: Player in world.players.values():
			if world.isles.player_pos(person).distance_squared_to(at) < 1.4 ** 2:
				blocked = true
				break
		if blocked:
			continue
		_doors.erase(id)
		p.data.open = false
		if p.kind == "gate":
			p.data.swing_at = Clock.now
		world.base._tell(p)


func farewell(id: int) -> void:
	var record: Dictionary = homes.get(id, {})
	if record.is_empty() or record.leaving:
		return
	record.leaving = true
	if record.get("out", false):
		_is_home(id)
		return
	_go_home(id, NeighbourPose.read(record.plan).at)


@rpc("authority", "reliable", "call_local")
func _greet(id: int, words: String) -> void:
	var actor: NeighbourActor = actors.get(id)
	if actor != null and world.me != null and world.me.global_position.distance_squared_to(actor.position) < 13.0 ** 2:
		actor.speak(words)


func wish_done(record: Dictionary, wish: int) -> bool:
	rooms.index()
	var at: Vector3 = record.at
	var flowers := 0
	for kind: String in [["stool", "chair", "sofa", "bench", "deck_chair", "porch_swing", "rocking_chair", "cove_chair", "cove_stool"], NeighbourRoom.PLANTS, ["aquarium", "tank"], NeighbourRoom.LIGHTS][wish]:
		for p: Base.Piece in rooms.kinds.get(kind, []):
			if p.pos.distance_squared_to(at) > (5.5 if wish == 3 else 12.0) ** 2:
				continue
			match wish:
				0:
					var direction := (Vector3.FORWARD.rotated(Vector3.UP, p.yaw))
					var point := p.pos + direction * 10.0
					if world.terrain.height(point.x, point.z) < 0.3 and world.isles.open_view(p.pos + Vector3.UP * 1.2, point + Vector3.UP * 1.2):
						return true
				1:
					if kind in ["flower_bed", "rose_trellis"] or kind in DeckData.FLOWERY or kind in ["pot", "vase"] and p.data.get("flower", "") in Items.FLOWERS:
						flowers += 2 if kind == "flower_bed" else 1
						if flowers >= 2:
							return true
				_:
					return true
	return false
