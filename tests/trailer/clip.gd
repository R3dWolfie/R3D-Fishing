extends RefCounted
## Watches a shot without a picture and writes down, frame by frame, who is inside what, and what comes
## too close to the lens. From the middle of every part of a body a line goes out to its furthest
## corners; if one of them goes through a triangle of something else, the two are inside each other.

const LENS := 0.30                   # nothing comes nearer to the lens than this, in metres
const DEEP := 0.045                  # so deep, or it's a touch
const FRIENDS := 0.12                # two who hug may do more
const SITS := 0.26                   # and this much into the seat of their own boat
const ROUND := 7.0                   # how far round a body things are looked at
const OFF := 0.22                    # so much nearer or further than made is a head that has come off; laughing takes 0.19
const EVERY := 8                     # frames between two looks round for what is there

var stage: Node
var world: World
var name_ := ""
var holds: Array = []                # pairs that hold on to each other
var _bodies: Array = []
var _names := {}
var _things: Array = []
var _said := {}                      # what in what -> [[first frame, last frame, deepest], ...]
var _heads := {}                     # who -> [head, last frame], and
var _quiet := {}                     # who -> [since when, how far it has moved]
var _moves: Array[String] = []
var _everybody: Array[Critter] = []
var _loosest := [0.0, "", 0]          # the furthest any head was from its neck
static var _nets := {}               # mesh -> TriangleMesh
static var _corners := {}            # mesh -> its furthest points


func _init(of: Node, title: String, hold := []) -> void:
	holds = hold
	stage = of
	world = of.world
	name_ = title


func step(frame: int, cam: Camera3D) -> void:
	if frame % EVERY == 0 or _things.is_empty():
		_who()
		_what(cam)
	for thing: Dictionary in _things:
		if thing.moves and is_instance_valid(thing.node):
			thing.at = thing.node.global_transform
			thing.box = thing.at * (thing.own as AABB)
			thing.back = thing.at.affine_inverse()
	for body: Dictionary in _bodies:
		if is_instance_valid(body.node) and (body.node as Node3D).is_visible_in_tree():
			_body(frame, body)
	_lens(frame, cam)
	_motion(frame, cam)
	_necks(frame)



## Everybody and everything that moves about.
func _who() -> void:
	_bodies.clear()
	for p: Player in world.players.values():
		if p == world.me and not p.camera.current or p._critter == null:
			continue
		if p != world.me:
			_bodies.append({"name": Net.name_of(p.id), "node": p, "kind": "friend", "ship": p.boat()})
			if p.companion != null:
				_bodies.append({"name": "%s's %s" % [Net.name_of(p.id), p.companion.data.kind], "node": p.companion, "kind": "mount", "ship": null, "rider": p})
	for ship: Ship in world.shipyard.ships.values():
		_bodies.append({"name": ship.title if ship.title else "ship", "node": ship, "kind": "ship", "ship": ship})
	for node in stage.get_tree().get_nodes_in_group("trailer"):
		if node is MeshInstance3D and node.mesh != null and not node.get_parent() is Critter:
			_bodies.append({"name": "prop " + str(node.name), "node": node, "kind": "prop", "ship": null})
	for body: Dictionary in _bodies:
		body["parts"] = _parts(body.node, body)


func _parts(root: Node3D, body: Dictionary) -> Array:
	var out: Array = []
	var meshes: Array = [root] if root is MeshInstance3D else []
	meshes.append_array(root.find_children("*", "MeshInstance3D", true, false))
	for m: MeshInstance3D in meshes:
		if m.mesh == null or not m.is_visible_in_tree() or not _solid(m) or body.kind == "ship" and _rides(m):
			continue
		var what := "body"
		var middle := m.mesh.get_aabb().get_center()
		if body.kind == "friend":
			var c: Critter = (root as Player)._critter
			if not c.is_ancestor_of(m):
				continue                     # a rod or a tool goes where it likes
			if m.get_parent() == c.head or c.head.is_ancestor_of(m):
				what = "head"
				middle = Figure.HEAD if m.get_parent() == c.head else Vector3.ZERO
				if m.get_parent() in c._ears:
					what = "ear"
			elif c._tail.is_ancestor_of(m):
				what = "tail"
				middle = Vector3.ZERO
			elif m.get_parent() in c._legs:
				what = "leg"
			elif m.get_parent() in c._arms:
				what = "arm"
				middle = Vector3.ZERO
		out.append([m, what, middle, _ends(m.mesh, middle)])
	return out


