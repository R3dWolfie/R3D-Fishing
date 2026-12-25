class_name TidyView
extends Node3D
## Everything of the basket lines you can see: the ropes, their little wheels, the shells
## that ride on them, and the arcs of things flying home. Each is one batch, made anew only
## when a line or a shell comes or goes. The shaders move them from the shared clock.

const MOST_FLYING := 26
const FALLS := 0.42                # seconds out of a shell and into the chest

var tidy: Tidy
var _ropes := MultiMeshInstance3D.new()
var _masts := MultiMeshInstance3D.new()
var _wheels := MultiMeshInstance3D.new()
var _hung := MultiMeshInstance3D.new()       # wheels at the end of an arm
var _poles := MultiMeshInstance3D.new()      # and the poles with those arms
var _stands := {}                  # end -> which of TidyData.poles it stands in
var _ask: Array[int] = []          # ends whose pole still has to look for room
var _ask_in := 0
var _cups := MultiMeshInstance3D.new()
var _rings := MultiMeshInstance3D.new()      # where a rope goes through the wall of a room
var _goods := {}                   # what's in a shell -> its batch
var _places := {}                  # end -> [batch, place], to turn its wheel
var _stale := false
var _flying := 0
var openings := Openings.new()     # lids and drawers


func _ready() -> void:
	for pair: Array in [[_ropes, TidyLooks.line_material()], [_masts, TidyLooks.material(TidyLooks.Mode.WHEEL)], [_wheels, TidyLooks.material(TidyLooks.Mode.WHEEL)], [_hung, TidyLooks.material(TidyLooks.Mode.WHEEL)], [_poles, TidyLooks.material(TidyLooks.Mode.WHEEL)], [_cups, TidyLooks.shell_material()], [_rings, tidy.base._wood]]:
		pair[0].material_override = pair[1]
		pair[0].extra_cull_margin = 1.0
		add_child(pair[0])
	openings.tidy = tidy
	add_child(openings)
	_ropes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func clear() -> void:
	for one: MultiMeshInstance3D in [_ropes, _masts, _wheels, _hung, _poles, _cups, _rings] + _goods.values():
		one.multimesh = null
	_places.clear()
	_stands.clear()
	_ask.clear()


func lines_changed() -> void:
	if Net.dedicated:
		return
	_draw_lines()
	_stale = true


func shells_changed(_number := 0) -> void:
	_stale = true


func _process(_delta: float) -> void:
	if tidy._dirty:
		tidy.fresh()                     # guests have no slow tick of their own
	if not _ask.is_empty():
		_feel()
	if _stale and not Net.dedicated:
		_stale = false
		_draw_shells()


