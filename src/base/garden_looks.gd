class_name GardenLooks
## Shared meshes for six small plants, garden tools and furniture.

const GREEN := Color("6ba552")
const DEEP := Color("397444")
const PALE := Color("c2d884")
const WOOD := Color("af7549")
const EDGE := Color("d9a66f")
const IRON := Color("536c73")
const ITEMS := ["weed", "compost", "carrot", "pea", "seed_carrot", "seed_pea", "roast_carrot", "pea_bowl", "spoiled_fish"]
const NEW_FLOWERS := ["peachbloom", "plum_bell", "honey_spire"]
const FLOWER_LEAVES := {
	"daisy": Vector3(0.26, 0.14, 0.057), "poppy": Vector3(0.31, 0.18, 0.048),
	"tulip": Vector3(0.34, 0.13, 0.076), "sunflower": Vector3(0.52, 0.21, 0.092),
	"bluebell": Vector3(0.24, 0.15, 0.040), "lavender": Vector3(0.36, 0.14, 0.026),
	"peachbloom": Vector3(0.31, 0.155, 0.074), "plum_bell": Vector3(0.29, 0.18, 0.043),
	"honey_spire": Vector3(0.43, 0.155, 0.035),
}

static var _meshes := {}
static var _motion := {}
static var _water: ShaderMaterial
static var _gold: StandardMaterial3D


static func mesh(kind: String) -> ArrayMesh:
	if not _meshes.has(kind):
		var k := MeshKit.new()
		build(k, kind)
		_meshes[kind] = k.commit()
	return _meshes[kind]


static func star_mesh(count: int) -> ArrayMesh:
	var key := "harvest_stars%d" % count
	if not _meshes.has(key):
		var soft := Soft.new()
		for i in count:
			var at_ := Vector3((i - (count - 1) * 0.5) * 0.15, 0.026 if i == 1 and count == 3 else 0.0, 0)
			soft.star(at_, 0.068, Color("f7bb5f"))
			soft.star(at_ + Vector3(0.0, 0.005, 0.021), 0.050, Color("ffe6a1"))
		_meshes[key] = soft.commit()
	return _meshes[key]


static func harvest_stars(count: int) -> MeshInstance3D:
	if _gold == null:
		_gold = StandardMaterial3D.new()
		_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_gold.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_gold.billboard_keep_scale = true
		_gold.vertex_color_use_as_albedo = true
		_gold.no_depth_test = true
	var node := MeshInstance3D.new()
	node.mesh = star_mesh(count)
	node.material_override = _gold
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func sample(kind: String) -> ArrayMesh:
	var key := "sample/" + kind
	if not _meshes.has(key):
		var k := MeshKit.new()
		build(k, kind)
		if kind == "planter":
			var ground := soil(0.46, false, false)
			for i in Garden.PLACES:
				var arrays := ground.surface_get_arrays(0)
				for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
					k.verts.append(v + Garden.center(i))
				k.norms.append_array(arrays[Mesh.ARRAY_NORMAL])
				k.cols.append_array(arrays[Mesh.ARRAY_COLOR])
		else:
			build(k, "compost_lid" if kind == "compost_bin" else "scarecrow_sleeves")
		_meshes[key] = k.commit()
	return _meshes[key]


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		"planter":
			_bed(k)
		"compost_bin":
			_bin(k)
		"compost_lid":
			_lid(k)
		"compost_worm":
			_worm(k)
		"compost_steam":
			for i in 4:
				k.blob(Vector3(0, i * 0.15, 0), Vector3(0.075, 0.055, 0.075), Color("f7dfb3"), 4, 6)
		"scarecrow":
			_crow(k)
		"scarecrow_sleeves":
			_sleeves(k)
		"garden_gull":
			_gull(k)
		"garden_weed":
			_weed(k, Vector3.ZERO, 1.0)
		"giant_pumpkin":
			_pumpkin(k, Vector3(0, 0.27, 0), 0.53, Color("e58a3d"), 9)
			for i in 5:
				_leaf(k, Vector3(0, 0.03, 0), i * 2.4, 0.44, 0.12, GREEN)
		_:
			return Compost.build(k, kind) or GrowLooks.build(k, kind)
	return true


static func _bed(k: MeshKit) -> void:
	for x: float in [-0.64, 0.64]:
		for z: float in [-0.29, 0.29]:
			k.blob(Vector3(x, 0.077, z), Vector3(0.15, 0.087, 0.13), WOOD.darkened(0.2), 5, 8)
	k.blob(Vector3(0, 0.21, 0), Vector3(0.89, 0.17, 0.49), WOOD.darkened(0.25), 7, 16)
	# The rails form a rounded lip with open soil in the middle.
	for z: float in [-0.43, 0.43]:
		for i in 3:
			k.blob(Vector3(0, 0.19 + i * 0.085, z), Vector3(0.89 + i * 0.015, 0.067, 0.084), WOOD.lightened(i * 0.065), 6, 14)
		k.blob(Vector3(0, 0.405, z), Vector3(0.89, 0.057, 0.082), EDGE, 6, 14)
	for x: float in [-0.824, 0.824]:
		for i in 3:
			k.blob(Vector3(x, 0.19 + i * 0.085, 0), Vector3(0.084, 0.067, 0.45), WOOD.lightened(i * 0.06), 6, 14)
		k.blob(Vector3(x, 0.405, 0), Vector3(0.081, 0.056, 0.46), EDGE, 6, 14)
		for z: float in [-0.434, 0.434]:
			k.blob(Vector3(x, 0.409, z), Vector3(0.086, 0.067, 0.086), EDGE.lightened(0.09), 5, 8)
	for x: float in [-0.67, 0.67]:
		for z: float in [-0.508, 0.508]:
			k.blob(Vector3(x, 0.34, z), Vector3(0.018, 0.018, 0.009), IRON, 4, 6)


