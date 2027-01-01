class_name Openings
extends Node3D
## Where things go in when they come to a chest, a barrel or a machine by themselves. Lids jump
## open just before and clap shut after, or stay open a while when more is on its way; a drawer
## slides out; machines take it at their funnel or on their top. Only something to look at: what
## is in a chest was decided long before, by the host.

const UP := 1.66                   # radians a lid opens: a little past upright, so it stays
const SOONER := 0.30               # a lid opens this long before the first thing falls in
const LATER := 0.32                # and shuts this long after the last one
const MORE := 3.5                  # unless more comes within this many seconds

## Lids that come off, in the piece's own space. `hinge` behind, `top` where a sign stands on it.
const LIDS := {
	"chest": {"hinge": Vector3(0, 0.565, -0.30), "mouth": Vector3(0, 0.36, 0.05), "top": 0.785},
	"cafe_icebox": {"hinge": Vector3(0, 0.905, -0.37), "mouth": Vector3(0, 0.90, 0.05), "top": 1.165},
}
const DRAWER := {"at": Vector3(0.58, 1.55, 0.03), "out": 0.30, "mouth": Vector3(0.58, 1.53, 0.35)}

## The others. Add yours here before a world opens; anything unknown gets it put on top.
static var MOUTHS := {
	"parts_shelf": DRAWER.mouth,
	"fish_barrel": Vector3(0, 1.16, 0), "windup_mole": Vector3(0.0, 0.46, 0.3),
	"campfire": Vector3(0, 0.32, 0.02), "kiln": Vector3(0, 1.56, 0), "sunfurnace": Vector3(0, 0.92, 0),
	"sawbench": Vector3(0.62, 0.93, 0.05), "solder_bench": Vector3(0.06, 0.99, 0.2), "winder": Vector3(-0.42, 1.2, 0),
	"printer": Vector3(0, 0.86, 0.2), "cnc": Vector3(0.2, 0.9, 0.1), "lathe": Vector3(0, 0.9, 0.14), "sewing": Vector3(-0.38, 0.93, 0.14),
	"flour_mill": Vector3(-0.06, 0.24, 0), "spark_mill": SparkMillLooks.DRUM + Vector3(0, 0.12, 0),
	"delivery_crate": Vector3(0, 0.72, 0),
	"electric_stove": Vector3(-0.45, 1.02, 0.14), "fryer": Vector3(0, 1.12, 0), "coffee_machine": Vector3(-0.055, 0.64, -0.03), "waffle_iron": Vector3(0.235, 0.19, 0.02),
	"popcorn_cart": Vector3(0, 1.84, 0), "dishwasher": Vector3(0, 0.50, 0.40), "big_fridge": Vector3(0, 1.08, 0.40), "train_station": Vector3(0, 0.90, 0),      # src/lively
	"goods_pot": Vector3(-0.50, 0.70, 0), "goods_barrel": Vector3(0.19, 0.64, 0.33),      # src/trade: the kettle, the jar in front
}
## What it bends towards on the way, for those with something in the way right above.
const ROUND := {"kiln": Vector3(0.12, 2.6, 0.1), "sunfurnace": Vector3(1.0, 1.15, -1.0), "printer": Vector3(0.35, 1.5, 0.95), "campfire": Vector3(0.1, 1.05, -0.5), "windup_mole": Vector3(-0.1, 1.2, 0.75)}
## Things vanish into these. On everything else they lie for a moment, then they're put away.
const DEEP := ["chest", "cafe_icebox", "parts_shelf", "fish_barrel", "kiln", "winder", "campfire", "goods_pot", "goods_barrel", "delivery_crate", "big_fridge", "popcorn_cart", "dishwasher"]


class Lid:
	var p: Base.Piece
	var node: Node3D               # the model it belongs to; a new model starts shut
	var body: MeshInstance3D
	var shut: Mesh
	var leaf: MeshInstance3D
	var turn := 0.0                # radians, or metres for a drawer
	var speed := 0.0
	var from := 0.0
	var till := 0.0
	var opened := false