static func _batch(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	return mm


func _draw_lines() -> void:
	_places.clear()
	if tidy.lines.is_empty():
		_ropes.multimesh = null
		_masts.multimesh = null
		_wheels.multimesh = null
		_hung.multimesh = null
		_poles.multimesh = null
		_ask.clear()
		_rings.multimesh = null
		return
	var ropes := _batch(TidyLooks.rope(), tidy.lines.size())
	var holes: Array[Transform3D] = []
	for line: Vector2i in tidy.lines:
		var a := TidyData.pin(tidy.ends[line.x])
		var way := TidyData.pin(tidy.ends[line.y]) - a
		var right := way.normalized()
		var across := right.cross(Vector3.UP if absf(right.y) < 0.99 else Vector3.BACK).normalized()
		ropes.set_instance_transform(tidy.lines[line], Transform3D(Basis(way, across.cross(right), across), a))
		# A round copper porthole where it goes through the wall, square to the wall and wide
		# enough for shells going either way.
		var steps := ceili(way.length() / 0.12)
		var cell := Pieces.cell_of(a)
		var dry := tidy.base.is_room(cell)
		for i in range(1, steps + 1):
			var u := i / float(steps)
			var at := a + way * u - Vector3.UP * minf(0.6, way.length() * 0.05) * 4.0 * u * (1.0 - u)
			var there := Pieces.cell_of(at)
			var now := tidy.base.is_room(there)
			if now != dry:
				dry = now
				var out := there - cell
				if out.y != 0:
					holes.append(Transform3D(Basis(Vector3.UP, Vector3.LEFT, Vector3.BACK), at))
				else:
					var turn := Basis(Vector3.UP, 0.0 if out.x != 0 else PI / 2)
					holes.append(Transform3D(turn, at - Vector3.UP * 0.2))
			cell = there
	_ropes.multimesh = ropes
	_rings.multimesh = null
	if not holes.is_empty():
		var rings := _batch(TidyLooks.collar(), holes.size())
		for i in holes.size():
			rings.set_instance_transform(i, holes[i])
		_rings.multimesh = rings
	var on_mast: Array[int] = []
	var on_post: Array[int] = []
	var on_arm: Array[int] = []
	for id: int in tidy._near:
		if tidy.ends[id].kind == TidyData.POST:
			on_post.append(id)
		elif not TidyData.poles(tidy.ends[id].kind).is_empty():
			on_arm.append(id)
		else:
			on_mast.append(id)
	for set_: Array in [[_masts, on_mast, TidyLooks.mast()], [_wheels, on_post, TidyLooks.wheel()], [_hung, on_arm, TidyLooks.hung()]]:
		var ids: Array[int] = set_[1]
		var mm := _batch(set_[2], ids.size())
		for i in ids.size():
			var p: Base.Piece = tidy.ends[ids[i]]
			var at := TidyData.pin(p)
			# The wheel stands in line with its first rope.
			var way := TidyData.pin(tidy.ends[tidy._near[ids[i]][0]]) - at
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(-way.z, way.x)), at))
			mm.set_instance_custom_data(i, Color(-1.0, TidyData.mast_reach(p.kind), 0, 0))
			_places[ids[i]] = [mm, i]
		set_[0].multimesh = mm if not ids.is_empty() else null
	_poles.multimesh = _batch(TidyLooks.crook(), on_arm.size()) if not on_arm.is_empty() else null
	for i in on_arm.size():
		_stand(i, on_arm[i])
	_ask = on_arm
	_ask_in = 6                        # what was just built has to be there before one can feel for it


## Sets one pole up: from its foot on the floor to its arm over the middle.
func _stand(i: int, id: int) -> void:
	var p: Base.Piece = tidy.ends[id]
	var places := TidyData.poles(p.kind)
	var turn := p.node.basis.orthonormalized() if p.node != null else Basis(Vector3.UP, p.yaw)
	var foot: Vector3 = p.pos + turn * (places[mini(int(_stands.get(id, 0)), places.size() - 1)] as Vector3)
	var pin := TidyData.pin(p)
	var way := Vector3(pin.x - foot.x, 0, pin.z - foot.z)
	var floor_ := clampf(tidy.base._surface_under(foot + Vector3.UP * 0.2), p.pos.y - 1.5, p.pos.y + 0.6)
	_poles.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(-way.z, way.x)), Vector3(foot.x, pin.y, foot.z)))
	_poles.multimesh.set_instance_custom_data(i, Color(0, pin.y - 0.65 - floor_, way.length() - TidyLooks.ARM.x, 0))