static func soil(moisture: float, rich: bool, firm: bool) -> ArrayMesh:
	var damp := clampi(int(moisture * 5.0), 0, 5)
	var key := "soil%d%s%s" % [damp, rich, firm]
	if not _meshes.has(key):
		var k := MeshKit.new()
		var c := Color("a67a58").lerp(Color("5e4335"), damp / 5.0)
		if rich:
			c = c.darkened(0.20)
		k.blob(Vector3(0, -0.059, 0), Vector3(0.295, 0.070 if firm else 0.082, 0.244), c, 5, 10)
		for i in (2 if firm else 5):
			var a := i * 2.4 + 0.3
			var r := 0.045 + i * 0.025
			k.blob(Vector3(cos(a) * r, 0.004, sin(a) * r), Vector3(0.032, 0.012, 0.022), c.lightened(0.12 + (0.14 if rich else 0.0)), 3, 5)
		_meshes[key] = k.commit()
	return _meshes[key]


static func crop(id: String, step: int) -> ArrayMesh:
	if OwnPlants.is_own(id):
		return OwnPlantLooks.plant(id, step)
	var info: Dictionary = Items.CROPS.get(id, {})
	var looks: String = info.get("looks", id)
	var key := "crop/%s/%d" % [looks, step]
	if not _meshes.has(key):
		var k := MeshKit.new()
		if not SeaFarmLooks.crop(k, looks, step):
			_crop(k, looks, step)
		_meshes[key] = k.commit()
	return _meshes[key]


