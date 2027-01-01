class_name CableView
extends Node3D
## Draws it on this computer: the drum on somebody's back, on a boat or afloat, the cable that runs out
## of it, the ones on the sea floor, the islands' lamps and what moves on the cable house. Everything
## here follows from the data everybody has and from where people are.

const SEES := 130.0                # the drum and its cable, from our eye
const LIVE := 10                   # points of a way in one mesh, so only the newest is made again
const TURN := 0.31                 # the drum's radius where the cable lies
const CLACK := 0.85                # metres to a click
const RUNS := 55.0                 # metres a second the first spark goes along a new cable

var cable: IslandCable
var _t := 0.0
var _laid := {}                    # isle -> {key, meshes, long}
var _isles := {}                   # isle -> IsleLights
var _way := PackedVector2Array()   # what the live meshes show
var _times := PackedFloat32Array()
var _live: Array = []
var _drum: Node3D
var _spool: MeshInstance3D
var _flag: MeshInstance3D
var _cradle: MeshInstance3D
var _ends: Array[MeshInstance3D] = []
var _end_mats: Array[ShaderMaterial] = []
var _was := Vector3.INF
var _ran := 0.0
var _clack := 0.0
var _quiet := 0.0
var _plugs: Array = []             # what's still to come after a cable went in: [time, isle]
var _look_left := 0.0
var _seen_once := false
var _wheel := 0.0


func reset() -> void:
	for child: Node in get_children():
		child.queue_free()
	_laid.clear()
	_isles.clear()
	_live.clear()
	_way = PackedVector2Array()
	_times = PackedFloat32Array()
	_drum = null
	_ends.clear()
	_end_mats.clear()
	_was = Vector3.INF
	_plugs.clear()
	_seen_once = false


## Where the drum is drawn now, or INF.
func drum_at() -> Vector3:
	return _drum.position if _drum != null and _drum.visible else Vector3.INF


func _process(delta: float) -> void:
	if not Net.active or Net.dedicated or cable == null or cable.world.me == null:
		return
	_t += delta
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var p := cable.house()
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = 0.4
		_compare(p)
	if p == null:
		if _drum != null:
			_hide()
		return
	SeaCable.material().set_shader_parameter("now", _t)
	_carry(p, eye, delta)
	_isles_run(p, eye, delta)
	_house(p, eye, delta)


# ------------------------------------------------------------------ what lies there

func _compare(p: Base.Piece) -> void:
	var all := CableData.lines(p)
	for isle: int in _laid.keys():
		if not all.has(isle) or _laid[isle].key != hash(all[isle].way):
			for mi: Node in _laid[isle].meshes:
				mi.queue_free()
			_laid.erase(isle)
	for isle: int in _isles.keys():
		if p == null or _isles[isle].site != cable.world.isles.sites.get(isle):
			_isles[isle].queue_free()
			_isles.erase(isle)
		elif not all.has(isle):
			_isles[isle].disconnect_all()
	if p == null:
		_seen_once = false
		return
	for isle: int in all:
		if not _laid.has(isle):
			_laid[isle] = {"key": hash(all[isle].way), "meshes": SeaCable.whole(self, cable.world, all[isle].way), "long": CableData.length(all[isle].way)}
	for isle: int in cable.world.isles.sites:
		if not _isles.has(isle):
			var one := IsleLights.new()
			one.cable = cable
			one.site = cable.world.isles.sites[isle]
			one.isle = isle
			add_child(one)
			one.setup()
			_isles[isle] = one
		if all.has(isle):
			_isles[isle].connect_up()


func _isles_run(p: Base.Piece, eye: Vector3, delta: float) -> void:
	var all := CableData.lines(p)
	for isle: int in _isles:
		var one: IsleLights = _isles[isle]
		var has := all.has(isle)
		one.fill(float(cable.jars.get(isle, 0.0)) if has else 0.0)
		if has:
			one.run(all[isle].on, delta, eye, not _seen_once)
			var carries := 1.0 if cable.sends > 0.05 and float(cable.jars.get(isle, 0.0)) < 0.985 else 0.0
			if _laid.has(isle) and _laid[isle].get("carries", -1.0) != carries:
				_laid[isle]["carries"] = carries
				for mi: MeshInstance3D in _laid[isle].meshes:
					mi.set_instance_shader_parameter("carries", carries)
	_seen_once = true
	for row: Array in _plugs.duplicate():
		if _t >= float(row[0]):
			_plugs.erase(row)
			if _isles.has(row[1]):
				_arrive(row[1])


# ------------------------------------------------------------------ the drum on its way

func _hide() -> void:
	_drum.hide()
	for end in _ends:
		end.hide()
	for mi: Node in _live:
		mi.queue_free()
	_live.clear()
	_way = PackedVector2Array()
	_times = PackedFloat32Array()
	_was = Vector3.INF


