class_name RaceMeet
extends Node3D

signal said(line: String)

const MAX_BELLS := 48
const JOIN_DISTANCE := 20.0
const USE_DISTANCE := 6.0
const TICK := 0.10
const LIMIT := 680.0
const STRIDE := 0.8
const KINDS := [Ship.ACORN, Ship.WALNUT, "manta", "swim", Ship.HAZELNUT]
const NAMES := {Ship.ACORN: "Acorn", Ship.WALNUT: "Walnut", Ship.HAZELNUT: "Hazelnut", "manta": "Manta", "swim": "Swim"}

class Run:
	var kind := ""
	var ship_id := 0
	var name := ""
	var id := ""
	var index := 0
	var last := Vector3.ZERO
	var motion_budget := 1.8
	var path := PackedVector3Array()
	var interval := STRIDE
	var sample_at := 0.0

var world: World
var built := {}
var bells := {}
var courses := {}
var records := {}
var sessions := {}
var entries := {}             # peer -> the session's bell
var view := {}
var _last_request := {}
var _ready_art := {}
var _ready_root: Node3D
var _hint_root: Node3D
var _arrow: Node3D
var _target: Node3D
var _ghost: Node3D
var _ghost_path := PackedVector3Array()
var _ghost_stride := STRIDE
var _ghost_seconds := 0.0
var _bell_motion: Dictionary = {}
var _preview := 0
var _aimed := 0
var _look_left := 0.0
var _tick_left := TICK
var _time := 0.0
var _display_time := 0.0
var _watch := {}
var _build_tickets := {}


func _ready() -> void:
	Net.left.connect(_left)
	set_process(false)
	set_physics_process(false)


func reset() -> void:
	built.clear()
	bells.clear()
	courses.clear()
	records = {}
	sessions.clear()
	entries.clear()
	view = {}
	_watch.clear()
	_last_request.clear()
	_build_tickets.clear()
	_bell_motion.clear()
	_ready_art.clear()
	if _ready_root != null:
		_ready_root.queue_free()
		_ready_root = null
	if _hint_root != null:
		_hint_root.queue_free()
		_hint_root = null
	_ghost = null
	_preview = 0
	_aimed = 0
	_look_left = 0.0
	_time = 0.0
	_tick_left = TICK
	set_process(false)
	set_physics_process(false)


func begin() -> void:
	courses.merge(RaceCourses.ready(world), true)
	_ready_root = Node3D.new()
	add_child(_ready_root)
	if not Net.dedicated:
		for id: int in courses:
			if id < 0:
				_ready_course(id, courses[id])
		_hint_root = Node3D.new()
		add_child(_hint_root)
		_arrow = RaceLooks.arrow(_hint_root)
		_target = RaceLooks.target(_hint_root)
		set_process(true)
	set_physics_process(multiplayer.is_server())


func rebuild() -> void:
	for id: int in courses.keys():
		if id > 0:
			if multiplayer.is_server() and sessions.has(id):
				_end(id, "The course changed")
			courses.erase(id)
	if _preview > 0:
		preview(0)
	built.clear()
	bells.clear()
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == "start_bell":
			bells[p.id] = p
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == "race_buoy":
			_register(p)
	for id: int in bells:
		_rebuild_course(id)


func added(p: Base.Piece) -> void:
	if p.kind == "start_bell":
		bells[p.id] = p
		_rebuild_course(p.id)
	elif p.kind == "race_buoy":
		_register(p)
		_rebuild_course(int(p.data.get("race_bell", 0)))


func _register(p: Base.Piece) -> void:
	var bell := int(p.data.get("race_bell", 0))
	if bell > 0:
		var marks: Dictionary = built.get_or_add(bell, {})
		marks[p.id] = p


func removed(p: Base.Piece) -> void:
	if p.kind == "race_buoy":
		var bell := int(p.data.get("race_bell", 0))
		if built.has(bell):
			built[bell].erase(p.id)
		_rebuild_course(bell)
	elif p.kind == "start_bell":
		_bell_motion.erase(p.id)
		bells.erase(p.id)
		_rebuild_course(p.id)
		built.erase(p.id)
		# A deleted bell cannot be reused. Buoys can still be picked up.
		for key: String in records.keys():
			if key.begins_with("%d/" % p.id):
				records.erase(key)