static func _crop(k: MeshKit, id: String, step: int) -> void:
	var size: float = [0.24, 0.47, 0.76, 0.94, 1.0][step]
	var ripe := step == 4
	if IsleCraft.crop(k, id, Vector3.ZERO, size) or SmoresLooks.crop(k, id, step) or BakeLooks.crop(k, id, step) or FieldCropLooks.crop(k, id, step) or DrinkLooks.crop(k, id, step):
		return
	if id in Items.FLOWERS:
		if step >= 3:
			Plants.flower(k, id, Vector3.ZERO, size * (0.92 if ripe else 0.78), 2.0)
			Plants.flower(k, id, Vector3(0.10, 0, -0.05), size * (0.64 if ripe else 0.48), -0.7)
		else:
			var leaf: Vector3 = FLOWER_LEAVES[id]
			var top := Vector3(-0.024, leaf.x, 0) * size
			var tint := GREEN.lerp(Color("769487"), 0.55) if id in ["lavender", "honey_spire"] else GREEN
			_stem(k, Vector3.ZERO, top, 0.013, tint)
			for i in step + 2:
				var lift := top * (0.24 + i * 0.16)
				var length_ := leaf.y * (size + 0.10)
				_leaf(k, lift, i * 2.35, length_, leaf.z * (size + 0.10), tint.lerp(PALE, 0.2 * (i % 2)))
			if step == 2:
				k.blob(top, Vector3(0.028, 0.045 if id in ["tulip", "honey_spire"] else 0.031, 0.026), Items.LIST[id].flower.darkened(0.23), 5, 6)
		return
	match id:
		"tomato":
			var top := Vector3(0.035 * size, 0.67 * size, 0.02)
			_stem(k, Vector3.ZERO, top, 0.017, GREEN)
			for i in step + 3:
				var a := i * 2.3
				var leaf_at := top * (0.2 + i * 0.105)
				_leaf(k, leaf_at, a, 0.23 * size, 0.063 * size, GREEN)
				if step >= 2:
					_leaf(k, leaf_at + Vector3(cos(a), 0, sin(a)) * 0.086, a - 0.72, 0.11 * size, 0.038 * size, DEEP.lightened(0.11))
			if step >= 2:
				var post := Vector3(-0.098, 0, -0.03)
				_stem(k, post, post + Vector3.UP * (0.79 * size), 0.02, WOOD)
				k.rod(Vector3(-0.122, top.y * 0.65, -0.03), Vector3(0.035, top.y * 0.66, -0.003), 0.016, 0.012, 5, Color("e7ce9a"))
			for i in maxi(0, step - 1):
				var berry := Vector3(cos(i * 2.12), 0, sin(i * 2.12)) * 0.114 + Vector3(0, 0.19 + i * 0.14, 0)
				_stem(k, Vector3(0.025, berry.y + 0.065, 0.01), berry, 0.011, GREEN)
				if step == 2:
					_bloom(k, berry, 0.041, Color("ffe087"), Color("bd7845"), 5)
				else:
					k.blob(berry, Vector3(0.068, 0.061, 0.067) * (1.0 if ripe else 0.68), Color("db5136") if ripe else Color("aebf56"), 6, 8)
					_calyx(k, berry + Vector3.UP * (0.054 if ripe else 0.035), 0.045)
		"pumpkin":
			for i in step + 2:
				var a := i * 2.4
				var leaf_at := Vector3(cos(a) * 0.10, 0.03, sin(a) * 0.10) * size
				_stem(k, Vector3.ZERO, leaf_at + Vector3.UP * 0.06 * size, 0.013 * size, GREEN)
				_leaf(k, leaf_at + Vector3.UP * 0.06 * size, a, 0.18 * size, 0.103 * size, GREEN)
			if step == 2:
				_bloom(k, Vector3(-0.08, 0.13, 0.025), 0.061, Color("f1ac42"), EDGE, 5)
			if step >= 3:
				_pumpkin(k, Vector3(0.036, 0.068 if ripe else 0.042, 0.02), 0.151 if ripe else 0.086, Color("f39a39") if ripe else Color("a9bd59"), 7)
		"flax":
			for i in step + 2:
				var a := i * 2.4
				var foot := Vector3(cos(a), 0, sin(a)) * 0.07 * size
				var top := foot * 1.7 + Vector3.UP * (0.52 + 0.085 * (i % 3)) * size
				_stem(k, foot, top, 0.009, Color("a2aa55") if ripe else GREEN)
				for j in 3:
					_leaf(k, foot.lerp(top, 0.25 + j * 0.18), a + j, 0.12 * size, 0.019 * size, PALE.darkened(0.19))
				if step >= 2:
					if ripe:
						k.blob(top, Vector3(0.030, 0.038, 0.030), Color("dbb66e"), 5, 6)
					else:
						_bloom(k, top, 0.036 * size, Color("819adb"), Color("f2d476"), 5)
		"carrot":
			for i in step + 3:
				var a := i * 2.4
				var top := Vector3(cos(a) * 0.14, 0.39 + 0.035 * (i % 3), sin(a) * 0.14) * size
				_stem(k, Vector3.ZERO, top, 0.010, GREEN)
				for j in 2 + step:
					var at := top * (0.36 + j * 0.105)
					_leaf(k, at, a + (0.8 if j % 2 else -0.8), 0.11 * size, 0.026 * size, GREEN.lightened(0.08 * (j % 3)))
				if step >= 3 and i % 2 == 0:
					_bloom(k, top, 0.032, Color("f4e5ba"), Color("e6be70"), 5)
			if step >= 2:
				k.blob(Vector3(0, 0.003, 0), Vector3(0.087, 0.056, 0.075) * size, Color("ed8838") if ripe else Color("ddaa59"), 6, 9)
		"pea":
			var last := Vector3.ZERO
			for i in step + 3:
				var a := i * 1.6
				var point := Vector3(sin(a) * 0.085, 0.12 + i * 0.098, cos(a) * 0.04) * size
				_stem(k, last, point, 0.014, DEEP)
				for side: float in [-1.0, 1.0]:
					_leaf(k, point, a + side * 0.8, 0.15 * size, 0.054 * size, GREEN)
				if step == 2 or step == 3 and i % 2 == 0:
					_bloom(k, point + Vector3(0.04, 0, 0.055), 0.031, Color("f0c2d7"), Color("b4739e"), 4)
				if step >= 3 and i % 2 == 1:
					_pod(k, point + Vector3(0, -0.071, 0.065), 0.25 * size, ripe)
				last = point
		"glowcap":
			for i in step + 1:
				var foot := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (i * 0.032)
				var tall := (0.23 + 0.07 * (i % 3)) * size
				_stem(k, foot, foot + Vector3.UP * tall, 0.022, Color("cfe0d8"))
				var cap := Color("68d8ab") if ripe else Color("89aec1")
				k.blob(foot + Vector3.UP * tall, Vector3(0.103, 0.052, 0.095) * size, MeshKit.glow(cap, 0.43), 6, 8)
				if step >= 2:
					for j in 3:
						var a := j * 2.4
						k.blob(foot + Vector3(cos(a) * 0.05 * size, tall + 0.037 * size, sin(a) * 0.05 * size), Vector3.ONE * 0.014 * size, MeshKit.glow(Color("e0ffe6"), 0.3), 4, 6)
		"glow":
			for i in step + 1:
				var a := i * 2.4
				var top := Vector3(cos(a) * i * 0.032, (0.35 + 0.11 * (i % 2)) * size, sin(a) * i * 0.032)
				_stem(k, Vector3.ZERO, top, 0.018, Color("627254"))
				var c := Color("ffca58") if ripe else Color("aadb8d")
				k.blob(top, Vector3(0.057, 0.089, 0.057) * size, MeshKit.glow(c, 0.59), 5, 8)
				if step >= 2:
					_calyx(k, top - Vector3.UP * 0.055 * size, 0.049 * size)
		_:
			# The roots show through the earth only when ready to lift.
			for i in step + 3:
				var a := i * 2.4
				var top := Vector3(cos(a) * 0.12, 0.24 + 0.057 * (i % 3), sin(a) * 0.12) * size
				_stem(k, Vector3.ZERO, top, 0.015, DEEP)
				_leaf(k, top, a, 0.17 * size, 0.073 * size, GREEN)
				_leaf(k, top * 0.66, a + 0.7, 0.13 * size, 0.054 * size, DEEP.lightened(0.12))
				if step == 3 or step == 2 and i == 1:
					_bloom(k, top + Vector3.UP * 0.047, 0.032, Color("d9cae8"), Color("edbf58"), 5)
				if ripe and i % 2 == 0:
					k.blob(Vector3(cos(a) * 0.12, 0.015, sin(a) * 0.12), Vector3(0.076, 0.053, 0.061), Color("c69860"), 6, 8)