## Is there room for a pole here, or a wall, a neighbour?
func _room(p: Base.Piece, spot: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.07
	shape.height = TidyData.hook(p.kind).y - 0.3
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape
	ask.transform = Transform3D(Basis.IDENTITY, p.node.global_transform * spot + Vector3.UP * (shape.height * 0.5 + 0.28))
	ask.collision_mask = World.SOLID & ~World.ROCK      # the ground may be higher than a floor dug into it
	for part: Node in p.node.find_children("*", "CollisionObject3D", true, false):
		ask.exclude = ask.exclude + [(part as CollisionObject3D).get_rid()]
	var space := get_world_3d().direct_space_state
	if not space.intersect_shape(ask, 1).is_empty():
		return false
	# Nor may there be a wall in between.
	var high := Vector3.UP * (TidyData.hook(p.kind).y - 0.25)
	var ray := PhysicsRayQueryParameters3D.create(TidyData.pin(p) - Vector3.UP * 0.25, p.node.global_transform * spot + high, ask.collision_mask, ask.exclude)
	return space.intersect_ray(ray).is_empty()


## A few of them at a time feel for a free place.
func _feel() -> void:
	_ask_in -= 1
	if _ask_in > 0 or _poles.multimesh == null:
		return
	for turn in mini(6, _ask.size()):
		var i := _ask.size() - 1
		var id: int = _ask.pop_back()
		var p: Base.Piece = tidy.ends.get(id)
		if p == null or p.node == null or i >= _poles.multimesh.instance_count:
			continue
		var places := TidyData.poles(p.kind)
		var found := places.size() - 1
		for n in places.size():
			if _room(p, places[n]):
				found = n
				break
		if found != int(_stands.get(id, 0)):
			_stands[id] = found
			_stand(i, id)


func _draw_shells() -> void:
	var rows: Array = []               # [transform, custom, goods key]
	for n: int in tidy.shells:
		var s: Tidy.Shell = tidy.shells[n]
		var pins: Array[Vector3] = []
		for id in s.path:
			var p: Base.Piece = tidy.base.pieces.get(id)
			if p == null:
				break
			pins.append(TidyData.pin(p))
		if pins.size() < 2 or pins.size() != s.path.size():
			continue
		var all := 0.0
		for i in pins.size() - 1:
			all += pins[i].distance_to(pins[i + 1])
		var key := "fish:%d:0" % int(s.fish[0].species) if not s.fish.is_empty() else ""
		for item: String in s.items:
			if key.is_empty() and Items.LIST.has(item):
				key = "%s:%d" % [item, int(int(s.items[item]) >= 3)]
		var gone := 0.0
		var rides := s.ends if not s.waits else Clock.now
		for i in pins.size() - 1:
			var way := pins[i + 1] - pins[i]
			var on := lerpf(s.born, rides, gone / all) if not s.waits else -1.0
			gone += way.length()
			var off := lerpf(s.born, rides, gone / all)
			if s.waits:
				if i < pins.size() - 2:
					continue
				off = -0.5                 # got off long ago and stays
			var flat := Vector3(way.x, 0, way.z)
			var turn := atan2(-flat.z, flat.x) if flat.length() > 0.01 else 0.0
			rows.append([Transform3D(Basis(Vector3.UP, turn), pins[i]), Color(on, off, flat.length(), way.y), key])
			for end: int in [s.path[i], s.path[i + 1]]:
				if _places.has(end) and not s.waits:
					var place: Array = _places[end]
					var was: Color = place[0].get_instance_custom_data(place[1])
					place[0].set_instance_custom_data(place[1], Color(maxf(was.r, off), was.g, 0, 0))
	_fill(_cups, TidyLooks.nutshell(), rows)
	var by := {}
	for row: Array in rows:
		by.get_or_add(row[2], []).append(row)
	for key: String in _goods.keys():
		if not by.has(key):
			_goods[key].queue_free()
			_goods.erase(key)
	for key: String in by:
		if key.is_empty():
			continue
		if not _goods.has(key):
			var batch := MultiMeshInstance3D.new()
			batch.material_override = TidyLooks.shell_material()
			batch.extra_cull_margin = 1.0
			add_child(batch)
			_goods[key] = batch
		var cut := key.rfind(":")
		_fill(_goods[key], TidyLooks.goods(key.left(cut), key.ends_with("1")), by[key])


func _fill(on: MultiMeshInstance3D, mesh: Mesh, rows: Array) -> void:
	if rows.is_empty():
		on.multimesh = null
		return
	var mm := _batch(mesh, rows.size())
	var box := AABB(rows[0][0].origin, Vector3.ZERO)
	for i in rows.size():
		var at: Transform3D = rows[i][0]
		var c: Color = rows[i][1]
		mm.set_instance_transform(i, at)
		mm.set_instance_custom_data(i, c)
		box = box.expand(at.origin).expand(at.origin + at.basis.x * c.b + Vector3.UP * c.a)
	on.multimesh = mm
	on.custom_aabb = box.grow(1.2)       # they ride away from where they got on


## A shell got to its end: it tips over, what's in it drops into the chest, and the chest gives a hop.
func landed(n: int) -> void:
	var s: Tidy.Shell = tidy.shells.get(n)
	if s == null or Net.dedicated or s.path.is_empty():
		return
	var p: Base.Piece = tidy.base.pieces.get(s.path[-1])
	if p == null or not tidy.base.pieces.has(s.path[maxi(0, s.path.size() - 2)]):
		return
	var at := TidyData.pin(p)
	var eye := get_viewport().get_camera_3d()
	if s.ends > Clock.now + 0.3 or eye == null or eye.global_position.distance_to(at) > 26.0 or _flying >= MOST_FLYING:
		return
	var way := at - TidyData.pin(tidy.base.pieces[s.path[maxi(0, s.path.size() - 2)]])
	var holder := Node3D.new()
	add_child(holder)
	holder.global_transform = Transform3D(Basis(Vector3.UP, atan2(-way.z, way.x)), at)
	var cup := MeshInstance3D.new()
	cup.mesh = TidyLooks.nutshell()
	cup.material_override = tidy.base._wood
	holder.add_child(cup)
	var t := holder.create_tween()
	t.tween_property(cup, "rotation:x", 0.75, 0.22).set_trans(Tween.TRANS_SINE)
	t.tween_interval(0.24)
	t.tween_property(cup, "rotation:x", 0.0, 0.16)
	t.parallel().tween_property(cup, "scale", Vector3.ONE * 0.01, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(holder.queue_free)
	var wait := 0.16
	var full := s.items if s.brought.is_empty() else s.brought
	var spots := [Vector3(-0.075, -0.36, 0.02), Vector3(0.08, -0.36, -0.03), Vector3(0.0, -0.26, 0.01)]
	var load: Array[Mesh] = []
	for item: String in full:
		if Items.LIST.has(item):
			for i in clampi(int(full[item]), 1, 3):
				load.append(Items.mesh_of(item))
	if not s.fish.is_empty():
		load.append(TidyLooks.goods("fish:%d" % int(s.fish[0].species), false))
	load.resize(mini(load.size(), 3))
	var to := openings.expect(p, wait + FALLS, wait + FALLS + 0.08 * load.size())
	for i in load.size():
		_drop(cup, spots[i] + Vector3(0, 0, TidyLooks.BESIDE), p, load[i], wait, to, i == 0)
		wait += 0.08


## It lies in the shell until that tips over, then falls in where this one is open.
func _drop(cup: Node3D, spot: Vector3, p: Base.Piece, mesh: Mesh, wait: float, to: Vector3, first: bool) -> void:
	_flying += 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = tidy.base._wood
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := mi.mesh.get_aabb()
	var size := 0.21 / maxf(0.05, box.size[box.size.max_axis_index()])
	mi.scale = Vector3.ONE * size
	cup.add_child(mi)
	mi.position = spot - box.get_center() * size
	var deep := p.kind in Openings.DEEP
	var from := [Vector3.ZERO]
	var t := create_tween()
	t.tween_interval(wait)
	t.tween_callback(func() -> void:
		mi.reparent(self)
		from[0] = mi.global_position)
	t.tween_method(func(u: float) -> void:
		mi.global_position = Openings.way(p, from[0], to, u)
		mi.rotation = Vector3(u * 3.0, u * 4.0, 0)
		mi.scale = Vector3.ONE * size * (1.0 - (0.5 if deep else 0.3) * smoothstep(0.75, 1.0, u)), 0.0, 1.0, FALLS)
	t.tween_callback(func() -> void:
		if first:
			hop(p)
			Sfx.play_at("nut_knock", to, -9.0, randf_range(0.92, 1.1), 16.0))
	if deep:
		t.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.1)
	else:
		t.tween_property(mi, "position:y", 0.05, 0.08).as_relative()
		t.tween_property(mi, "position:y", -0.05, 0.08).as_relative()
		t.tween_interval(0.14)
		t.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		_flying -= 1
		mi.queue_free())