func _rebuild_course(id: int) -> void:
	if id <= 0:
		return
	if multiplayer.is_server() and sessions.has(id):
		_end(id, "The course changed")
	if not bells.has(id):
		courses.erase(id)
		if _preview == id:
			preview(0)
		return
	var bell: Base.Piece = bells[id]
	var buoys: Dictionary = built.get(id, {})
	var order := buoys.keys()
	order.sort()
	var gates := []
	var revision := PackedStringArray([str(bell.pos)])
	for i in mini(order.size(), RaceCourses.MAX_BUOYS):
		var p: Base.Piece = buoys[order[i]]
		var side := Vector3.RIGHT.rotated(Vector3.UP, p.yaw)
		var gate := {"at": p.pos, "side": side, "target": p.pos + side * RaceCourses.SIDE, "reach": RaceCourses.PASS}
		gates.append(gate)
		revision.append("%d:%s:%s" % [p.id, p.pos, side])
		if p.parts.has("race_number"):
			RaceLooks.write_number(p.parts.race_number, str(i + 1))
	var rev := "|".join(revision).sha256_text().left(12)
	courses[id] = {"name": "Buoy race", "at": bell.pos, "gates": gates, "dive": false, "rev": rev}
	if multiplayer.is_server():
		for key: String in records.keys():
			if key.begins_with("%d/" % id) and not key.begins_with("%d/%s/" % [id, rev]):
				records.erase(key)
	_draw_board(id)
	if _preview == id:
		_preview = 0
		preview(id)


func nearest_bell(at: Vector3) -> int:
	var best := 240.0 ** 2
	var id := 0
	for key: int in bells:
		var bell: Base.Piece = bells[key]
		var distance := bell.pos.distance_squared_to(at)
		if distance < best:
			best = distance
			id = key
	return id


func count_buoys(id: int) -> int:
	return built.get(id, {}).size()


func mark_near(at: Vector3, reach: float) -> bool:
	for course: Dictionary in courses.values():
		if course.at.distance_squared_to(at) < reach * reach:
			return true
		for gate: Dictionary in course.gates:
			if gate.at.distance_squared_to(at) < reach * reach:
				return true
	return false


func new_ticket(peer: int, ticket: int) -> bool:
	if ticket <= int(_build_tickets.get(peer, 0)):
		return false
	_build_tickets[peer] = ticket
	return true


func _left(peer: int, _who: String) -> void:
	_last_request.erase(peer)
	_build_tickets.erase(peer)
	_drop(peer)


func _drop(peer: int) -> void:
	if not entries.has(peer):
		return
	var bell: int = entries[peer]
	entries.erase(peer)
	if sessions.has(bell):
		sessions[bell].runs.erase(peer)


func _ready_course(id: int, course: Dictionary, parent: Node3D = null) -> void:
	if parent == null:
		parent = _ready_root
	var bell := Node3D.new()
	parent.add_child(bell)
	bell.position = course.at
	bell.rotation.y = PI if id == RaceCourses.ARCHES else (PI * 0.5 if id == RaceCourses.LIGHT else -PI * 0.5)
	_ready_art[id] = RaceLooks.bell(bell, true)
	# Somebody built where the festival swim starts: the arch would stand up through their floor.
	bell.visible = id > 0 or parent == _ready_root or not world.base.slots.has(Base.key(Pieces.cell_of(Vector3(course.at.x, Pieces.DATUM, course.at.z)), 0))
	for i in course.gates.size():
		var gate: Dictionary = course.gates[i]
		var mark := Node3D.new()
		parent.add_child(mark)
		mark.position = gate.at
		var side: Vector3 = gate.side
		mark.rotation.y = atan2(-side.z, side.x)
		var number := RaceLooks.buoy(mark, course.dive)
		RaceLooks.write_number(number, str(i + 1))
	_draw_board(id)