static func _stem(k: MeshKit, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	k.rod(a, b, width, width * 0.70, 6, color)


static func _leaf(k: MeshKit, foot: Vector3, angle: float, length_: float, width: float, color: Color) -> void:
	var along := Vector3(cos(angle), 0, sin(angle))
	var across := along.cross(Vector3.UP)
	var middle := foot + along * length_ * 0.49 + Vector3.UP * length_ * 0.17
	var up := middle + Vector3.UP * width * 0.24
	var tip := foot + along * length_ + Vector3.UP * length_ * 0.14
	var a := middle - across * width
	var b := middle + across * width
	var low := foot.lerp(middle, 0.57)
	for s: float in [-1.0, 1.0]:
		var rim := a if s < 0.0 else b
		var shoulder := low + across * width * s * 0.67
		k.fin(foot, shoulder, up, color)
		k.fin(shoulder, rim, up, color.lightened(0.05 if s > 0 else 0.0))
		k.fin(up, rim, tip, color.lightened(0.10 if s > 0 else 0.02))


static func _bloom(k: MeshKit, at_: Vector3, r: float, color: Color, eye: Color, petals: int) -> void:
	for i in petals:
		var a := i * TAU / petals
		var out := Vector3(cos(a), 0.22, sin(a))
		k.blob(at_ + out * r * 0.62, Vector3(r * 0.48, r * 0.27, r * 0.48), color.lightened(0.07 * (i % 2)), 4, 6)
	k.blob(at_ + Vector3.UP * r * 0.24, Vector3(r * 0.34, r * 0.22, r * 0.34), eye, 4, 7)


static func _calyx(k: MeshKit, at_: Vector3, r: float) -> void:
	for i in 5:
		_leaf(k, at_, i * TAU / 5.0, r, r * 0.23, DEEP)


static func _pumpkin(k: MeshKit, at_: Vector3, r: float, c: Color, ribs: int) -> void:
	var loops: Array[PackedVector3Array] = []
	var sides := ribs * 5
	for y in 11:
		var row := PackedVector3Array()
		var tilt := PI * y / 10.0
		for x in sides:
			var a := TAU * x / sides
			var lobe := cos(a * ribs)
			var reach := pow(sin(tilt), 0.81) * (0.88 + 0.12 * lobe)
			row.append(at_ + r * Vector3(cos(a) * reach, cos(tilt) * (0.59 - 0.077 * pow(absf(cos(tilt)), 4.0)), sin(a) * reach))
		loops.append(row)
	for y in 10:
		for x in sides:
			var other := (x + 1) % sides
			var lobe := cos(TAU * (x + 0.5) / 5.0)
			var shade := c.darkened((1.0 - lobe) * 0.064 + maxf(0.0, (y - 5) * 0.031))
			k.quad_out(loops[y][x], loops[y][other], loops[y + 1][other], loops[y + 1][x], shade, at_)
	var stem := at_ + Vector3.UP * r * 0.46
	k.blob(stem, Vector3(0.25, 0.060, 0.25) * r, c.darkened(0.22), 5, 10)
	var joint := at_ + Vector3(0.025, 0.65, -0.02) * r
	_stem(k, stem, joint, r * 0.14, Color("7e8b53"))
	_stem(k, joint, joint + Vector3(0.16, 0.13, -0.075) * r, r * 0.092, Color("9a9d60"))
	var last := at_ + Vector3(0.10, 0.52, -0.03) * r
	for i in 8:
		var a := i * 0.89
		var next := at_ + Vector3(0.22 + i * 0.044, 0.54 + sin(a) * 0.17, cos(a) * 0.16) * r
		_stem(k, last, next, r * 0.025, GREEN)
		last = next


static func _pod(k: MeshKit, at_: Vector3, size: float, ripe: bool) -> void:
	var c := Color("82b850") if ripe else Color("a4be69")
	var tip := at_ + Vector3(0.16, 0.78, 0.16) * size
	var turn := Basis(Vector3.BACK, -0.24)
	var shell := Soft.new()
	shell.ball(at_.lerp(tip, 0.43), Vector3(0.20, 0.48, 0.155) * size, c, turn, 6)
	_merge(k, shell)
	k.rod(at_ + Vector3(0.02, 0.24, 0.085) * size, tip + Vector3(-0.04, -0.08, 0.03) * size, 0.040 * size, 0.017 * size, 6, c.lightened(0.16))
	for i in 3:
		var pea := at_.lerp(tip, 0.20 + i * 0.21) + Vector3(0.038, 0, 0.111) * size
		k.blob(pea, Vector3(0.111, 0.126, 0.070) * size, c.lightened(0.03 * i), 5, 7)
	_stem(k, tip, tip + Vector3(0.05, 0.09, -0.065) * size, size * 0.053, DEEP)


static func _weed(k: MeshKit, at_: Vector3, size: float) -> void:
	for i in 6:
		_leaf(k, at_ + Vector3.UP * size * 0.021, i * 2.4, size * (0.13 + 0.015 * (i % 3)), size * 0.042, Color("9bb84e").darkened(0.09 * (i % 3)))
	var top := at_ + Vector3(0.045, 0.20, 0.005) * size
	_stem(k, at_, top, 0.012 * size, DEEP)
	_bloom(k, top, 0.039 * size, Color("e8d588"), Color("cc9b44"), 6)


static func flower(k: MeshKit, id: String, at_: Vector3, size: float, turn: float) -> void:
	var c: Color = Items.LIST[id].flower
	var height := (0.58 if id == "honey_spire" else 0.42) * size
	var out := Vector3(cos(turn), 0, sin(turn))
	var head := at_ + out * 0.07 * size + Vector3.UP * height
	_stem(k, at_, head, 0.015 * size, GREEN)
	for i in 3:
		_leaf(k, at_.lerp(head, 0.23 + i * 0.18), turn + i * 2.4, 0.135 * size, 0.053 * size, GREEN)
	match id:
		"peachbloom":
			_bloom(k, head, 0.118 * size, c, Color("c96d55"), 7)
			_bloom(k, head + Vector3.UP * 0.023 * size, 0.066 * size, c.lightened(0.20), Color("f0bf72"), 5)
		"plum_bell":
			for i in 3:
				var bell := head + (out.rotated(Vector3.UP, i * 2.1) * 0.072 - Vector3.UP * i * 0.086) * size
				_stem(k, bell - out * 0.065 * size, bell, 0.014 * size, GREEN)
				k.blob(bell, Vector3(0.056, 0.067, 0.06) * size, c, 6, 8)
				_bloom(k, bell - Vector3.UP * 0.041 * size, 0.058 * size, c.lightened(0.16), Color("f6cccf"), 5)
		"honey_spire":
			for i in 6:
				var low := head - Vector3.UP * (0.23 - i * 0.041) * size
				_bloom(k, low, (0.074 - i * 0.007) * size, c.lightened(i * 0.067), Color("d48142"), 5)


static func _bin(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.11, 0), Vector3(0.41, 0.13, 0.41), WOOD.darkened(0.29), 6, 14)
	for i in 13:
		var a := i * TAU / 13.0
		var along := Vector3(cos(a), 0, sin(a))
		k.rod(along * 0.375 + Vector3.UP * 0.13, along * 0.456 + Vector3.UP * 0.51, 0.103, 0.119, 8, WOOD.lightened(0.04 * (i % 4)))
		k.rod(along * 0.456 + Vector3.UP * 0.51, along * 0.403 + Vector3.UP * 0.84, 0.119, 0.098, 8, WOOD.lightened(0.04 * (i % 4)))
	k.rod(Vector3.UP * (Compost.FLOOR - 0.03), Vector3.UP * Compost.FLOOR, 0.405, 0.405, 16, Color("5c4433"))
	var soft := Soft.new()
	soft.ring(Vector3.UP * 0.265, Vector2.ONE * 0.512, 0.022, IRON)
	soft.ring(Vector3.UP * 0.700, Vector2.ONE * 0.534, 0.023, IRON)
	soft.ring(Vector3.UP * 0.843, Vector2.ONE * 0.449, 0.047, EDGE)
	_merge(k, soft)
	k.blob(Vector3(0, 0.47, 0.543), Vector3(0.133, 0.102, 0.033), Color("ead1a4"), 6, 10)
	k.blob(Vector3(0, 0.52, 0.574), Vector3(0.016, 0.016, 0.009), IRON, 5, 7)
	_stem(k, Vector3(0, 0.421, 0.579), Vector3(-0.008, 0.494, 0.581), 0.009, DEEP)
	_leaf(k, Vector3(0, 0.431, 0.587), 0.13, 0.074, 0.024, GREEN)
	_leaf(k, Vector3(0, 0.446, 0.587), 3.23, 0.074, 0.023, PALE.darkened(0.21))