static func hop(p: Base.Piece) -> void:
	if p.node == null or p.node.has_meta("hop") and is_instance_valid(p.node.get_meta("hop")) and p.node.get_meta("hop").is_running():
		return
	var t := p.node.create_tween()
	p.node.set_meta("hop", t)
	t.tween_property(p.node, "scale", Vector3.ONE * 1.05, 0.07)      # the same every way: it has a solid part too
	t.tween_property(p.node, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Things put away fly to their chests in little arcs, one after another.
func fly(from: Vector3, went: Array) -> void:
	if Net.dedicated or not from.is_finite():
		return
	var eye := get_viewport().get_camera_3d()
	if eye != null and eye.global_position.distance_to(from) > 45.0:
		return
	var wait := 0.0
	for row: Array in went.slice(0, 40):
		var p: Base.Piece = tidy.base.pieces.get(row[0])
		if p == null or not Items.LIST.has(row[1]):
			continue
		var many := clampi(ceili(int(row[2]) / 8.0), 1, 3)
		for i in many:
			if _flying >= MOST_FLYING:
				break
			_toss(from, p, row[1], wait, i == many - 1)
			wait += 0.055


func _toss(from: Vector3, p: Base.Piece, item: String, wait: float, last: bool) -> void:
	_flying += 1
	var mi := MeshInstance3D.new()
	mi.mesh = Items.mesh_of(item)
	mi.material_override = tidy.base._wood
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	mi.scale = Vector3.ONE * 0.05
	add_child(mi)
	var lasts := 0.55 + from.distance_to(p.pos) * 0.025
	var to := openings.expect(p, wait + lasts, wait + lasts)
	var side := Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
	from += (to - from).limit_length(0.7) - Vector3.UP * 0.15      # from in front of you, not out of your eyes
	var high := clampf(from.distance_to(to) * 0.16, 0.35, 1.1)
	var ease_ := func(t: float) -> void:
		var at := from.lerp(to, t) + side * sin(PI * t) + Vector3.UP * high * 4.0 * t * (1.0 - t)
		mi.global_position = at
		mi.rotation = Vector3(t * 3.0, t * 5.0, 0)
		mi.scale = Vector3.ONE * 0.34 * minf(1.0, minf(0.15 + t * 1.5, (1.0 - t) * 6.0 + 0.25))      # small while it's in front of your nose
	ease_.call(0.0)
	var tw := mi.create_tween()
	tw.tween_interval(wait)
	tw.tween_callback(func() -> void: mi.visible = true)
	tw.tween_method(ease_, 0.0, 1.0, lasts).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_flying -= 1
		if last:
			hop(p)
			Sfx.play_at("nut_knock", to, -7.0, randf_range(1.0, 1.25), 18.0)
		mi.queue_free())