func _make_drum() -> void:
	_drum = Node3D.new()
	_drum.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_drum)
	_spool = MeshInstance3D.new()
	_spool.mesh = CableLooks.drum()
	_spool.material_override = Scenery.material()
	_drum.add_child(_spool)
	_flag = MeshInstance3D.new()
	_flag.mesh = CableLooks.flag()
	_flag.material_override = Scenery.material()
	_drum.add_child(_flag)
	_cradle = MeshInstance3D.new()
	_cradle.material_override = Scenery.material()
	_cradle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cradle)
	_cradle.hide()
	var rod := CableLooks.cached("end", func(k: MeshKit) -> void:
		for i in 18:
			k.rod(Vector3(i / 18.0, 0, 0), Vector3((i + 1) / 18.0, 0, 0), 1.0, 1.0, 7, Color.WHITE, false))
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = rod
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/sea_cable_end.gdshader")
		mi.material_override = mat
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_ends.append(mi)
		_end_mats.append(mat)


## The bit from `a` to `c`, hanging down a little in between. Its box goes with it, or it would be culled.
func _draw_end(i: int, a: Vector3, b: Vector3, c: Vector3, thick: float) -> void:
	var mi := _ends[i]
	mi.show()
	mi.position = a
	mi.custom_aabb = AABB(Vector3.ZERO, Vector3.ZERO).expand(b - a).expand(c - a).grow(0.3)
	var mat := _end_mats[i]
	mat.set_shader_parameter("a", Vector3.ZERO)
	mat.set_shader_parameter("b", b - a)
	mat.set_shader_parameter("c", c - a)
	mat.set_shader_parameter("ran", -_ran)
	mat.set_shader_parameter("thick", thick)


func _carry(p: Base.Piece, eye: Vector3, delta: float) -> void:
	var lay := CableData.lay(p)
	if lay.is_empty():
		if _drum != null and (_drum.visible or not _way.is_empty()):
			_hide()
		return
	if _drum == null:
		_make_drum()
	_follow(lay.way)
	var who: Player = cable.world.players.get(cable.carrier())
	var out := Vector3.ZERO                # where the cable leaves
	var spot := Transform3D.IDENTITY
	var roller := Vector3.INF
	var tied := Vector3.INF
	var size := 0.8
	_flag.visible = who == null
	_cradle.hide()
	if who == null:
		var at: Vector3 = lay.at
		if cable.afloat(at):
			at.y = Ocean.height(at.x, at.z) + 0.13
			spot = Transform3D(Basis.from_euler(Vector3(0.06 * sin(_t * 1.3), _t * 0.05, 0.07 * sin(_t * 0.9 + 1.0))), at)
		else:
			at.y = maxf(at.y, cable.world.terrain.height(at.x, at.z)) + CableLooks.DRUM_R
			spot.origin = at
		size = 1.0
		out = spot.origin - Vector3.UP * 0.25
	else:
		var ship := cable.world.shipyard.aboard(who.id)
		if ship != null and CableLooks.MOUNTS.has(ship.kind):
			var hull := ship.drawn()
			spot = hull * Transform3D(Basis.IDENTITY, CableLooks.MOUNTS[ship.kind][0])
			roller = hull * (CableLooks.MOUNTS[ship.kind][1] as Vector3)
			out = spot * Vector3(0, TURN * size, 0.06)
			_cradle.mesh = CableLooks.cradle(ship.kind)
			_cradle.global_transform = hull
			_cradle.show()
		else:
			var at := who.get_global_transform_interpolated().origin if who.local else who.global_position
			var turn := Basis(Vector3.UP, who.yaw)
			var pulls := ship != null and ship.kind == Ship.HAZELNUT
			if pulls:
				turn = Basis(Vector3.UP, ship.rotation.y)
				at = ship.drawn().origin + turn.z * 1.0
				tied = at + Vector3.UP * 0.15
			if who.swimming or pulls:
				at += turn.z * 1.35
				var top := Ocean.height(at.x, at.z) + 0.13
				at.y = top if at.y > top - 2.6 else at.y + 0.5
				spot = Transform3D(turn, at)
			else:
				spot = Transform3D(turn, at + Vector3.UP * 0.80 + turn.z * 0.47)
				size = 0.72
			out = spot * Vector3(0, -TURN * size, 0.10)
	_drum.transform = spot
	_spool.scale = Vector3.ONE * size
	_drum.visible = spot.origin.distance_squared_to(eye) < SEES * SEES
	var go := 0.0
	if who != null and _was.is_finite():
		go = Vector2(spot.origin.x - _was.x, spot.origin.z - _was.z).length()
	_was = spot.origin
	if go < 3.0:
		_ran += go
		_spool.rotation.x = -_ran / TURN
		_click(go, spot.origin, delta)
	var last := _last_spot()
	var from := roller if roller.is_finite() else out
	if not _drum.visible and last.distance_squared_to(eye) > SEES * SEES:
		_ends[0].hide()
		_ends[1].hide()
		return
	var mid := from.lerp(last, 0.38)
	mid.y = lerpf(from.y, last.y, 0.8)
	_draw_end(0, from, mid, last, SeaCable.THICK * (1.0 if from.distance_to(eye) > 6.0 else 0.8))
	if roller.is_finite():
		_draw_end(1, out, out.lerp(roller, 0.5), roller, SeaCable.THICK * 0.55)
	elif tied.is_finite():
		_draw_end(1, tied, tied.lerp(spot.origin, 0.5) - Vector3.UP * 0.12, spot.origin, 0.02)
	else:
		_ends[1].hide()