static func _lid(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.904, 0), Vector3(0.509, 0.094, 0.509), EDGE, 8, 18)
	var soft := Soft.new()
	soft.ring(Vector3.UP * 0.884, Vector2.ONE * 0.482, 0.037, WOOD.darkened(0.16))
	_merge(k, soft)
	k.blob(Vector3(0, 1.015, 0.04), Vector3(0.137, 0.047, 0.064), IRON, 6, 9)
	for x: float in [-0.088, 0.088]:
		k.blob(Vector3(x, 0.986, 0.04), Vector3(0.041, 0.038, 0.036), IRON, 5, 7)


static func _worm(k: MeshKit) -> void:
	for i in 6:
		var q := Vector3(0.36 + sin(i * 0.46) * 0.047, 0.80 + i * 0.035, 0.23 + i * 0.008)
		k.blob(q, Vector3(0.049, 0.041, 0.042), Color("d48483").lightened(i * 0.035), 5, 8)
	for x: float in [0.377, 0.413]:
		k.blob(Vector3(x, 0.988, 0.306), Vector3.ONE * 0.009, Color("453638"), 5, 6)


static func _crow(k: MeshKit) -> void:
	k.rod(Vector3(0.015, 0.03, 0), Vector3(0, 1.27, 0), 0.072, 0.046, 8, WOOD)
	k.blob(Vector3(0, 0.11, 0), Vector3(0.27, 0.13, 0.22), Color("a6957d"), 5, 9)
	k.blob(Vector3(0, 0.93, 0), Vector3(0.32, 0.39, 0.23), Color("638b85"), 8, 12)
	k.blob(Vector3(0.073, 0.76, 0.205), Vector3(0.134, 0.106, 0.052), Color("94b3a6"), 6, 9)
	for i in 6:
		var a := 0.40 + i * 0.53
		k.blob(Vector3(0.072 + sin(a) * 0.106, 0.771 - cos(a) * 0.082, 0.242), Vector3.ONE * 0.013, Color("e3d5a4"), 4, 6)
	k.rod(Vector3.UP * 1.23, Vector3.UP * 1.30, 0.176, 0.172, 9, Color("d77f60"))
	k.blob(Vector3(0, 1.47, 0), Vector3(0.26, 0.25, 0.232), Color("e5bf88"), 9, 12)
	var soft := Soft.new()
	soft.ring(Vector3(0, 1.68, 0), Vector2(0.344, 0.308), 0.047, Color("c69250"), Basis(Vector3.BACK, 0.12))
	_merge(k, soft)
	k.blob(Vector3(0, 1.69, 0), Vector3(0.321, 0.052, 0.273), Color("d5a464"), 7, 12)
	k.blob(Vector3(-0.022, 1.77, 0), Vector3(0.216, 0.149, 0.183), Color("ddb47c"), 7, 12)
	k.rod(Vector3(-0.01, 1.715, 0), Vector3(-0.017, 1.755, 0), 0.209, 0.206, 12, Color("c17157"))
	_bloom(k, Vector3(0.17, 1.758, 0.13), 0.054, Color("f5d28a"), Color("ab6d4b"), 6)
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(x * 0.093, 1.507, 0.217), Vector3(0.028, 0.034, 0.023), Color("4b3a35"), 6, 8)
		k.blob(Vector3(x * 0.142, 1.448, 0.190), Vector3(0.045, 0.022, 0.029), Color("df9f77"), 5, 7)
	for i in 7:
		var x := (i - 3) * 0.018
		k.blob(Vector3(x, 1.389 + x * x * 11.0, 0.214), Vector3.ONE * 0.012, Color("704938"), 4, 6)
	k.blob(Vector3(0, 1.457, 0.237), Vector3(0.043, 0.035, 0.032), Color("d58262"), 6, 8)
	for y: float in [0.96, 1.085]:
		k.blob(Vector3(0, y, 0.226), Vector3.ONE * 0.026, Color("e9c57e"), 5, 8)