## Somebody aboard isn't part of the hull.
func _rides(m: Node) -> bool:
	var up := m.get_parent()
	while up != null and up != world:
		if up is Critter or up is Player:
			return true
		up = up.get_parent()
	return false


static func _solid(m: GeometryInstance3D) -> bool:
	if m.transparency > 0.5:
		return false
	var mat: Material = m.material_override
	if mat == null and m is MeshInstance3D and m.mesh != null and m.mesh.get_surface_count() > 0:
		mat = m.mesh.surface_get_material(0)
	if mat is StandardMaterial3D:
		return (mat as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		var code := (mat as ShaderMaterial).shader.code
		return "depth_draw_never" not in code and "blend_add" not in code and "skip_vertex_transform" not in code
	return true


## The furthest points of a mesh in twenty-six directions, a little inside its skin.
static func _ends(mesh: Mesh, middle: Vector3) -> PackedVector3Array:
	if _corners.has(mesh):
		return _corners[mesh]
	var points := PackedVector3Array()
	for i in mesh.get_surface_count():
		points.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	var out := PackedVector3Array()
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			for z in [-1, 0, 1]:
				if x == 0 and y == 0 and z == 0 or points.is_empty():
					continue
				var way := Vector3(x, y, z).normalized()
				var best := points[0]
				var far := -INF
				for p in points:
					var d := (p - middle).dot(way)
					if d > far:
						far = d
						best = p
				if best not in out:
					out.append(best)
	_corners[mesh] = out
	return out


static func _net(mesh: Mesh) -> TriangleMesh:
	if not _nets.has(mesh):
		_nets[mesh] = mesh.generate_triangle_mesh()
	return _nets[mesh]


## All that can be seen near somebody or near the lens.
func _what(cam: Camera3D) -> void:
	_things.clear()
	var near: Array[Vector3] = [cam.global_position]
	for body: Dictionary in _bodies:
		near.append((body.node as Node3D).global_position)
	var skip: Array[Node] = [world.terrain, world.ocean]
	if world.me._critter != null:
		skip.append(world.me)                       # nobody sees themselves
		skip.append(world.me._critter)
	for node in world.find_children("*", "GeometryInstance3D", true, false):
		if not node is MeshInstance3D and not node is MultiMeshInstance3D or not node.is_visible_in_tree() or not _solid(node):
			continue
		if skip.any(func(s: Node) -> bool: return s == node or s.is_ancestor_of(node)):
			continue
		if node is MeshInstance3D:
			if node.mesh == null or node.mesh.get_surface_count() == 0:
				continue
			_add(node, node.mesh, node.global_transform, near, true)
		else:
			var many: MultiMesh = (node as MultiMeshInstance3D).multimesh
			if many == null or many.mesh == null or many.mesh.get_aabb().size.y < 0.5 and many.mesh.get_aabb().size.length() < 0.9:
				continue                       # grass and pebbles
			var count := many.visible_instance_count if many.visible_instance_count >= 0 else many.instance_count
			for i in count:
				var at: Transform3D = node.global_transform * many.get_instance_transform(i)
				if near.any(func(p: Vector3) -> bool: return p.distance_squared_to(at.origin) < 100.0):
					_add(node, many.mesh, at, near, false)


func _add(node: Node3D, mesh: Mesh, at: Transform3D, near: Array[Vector3], moves: bool) -> void:
	var own := mesh.get_aabb()
	var box := at * own
	if box.size.length() > 260.0 or absf(at.basis.determinant()) < 0.0000001 or box.size.length() < 0.05:
		return
	var wide := box.grow(ROUND)
	if not near.any(func(p: Vector3) -> bool: return wide.has_point(p)):
		return
	_things.append({"node": node, "mesh": mesh, "own": own, "at": at, "back": at.affine_inverse(), "box": box, "moves": moves, "body": _whose(node), "soft": _leafy(node), "what": "", "water": world.together.plunge.is_ancestor_of(node) or node.get_parent() is FishingWater or node is FishingWater})


## Leaves give way; stone and wood don't.
static func _leafy(node: GeometryInstance3D) -> bool:
	var mat: Material = node.material_override
	if mat == null and node is MeshInstance3D and node.mesh != null and node.mesh.get_surface_count() > 0:
		mat = node.mesh.surface_get_material(0)
	var file := (mat as ShaderMaterial).shader.resource_path.get_file() if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null else ""
	return file in ["kelp.gdshader", "plants.gdshader", "grass.gdshader", "sea_grass.gdshader"]


## What it is, how big and where, so that one can go there.
func _named(thing: Dictionary) -> String:
	# Things that move keep the name they had first.
	if thing.what == "" and _names.has(thing.node) and not thing.node is MultiMeshInstance3D:
		thing.what = _names[thing.node]
	if thing.what == "":
		var mat: Material = (thing.node as GeometryInstance3D).material_override
		var file := (mat as ShaderMaterial).shader.resource_path.get_file().get_basename() if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null else ""
		var box: AABB = thing.box
		var c := box.get_center()
		thing.what = "%s%s %.1fx%.1fx%.1f at (%.1f, %.1f, %.1f)" % [_call(thing.node), " " + file if file else "", box.size.x, box.size.y, box.size.z, c.x, c.y, c.z]
		_names[thing.node] = thing.what
	return thing.what


func _whose(node: Node) -> int:
	var up: Node = node
	while up != null and up != world:
		for i in _bodies.size():
			if _bodies[i].node == up:
				return i
		up = up.get_parent()
	return -1


func _body(frame: int, body: Dictionary) -> void:
	var me := _bodies.find(body)
	for part: Array in body.parts:
		if not is_instance_valid(part[0]):
			continue                               # red cheeks and the like come and go
		var m: MeshInstance3D = part[0]
		if not m.is_visible_in_tree():
			continue
		var at := m.global_transform
		var middle: Vector3 = at * (part[2] as Vector3)
		var box := (at * m.mesh.get_aabb()).grow(0.02)
		# The ground is a picture of heights, not a mesh.
		if body.kind != "ship" and part[1] not in ["leg"]:
			var low := INF
			var under := 0.0
			for end: Vector3 in part[3]:
				var p := at * end
				var deep := world.terrain.height(p.x, p.z) - p.y
				if deep > under and p.y > world.terrain.height(p.x, p.z) - 3.0:
					under = deep
					low = p.y
			if under > 0.10 and is_finite(low):
				_say(frame, body.name, "the ground", under, part[1])
		for thing: Dictionary in _things:
			if thing.water or thing.body == me or not (thing.box as AABB).intersects(box) or not is_instance_valid(thing.node):
				continue
			var other: Dictionary = _bodies[thing.body] if thing.body >= 0 else {}
			if other.is_empty() and holds.any(func(pair: Array) -> bool: return pair[0] == body.name and _named(thing).begins_with(pair[1])):
				continue                           # they sit on it
			var limit := DEEP
			if not other.is_empty():
				if other.kind == "friend" and body.kind == "friend":
					limit = FRIENDS
				# Sitting in it, on it, or holding on to it.
				if other.kind in ["ship", "mount"] and (body.get("ship") == other.node or other.get("rider") == body.node) and part[1] != "head" and part[1] != "ear":
					# Sitting presses them a little into the seat; more than that sticks out on the other side.
					if other.kind == "mount":
						continue
					limit = SITS
				if body.kind in ["ship", "mount"] and other.kind == "friend" and (other.get("ship") == body.node or body.get("rider") == other.node):
					continue
				if holds.any(func(pair: Array) -> bool: return pair[0] in [body.name, other.name] and pair[1] in [body.name, other.name]):
					limit = 0.45
			if part[1] in ["leg", "tail"]:
				limit = maxf(limit, 0.14)
			var deepest := 0.0
			var net := _net(thing.mesh)
			if net == null:
				continue
			for end: Vector3 in part[3]:
				var to := at * end
				var hit := net.intersect_segment(thing.back * middle, thing.back * to)
				if not hit.is_empty():
					deepest = maxf(deepest, (thing.at * (hit.position as Vector3)).distance_to(to))
			if deepest > limit:
				_say(frame, ("(leaves) " if thing.soft else "") + str(body.name), other.name if not other.is_empty() else _named(thing), deepest, part[1])


## Something right in front of the lens fills the picture, or is cut open by it.
func _lens(frame: int, cam: Camera3D) -> void:
	var from := cam.global_position
	for thing: Dictionary in _things:
		if not is_instance_valid(thing.node) or not (thing.box as AABB).grow(LENS).has_point(from) or thing.body >= 0 and _bodies[thing.body].node == world.me:
			continue
		var net := _net(thing.mesh)
		if net == null:
			continue
		var nearest := INF
		for i in 60:
			var y := 1.0 - 2.0 * (i + 0.5) / 60.0
			var a := i * 2.39996
			var way := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
			var hit := net.intersect_segment(thing.back * from, thing.back * (from + way * LENS))
			if not hit.is_empty():
				nearest = minf(nearest, (thing.at * (hit.position as Vector3)).distance_to(from))
		if nearest < LENS:
			_say(frame, "THE LENS", "%s, %.2f m" % [_bodies[thing.body].name if thing.body >= 0 else _named(thing), snappedf(nearest, 0.1)], LENS - nearest)
	if world.terrain.height(from.x, from.z) > from.y - 0.08:
		_say(frame, "THE LENS", "the ground", 0.3)


## A head is on its neck, with everybody there is: us, guests, neighbours, islanders.
func _necks(frame: int) -> void:
	if frame % EVERY == 0 or _everybody.is_empty():
		_everybody.assign(stage.get_tree().root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Critter))
	for c in _everybody:
		if not is_instance_valid(c) or not c.is_visible_in_tree() or c.head == null or c._body == null:
			continue
		# A head nods about its middle, then its foot wanders and the neck stays closed all the same. What must
		# not change is how far it is from the neck to the middle of the head.
		var middle: Vector3 = c.get_script().get_script_constant_map().get("NAPE", Vector3(0, 0.42, 0))
		var neck := c._body.to_global(Critter.NECK)
		var long := (c._body.global_basis * middle).length()
		var off := absf(neck.distance_to(c.head.to_global(middle)) - long)
		var who := _call(c)
		if off > float(_loosest[0]):
			_loosest = [off, who, frame]
		if off > OFF:
			_say(frame, who, "NO NECK, the head is off it", off, "head")