var tidy: Tidy
var lids := {}                     # piece id -> Lid
var _time := 0.0


## Something falls in from `first` to `last` seconds from now. Returns the point it goes to.
func expect(p: Base.Piece, first: float, last: float) -> Vector3:
	if p.node == null or not (LIDS.has(p.kind) or p.kind == "parts_shelf"):
		return mouth(p)
	var lid: Lid = lids.get(p.id)
	if lid == null or lid.node != p.node:
		if LIDS.has(p.kind) and _covered(p):
			return p.node.global_transform * Vector3(0, float(LIDS[p.kind].top), 0.08)
		lid = _take_off(p)
		if lid == null:
			return mouth(p)
		lid.from = _time + first - SOONER
		lids[p.id] = lid
	lid.till = maxf(lid.till, _time + last + LATER)
	lid.from = minf(lid.from, _time + first - SOONER)
	return mouth(p)


static func mouth(p: Base.Piece) -> Vector3:
	var at: Vector3 = LIDS[p.kind].mouth if LIDS.has(p.kind) else MOUTHS.get(p.kind, Vector3.UP * float(Pieces.LIST[p.kind].get("size", Vector3.ONE).y))
	return p.node.global_transform * at if p.node != null else p.pos + at.rotated(Vector3.UP, p.yaw)


## The way there: up a little, over the edge and in from above. `u` from 0 to 1.
static func way(p: Base.Piece, from: Vector3, to: Vector3, u: float) -> Vector3:
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	var over := Vector3(to.x, maxf(from.y, to.y + 0.3) + 0.08 + flat * 0.45, to.z)
	if ROUND.has(p.kind) and p.node != null:
		over = p.node.global_transform * (ROUND[p.kind] as Vector3)
	return from.lerp(over, u).lerp(over.lerp(to, u), u)


## Somebody or something stands on it.
func _covered(p: Base.Piece) -> bool:
	var size: Vector3 = Pieces.LIST[p.kind].size
	var top := float(LIDS[p.kind].top)
	var box := BoxShape3D.new()
	box.size = Vector3(size.x * 0.8, 0.3, size.z * 0.7)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = box
	ask.transform = p.node.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0, top + 0.26, 0))
	ask.collision_mask = World.SOLID & ~World.ROCK
	ask.exclude = [p.node.get_child(0).get_rid()] if p.node.get_child(0) is CollisionObject3D else []
	if not get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty():
		return true
	for who: Player in tidy.base.world.players.values():
		var there: Vector3 = p.node.global_transform.affine_inverse() * who.global_position
		if absf(there.x) < size.x * 0.6 and absf(there.z) < size.z * 0.6 and there.y > top - 0.3 and there.y < top + 0.6:
			return true
	return false


## The closed model makes way for one with a hollow and a lid of its own.
func _take_off(p: Base.Piece) -> Lid:
	var whole := Pieces.plain(p.kind)
	for one: Node in p.node.get_children():
		var body := one as MeshInstance3D
		if body == null or body.mesh != whole:
			continue
		var lid := Lid.new()
		lid.p = p
		lid.node = p.node
		lid.body = body
		lid.shut = whole
		lid.leaf = MeshInstance3D.new()
		lid.leaf.material_override = body.material_override
		match p.kind:
			"chest":
				body.mesh = _mesh("chest_open", _chest)
				lid.leaf.mesh = _mesh("chest_lid", func(k: MeshKit) -> void:
					RoundLooks.chest_lid(k)
					RoundLooks._board(k, Vector3(0, 0.572, 0), Vector3(1.05, 0.024, 0.68), 0.06, 0.01, RoundLooks.PALE.darkened(0.1))
					Homely._soft(k, Vector3(0, 0.568, 0), Vector3(0.94, 0.05, 0.56), 0.024, Color("8fc4bd")))
			"cafe_icebox":
				body.mesh = _mesh("icebox_open", _icebox)
				lid.leaf.mesh = _mesh("icebox_lid", func(k: MeshKit) -> void:
					CafeLooks.icebox_lid(k)
					RoundLooks._board(k, Vector3(0, 0.907, 0), Vector3(1.21, 0.024, 0.84), 0.06, 0.01, Color("a9d5dc"))
					Homely._soft(k, Vector3(0, 0.903, 0), Vector3(1.08, 0.05, 0.7), 0.024, Color("dff0ee")))
			_:
				lid.leaf.mesh = _mesh("shelf_drawer", _drawer)
		p.node.add_child(lid.leaf)
		# Painted like the rest of it.
		for row: Dictionary in body.get_property_list():
			if str(row.name).begins_with("instance_shader_parameters/"):
				lid.leaf.set(row.name, body.get(row.name))
		_pose(lid)
		return lid
	return null