## A course that is only there for a day, like the festival swim. Its marks go under
## `root`, which the caller frees. An empty course takes it away again.
func day_course(id: int, course: Dictionary, root: Node3D) -> void:
	if course.is_empty():
		if multiplayer.has_multiplayer_peer() and multiplayer.is_server() and sessions.has(id):
			_end(id, "The festival is over")
		courses.erase(id)
		_ready_art.erase(id)
		if _preview == id:
			preview(0)
		return
	courses[id] = course
	if root != null and not Net.dedicated:
		_ready_course(id, course, root)


func _draw_board(id: int) -> void:
	var course: Dictionary = courses.get(id, {})
	var label: Label3D = _ready_art.get(id)
	if id > 0 and bells.has(id):
		label = bells[id].parts.get("race_times")
	if label == null or course.is_empty():
		return
	var cols := PackedStringArray()
	for kind: String in KINDS:
		if course.dive and kind == Ship.ACORN:
			continue
		var list := standings(id, kind)
		var column := PackedStringArray([NAMES[kind]])
		for item: Dictionary in list:
			column.append("%s  %s" % [str(item.name).left(10), stamp(item.seconds)])
		cols.append("\n".join(column))
	var parent: Node3D = label.get_parent()
	label.text = "%s\n%s" % [course.name, ("Set 3 to 16 buoys" if course.gates.size() < 3 else "%d buoys" % course.gates.size())]
	var wide := 2.2 / maxi(cols.size(), 1)
	for i in 5:
		var l: Label3D = parent.get_node("Times%d" % i)
		l.position.x = (i - (cols.size() - 1) * 0.5) * wide
		l.text = cols[i] if i < cols.size() and course.gates.size() >= 3 else ""
		RaceLooks.fit_lines(l, wide - 0.04, 28)


func standings(id: int, kind: String) -> Array:
	var course: Dictionary = courses[id]
	var list: Array = records.get(_key(id, kind), []).duplicate()
	if id < 0:
		var distance := RaceCourses.length(course)
		var pace: float = {Ship.ACORN: 7.9, Ship.WALNUT: 5.4, "manta": 5.0, "swim": 4.1, Ship.HAZELNUT: 7.4}[kind]
		for i in IsleStories.PEOPLE.size():
			var person: Dictionary = IsleStories.PEOPLE[i]
			for run in 3:
				var slow := 1.13 + run * 0.25 + posmod(i + KINDS.find(kind) * 2, 5) * 0.115
				list.append({"name": person.name, "seconds": distance / pace * slow + 2.0})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.seconds) < float(b.seconds))
	return list.slice(0, 10)


func _key(bell: int, kind: String) -> String:
	return "%d/%s/%s" % [bell, courses[bell].rev, kind]


static func stamp(seconds: float) -> String:
	var tenths := maxi(0, int(seconds * 10.0))
	return "%d:%02d.%d" % [int(tenths / 600.0), int(tenths / 10.0) % 60, tenths % 10]


static func position_of(p: Player) -> Vector3:
	var ship := p.world.shipyard.aboard(p.id)
	if ship != null:
		return ship.global_position
	return p.global_position if p.local else p.net_position


func racing_ship(ship: Ship) -> bool:
	for peer: int in ship.crew:
		if entries.has(peer):
			return true
	return false


func _ride(p: Player, at: Vector3) -> String:
	var ship := world.shipyard.aboard(p.id)
	if ship != null:
		return ship.kind if ship.berth == Ship.Berth.FREE else ""
	if p.asleep or p.frozen or at.y > 0.3 or world.is_rock(at + Vector3.UP * 0.35):
		return ""
	# The bob of a wave can put a floating swimmer above the swim threshold for a frame.
	var water := world.base.water_level(at)
	if water - at.y < 0.45 or world.terrain.height(at.x, at.z) > at.y - 0.20:
		return ""
	var friend := p.companion
	if friend != null and friend.mounted:
		var mount_at := friend.global_position if p.local else friend.net_at
		if mount_at.distance_squared_to(at) < 12.0:
			return "manta" if friend.data.kind == "manta" else ""
	# Wild rides use the ray's shared pose, so a remote swim flag alone cannot qualify.
	var ray := p.riding
	if not p.local and p.net_race_ray > 0 and p.net_race_ray <= world.sealife.beasts.size():
		ray = world.sealife.beasts[p.net_race_ray - 1]
	if ray != null and ray.installed() and not world.sealife.gone.has(ray.id) and world.sealife.seat(ray).distance_squared_to(at) < 4.0:
		return "manta" if ray.kind == "manta" else ""
	return "swim"