func _click(go: float, at: Vector3, delta: float) -> void:
	_clack += go
	_quiet -= delta
	if _clack > CLACK and _quiet <= 0.0:
		_clack = minf(_clack - CLACK, CLACK)
		_quiet = 0.10
		Sfx.play_at("cable_click", at, -13.0, randf_range(0.93, 1.07), 26.0)


## The end of what has run out, on its way down.
func _last_spot() -> Vector3:
	if _way.is_empty():
		return _was
	var at := SeaCable.on_ground(cable.world, _way[-1])
	var deep := maxf(-at.y, 0.0)
	at.y += deep * (1.0 - smoothstep(0.0, 1.0, (_t - _times[-1]) / (1.2 + deep * 0.34)))
	return at


## The meshes of what has run out so far. Only the ones that changed are made again.
func _follow(way: PackedVector2Array) -> void:
	if way == _way:
		return
	var same := 0
	while same < mini(way.size(), _way.size()) and way[same] == _way[same]:
		same += 1
	var fresh := _way.size() > 0 and way.size() - same <= 3
	_times.resize(same)
	while _times.size() < way.size():
		_times.append(_t if fresh else SeaCable.LONG_AGO)
	_way = way.duplicate()
	var first := maxi(same - 1, 0) / LIVE
	while _live.size() > first:
		_live.pop_back().queue_free()
	var along := 0.0
	for i in first * LIVE:
		along += way[i].distance_to(way[i + 1])
	while _live.size() * LIVE < way.size() - 1:
		var from := _live.size() * LIVE
		var upto := mini(from + LIVE + 1, way.size())
		var bit := way.slice(from, upto)
		var mi := SeaCable.show(self, SeaCable.spots(cable.world, bit, along, _times.slice(from, upto)))
		mi.extra_cull_margin = 16.0
		_live.append(mi)
		along += CableData.length(bit)


# ------------------------------------------------------------------ the plug goes in

func plugged(isle: int) -> void:
	if Net.dedicated:
		return
	_compare(cable.house())
	var at := cable.post_at(isle)
	Sfx.play_at("cable_plug", at + Vector3.UP * 0.8, 0.0, 1.0, 46.0)
	if _laid.has(isle):
		for mi: MeshInstance3D in _laid[isle].meshes:
			mi.set_instance_shader_parameter("pulse", _t)
	_plugs.append([_t + minf(float(_laid.get(isle, {}).get("long", 0.0)) / RUNS, 7.0) + 0.3, isle])


func _arrive(isle: int) -> void:
	_isles[isle].show_left = IsleLights.SHOWS
	var me := cable.world.me
	if me.global_position.distance_to(cable.post_at(isle)) < 70.0:
		cable.world.base.said.emit("%s has a cable. Its lamps come on at dusk while you have sparks left over" % CableWords.isle_name(isle))
	var actor: IsleResident = cable.world.isles.sites[isle].actor
	if not actor.dining and not actor.visiting.is_finite() and actor.job != 4 and me.global_position.distance_to(actor.global_position) < 45.0:
		actor.say(CableWords.LINES[isle][0])


# ------------------------------------------------------------------ the house

func _house(p: Base.Piece, eye: Vector3, delta: float) -> void:
	var parts: Dictionary = p.parts.get("cable", {})
	if parts.is_empty() or p.node == null or p.pos.distance_squared_to(eye) > 70.0 * 70.0:
		return
	var now := clampf(cable.sends / 24.0, 0.0, 1.0)
	_wheel += delta * (1.2 + 5.0 * now) if cable.sends > 0.05 else 0.0
	(parts.wheel as Node3D).rotation.y = _wheel
	(parts.needle as Node3D).rotation.z = lerp_angle((parts.needle as Node3D).rotation.z, 1.9 - 3.8 * sqrt(now), 1.0 - exp(-3.0 * delta))
	(parts.dial as GeometryInstance3D).set_instance_shader_parameter("lit", 0.9 if cable.sends > 0.05 else 0.12)
	var all := CableData.lines(p)
	for i in 5:
		(parts.bulbs[i] as GeometryInstance3D).set_instance_shader_parameter("lit", 0.25 + 0.75 * float(cable.jars.get(i, 0.0)) if all.has(i) else 0.0)