## One thing it just dug, from in front of it over its head into the basket.
func hop_in(p: Base.Piece, item: String) -> void:
	var eye := get_viewport().get_camera_3d()
	if Net.dedicated or eye == null or eye.global_position.distance_to(p.pos) > 22.0 or _flying >= MOST_FLYING:
		return
	_flying += 1
	var mi := MeshInstance3D.new()
	mi.mesh = Items.mesh_of(item)
	mi.material_override = tidy.base._wood
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var turn := Basis(Vector3.UP, p.yaw)
	var from := p.pos + turn * Vector3(0.15, 0.3, 0.75)
	var to := p.pos + turn * Vector3(0, 0.55, -0.26)
	var ride := func(t: float) -> void:
		mi.global_position = from.lerp(to, t) + Vector3.UP * 3.0 * t * (1.0 - t)
		mi.rotation = Vector3(t * 5.0, p.yaw, t * 2.0)
		mi.scale = Vector3.ONE * lerpf(0.12, 0.25, minf(t * 3.0, 1.0))
	ride.call(0.0)
	var t := mi.create_tween()
	t.tween_method(ride, 0.0, 1.0, 0.7)
	t.tween_callback(func() -> void:
		_flying -= 1
		mi.queue_free())
	Sfx.play_at("nut_knock", from, -14.0, randf_range(1.2, 1.5), 9.0)