## Does anybody we see jump from one place to another, whip round in one frame, or stand like a doll?
func _motion(frame: int, cam: Camera3D) -> void:
	for p: Player in world.players.values():
		if p == world.me or p._critter == null or not p._critter.is_visible_in_tree():
			continue
		var head := p._critter.head.global_transform
		var who := Net.name_of(p.id)
		if _heads.has(who) and frame - int(_heads[who][1]) == 1:
			var was: Transform3D = _heads[who][0]
			var far := head.origin.distance_to(was.origin)
			var turned := head.basis.orthonormalized().get_rotation_quaternion().angle_to(was.basis.orthonormalized().get_rotation_quaternion())
			if cam.is_position_in_frustum(head.origin):
				if far > 0.30:
					_moves.append("MOVE  %s  frame %3d  %s jumps %.2f m" % [name_, frame, who, far])
				if turned > 0.42:
					_moves.append("MOVE  %s  frame %3d  %s whips round %.0f degrees" % [name_, frame, who, rad_to_deg(turned)])
				var quiet: Array = _quiet.get_or_add(who, [frame, 0.0])
				quiet[1] += far + turned * 0.3
				if frame - int(quiet[0]) >= 36:
					if quiet[1] < 0.035:
						_moves.append("MOVE  %s  frames %3d to %3d  %s stands like a doll" % [name_, quiet[0], frame, who])
					_quiet.erase(who)
			else:
				_quiet.erase(who)
		_heads[who] = [head, frame]