static func _gull(k: MeshKit) -> void:
	var white := Color("f3e8d6")
	var grey := Color("a6b2b4")
	k.parts = true
	k.blob(Vector3(0, 0.15, 0.01), Vector3(0.105, 0.105, 0.17), white, 7, 10)
	k.blob(Vector3(0, 0.242, 0.106), Vector3(0.075, 0.078, 0.074), white, 7, 9)
	k.rod(Vector3(0, 0.229, 0.158), Vector3(0, 0.211, 0.246), 0.027, 0.009, 7, Color("e5a953"))
	k.blob(Vector3(0, 0.143, -0.14), Vector3(0.075, 0.031, 0.106), grey, 5, 7)
	for side: float in [-1.0, 1.0]:
		k.blob(Vector3(side * 0.059, 0.257, 0.145), Vector3.ONE * 0.014, Color("493c3b"), 5, 7)
		_stem(k, Vector3(side * 0.045, 0.087, 0.03), Vector3(side * 0.048, 0.009, 0.025), 0.012, Color("d9a053"))
		k.blob(Vector3(side * 0.055, 0.016, 0.048), Vector3(0.032, 0.012, 0.040), Color("e5a953"), 4, 7)
	for side: float in [-1.0, 1.0]:
		k.part = side
		k.blob(Vector3(side * 0.145, 0.169, -0.030), Vector3(0.11, 0.036, 0.125), grey, 6, 8)
		k.blob(Vector3(side * 0.237, 0.16, -0.097), Vector3(0.107, 0.022, 0.075), IRON, 5, 8)


static func _sleeves(k: MeshKit) -> void:
	k.blob(Vector3(-0.155, 1.158, 0.171), Vector3(0.103, 0.082, 0.054), Color("df9475"), 6, 8)
	k.rod(Vector3(-0.158, 1.17, 0.176), Vector3(-0.33, 1.015, 0.198), 0.057, 0.048, 8, Color("d77f60"))
	k.rod(Vector3(-0.166, 1.174, 0.166), Vector3(-0.36, 1.081, 0.152), 0.053, 0.045, 8, Color("e2a386"))
	for side: float in [-1.0, 1.0]:
		var cuff := Vector3(side * 0.61, 1.04, 0.025)
		k.rod(Vector3(side * 0.177, 1.17, 0), cuff, 0.136, 0.087, 9, Color("668f88"))
		k.blob(cuff, Vector3(0.102, 0.088, 0.093), Color("507b75"), 6, 8)
		for i in 4:
			var offset := Vector3(0, i * 0.023 - 0.041, sin(i) * 0.031)
			_stem(k, cuff + offset, cuff + offset + Vector3(side * (0.13 + i * 0.011), -0.048, 0.012), 0.012, Color("ebcc8b"))


static func _merge(k: MeshKit, soft: Soft) -> void:
	k.verts.append_array(soft.verts)
	k.norms.append_array(soft.norms)
	k.cols.append_array(soft.cols)