@rpc("any_peer", "reliable", "call_local")
func ring(id: int) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	var peer := Net.sender()
	var p: Player = world.players.get(peer)
	var course: Dictionary = courses.get(id, {})
	if p == null or course.is_empty() or p.frozen or p.asleep or _time < float(_last_request.get(peer, -2.0)) + 0.75:
		return
	_last_request[peer] = _time
	var eye := position_of(p) + Vector3.UP * Player.EYE
	var point: Vector3 = course.at + Vector3.UP * 1.1
	var to := point - eye
	var look := p.look_basis() * Vector3.FORWARD
	if to.length_squared() > USE_DISTANCE ** 2 or to.dot(look) < 0.0 or to.cross(look).length_squared() > 2.0 or not _clear(eye, point):
		return
	if sessions.has(id):
		_watch_one.rpc_id(peer, id, sessions[id].elapsed)
		return
	if course.gates.size() < RaceCourses.MIN_BUOYS:
		_note.rpc_id(peer, "Set at least three buoys for this bell")
		return
	var runs := {}
	for other: Player in world.players.values():
		var at := position_of(other)
		if entries.has(other.id) or at.distance_squared_to(course.at) > JOIN_DISTANCE ** 2:
			continue
		var kind := _ride(other, at)
		if kind.is_empty() or course.dive and kind == Ship.ACORN:
			continue
		var run := Run.new()
		run.kind = kind
		run.last = at
		run.id = FishingContest.token(other.id)
		run.name = Net.name_of(other.id).left(16)
		var ship := world.shipyard.aboard(other.id)
		run.ship_id = ship.id if ship != null else 0
		runs[other.id] = run
	if runs.is_empty():
		_note.rpc_id(peer, "Bring a boat or get into the water")
		return
	sessions[id] = {"runs": runs, "elapsed": -3.0}
	for rider: int in runs:
		entries[rider] = id
		_show_run.rpc_id(rider, id, runs[rider].kind, -3.0)
	_chime.rpc(id, -3.0, Clock.now)


func _clear(from: Vector3, to: Vector3) -> bool:
	if from.distance_squared_to(to) < 0.0001:
		return true
	var ray := PhysicsRayQueryParameters3D.create(from, to, World.SOLID)
	return world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _physics_process(delta: float) -> void:
	if not Net.active:
		return
	_time += delta
	if sessions.is_empty():
		_tick_left = TICK
		return
	_tick_left -= delta
	if _tick_left > 0.0001:
		return
	var elapsed := TICK - _tick_left
	_tick_left = TICK
	for bell: int in sessions.keys():
		_step(bell, elapsed)


func _step(bell: int, delta: float) -> void:
	var session: Dictionary = sessions[bell]
	var course: Dictionary = courses[bell]
	var before: float = session.elapsed
	var elapsed := before + delta
	session.elapsed = elapsed
	if before < 0.0 and elapsed >= 0.0:
		_chime.rpc(bell, 0.0, Clock.now)
	elif (before < -2.0 and elapsed >= -2.0) or (before < -1.0 and elapsed >= -1.0):
		_chime.rpc(bell, elapsed, Clock.now)
	for peer: int in session.runs.keys():
		var run: Run = session.runs[peer]
		var p: Player = world.players.get(peer)
		if p == null:
			_drop(peer)
			continue
		if elapsed > LIMIT or not _advance(bell, course, peer, run, p, delta, before, elapsed):
			if entries.has(peer):
				_end_one.rpc_id(peer, "Run ended")
				_drop(peer)
	if session.runs.is_empty():
		sessions.erase(bell)
		_race_gone.rpc(bell)