func _process(delta: float) -> void:
	_time += delta
	for id: int in lids.keys():
		var lid: Lid = lids[id]
		if not is_instance_valid(lid.node) or not is_instance_valid(lid.body) or lid.p.node != lid.node or not is_instance_valid(lid.leaf):
			lids.erase(id)
			continue
		var open := _time >= lid.from and (_time < lid.till or _more(id))
		if open and not lid.opened:
			lid.opened = true
			Sfx.play_at("fit_click", lid.node.global_position + Vector3.UP * 0.6, -15.0, randf_range(0.8, 0.95), 14.0)
		var full: float = DRAWER.out if lid.p.kind == "parts_shelf" else UP
		var left := minf(delta, 0.1)
		while left > 0.0:
			var step := minf(left, 0.008)
			left -= step
			if open:
				lid.speed += ((full - lid.turn) * 520.0 - lid.speed * 27.0) * step
			else:
				lid.speed -= full * (30.0 + 60.0 * (1.0 - lid.turn / full)) * step       # it tips over and falls shut
			lid.turn += lid.speed * step
			if lid.turn < 0.0:
				lid.turn = 0.0
				if lid.opened and not open and lid.speed < -full * 2.0:
					Sfx.play_at("knock", lid.node.global_position + Vector3.UP * 0.6, -13.0, randf_range(1.25, 1.4), 16.0)
				lid.speed = -lid.speed * 0.16 if lid.speed < -full * 2.0 else 0.0
		_pose(lid)
		if not open and lid.opened and lid.turn <= 0.0 and lid.speed <= 0.0:
			lid.body.mesh = lid.shut
			lid.leaf.queue_free()
			lids.erase(id)


func _pose(lid: Lid) -> void:
	if lid.p.kind == "parts_shelf":
		lid.leaf.position = Vector3(0, 0, lid.turn)
		return
	var hinge: Vector3 = LIDS[lid.p.kind].hinge
	lid.leaf.transform = Transform3D(Basis.IDENTITY, hinge) * Transform3D(Basis(Vector3.RIGHT, -lid.turn), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hinge)
	# The sign on it lies down on its back as the lid opens, so nothing stands far out behind.
	if lid.p.parts.has("sign") and is_instance_valid(lid.p.parts.sign):
		var rest := TidyLooks.sign_at(lid.p.kind)
		var foot := Vector3(0, float(LIDS[lid.p.kind].top) + 0.03, rest.z - 0.03)
		var lies := Basis(Vector3.RIGHT, -PI * 0.5 * smoothstep(0.0, UP * 0.8, lid.turn))
		(lid.p.parts.sign as Node3D).transform = lid.leaf.transform * Transform3D(Basis.IDENTITY, foot) * Transform3D(lies, Vector3.ZERO) * Transform3D(Basis.IDENTITY, rest - foot)


