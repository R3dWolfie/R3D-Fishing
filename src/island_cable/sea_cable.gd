class_name SeaCable
extends RefCounted
## A cable along the sea floor as a few thin meshes of some forty metres each, so only what is close by is
## drawn. The ground is the same on every computer, so a way is only its corners.

const THICK := 0.055
const EVERY := 1.25                # metres from one ring of corners to the next
const CHUNK := 40.0
const SEEN := 74.0
const LONG_AGO := -1000.0

static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/sea_cable.gdshader")
	return _material


static func on_ground(world: World, at: Vector2) -> Vector3:
	return Vector3(at.x, world.terrain.height(at.x, at.y) + 0.05, at.y)


## Spots on the ground along a way. Each is [where, metres along, when it ran out, how deep].
static func spots(world: World, way: PackedVector2Array, from := 0.0, times := PackedFloat32Array()) -> Array:
	var out: Array = []
	var along := from
	for i in way.size() - 1:
		var long := way[i].distance_to(way[i + 1])
		var n := maxi(1, ceili(long / EVERY))
		for j in n:
			var t := float(j) / n
			out.append([on_ground(world, way[i].lerp(way[i + 1], t)), along + long * t, lerpf(times[i], times[i + 1], t) if times.size() > i + 1 else LONG_AGO])
			out[-1].append(maxf(-out[-1][0].y, 0.0))
		along += long
	if not way.is_empty():
		out.append([on_ground(world, way[-1]), along, times[-1] if times.size() == way.size() else LONG_AGO])
		out[-1].append(maxf(-out[-1][0].y, 0.0))
	return out


static func mesh(row: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var corners := PackedInt32Array()
	var sides := 5
	for i in row.size():
		var at: Vector3 = row[i][0]
		var way: Vector3 = ((row[mini(i + 1, row.size() - 1)][0] as Vector3) - (row[maxi(i - 1, 0)][0] as Vector3)).normalized()
		var side := way.cross(Vector3.UP).normalized()
		if side.is_zero_approx():
			side = Vector3.RIGHT
		var up := side.cross(way)
		for s in sides:
			var a := TAU * s / sides
			var out := side * cos(a) + up * sin(a)
			v.append(at + out * THICK)
			normals.append(out)
			uv.append(Vector2(row[i][1], a))
			uv2.append(Vector2(row[i][2], row[i][3] if float(row[i][2]) > LONG_AGO else 0.0))
			if i > 0:
				var b := (i - 1) * sides
				var n := (s + 1) % sides
				corners.append_array([b + s, b + sides + s, b + n, b + n, b + sides + s, b + sides + n])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = corners
	var out_ := ArrayMesh.new()
	if row.size() > 1:
		out_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out_


static func show(parent: Node3D, row: Array) -> MeshInstance3D:
	# Each has its own middle, or it would be seen or not from where the world begins.
	var mid: Vector3 = row[row.size() / 2][0]
	var own := row.map(func(spot: Array) -> Array: return [spot[0] - mid, spot[1], spot[2], spot[3]])
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(own)
	mi.position = mid
	mi.material_override = material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Settings.draw_until(mi, SEEN)
	parent.add_child(mi)
	return mi


## The whole of a cable that lies there already.
static func whole(parent: Node3D, world: World, way: PackedVector2Array) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var all := spots(world, way)
	var step := int(CHUNK / EVERY)
	var i := 0
	while i < all.size() - 1:
		out.append(show(parent, all.slice(i, mini(i + step + 1, all.size()))))
		i += step
	return out