func _advance(bell: int, course: Dictionary, peer: int, run: Run, p: Player, delta: float, before: float, elapsed: float) -> bool:
	var at := position_of(p)
	var ship := world.shipyard.aboard(peer)
	if _ride(p, at) != run.kind or (ship.id if ship != null else 0) != run.ship_id:
		return false
	if at.length_squared() >= 540.0 ** 2:
		return false
	var travel := at.distance_to(run.last)
	var speed := ship.speed_limit() + 2.0 if ship != null else (13.0 if run.kind == "manta" else 10.0)
	run.motion_budget = minf(1.9, run.motion_budget + delta * speed - travel)
	if run.motion_budget < 0.0 or travel > 0.12 and ship == null and not _clear(run.last + Vector3.UP * 0.55, at + Vector3.UP * 0.55):
		return false
	if elapsed < 0.0 or before < 0.0:
		run.last = at
		if before < 0.0 and elapsed >= 0.0:
			run.path.append(at)
			run.sample_at = run.interval
		return at.distance_squared_to(course.at) <= JOIN_DISTANCE ** 2
	if elapsed >= run.sample_at:
		if run.path.size() >= RaceProfile.MAX_POINTS:
			var sparse := PackedVector3Array()
			for i in range(0, run.path.size(), 2):
				sparse.append(run.path[i])
			run.path = sparse
			run.interval *= 2.0
			run.sample_at = run.interval * run.path.size()
		if elapsed >= run.sample_at:
			run.path.append(run.last.lerp(at, clampf((run.sample_at - before) / delta, 0.0, 1.0)))
			run.sample_at += run.interval
	var passed := travel > 0.001 and RaceCourses.passed(course.gates[run.index], run.last, at)
	run.last = at
	if not passed:
		return true
	run.index += 1
	if run.index == course.gates.size():
		_finish(bell, peer, run, elapsed, at)
		return false
	_gate.rpc_id(peer, run.index, elapsed)
	return true


func _finish(bell: int, peer: int, run: Run, seconds: float, at: Vector3) -> void:
	var key := _key(bell, run.kind)
	var list: Array = records.get_or_add(key, [])
	var old := list.find_custom(func(row: Dictionary) -> bool: return row.id == run.id)
	if old < 0 or seconds < list[old].seconds:
		if old >= 0:
			list.remove_at(old)
		list.append({"id": run.id, "name": run.name, "seconds": seconds})
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.seconds < b.seconds)
		if list.size() > 10:
			list.resize(10)
		_times.rpc(bell, run.kind, _public_times(list))
	var last := run.path.size() - 1
	if last < RaceProfile.MAX_POINTS - 1:
		run.path.append(at)
	else:
		run.path[last] = at
	_finish_one.rpc_id(peer, _ghost_key(bell, run.kind), seconds, run.interval, RaceProfile.trace(run.path))
	var session: Dictionary = sessions[bell]
	if seconds >= float(session.get("cheered", -2.0)) + 0.8:
		session.cheered = seconds
		_cheer.rpc(at)
	_drop(peer)


func _ghost_key(bell: int, kind: String) -> String:
	return ("ready/" if bell < 0 else world.contest.world_key + "/") + _key(bell, kind)


func _end(bell: int, line: String) -> void:
	for peer: int in sessions[bell].runs.keys():
		_end_one.rpc_id(peer, line)
		_drop(peer)
	sessions.erase(bell)
	_race_gone.rpc(bell)


func send_to(peer: int) -> void:
	_welcome.rpc_id(peer, world.contest.world_key)
	for key: String in records:
		var bits := key.split("/")
		if courses.has(int(bits[0])):
			_times.rpc_id(peer, int(bits[0]), bits[2], _public_times(records[key]))
	for bell: int in sessions:
		_watch_one.rpc_id(peer, bell, sessions[bell].elapsed)


static func _public_times(list: Array) -> Array:
	return list.map(func(row: Dictionary) -> Dictionary: return {"name": row.name, "seconds": row.seconds})


@rpc("authority", "reliable")
func _welcome(key: String) -> void:
	world.contest.world_key = key


@rpc("authority", "reliable", "call_local")
func _times(bell: int, kind: String, list: Array) -> void:
	if not courses.has(bell):
		return
	if not multiplayer.is_server():
		records[_key(bell, kind)] = list
	_draw_board(bell)


@rpc("authority", "reliable", "call_local")
func _watch_one(bell: int, elapsed: float) -> void:
	_watch[bell] = elapsed


@rpc("authority", "reliable", "call_local")
func _race_gone(bell: int) -> void:
	_watch.erase(bell)