static func item(k: MeshKit, id: String) -> void:
	match id:
		"weed":
			_weed(k, Vector3(0, -0.13, 0), 2.3)
			_stem(k, Vector3(0, -0.2, 0), Vector3(-0.08, -0.39, 0.03), 0.037, WOOD)
		"compost":
			k.blob(Vector3(0, -0.10, 0), Vector3(0.37, 0.30, 0.27), Color("997255"), 8, 10)
			k.blob(Vector3(0, 0.17, 0), Vector3(0.24, 0.095, 0.20), Color("694835"), 6, 9)
			k.rod(Vector3.UP * 0.11, Vector3.UP * 0.15, 0.271, 0.255, 10, Color("d9bf83"))
			_leaf(k, Vector3(-0.11, -0.09, 0.24), 0.48, 0.24, 0.075, GREEN)
			_leaf(k, Vector3(0.03, -0.10, 0.25), -0.55, 0.23, 0.073, PALE)
		"carrot":
			for i in 3:
				var from := Vector3(-0.22 + i * 0.21, 0.16 + (i % 2) * 0.05, i * 0.07 - 0.10)
				var to := from + Vector3(-0.17 + i * 0.14, -0.55, 0.01)
				k.rod(to, from, 0.009, 0.114, 10, Color("ea8a44"))
				k.blob(from, Vector3(0.11, 0.074, 0.107), Color("f5a44e"), 6, 10)
				for j in 3:
					_leaf(k, from + Vector3.UP * (0.065 + j * 0.038), j * 2.4 + i, 0.17, 0.044, GREEN)
		"roast_carrot":
			_plate(k)
			for i in 6:
				var a := i * TAU / 6.0
				var out := Vector3(cos(a), 0.0, sin(a))
				var at_ := Vector3(0, -0.295, 0) + out * 0.24
				var top := at_ + out * (0.035 + (i % 2) * 0.04) + Vector3.UP * 0.11
				k.rod(at_ - out * 0.06, top, 0.068, 0.088, 9, Color("c96c38").lightened(i * 0.034))
				k.rod(top, top + Vector3.UP * 0.008, 0.083, 0.076, 9, Color("f3ab5f"))
				k.blob(top + Vector3.UP * 0.009, Vector3(0.035, 0.008, 0.032), Color("ffc779"), 4, 7)
				if i % 2 == 0:
					_leaf(k, top, a, 0.068, 0.016, GREEN)
		"pea":
			for i in 3:
				_pod(k, Vector3(-0.32 + i * 0.26, -0.24 + (i % 2) * 0.04, 0.11 - i * 0.12), 0.63, true)
		"pea_bowl":
			k.rod(Vector3(0, -0.34, 0), Vector3(0, -0.17, 0), 0.28, 0.43, 14, Color("62958a"))
			k.rod(Vector3(0, -0.17, 0), Vector3(0, -0.128, 0), 0.43, 0.412, 14, Color("b7c8a1"))
			k.rod(Vector3(0, -0.127, 0), Vector3(0, -0.117, 0), 0.39, 0.37, 14, Color("ebd5a7"))
			for i in 17:
				var a := i * 2.4
				var r := 0.073 * sqrt(i)
				var pea := Vector3(cos(a) * r, -0.096 - r * 0.14, sin(a) * r)
				k.blob(pea, Vector3(0.066, 0.061, 0.066), Color("93b957").lightened(i % 4 * 0.063), 5, 8)
			_leaf(k, Vector3(-0.025, -0.024, 0.01), 0.35, 0.19, 0.047, DEEP)
			_leaf(k, Vector3(-0.023, -0.018, 0.02), 2.19, 0.14, 0.041, GREEN)
		"seed_carrot", "seed_pea":
			var c := Color("e89553") if id == "seed_carrot" else Color("8eae60")
			k.blob(Vector3(0, -0.05, 0), Vector3(0.29, 0.38, 0.125), Color("e1c79e"), 7, 10)
			k.rod(Vector3(0, 0.22, 0), Vector3(0, 0.27, 0), 0.20, 0.182, 9, Color("ba935f"))
			_bloom(k, Vector3(0, 0, 0.13), 0.12, c, c.darkened(0.15), 5)
		"spoiled_fish":
			k.blob(Vector3.ZERO, Vector3(0.31, 0.17, 0.11), Color("a1a18c"), 5, 8)
			k.fin(Vector3(0.20, 0, 0), Vector3(0.44, 0.17, 0), Vector3(0.44, -0.15, 0), Color("7e8e78"))
			k.blob(Vector3(-0.15, 0.04, 0.09), Vector3.ONE * 0.034, IRON, 4, 6)


static func _plate(k: MeshKit) -> void:
	k.blob(Vector3(0, -0.39, 0), Vector3(0.48, 0.073, 0.42), Color("d9d7ae"), 6, 12)


static func setup(base: Base, p: Base.Piece, root: Node3D) -> void:
	match p.kind:
		"planter", "greenhouse", SeaCrops.BED, GrowShelf.KIND, FieldData.ROW:
			var soils: Array[MeshInstance3D] = []
			for i in Garden.PLACES:
				var s := base._mesh(root, _ground(p.kind, p.data.moisture, p.data.rich > 0, false))
				s.position = Garden.center(i, p.kind)
				Settings.draw_until(s, 55.0)
				soils.append(s)
			p.parts["garden_soils"] = soils
			p.parts["garden_plants"] = {}
			p.parts["garden_weeds"] = {}
			var pick := Area3D.new()
			pick.collision_layer = Trees.PICK_LAYER
			pick.collision_mask = 0
			pick.monitoring = false
			pick.monitorable = false
			pick.set_meta("piece", p.id)
			pick.set_meta("garden_pick", true)
			root.add_child(pick)
			p.parts["garden_pick"] = pick
			for i in Garden.PLACES:
				var col := CollisionShape3D.new()
				col.disabled = true
				col.set_meta("plot", i)
				var box := BoxShape3D.new()
				col.shape = box
				pick.add_child(col)
		"compost_bin":
			for bits: Array in [["lid", 0], ["worm", 1], ["steam", 2]]:
				var part := base._mesh(root, mesh("compost_" + bits[0]), motion(bits[1]))
				part.extra_cull_margin = 0.9
				p.parts["compost_" + bits[0]] = part
			p.parts.compost_steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"scarecrow":
			var sleeves := base._mesh(root, mesh("scarecrow_sleeves"), motion(3))
			base._wind_mesh(p, sleeves)


## Earth, or the sand of a sea bed, or the little pots of earth in a mossy trough.
static func _ground(kind: String, damp: float, rich: bool, firm: bool) -> ArrayMesh:
	if kind == SeaCrops.BED:
		return SeaFarmLooks.sand(rich)
	if kind == FieldData.ROW:
		return FieldRow.soil(damp, rich, firm)
	return SeaFarmLooks.moss(rich) if kind == GrowShelf.KIND else soil(damp, rich, firm)


static func motion(mode: int) -> ShaderMaterial:
	if not _motion.has(mode):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/garden.gdshader")
		mat.set_shader_parameter("mode", mode)
		_motion[mode] = mat
	return _motion[mode]