## A name one can find again: the node and who it hangs on.
func _call(node: Node) -> String:
	var words: Array[String] = []
	var up: Node = node
	while up != null and up != world and words.size() < 4:
		if not str(up.name).begins_with("@"):
			words.append(str(up.name))
		elif up.get_script() != null and up.get_script().get_global_name():
			words.append(str(up.get_script().get_global_name()))
		if up.has_meta("piece"):
			var p: Base.Piece = world.base.pieces.get(up.get_meta("piece"))
			if p != null:
				words.append(p.kind)
				break
		up = up.get_parent()
	for p: Base.Piece in world.base.pieces.values():
		if p.node != null and (p.node == node or p.node.is_ancestor_of(node)):
			return p.kind
	return "/".join(words) if not words.is_empty() else "something (%s)" % [node.get_class()]


func _say(frame: int, a: String, b: String, deep: float, part := "") -> void:
	var key := a + " in " + b
	var list: Array = _said.get_or_add(key, [])
	if not list.is_empty() and frame - int(list[-1][1]) <= 3:
		list[-1][1] = frame
		if deep > float(list[-1][2]):
			list[-1][2] = deep
			list[-1][3] = part
			list[-1][4] = frame
	else:
		list.append([frame, frame, deep, part, frame])


## What the check sees, to know whether it can find anything at all.
func about() -> String:
	var parts := 0
	var ends := 0
	for body: Dictionary in _bodies:
		parts += body.parts.size()
		for part: Array in body.parts:
			ends += part[3].size()
	var names := {}
	for thing: Dictionary in _things.filter(func(x: Dictionary) -> bool: return is_instance_valid(x.node)):
		names[_call(thing.node)] = names.get(_call(thing.node), 0) + 1
	return "%d bodies %s, %d parts, %d ends, %d things: %s" % [_bodies.size(), _bodies.map(func(b: Dictionary) -> String: return b.name), parts, ends, _things.size(), str(names).left(700)]


func tell() -> int:
	print("NOTE  sees ", about())
	var n := 0
	var keys := _said.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(_said[a][0][0]) < int(_said[b][0][0]))
	for key: String in keys:
		for span: Array in _said[key]:
			if int(span[1]) - int(span[0]) < 1 and float(span[2]) < 0.08:
				continue                       # one frame, a hair's breadth
			n += 1
			print("CLIP  %s  frames %3d to %3d  %s, %.2f m%s" % [name_, span[0], span[1], key, span[2], " (%s, frame %d)" % [span[3], span[4]] if span[3] else ""])
	print("NOTE  necks %s: %d people, furthest off %.3f m (%s, frame %d)" % [name_, _everybody.size(), _loosest[0], _loosest[1], _loosest[2]])
	for line in _moves:
		print(line)
	print("CLIP  %s  %s" % [name_, "clean" if n == 0 else "%d places" % n])
	return n