@rpc("authority", "reliable", "call_local")
func _show_run(bell: int, kind: String, elapsed: float) -> void:
	if not courses.has(bell):
		return
	view = {"bell": bell, "kind": kind, "next": 0}
	_display_time = elapsed
	_preview = 0
	var key := _ghost_key(bell, kind)
	var best: Variant = Save.race_bests.get(key)
	if best is Dictionary and best.get("path") is String and float(best.get("stride", 0.0)) >= STRIDE:
		_ghost_path = RaceProfile.points(best.path)
		_ghost_stride = float(best.stride)
		_ghost_seconds = float(best.seconds)
		if _ghost_path.size() > 1 and _hint_root != null:
			_ghost = RaceLooks.ghost(_hint_root, kind)


@rpc("authority", "reliable", "call_local")
func _gate(next: int, elapsed: float) -> void:
	if not view.is_empty():
		view.next = next
		_display_time = elapsed
		Sfx.play("plop", -14.0, 1.4)


@rpc("authority", "reliable", "call_local")
func _finish_one(key: String, seconds: float, stride: float, encoded: String) -> void:
	RaceProfile.keep(key, seconds, stride, RaceProfile.points(encoded))
	_end_one("Finished in %s" % stamp(seconds))


@rpc("authority", "reliable", "call_local")
func _end_one(line: String) -> void:
	view = {}
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	said.emit(line)


@rpc("authority", "reliable", "call_local")
func _note(line: String) -> void:
	said.emit(line)


@rpc("authority", "reliable", "call_local")
func _chime(bell: int, elapsed: float, stroke_at: float) -> void:
	if courses.has(bell):
		if not view.is_empty() and view.bell == bell:
			_display_time = elapsed
		var at: Vector3 = courses[bell].at
		if elapsed < 0.0:
			Sfx.play_at("walnut_bell", at + Vector3.UP, -5.0, 1.0, 54.0)
			_bell_motion[bell] = stroke_at
		_watch[bell] = elapsed


@rpc("authority", "reliable", "call_local")
func _cheer(at: Vector3) -> void:
	Sfx.play_at("walnut_bell", at + Vector3.UP, -7.0, 1.52, 50.0)
	Sfx.play_at("splash", at, -14.0, 1.12, 28.0)
	if _hint_root != null and world.me != null and world.me.global_position.distance_squared_to(at) < 65.0 ** 2:
		RaceLooks.splash(_hint_root, at)


func timer() -> String:
	if not view.is_empty():
		var gates: Array = courses.get(view.bell, {}).get("gates", [])
		if _display_time < -0.02:
			return "Starting in %d" % clampi(ceili(-_display_time), 1, 3)
		return "%s   ·   %d / %d" % [stamp(_display_time), view.next, gates.size()]
	if _aimed != 0 and _watch.has(_aimed):
		return "Starting in %d" % clampi(ceili(-_watch[_aimed]), 1, 3) if _watch[_aimed] < 0.0 else "Race underway  %s" % stamp(_watch[_aimed])
	return ""


func aim(p: Player, delta: float) -> int:
	_look_left -= delta
	if _look_left > 0.0:
		return _aimed
	_look_left = 0.09
	_aimed = 0
	var eye := p.eye()
	var look := p.look_basis() * Vector3.FORWARD
	var best := USE_DISTANCE ** 2
	for id: int in courses:
		var at: Vector3 = courses[id].at + Vector3.UP * 1.1
		var diff := at - eye
		var d := diff.length_squared()
		if d < best and diff.dot(look) > 0.0 and diff.cross(look).length_squared() < 0.90 and _clear(eye, at):
			_aimed = id
			best = d
	return _aimed


func preview(id: int) -> void:
	if _hint_root == null or _preview == id:
		return
	_preview = id
	var old := _hint_root.get_node_or_null("CourseLights")
	if old != null:
		_hint_root.remove_child(old)
		old.queue_free()
	if id != 0 and courses.has(id):
		RaceLooks.course_lights(_hint_root, courses[id])