func _more(id: int) -> bool:
	for shell: Tidy.Shell in tidy.shells.values():
		if not shell.waits and not shell.path.is_empty() and shell.path[-1] == id and shell.ends > Clock.now - 0.5 and shell.ends < Clock.now + MORE:
			return true
	return false


# ------------------------------------------------------------------ models

static var _made := {}


static func _mesh(name_: String, build: Callable) -> ArrayMesh:
	if not _made.has(name_):
		var k := MeshKit.new()
		build.call(k)
		k.soften()
		_made[name_] = k.commit()
	return _made[name_]


## The inside of a box: walls that look inwards, a bottom, and the rim up to the outer edge.
static func _hollow(k: MeshKit, inner: Vector2, outer: Vector2, low: float, high: float, wall: Color, bottom: Color, rim: Color) -> void:
	var round_ := func(half: Vector2, corner: float, y: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for c in 4:
			var mid: Vector2 = Vector2(half.x - corner, half.y - corner) * [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][c]
			for i in 5:
				var a := PI * 0.5 * (c + i / 4.0)
				out.append(Vector3(mid.x + cos(a) * corner, y, mid.y + sin(a) * corner))
		return out
	var edge: PackedVector3Array = round_.call(outer, 0.1, high)
	var top: PackedVector3Array = round_.call(inner, 0.07, high)
	var foot: PackedVector3Array = round_.call(inner - Vector2(0.01, 0.01), 0.07, low)
	for i in 20:
		var n := (i + 1) % 20
		k.quad_out(edge[i], edge[n], top[n], top[i], rim, Vector3(0, high - 1.0, 0))
		var far := (top[i] + foot[n]) * 0.5 * Vector3(3.0, 1.0, 3.0)
		k.quad_out(top[i], top[n], foot[n], foot[i], wall, far)
		k.tri_out(Vector3(0, low, 0), foot[i], foot[n], bottom, Vector3(0, low - 1.0, 0))


static func _chest(k: MeshKit) -> void:
	RoundLooks.chest_box(k, false)
	_hollow(k, Vector2(0.44, 0.255), Vector2(0.514, 0.314), 0.22, 0.572, RoundLooks.WOOD.darkened(0.32), RoundLooks.DARK.darkened(0.35), RoundLooks.DARK.lightened(0.17))


## Full of ice, as it should be.
static func _icebox(k: MeshKit) -> void:
	CafeLooks.icebox_box(k)
	RoundLooks._rim(k, Vector3(0, 0.90, 0), Vector2(0.53, 0.32), 0.12, 0.035, Color("a9d5dc"))
	for i in 34:
		var a := i * 2.4
		var r := sqrt((i + 0.5) / 34.0)
		k.blob(Vector3(cos(a) * r * 0.46, 0.895, sin(a) * r * 0.26), Vector3(0.075, 0.035 + 0.012 * (i % 3), 0.07), [Color("eefaff"), Color("cfeef7"), Color("ddf4fb")][i % 3], 4, 7)


## The top right drawer once more, with room in it.
static func _drawer(k: MeshKit) -> void:
	var at: Vector3 = DRAWER.at
	var pink := Color("f58fb0")
	RoundLooks._board(k, at + Vector3(0, 0, 0.165), Vector3(0.259, 0.204, 0.036), 0.017, 0.016, pink)
	for s: float in [-1.0, 1.0]:
		RoundLooks._board(k, at + Vector3(s * 0.116, -0.005, -0.005), Vector3(0.024, 0.19, 0.33), 0.011, 0.01, pink.darkened(0.06))
	RoundLooks._board(k, at + Vector3(0, -0.09, -0.005), Vector3(0.23, 0.02, 0.33), 0.01, 0.009, pink.darkened(0.4))
	k.blob(at + Vector3(0, -0.035, 0.188), Vector3(0.028, 0.028, 0.02), RoundLooks.BRASS, 4, 9)
	k.blob(at + Vector3(0, 0.04, 0.183), Vector3(0.06, 0.024, 0.006), RoundLooks.CREAM, 3, 10)