static func dress(base: Base, p: Base.Piece) -> void:
	if p.kind == "compost_bin":
		for part: String in ["compost_lid", "compost_worm", "compost_steam"]:
			var mi: MeshInstance3D = p.parts[part]
			mi.set_instance_shader_parameter("opened", p.data.get("lid_at", -10.0))
			mi.set_instance_shader_parameter("day_length", Clock.DAY)
			mi.set_instance_shader_parameter("working", p.data.has("compost_left"))
		Compost.dress(base, p)
		return
	if not Garden.bed(p.kind):
		return
	var d := p.data
	p.parts["garden_skin"] = Garden.skin(d)
	var wet := base.is_wet(p.pos + Garden.WET_OFFSET)
	var damp: float = 1.0 if wet else d.moisture
	_dress_gull(base, p)
	for i in Garden.PLACES:
		var plot: Dictionary = d.plots[i]
		p.parts.garden_soils[i].mesh = _ground(p.kind, damp, d.rich > 0, plot.get("firm", false))
		_dress_weed(base, p, plot, i)
		_dress_plant(base, p, plot, i, wet)
		GrowLooks.feather(base, p, plot, i)
		GrowLooks.best(base, p, plot, i)
	OwnPlantDress.bed(base, p)


static func _dress_gull(base: Base, p: Base.Piece) -> void:
	var gull: Dictionary = p.data.get("gull", {})
	var node: MeshInstance3D = p.parts.get("gull")
	if gull.is_empty():
		if node != null:
			node.queue_free()
			p.parts.erase("gull")
		return
	if node == null:
		node = base._mesh(p.node, mesh("garden_gull"), motion(4))
		node.extra_cull_margin = 9.0
		Settings.draw_until(node, 95.0)
		p.parts["gull"] = node
	node.position = Garden.center(gull.slot, p.kind) + Vector3.UP * 0.022
	node.rotation.y = PI if gull.slot < 3 else 0.0
	node.set_instance_shader_parameter("opened", gull.at)
	node.set_instance_shader_parameter("departed", gull.get("off", -1.0))


static func _dress_weed(base: Base, p: Base.Piece, plot: Dictionary, i: int) -> void:
	var weed: MeshInstance3D = p.parts.garden_weeds.get(i)
	if not plot.get("weed", false):
		if weed != null:
			weed.queue_free()
			p.parts.garden_weeds.erase(i)
		return
	if weed == null:
		weed = base._mesh(p.node, mesh("garden_weed"), Scenery.moving(Scenery.Motion.STEM))
		base._wind_mesh(p, weed)
		Settings.draw_until(weed, 48.0)
		p.parts.garden_weeds[i] = weed
		weed.scale = Vector3.ONE * 0.12
		weed.create_tween().tween_property(weed, "scale", Vector3.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	weed.position = Garden.center(i, p.kind) + (Vector3(0.11, 0.009, 0.13 if i >= 3 else -0.13) if plot.has("crop") else Vector3.UP * 0.009)
	if p.kind == GrowShelf.KIND:
		weed.position = Garden.center(i, p.kind) + Vector3(0.12, 0.0, 0.05)


static func _dress_plant(base: Base, p: Base.Piece, plot: Dictionary, i: int, wet: bool) -> void:
	var node: MeshInstance3D = p.parts.garden_plants.get(i)
	var pick: CollisionShape3D = p.parts.garden_pick.get_child(i)
	var id: String = plot.get("crop", "")
	OwnPlants.learn(id)
	var mate: int = plot.get("giant", -1)
	if not Items.CROPS.has(id) or (mate >= 0 and mate < i):
		pick.set_deferred("disabled", true)
		if node != null:
			node.queue_free()
			p.parts.garden_plants.erase(i)
		return
	var step := Garden.stage(plot.grown)
	var droop := Garden.wilt(plot, p.data.moisture) or SeaCrops.droops(base, p, plot)
	var key := [id, step, mate, droop]
	if node != null and key == node.get_meta("garden_skin"):
		return
	var before: Array = [] if node == null else node.get_meta("garden_skin")
	if node == null:
		node = base._mesh(p.node, null)
		p.parts.garden_plants[i] = node
		Settings.draw_until(node, 90.0)
	if wet and _water == null:
		_water = Scenery.material(1.1)
	node.material_override = _water if wet else Scenery.moving(Scenery.Motion.STEM)
	if SeaFarmLooks.CROP_MODE.has(id):
		node.material_override = SeaFarmLooks.material(SeaFarmLooks.CROP_MODE[id])
		node.extra_cull_margin = 0.7
	base._wind_mesh(p, node)
	node.set_meta("garden_skin", key)
	node.mesh = mesh("giant_pumpkin") if mate >= 0 else (FieldRow.crop(id, step) if p.kind == FieldData.ROW else Pieces.crop(id, step))
	node.position = (Garden.center(i, p.kind) + Garden.center(mate, p.kind)) * 0.5 if mate >= 0 else Garden.center(i, p.kind)
	node.rotation.y = 0.41 * i
	if OwnPlants.is_own(id):
		OwnPlantDress.plant(node, p, i)
	var rest := Vector3(1.05, 0.57, 1.05) if droop else Vector3.ONE
	if p.kind == GrowShelf.KIND:
		rest *= GrowShelf.SMALL
	var tilt := 0.43 if droop else 0.0
	var height := node.mesh.get_aabb().end.y * rest.y
	var box: BoxShape3D = pick.shape
	box.set_deferred("size", Vector3(0.53, height, 0.48) if mate >= 0 else Vector3(0.84 if p.kind == FieldData.ROW else 0.30, height, 0.26))
	pick.set_deferred("position", node.position + Vector3.UP * (height * 0.5))
	pick.set_deferred("disabled", step < 2)
	if before.is_empty():
		node.scale = rest
		node.rotation.x = tilt
	else:
		if step > before[1]:
			node.scale.y *= 0.85
		if node.has_meta("garden_tween"):
			node.get_meta("garden_tween").kill()
		var move := node.create_tween().set_parallel(true)
		node.set_meta("garden_tween", move)
		move.tween_property(node, "scale", rest, 0.40).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		move.tween_property(node, "rotation:x", tilt, 0.42)