func _process(delta: float) -> void:
	_display_time += delta
	for bell: int in _bell_motion.keys():
		var plaque: Label3D = _ready_art.get(bell)
		if bell > 0 and bells.has(bell):
			plaque = bells[bell].parts.get("race_times")
		if plaque == null:
			_bell_motion.erase(bell)
			continue
		var s := clampf(Clock.now - float(_bell_motion[bell]), 0.0, 0.85)
		var bronze: Node3D = plaque.get_parent().get_node("Bronze")
		bronze.rotation.z = sin(s * 22.0) * exp(-s * 6.0) * 0.47
		if s >= 0.85:
			bronze.rotation.z = 0.0
			_bell_motion.erase(bell)
	for bell: int in _watch:
		_watch[bell] += delta
	var course: Dictionary = courses.get(view.get("bell", 0), {})
	var running: bool = not course.is_empty() and int(view.next) < course.gates.size() and world.me != null
	_arrow.visible = running
	_target.visible = running
	if not running:
		return
	var gate: Dictionary = course.gates[view.next]
	var at: Vector3 = position_of(world.me)
	var target: Vector3 = gate.target
	if not course.dive:
		target.y = maxf(0.55, at.y)
	var to := target - at
	_arrow.position = at + to.normalized() * minf(7.0, to.length() * 0.55)
	_arrow.position.y += 1.2 if not course.dive else 0.35
	if to.length_squared() > 0.1:
		_arrow.look_at(_arrow.position + to, Vector3.FORWARD if absf(to.normalized().y) > 0.98 else Vector3.UP)
	_target.position = gate.at + Vector3.UP * (0.95 if not course.dive else 0.0)
	if _ghost != null:
		var where := clampf(_display_time / _ghost_stride, 0.0, _ghost_path.size() - 1.001)
		var last_sample := (_ghost_path.size() - 2) * _ghost_stride
		if _display_time >= last_sample:
			where = _ghost_path.size() - 2 + clampf((_display_time - last_sample) / maxf(0.01, _ghost_seconds - last_sample), 0.0, 0.999)
		var i := int(where)
		_ghost.position = _ghost_path[i].lerp(_ghost_path[i + 1], where - i)
		var direction := _ghost_path[i + 1] - _ghost_path[i]
		direction.y = 0.0
		if direction.length_squared() > 0.01:
			_ghost.look_at(_ghost.position + direction)
		_ghost.visible = _display_time < _ghost_seconds


func place_piece(kind: String, at: Vector3, yaw: float, pay: Array) -> String:
	if kind in RacePieces.RIBBONS and (not Save.has_all(Pieces.cost_of(kind, 0)) or pay[0].is_empty()):
		return "Take the ribbon from your pack"
	if not Save.take(pay[0]):
		return "Check the materials"
	var ticket := world.base._hold_payment(pay[0], [])
	var label := RacePieces.inscription(kind) if kind in RacePieces.RIBBONS else ""
	if rpc_id(1, &"_request_piece", kind, at, yaw, pay[0], pay[1], ticket, label) != OK:
		world.base._use_answer(ticket, "Could not reach the host")
	return ""


func piece_near(peer: int, at: Vector3) -> bool:
	var p: Player = world.players.get(peer)
	return p != null and not p.frozen and not p.asleep and position_of(p).distance_squared_to(at) <= (Builder.REACH + 0.5) ** 2


@rpc("any_peer", "reliable", "call_local")
func _request_piece(kind: String, at: Vector3, yaw: float, paid: Dictionary, from: Dictionary, ticket: int, label: String) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	if not new_ticket(peer, ticket):
		return
	var why := RacePieces.build_on_host(self, peer, kind, at, yaw, paid, from, label)
	if why.is_empty() and kind in RacePieces.RIBBONS:
		_ribbon_placed.rpc_id(peer, kind, label)
	world.base._use_answer.rpc_id(peer, ticket, why)


@rpc("authority", "reliable", "call_local")
func _ribbon_placed(kind: String, label: String) -> void:
	if Save.contest_ribbons.has(kind):
		Save.contest_ribbons[kind].erase(label)
		Save.touch()


@rpc("authority", "reliable", "call_local")
func ribbon_back(kind: String, label: String) -> void:
	var tags: Array = Save.contest_ribbons.get_or_add(kind, [])
	tags.append(label)
	Save.touch()
