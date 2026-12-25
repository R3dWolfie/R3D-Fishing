extends Bot
## tools/test.sh signs: words painted on something have it right behind them. Looks through every
## piece, ship and board in the world and feels behind the four corners and the middle of every
## line: nothing there, or more than a finger's breadth away, and from the side the words hang in the air.

const FAR := 0.03                # more than this between paint and wood shows
const HOLD := 0.35               # where nothing is that near, the words are over the edge

var seen := {}
var bad := {}
var _tri := {}


func _ready() -> void:
	await start()
	Net.play_solo()
	await wait(0.5)
	world.lurker.set_physics_process(false)
	world.neighbours.set_process(false)
	open_test_ideas()
	Net.set_rule("free_building", true)
	Clock.now = Clock.DAY * 1.4
	world.contest.record(1, 0, 0.39, 3.0, 8.0, 0, 0.0, 1)
	await wait(1.0)
	_look(world, "world")
	await _pieces()
	await _ships()
	check(seen.size() > 25, "%d kinds of writing looked at" % seen.size())
	for what: String in bad:
		check(false, "%s: %s" % [what, bad[what]])
	check(bad.is_empty(), "all of it lies on something")
	finish()


## What a piece needs to know to have something written on it.
func _data(kind: String) -> Dictionary:
	var mine := Cafe.my_key()
	return {"text": "Welcome home", "words": "Welcome home", "wants": "stone", "price": 12, "owner": mine, "name": "Hazel & Moss", "title": "Hazel & Moss", "by": "Moss", "by_name": "Moss", "for_name": "Hazel", "for": "", "inscription": "Day 4\nBiggest fish", "present": "", "label": {"name": "Hazel & Moss"}, "items": {"stone": 3, "jam": 2}, "goods": {"stone": 3}} if kind != "" else {}


func _pieces() -> void:
	var kinds: Array = Pieces.LIST.keys()
	var at := Vector3(-60, 40, -200)
	var n := 0
	for kind: String in kinds:
		var id := world.base._next_id
		var spot := at + Vector3(n % 12 * 6.0, 0, -(n / 12) * 6.0)
		if Pieces.LIST[kind].get("slot", "") != "free" or kind in ["castle", "treasure_map"]:
			continue
		world.base._add(id, kind, Vector3i.ZERO, 0, spot, 0.0, _data(kind), false)
		n += 1
		if n % 40 == 0:
			await wait(0.1)
		var p: Base.Piece = world.base.pieces.get(id)
		if p != null and p.node != null:
			p.node.set_meta("kind_", kind)
	await wait(1.2)
	for p: Base.Piece in world.base.pieces.values():
		if p.node != null:
			_look(p.node, p.kind)


func _ships() -> void:
	for kind: String in Ship.KINDS:
		var ship := world.shipyard._new_ship(900 + seen.size(), Vector3(60, 0.0, -260), 0.0, kind)
		if ship == null:
			continue
		ship.title = "Hazel & Moss"
		await wait(0.4)
		_look(ship, "ship " + kind)
		world.shipyard.ships.erase(ship.id)
		ship.queue_free()
		await wait(0.1)


func _look(from: Node, what: String) -> void:
	for l: Label3D in from.find_children("*", "Label3D", true, false):
		if l.billboard != BaseMaterial3D.BILLBOARD_DISABLED or l.text.strip_edges().is_empty() or not l.is_visible_in_tree() or l.no_depth_test:
			continue
		var key := "%s \"%s\"" % [what, l.text.replace("\n", " / ").left(30)]
		if seen.has(key):
			continue
		seen[key] = true
		var why := _hangs(l)
		if why:
			bad[key] = why


func _hangs(l: Label3D) -> String:
	var box := l.get_aabb()
	var solid: Array = []
	var top: Node = l
	for i in 5:                              # whatever it's painted on hangs somewhere near it in the tree
		if top.get_parent() == null or top.get_parent() == world:
			break
		top = top.get_parent()
	for m: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null and m.is_visible_in_tree() and m.global_transform.affine_inverse().is_finite() and (m.global_transform * m.get_aabb()).grow(HOLD).has_point(l.global_position):
			solid.append(m)
	if top is MeshInstance3D:
		solid.append(top)
	var worst := 0.0
	var where := ""
	for spot: Array in [["middle", 0.5, 0.5], ["left", 0.04, 0.5], ["right", 0.96, 0.5], ["top left", 0.1, 0.9], ["top right", 0.9, 0.9], ["bottom left", 0.1, 0.1], ["bottom right", 0.9, 0.1]]:
		if l.text.contains("\n") and spot[0] not in ["middle", "left", "right"]:
			spot = [spot[0], 0.5, spot[2]]                 # lines are of different lengths, the corners may be empty
		var p := l.global_transform * (box.position + Vector3(box.size.x * spot[1], box.size.y * spot[2], 0.0))
		var back := -l.global_basis.z.normalized()
		var near := INF
		for m: MeshInstance3D in solid:
			near = minf(near, _behind(m, p, back))
		if near == INF:
			return "nothing behind its %s" % spot[0]
		if near > worst:
			worst = near
			where = spot[0]
	return "%.0f mm of air behind its %s" % [worst * 1000.0, where] if worst > FAR else ""


## How far behind a point this mesh begins, or INF.
func _behind(m: MeshInstance3D, p: Vector3, back: Vector3) -> float:
	var id := m.mesh.get_instance_id()
	if not _tri.has(id):
		_tri[id] = m.mesh.generate_triangle_mesh()
	var tri: TriangleMesh = _tri[id]
	if tri == null:
		return INF
	var inv := m.global_transform.affine_inverse()
	var from := inv * (p - back * 0.004)                  # painted a hair inside is painted on
	var dir := inv.basis * back
	var hit := tri.intersect_ray(from, dir.normalized())
	if hit.is_empty():
		return INF
	var gap := (m.global_transform * (hit.position as Vector3)).distance_to(p)
	return gap if gap <= HOLD else INF
