class_name GreatBell
extends RefCounted
## An old bell on a bent post, with a bit of green on it. Nobody remembers hanging it there.

const WOOD := Color("6d5140")
const BRASS := Color("c7974f")
const GREEN := Color("7d9a5b")
const ROPE := Color("d9c08f")


static func make() -> Node3D:
	var root := Node3D.new()
	var still := Soft.new()
	still.chain([Vector3(0, -0.02, 0.10), Vector3(-0.03, 0.6, 0.08), Vector3(0.02, 1.2, 0.05), Vector3(0.0, 1.72, 0.0), Vector3(0.0, 1.96, -0.22), Vector3(0.0, 1.98, -0.47)], [0.105, 0.088, 0.078, 0.068, 0.056, 0.05], func(_i: int) -> Color: return WOOD)
	still.ball(Vector3(0, 0.03, 0.10), Vector3(0.20, 0.09, 0.20), WOOD.darkened(0.2))
	for row: Array in [[Vector3(0.02, 1.74, 0.03), 0.10], [Vector3(-0.05, 0.10, 0.02), 0.12], [Vector3(0.07, 0.13, 0.14), 0.08], [Vector3(0.0, 2.0, -0.18), 0.075]]:
		still.ball(row[0], Vector3(row[1], row[1] * 0.55, row[1]), GREEN, Basis.IDENTITY, 6)
	_add(root, still)
	var swings := Node3D.new()
	swings.name = "Swings"
	swings.position = Vector3(0, 1.93, -0.47)
	root.add_child(swings)
	var bell := Soft.new()
	bell.ring(Vector3(0, -0.02, 0), Vector2(0.05, 0.05), 0.016, ROPE, Basis(Vector3.RIGHT, PI / 2))
	var rows: Array = []
	for cut: Array in [[-0.05, 0.03], [-0.07, 0.10], [-0.12, 0.145], [-0.22, 0.165], [-0.34, 0.185], [-0.42, 0.225], [-0.46, 0.262], [-0.475, 0.262], [-0.465, 0.235]]:
		var line: Array[Vector3] = []
		for i in 20:
			line.append(Vector3(cos(TAU * i / 20.0) * cut[1], cut[0], sin(TAU * i / 20.0) * cut[1]))
		rows.append(line)
	bell.sheet(rows, func(i: int, _j: int) -> Color: return BRASS.lerp(GREEN, [0.55, 0.40, 0.20, 0.05, 0.0, 0.0, 0.0, 0.0][mini(i, 7)]).darkened(0.12 if i in [2, 5] else 0.0), Vector3(0, -0.2, 0))
	bell.ball(Vector3(0, -0.47, 0), Vector3(0.05, 0.06, 0.05), WOOD.darkened(0.3))
	bell.limb(Vector3(0, -0.5, 0), Vector3(0.0, -0.82, 0.02), 0.014, 0.014, ROPE)
	bell.ball(Vector3(0, -0.86, 0.02), Vector3(0.04, 0.055, 0.04), ROPE.darkened(0.1))
	_add(swings, bell)
	return root


static func _add(to: Node3D, shape: Soft) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = shape.commit()
	mi.material_override = Critter.felt()
	to.add_child(mi)


## `since` is how long ago it was rung.
static func swing(bell: Node3D, since: float, now: float) -> void:
	var node: Node3D = bell.get_node("Swings")
	node.rotation.x = 0.55 * exp(-since * 0.55) * sin(since * 5.2) + 0.02 * sin(now * 1.1)
	node.rotation.z = 0.015 * sin(now * 0.8)
