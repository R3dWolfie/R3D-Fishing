class_name IsleModels
## One set of low-poly batches per island. The wind and lamps run in shaders.

const CREAM := Color("f2d49c")
const WOOD := Color("a77352")
const BARK := Color("805a48")
const DARK := Color("634450")
const GREEN := Color("91ac68")
const LEAF := Color("668d62")
const CLOTH := Color("fff0c7")
const STONE := Color("a99b8b")
const HOUSE := [Color("e9c079"), Color("e6a282"), Color("76b7aa"), Color("b495c4"), Color("b7a16d")]
const ROOF := [Color("a45a53"), Color("974b5d"), Color("486b8c"), Color("774e91"), Color("53755b")]


static func dress(site: IsleSite) -> void:
	var n := site.index
	var rng := RandomNumberGenerator.new()
	rng.seed = 9525 + n * 43
	var paint := Scenery.material()
	var k := MeshKit.new()
	_house(k, n)
	_porch_feet(site, k, n)
	_show(site, k, site.home, paint, true)
	_block(site, site.home, 2.6)
	_lamp(site, site.home + Vector3(-1.55, 1.61, 2.77), Color("ffd29c"), 9.0, 1.3)
	var yard := MeshKit.new()
	_jetty(site, yard)
	_paths(site, yard)
	_work_site(yard, site)
	_camp(site)
	_decoration(site, yard, rng)
	_show(site, yard, Vector3.ZERO, paint)
	_plants(site, rng)
	_clues(site)
	if n == 0:
		_sails(site, site.home + Vector3(0.0, 5.35, 2.1), 2.5, 0.0)
		var mill := site.ground(Vector2(-13, -9))
		var frame := MeshKit.new()
		frame.rod(Vector3.ZERO, Vector3.UP * 4.3, 0.35, 0.16, 8, WOOD)
		frame.blob(Vector3.UP * 4.05, Vector3(0.42, 0.37, 0.43), CREAM, 5, 9)
		_show(site, frame, mill, paint)
		_sails(site, mill + Vector3(0, 4.1, 0.42), 1.55, 0.3)
		_wind_sign(site, site.ground(Vector2(-7, 13)))
	if n == 1:
		_haze(site, site.ground(Vector2(-7, 1)) + Vector3.UP * 0.27, Color("f5decb"), true)
		_haze(site, site.ground(Vector2(-8.8, 3.15)) + Vector3.UP * 0.22, Color("fff1dd"), true)
	if n == 3:
		_haze(site, site.ground(Vector2(-8, 1)) + Vector3.UP * 0.16, Color("cfc4e4"), false)
		_haze(site, site.ground(Vector2(5, -3.6)) + Vector3.UP * 0.16, Color("ded1ea"), false)
	if n == 2:
		_lagoon_bridge(site)
		_lamp(site, site.ground(Vector2(-1, -4)) + Vector3.UP, Color("5cfcdf"), 13, 1.28)
		_lamp(site, site.ground(Vector2(4, -5)) + Vector3.UP, Color("92b4ff"), 10, 0.9)
	var fire := site.fire + Vector3(0.85, 0.0, 0.15)
	fire.y = site.world.terrain.height(fire.x, fire.z) + 0.16
	var flame := MeshInstance3D.new()
	flame.position = fire
	flame.mesh = Pieces.plain("flame")
	flame.material_override = Scenery.material(0.84)
	Settings.draw_until(flame, 65)
	site.add_child(flame)
	_lamp(site, fire + Vector3.UP * 0.3, Color("ffa461"), 8.7, 1.5)
	for off: Vector2 in [Vector2(4, 13.3), IsleSite.WORK[n] + Vector2(-1.65, 0.6)]:
		var p := site.ground(off)
		if p.y > 0.45:
			_path_light(site, p)
	for at: Vector3 in site.resources:
		var plant := MeshKit.new()
		IsleCraft.crop(plant, IsleStories.PEOPLE[n].crop, Vector3.ZERO, 1.6)
		site.resource_meshes.append(_show(site, plant, at, Scenery.moving(Scenery.Motion.STEM)))
	var border := MeshKit.new()
	for j in 4:
		var a := PI * 0.25 + j * TAU / 4.0
		var p := site.plot + Vector3(cos(a), 0, sin(a)) * 2.04
		p.y = site.world.terrain.height(p.x, p.z)
		border.rod(p, p + Vector3.UP * 0.37, 0.055, 0.042, 6, WOOD)
		border.blob(p + Vector3.UP * 0.37, Vector3.ONE * 0.095, MeshKit.glow(CREAM, 0.48), 4, 7)
	site.plot_mark = _show(site, border, Vector3.ZERO, paint)
	site.plot_mark.hide()


static func _house(k: MeshKit, n: int) -> void:
	var walls: Color = HOUSE[n]
	var roof: Color = ROOF[n]
	var h := 3.9 if n == 0 else (3.0 if n == 2 else 2.48)
	var w := 2.08 if n == 0 else 2.33
	# Rounded plaster walls and a scalloped roof, laid in overlapping rows.
	k.rod(Vector3.DOWN * 1.65, Vector3.UP * 0.13, w + 0.07, w + 0.14, 16, walls.darkened(0.27))
	for row in 4:
		var a := row / 4.0
		var b := (row + 1) / 4.0
		var ra := w * (1.0 + 0.07 * sin(a * PI) - 0.08 * a)
		var rb := w * (1.0 + 0.07 * sin(b * PI) - 0.08 * b)
		k.rod(Vector3.UP * (0.11 + a * h), Vector3.UP * (0.11 + b * h), ra, rb, 16, walls.lightened(0.02 * row), false)
	k.rod(Vector3.UP * (h - 0.12), Vector3.UP * (h + 0.10), w + 0.23, w + 0.28, 16, CREAM, false)
	var rise := [2.3, 1.46, 1.82, 1.12, 1.68]
	var spread := [2.43, 2.93, 2.54, 3.42, 2.9]
	for row in 7:
		var a := row / 7.0
		var b := (row + 1) / 7.0
		var ra: float = spread[n] * pow(maxf(0.0, 1.0 - a * a), 0.67)
		var rb: float = spread[n] * pow(maxf(0.0, 1.0 - b * b), 0.67)
		if n == 1 or n == 4:
			ra *= 1.0 - a * 0.43
			rb *= 1.0 - b * 0.43
		k.rod(Vector3.UP * (h + 0.1 + a * rise[n]), Vector3.UP * (h + 0.1 + b * rise[n]), ra, rb, 18, roof.lightened(0.028 * (row % 3)), false)
		if n != 3 and row < 6:
			k.rod(Vector3.UP * (h + 0.07 + a * rise[n]), Vector3.UP * (h + 0.14 + a * rise[n]), ra + 0.025, ra, 18, roof.darkened(0.12), false)
	k.blob(Vector3.UP * (h + rise[n] + 0.18), Vector3(0.19, 0.15, 0.19), CREAM, 4, 8)
	_entry(k, w, roof)
	for a: float in [-1.52, 1.52, 2.8]:
		var out := Vector3(sin(a), 0, cos(a))
		var mid := out * (w + 0.13) + Vector3.UP * 1.65
		_window(k, mid, out, 0.45)
	if n == 1:
		k.rod(Vector3(-1.5, 2.2, -0.6), Vector3(-1.59, 4.0, -0.55), 0.36, 0.29, 10, Color("bd7465"))
		k.rod(Vector3(-1.59, 3.95, -0.55), Vector3(-1.59, 4.12, -0.55), 0.42, 0.39, 10, CREAM)
		k.rod(Vector3(1.4, 0.25, -0.4), Vector3(2.6, 0.82, -0.5), 0.47, 0.32, 10, walls)
		k.rod(Vector3(2.6, 0.82, -0.5), Vector3(3.23, 1.46, -0.52), 0.32, 0.23, 10, walls)
	if n == 2:
		var lens := Vector3.UP * (h + 0.71)
		for j in 7:
			var a := TAU * j / 7.0
			var p := lens + Vector3(cos(a), 0, sin(a)) * 2.12
			k.blob(p, Vector3(0.22, 0.22, 0.23), MeshKit.glow(Color("b0f2ce"), 0.75), 5, 8)
	if n == 3:
		for j in 15:
			var a := j * 2.399
			var d := 0.85 + 2.1 * j / 15.0
			k.blob(Vector3(cos(a) * d, h + 0.18 + sqrt(1.0 - pow(d / 3.5, 2)) * 1.06, sin(a) * d),
				Vector3(0.19, 0.045, 0.16), Color("eccac8"), 4, 8)


static func _entry(k: MeshKit, w: float, roof: Color) -> void:
	var z := w + 0.15
	k.blob(Vector3(0, 0.92, z), Vector3(0.67, 0.99, 0.17), DARK, 7, 14)
	k.blob(Vector3(0, 0.91, z + 0.06), Vector3(0.57, 0.88, 0.16), roof.lightened(0.27), 7, 14)
	k.blob(Vector3(0.31, 0.88, z + 0.21), Vector3.ONE * 0.07, CREAM, 5, 8)
	k.blob(Vector3(0, 0.07, z + 0.53), Vector3(0.96, 0.14, 0.55), WOOD, 4, 10)
	var top := Vector3(0, 2.23, z + 0.60)
	k.blob(top, Vector3(1.63, 0.235, 1.07), roof, 5, 14)
	k.blob(top + Vector3(0, -0.11, 0), Vector3(1.53, 0.10, 1.0), CLOTH, 4, 12)
	for x: float in [-1.44, 1.44]:
		k.rod(Vector3(x, -0.64, z + 1.14), Vector3(x, 2.13, z + 1.14), 0.093, 0.072, 8, WOOD)


## The doorstep and the porch posts reach the ground wherever the hill falls away in front.
static func _porch_feet(site: IsleSite, k: MeshKit, n: int) -> void:
	var z := (2.08 if n == 0 else 2.33) + 0.15
	var home := site.home
	var low := func(x0: float, z0: float) -> float:
		var lowest := INF
		for dx: float in [-0.75, 0.0, 0.75]:
			for dz: float in [-0.35, 0.0, 0.35]:
				lowest = minf(lowest, site.world.terrain.height(home.x + x0 + dx, home.z + z0 + dz))
		return lowest - home.y
	var under: float = low.call(0.0, z + 0.53)
	# Round stones under the step, and a lower step where the drop is tall.
	if under < -0.04:
		var tall := 0.3 - under
		k.blob(Vector3(0, 0.02 - tall * 0.5, z + 0.5), Vector3(0.86, tall * 0.5 + 0.06, 0.5), STONE, 5, 12)
	var front: float = low.call(0.0, z + 1.22)
	if front < -0.3:
		var top := front * 0.5
		k.blob(Vector3(0, top, z + 1.22), Vector3(0.74, 0.11, 0.34), WOOD.darkened(0.06), 4, 10)
		var tall := top - front + 0.28
		k.blob(Vector3(0, top - 0.02 - tall * 0.5, z + 1.2), Vector3(0.62, tall * 0.5 + 0.05, 0.32), STONE.darkened(0.05), 5, 11)
	for x: float in [-1.44, 1.44]:
		var foot := site.world.terrain.height(home.x + x, home.z + z + 1.14) - home.y
		if foot < -0.5:
			k.rod(Vector3(x, foot - 0.25, z + 1.14), Vector3(x, -0.45, z + 1.14), 0.093, 0.093, 8, WOOD)


static func _window(k: MeshKit, mid: Vector3, out: Vector3, size: float) -> void:
	k.rod(mid - out * 0.10, mid + out * 0.11, size, size, 12, WOOD)
	k.rod(mid + out * 0.11, mid + out * 0.21, size * 0.78, size * 0.74, 12, MeshKit.glow(Color("ffe0a3"), 0.86))
	var side := out.cross(Vector3.UP)
	for axis: Vector3 in [Vector3.UP, side]:
		k.rod(mid + out * 0.235 - axis * size * 0.74, mid + out * 0.235 + axis * size * 0.74, 0.031, 0.031, 5, CREAM)


static func _jetty(site: IsleSite, k: MeshKit) -> void:
	var beach := site.center + Vector2(2, 0)
	var edge := 18
	while edge < 33 and site.world.terrain.height(beach.x, beach.y + edge) > 0:
		edge += 1
	var short := site.ground(Vector2(2, edge - 4))
	var end := site.ground(Vector2(2, edge + 2))
	var top := maxf(short.y, 0.52)
	for i in 11:
		var f := i / 10.0
		var at := short.lerp(end, f)
		at.y = lerpf(top, 0.52, f)
		k.box(at, Vector3(2.25 + sin(i * 1.9) * 0.09, 0.13, 0.53), WOOD.lightened(0.05 * (i % 3)))
		if i in [1, 6, 10]:
			k.rod(at + Vector3(-1.01, -0.14, 0), at + Vector3(1.01, -0.14, 0), 0.07, 0.07, 6, BARK)
			for x: float in [-1.01, 1.01]:
				var post := at + Vector3(x, 0, 0)
				k.rod(post - Vector3.UP * 3.5, post + Vector3.UP * 0.52, 0.13, 0.10, 8, BARK)
				k.rod(post + Vector3.UP * 0.34, post + Vector3.UP * 0.44, 0.133, 0.132, 8, CREAM)
	# Two beams under the planks, the length of the jetty.
	for x: float in [-0.78, 0.78]:
		var a := Vector3(short.x + x, top - 0.13, short.z)
		var b := Vector3(end.x + x, 0.52 - 0.13, end.z)
		var along := (b - a).normalized()
		k.rod(a - along * 0.3, b + along * 0.3, 0.075, 0.075, 6, BARK)
	var planks := MeshKit.new()
	var mid := Vector3(short.x, (top + 0.52) * 0.5 - 0.04, (short.z + end.z) * 0.5)
	planks.box(mid, Vector3(2.2, 0.13, 6.6), WOOD, Basis(Vector3.RIGHT, atan2(top - 0.52, 6)))
	_solid(site, planks, Vector3.ZERO)
	var light := Vector3(end.x + 0.94, 1.25, end.z)
	_lamp(site, light, Color("ffca89"), 6.0, 0.56)
	_lantern(k, light, Color("ffce8b"), 0.19)


static func _paths(site: IsleSite, k: MeshKit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 234 + site.index
	var end: Vector2 = IsleSite.HOUSE[site.index] + Vector2(0, 3.9)
	var start := Vector2(2, 18)
	var points: Array[Vector2] = [start, Vector2(4, 13), (end + Vector2(2, 13)) * 0.5, end]
	if site.index == 2:
		points = [start, Vector2(8, 13), Vector2(11, 8), Vector2(11, 1), end]
	for j in points.size() - 1:
		var a := points[j]
		var b := points[j + 1]
		for i in maxi(1, ceili(a.distance_to(b) / 0.68)):
			var at := a.move_toward(b, i * 0.68) + Vector2(rng.randf_range(-0.53, 0.53), 0)
			var p := site.ground(at)
			if p.y > 0.25:
				k.blob(p + Vector3.UP * 0.015, Vector3(rng.randf_range(0.34, 0.63), 0.085, 0.33), CREAM.darkened(0.08 * (i % 3)), 4, 8)


static func _work_site(k: MeshKit, site: IsleSite) -> void:
	var ground := site.world.terrain
	var work := site.work + Vector3(1.15, 0, 0.2)
	work.y = ground.height(work.x, work.z)
	k.rod(work + Vector3.DOWN * 0.3, work + Vector3.UP * 0.67, 0.32, 0.17, 9, BARK)
	k.blob(work + Vector3.UP * 0.74, Vector3(0.59, 0.10, 0.49), CREAM, 5, 11)
	for j in 3:
		var p := work + Vector3(j * 0.22 - 0.22, 0.86, -0.13 + 0.1 * (j % 2))
		k.rod(p, p + Vector3.UP * (0.20 - j * 0.03), 0.106, 0.11, 9, HOUSE[site.index].lightened(j * 0.06))
	_work_details(k, work + Vector3.UP * 0.79, site.index)
	var fire := site.fire + Vector3(0.85, 0, 0.15)
	fire.y = ground.height(fire.x, fire.z)
	for j in 9:
		var a := j * TAU / 9.0
		var stone := fire + Vector3(cos(a) * 0.52, 0.0, sin(a) * 0.52)
		stone.y = ground.height(stone.x, stone.z) + 0.05
		k.blob(stone, Vector3(0.18, 0.13, 0.19), Color("987c6e").lightened(j * 0.013), 4, 7)
	for j in 4:
		var a := j * 2.44
		var side := Vector3(cos(a), 0, sin(a)) * 0.33
		k.rod(fire - side, fire + side + Vector3.UP * 0.25, 0.075, 0.065, 7, BARK)
	# A log to sit on, lying along the ground.
	var ends: Array[Vector3] = []
	for x: float in [-0.86, 0.22]:
		var p := site.fire + Vector3(x, 0, 0)
		ends.append(Vector3(p.x, ground.height(p.x, p.z) + 0.16, p.z))
	k.rod(ends[0], ends[1], 0.18, 0.17, 9, WOOD)
	for e in ends:
		var out := (e - ends[1] if e == ends[0] else e - ends[0]).normalized()
		k.rod(e, e + out * 0.012, 0.15, 0.15, 9, CREAM.darkened(0.12))
	# The visitors' log across the fire, so nobody toasts behind the islander's back.
	var side := site.seat_face.cross(Vector3.UP)
	var guest: Array[Vector3] = []
	for d: float in [-0.56, 0.56]:
		var p := site.seat + side * d
		guest.append(Vector3(p.x, ground.height(p.x, p.z) + 0.16, p.z))
	k.rod(guest[0], guest[1], 0.18, 0.17, 9, WOOD.darkened(0.05))
	for e in guest:
		var out := (e - guest[1] if e == guest[0] else e - guest[0]).normalized()
		k.rod(e, e + out * 0.012, 0.15, 0.15, 9, CREAM.darkened(0.12))


static func _work_details(k: MeshKit, at: Vector3, n: int) -> void:
	var side := at + Vector3(0.13, 0.0, 0.19)
	var tint: Color = HOUSE[n]
	match n:
		0:
			for j in 3:
				var p := side + Vector3.LEFT * 0.19 * j
				k.rod(p, p + Vector3.UP * 0.18, 0.11, 0.11, 10, WOOD)
				k.rod(p + Vector3.UP * 0.03, p + Vector3.UP * 0.15, 0.09, 0.09, 10, tint.lerp(Color("9f5869"), j / 3.0))
		1:
			k.blob(side + Vector3.UP * 0.19, Vector3(0.24, 0.19, 0.17), Color("8ca086"), 7, 12)
			k.rod(side + Vector3(0.13, 0.20, 0.02), side + Vector3(0.34, 0.33, 0.02), 0.064, 0.035, 7, Color("8ca086"))
			k.blob(side + Vector3.UP * 0.38, Vector3(0.041, 0.041, 0.041), CREAM, 4, 7)
		2:
			_lantern(k, side + Vector3(-0.14, 0.22, -0.08), Color("ffffb9"), 0.20)
			_lantern(k, side + Vector3(0.22, 0.16, 0.03), Color("afefd9"), 0.15)
		3:
			for j in 3:
				k.blob(side + Vector3(-0.07, j * 0.044 + 0.039, 0), Vector3(0.28, 0.038, 0.13), tint.lightened(j * 0.12), 5, 9)
		4:
			k.rod(side + Vector3.LEFT * 0.30, side + Vector3.RIGHT * 0.21, 0.074, 0.062, 8, CREAM)
			k.rod(side + Vector3(0.11, 0.05, -0.33), side + Vector3(-0.23, 0.07, 0.24), 0.024, 0.019, 5, tint.darkened(0.28))


static func hand_prop(i: int) -> ArrayMesh:
	var k := MeshKit.new()
	var at := Vector3(0.0, 0.03, -0.10)
	match i:
		0, 3:
			k.rod(at + Vector3.FORWARD * 0.13, at + Vector3.BACK * 0.11, 0.042, 0.042, 8, CREAM)
			k.blob(at, Vector3(0.062, 0.062, 0.093), Color("b783a1") if i == 3 else Color("da967e"), 4, 9)
		1:
			k.rod(at + Vector3.FORWARD * 0.24, at + Vector3.BACK * 0.08, 0.022, 0.026, 7, WOOD)
			k.blob(at + Vector3.FORWARD * 0.25, Vector3(0.067, 0.029, 0.072), CREAM, 5, 9)
		2:
			_lantern(k, at + Vector3.DOWN * 0.069, Color("a5e9d3"), 0.102)
		4:
			k.rod(at + Vector3.FORWARD * 0.24, at + Vector3.BACK * 0.09, 0.022, 0.022, 7, CREAM)
			k.rod(at + Vector3.FORWARD * 0.25, at + Vector3.FORWARD * 0.29, 0.022, 0.004, 6, DARK)
	return k.commit()


## A bedroll by the fire under a little awning: islanders sleep out, but not on the bare ground.
static func _camp(site: IsleSite) -> void:
	var tint: Color = HOUSE[site.index]
	var k := MeshKit.new()
	# +Z runs from the pillow to the feet, which point at the fire.
	k.blob(Vector3(0, 0.03, -0.42), Vector3(0.47, 0.05, 0.9), tint.darkened(0.24), 4, 16)
	k.blob(Vector3(0, 0.06, -0.42), Vector3(0.42, 0.055, 0.85), CLOTH.darkened(0.06), 4, 16)
	k.blob(Vector3(0, 0.13, -1.0), Vector3(0.3, 0.08, 0.17), CREAM, 5, 10)
	# The quilt, rolled up at the feet for the day.
	k.rod(Vector3(-0.43, 0.17, 0.3), Vector3(0.43, 0.17, 0.3), 0.12, 0.12, 12, tint.lightened(0.06))
	for x: float in [-0.22, 0.22]:
		k.rod(Vector3(x - 0.035, 0.17, 0.3), Vector3(x + 0.035, 0.17, 0.3), 0.125, 0.125, 12, CREAM, false)
	# An arched awning over the pillow end, on four poles with round tops.
	var back := -1.34
	var front := -0.5
	for x: float in [-0.56, 0.56]:
		k.rod(Vector3(x, -0.2, back), Vector3(x, 1.0, back), 0.036, 0.03, 6, WOOD)
		k.rod(Vector3(x, -0.2, front), Vector3(x, 0.74, front), 0.036, 0.03, 6, WOOD)
		k.blob(Vector3(x, 1.03, back), Vector3.ONE * 0.05, CREAM, 4, 7)
		k.blob(Vector3(x, 0.77, front), Vector3.ONE * 0.05, CREAM, 4, 7)
	var steps := 8
	for i in steps:
		var x0 := lerpf(-0.64, 0.64, float(i) / steps)
		var x1 := lerpf(-0.64, 0.64, float(i + 1) / steps)
		var arch := func(x: float) -> float: return 0.13 * cos(x / 0.64 * PI * 0.5)
		var a := Vector3(x0, 1.0 + arch.call(x0), back - 0.08)
		var b := Vector3(x1, 1.0 + arch.call(x1), back - 0.08)
		var c := Vector3(x1, 0.72 + arch.call(x1), front + 0.12)
		var d := Vector3(x0, 0.72 + arch.call(x0), front + 0.12)
		var shade := tint.lightened(0.2) if i % 2 == 0 else CLOTH
		k.quad_out(a, b, c, d, shade, Vector3(0, -3, 0))
		k.quad_out(a, b, c, d, shade.darkened(0.1), Vector3(0, 3, 0))
		var tip := (c + d) * 0.5 + Vector3(0, -0.09, 0.01)
		k.tri(d, c, tip, shade)
		k.tri(c, d, tip, shade.darkened(0.1))
	var turn := site.world.terrain.lean(site.bed.x, site.bed.z, 0.7) * Basis(Vector3.UP, atan2(site.bed_face.x, site.bed_face.z))
	_show(site, k, site.bed + Vector3.DOWN * 0.02, Scenery.material(), false, turn)
	_block(site, site.bed - site.bed_face * 0.4, 0.9)


static func _decoration(site: IsleSite, k: MeshKit, rng: RandomNumberGenerator) -> void:
	var n := site.index
	for i in 36:
		var a := i * 2.399
		var at := Vector2(cos(a), sin(a)) * rng.randf_range(11, 24)
		var p := site.ground(at)
		if p.y < -1.4 or p.distance_to(site.plot) < 3.2 or (absf(at.x - 2.0) < 3.1 and at.y > 10.0):
			continue
		var s := rng.randf_range(0.20, 0.93)
		k.blob(p, Vector3(s, s * 0.43, s * 0.76), HOUSE[n].darkened(0.28 + 0.08 * (i % 4)), 5, 8, 0.08, rng)
	if n == 0:
		for j in 12:
			var x := -12.0 + j * 0.76
			var p := site.ground(Vector2(x, 6.2 + 0.10 * sin(j * 0.5)))
			k.blob(p, Vector3(0.50, 0.25 + 0.06 * (j % 3), 0.32), Color("9c8e76").lightened(0.042 * (j % 4)), 5, 8)
			k.blob(p + Vector3.UP * 0.24, Vector3(0.36, 0.11, 0.30), Color("a49e70"), 4, 8)
	if n == 1:
		var spring := site.ground(Vector2(-7, 1))
		for j in 17:
			var a := j * TAU / 17.0
			var p := site.ground(Vector2(-7, 1) + Vector2(cos(a), sin(a)) * 3.7)
			k.blob(p, Vector3(1.04, 0.65 + 0.2 * sin(j * 2.2), 0.88), Color("b87f73").lightened(0.055 * (j % 4)), 6, 9)
		var pool := Vector3(spring.x, spring.y + 0.09, spring.z)
		k.blob(pool, Vector3(3.52, 0.075, 3.36), Color("6aaea9"), 4, 26)
		k.blob(pool + Vector3(0.25, 0.06, -0.31), Vector3(2.49, 0.024, 2.55), Color("89c7b2"), 4, 24)
		for j in 9:
			var a := j * 2.399
			var p := pool + Vector3(cos(a), 0.084, sin(a)) * (0.45 + j * 0.27)
			k.blob(Vector3(p.x, pool.y + 0.082, p.z), Vector3(0.28, 0.013, 0.19), Color("c8ded1"), 3, 8)
		for j in 6:
			var p := site.ground(Vector2(-10.5 - j * 0.22, 1.5 - 0.68 * j))
			k.blob(p + Vector3.UP * 0.09, Vector3(0.72, 0.14, 0.46), Color("d29e86"), 4, 9)
	if n == 2:
		for j in 32:
			var a := TAU * j / 32.0
			var p := site.ground(Vector2(-2, -4) + Vector2(cos(a) * 8.5, sin(a) * 8.8))
			var h := 0.16 + 0.11 * (j % 4)
			k.blob(p + Vector3.UP * 0.16, Vector3(h * 1.3, h, h * 0.85), MeshKit.glow(Color("7bddc6").lerp(Color("8b81cb"), (j % 5) / 5.0), 0.77), 4, 8)
		for off: Vector2 in [Vector2(-10, 9), Vector2(17, 4), Vector2(10, -17)]:
			var at := site.ground(off)
			k.rod(at, at + Vector3.UP * 1.7, 0.13, 0.09, 7, WOOD)
			_lantern(k, at + Vector3.UP * 1.64, Color("91e9db"), 0.25)
	if n == 3:
		for off: Vector2 in [Vector2(7, -9), Vector2(-12, -7), Vector2(13, -3), Vector2(-13, 3), Vector2(1, -14), Vector2(-9, 11), Vector2(11, 8), Vector2(-5, 12)]:
			var at := site.ground(off)
			var height := rng.randf_range(2.5, 4.3)
			IsleCraft.mushroom(k, at, height, ROOF[n].lightened(rng.randf_range(0.06, 0.30)))
			for j in 4:
				var a := j * 2.399
				var p := site.ground(off + Vector2(cos(a), sin(a)) * (0.58 + j * 0.28))
				IsleCraft.mushroom(k, p, 0.49 + j * 0.23, Color("ad79ab").lightened(0.055 * j))
			if off in [Vector2(11, 8), Vector2(-5, 12), Vector2(13, -3)]:
				_lamp(site, at + Vector3.UP * height * 0.66, Color("e0b0e9"), 5.1, 0.8)
		for off: Vector2 in [Vector2(-2, 13), Vector2(-10, 8), Vector2(12, 12), Vector2(12, 5), Vector2(-10, -11)]:
			for j in 4:
				var a := j * 2.65
				var p := site.ground(off + Vector2(cos(a), sin(a)) * (0.46 + j * 0.28))
				var h := 0.52 + j * 0.18
				IsleCraft.mushroom(k, p, h, Color("a570ac").lightened(0.081 * j))
		var wreck := MeshKit.new()
		Scenery.boat(wreck, Color("655173"), Color("cc9e88"), 0.84)
		_show(site, wreck, site.ground(Vector2(-21, 14)) - Vector3.UP * 0.25, Scenery.material(), false, Basis(Vector3.UP, 0.53) * Basis(Vector3.BACK, 0.23))
	if n == 4:
		_tree(site, site.ground(Vector2(-10.5, -13)), 1.43, rng)
		_tree(site, site.ground(Vector2(9.5, -9)), 0.75, rng)
		_tree(site, site.ground(Vector2(-12, 5)), 0.64, rng)
		for off: Vector2 in [Vector2(8.4, 8), Vector2(10.3, 5), Vector2(12.2, 5.6),
				Vector2(-11.3, 9), Vector2(-13, 6.7), Vector2(-7.5, -9.6), Vector2(7, -9.2)]:
			var at := site.ground(off)
			k.blob(at + Vector3.UP * 0.23, Vector3(0.86, 0.54, 0.72), Color("738d61"), 5, 9, 0.13, rng)
			for j in 4:
				var a := j * 2.399
				k.blob(at + Vector3(cos(a) * 0.48, 0.59 + 0.12 * (j % 2), sin(a) * 0.38),
					Vector3(0.11, 0.087, 0.11), Color("c99d60").lightened(j * 0.06), 4, 6)


static func _tree(site: IsleSite, at: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	var bole := MeshKit.new()
	var crown := MeshKit.new()
	var second := Vector3(-0.2, 3.8, 0.15) * size
	var fork := Vector3(0.65, 6.8, -0.3) * size
	bole.rod(Vector3.DOWN * 0.8, second, 1.12 * size, 0.75 * size, 12, BARK)
	bole.rod(second, fork, 0.75 * size, 0.37 * size, 10, WOOD.darkened(0.14))
	for j in 8:
		var a := j * TAU / 8.0
		var side := Vector3(cos(a), 0, sin(a))
		var tip := (side * (2.05 + 0.22 * (j % 3)) + Vector3(0, -0.18, 0)) * size
		bole.rod(tip, Vector3.UP * 1.15 * size, 0.13 * size, 0.46 * size, 7, BARK)
		var end := fork + side * (2.6 + (j % 3) * 0.71) * size + Vector3.UP * sin(j) * 0.7 * size
		bole.rod(second.lerp(fork, 0.49 + 0.05 * j), end, 0.35 * size, 0.15 * size, 8, WOOD.darkened(0.13))
		crown.blob(end + Vector3.UP * 0.48 * size, Vector3(2.32, 1.9, 2.16) * size, LEAF.lightened(0.053 * (j % 5)), 7, 11, 0.07, rng, GREEN.darkened(0.10))
	crown.blob(fork + Vector3.UP * 1.6 * size, Vector3(3.1, 2.3, 2.9) * size, GREEN, 7, 12, 0.08, rng)
	if size > 1.0:
		var y := 4.1 * size
		_tree_room(site, at + Vector3(0.92, y - 0.03, 0.84))
		bole.rod(Vector3.UP * (y - 0.22), Vector3.UP * y, 2.85, 2.95, 15, WOOD)
		for j in 10:
			if j == 4:
				continue          # left open where the ladder comes up
			var a := TAU * j / 12.0
			var p := Vector3(cos(a) * 2.84, y, sin(a) * 2.84)
			bole.rod(p, p + Vector3.UP * 0.74, 0.067, 0.059, 6, WOOD)
			_lantern(bole, p + Vector3.UP * 0.84, Color("edba67"), 0.105)
		# The ladder is climbed, not bumped into, so it has no collision.
		var climb := MeshKit.new()
		for j in 11:
			var p := Vector3(-2.1, 0.39 + j * 0.47, 3.7 - j * 0.09)
			climb.rod(p + Vector3.LEFT * 0.42, p + Vector3.RIGHT * 0.42, 0.072, 0.07, 6, CREAM)
		for x: float in [-2.52, -1.68]:
			climb.rod(Vector3(x, -0.2, 3.77), Vector3(x, y + 0.05, 2.64), 0.087, 0.087, 7, WOOD)
		_show(site, climb, at, Scenery.material())
		site.ladders.append([at + Vector3(-2.1, 0, 3.73), at + Vector3(-2.1, y, 2.65), Vector3(2.1, 0, -2.65).normalized()])
	_show(site, bole, at, Scenery.material(), true)
	_show(site, crown, at, Scenery.material(0.002))
	_block(site, at, 1.4 * size)


static func _tree_room(site: IsleSite, at: Vector3) -> void:
	var k := MeshKit.new()
	k.rod(Vector3.ZERO, Vector3.UP * 1.25, 0.92, 0.81, 13, Color("bc9f73"))
	k.blob(Vector3.UP * 1.24, Vector3(1.04, 0.24, 1.04), Color("688962"), 5, 12)
	k.blob(Vector3.UP * 1.43, Vector3(0.84, 0.43, 0.83), Color("5d8066"), 6, 12)
	_window(k, Vector3(0.0, 0.78, 0.86), Vector3.BACK, 0.26)
	_window(k, Vector3(0.88, 0.78, 0), Vector3.RIGHT, 0.24)
	k.blob(Vector3(0, 0.18, 0.93), Vector3(0.31, 0.095, 0.28), CREAM, 5, 9)
	_show(site, k, at, Scenery.material(), true)
	_lamp(site, at + Vector3(0.25, 0.86, 1.05), Color("ffce8b"), 6.2, 1.5)


static func _lagoon_bridge(site: IsleSite) -> void:
	var k := MeshKit.new()
	var c := site.center + Vector2(-13, -4)
	for j in 12:
		var z := c.y - 4.1 + j * 0.74
		var y := 1.43 + 0.45 * sin(PI * j / 11.0)
		k.box(Vector3(c.x, y, z), Vector3(1.75, 0.14, 0.76), WOOD.lightened((j % 3) * 0.06))
		if j < 11:
			var y2 := 1.43 + 0.45 * sin(PI * (j + 1) / 11.0)
			for x: float in [-0.55, 0.55]:
				k.rod(Vector3(c.x + x, y - 0.13, z - 0.04), Vector3(c.x + x, y2 - 0.13, z + 0.78), 0.065, 0.065, 6, BARK)
		if j % 3 == 0 or j == 11:
			k.rod(Vector3(c.x - 0.78, y - 0.13, z), Vector3(c.x + 0.78, y - 0.13, z), 0.06, 0.06, 6, BARK)
		for x: float in [-0.78, 0.78]:
			if j % 3 == 0 or j == 11:
				var p := Vector3(c.x + x, y, z)
				k.rod(p - Vector3.UP * 2.9, p + Vector3.UP * 0.72, 0.082, 0.056, 8, BARK)
			if j < 11:
				var y1 := 1.43 + 0.45 * sin(PI * (j + 1) / 11.0)
				var p := Vector3(c.x + x, y + 0.57, z)
				var b := Vector3(c.x + x, y1 + 0.57, z + 0.74)
				k.rod(p, p.lerp(b, 0.5) - Vector3.UP * 0.065, 0.027, 0.026, 6, CREAM)
				k.rod(p.lerp(b, 0.5) - Vector3.UP * 0.065, b, 0.026, 0.027, 6, CREAM)
	for z: float in [-4.29, 4.25]:
		var p := Vector3(c.x - 0.70, 2.27, c.y + z)
		_lantern(k, p, Color("a9e3cb"), 0.18)
		_lamp(site, p, Color("97e6ca"), 4.8, 0.78)
	_show(site, k, Vector3.ZERO, Scenery.material(), true)


static func _plants(site: IsleSite, rng: RandomNumberGenerator) -> void:
	var n := site.index
	var paint := Scenery.moving(Scenery.Motion.STEM)
	var grass := MeshKit.new()
	for j in 7:
		var a := j * 2.4
		var d := Vector3(cos(a), 0, sin(a))
		var p := d * (0.05 + 0.02 * j)
		var tip := p + d * 0.21 + Vector3.UP * (0.35 + (0.95 if n == 0 else 0.44) * (j % 4) / 3.0)
		grass.fin(p - d.cross(Vector3.UP) * 0.025, tip, p + d.cross(Vector3.UP) * 0.025,
			GREEN.lerp([Color("e5cc86"), Color("c1aa72"), Color("68c4ab"), Color("c397c5"), Color("8aba72")][n], j / 7.0))
	var blooms := MeshKit.new()
	var flowers := ["sunflower", "poppy", "bluebell", "lavender", "daisy"]
	for i in 3:
		var a := i * 2.4
		Plants.flower(blooms, flowers[n], Vector3(cos(a), 0, sin(a)) * 0.17, 1.17, a)
	var turns: Array[Transform3D] = []
	var petals: Array[Transform3D] = []
	for j in 670:
		var a := rng.randf() * TAU
		var at := Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * 21
		var p := site.ground(at)
		if p.y < 0.58 or p.distance_to(site.home) < 3.8 or p.distance_to(site.plot) < 2.6 or p.distance_to(site.work) < 1.8:
			continue
		if absf(at.x - 2.0) < 2.5 and at.y > 12.0:
			continue
		var size := rng.randf_range(0.62, 1.4)
		var t := Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * size), p)
		if j % (10 if n == 0 else 5) == 0:
			petals.append(t)
		else:
			turns.append(t)
	_batch(site, grass.commit(), paint, turns)
	_batch(site, blooms.commit(), paint, petals)


static func _clues(site: IsleSite) -> void:
	for id: String in site.marks:
		var at: Vector3 = site.marks[id]
		var k := MeshKit.new()
		match id:
			"cup":
				k.blob(Vector3.DOWN * 0.18, Vector3(0.38, 0.18, 0.30), Color("af8b77"), 5, 8)
				k.rod(Vector3.DOWN * 0.01, Vector3.UP * 0.19, 0.11, 0.15, 10, Color("649092"))
				k.blob(Vector3(0.16, 0.09, 0), Vector3(0.08, 0.08, 0.044), CREAM, 4, 7)
			"hat":
				k.blob(Vector3.ZERO, Vector3(0.34, 0.055, 0.28), Color("e5b2d6"), 6, 10)
				k.blob(Vector3.UP * 0.09, Vector3(0.19, 0.13, 0.18), Color("925b9f"), 6, 10)
				site.lost_hat = _show(site, k, at, Scenery.material())
				k = MeshKit.new()
				k.rod(Vector3.LEFT * 0.19, Vector3.RIGHT * 0.18, 0.029, 0.026, 7, Color("b777a6"))
				k.blob(Vector3(0.02, 0.01, 0), Vector3(0.083, 0.042, 0.073), Color("c991b4"), 4, 8)
				site.hat_tie = _show(site, k, at, Scenery.material())
				site.hat_tie.hide()
				continue
			"measure":
				k.rod(Vector3.DOWN * 1.10, Vector3.UP * 0.8, 0.14, 0.12, 8, WOOD)
				for j in 5:
					k.box(Vector3(0, j * 0.18 - 0.25, 0.135), Vector3(0.15 - j * 0.012, 0.035, 0.024), CREAM)
			_:
				k.rod(Vector3.DOWN * 1.17, Vector3.UP * 0.32, 0.095, 0.065, 8, WOOD)
				_show(site, k, at, Scenery.material())
				k = MeshKit.new()
				k.parts = true
				k.cloth(Vector3(0, 0.27, 0), Vector3(0.64, 0.04, 0.02), Vector3(0, -0.09, 0), Vector3(0, 0.08, 0.32), 1.0,
					Color("bf82ad") if id == "tag" else Color("f3a35a"))
		_show(site, k, at, Scenery.moving(Scenery.Motion.CLOTH) if k.parts else Scenery.material())


static func _wind_sign(site: IsleSite, at: Vector3) -> void:
	var pole := MeshKit.new()
	pole.rod(Vector3.ZERO, Vector3.UP * 2.4, 0.098, 0.067, 8, WOOD)
	pole.blob(Vector3.UP * 2.4, Vector3.ONE * 0.10, CREAM, 5, 8)
	_show(site, pole, at, Scenery.material())
	var cloth := MeshKit.new()
	cloth.parts = true
	for j in 5:
		var near := Vector3(j * 0.27, -0.034 * j, 0)
		var far := near + Vector3(0.27, -0.033, 0)
		var wide := 0.18 - j * 0.027
		var color := CLOTH if j % 2 else Color("de9d67")
		cloth.cloth(near + Vector3.UP * wide, far + Vector3.UP * (wide - 0.027), far - Vector3.UP * (wide - 0.027),
			Vector3(0.03, -0.07, 0.1 + j * 0.075), 1.0 + j * 0.19, color)
		cloth.cloth(near + Vector3.UP * wide, far - Vector3.UP * (wide - 0.027), near - Vector3.UP * wide,
			Vector3(0.03, -0.07, 0.1 + j * 0.075), 1.0 + j * 0.19, color)
	_show(site, cloth, at + Vector3.UP * 2.16, Scenery.moving(Scenery.Motion.CLOTH))


static func _sails(site: IsleSite, at: Vector3, length: float, turn: float) -> void:
	var k := MeshKit.new()
	k.blob(Vector3.ZERO, Vector3(0.22, 0.22, 0.18), WOOD, 5, 9)
	for j in 4:
		var a := j * PI / 2.0 + 0.15
		var d := Vector3(cos(a), sin(a), 0)
		var s := Vector3(-d.y, d.x, 0)
		k.rod(d * 0.10, d * length, 0.061, 0.044, 8, BARK)
		for l in 6:
			var a0 := length * (0.28 + l * 0.11)
			var a1 := a0 + length * 0.11
			var q0 := s * (sin(l * 0.45 + 0.2) * length * 0.30 + 0.12)
			var q1 := s * (sin((l + 1) * 0.45 + 0.2) * length * 0.30 + 0.12)
			k.quad_out(d * a0, d * a1, d * a1 + q1, d * a0 + q0, CLOTH.darkened(0.05 * (l % 2)), Vector3.BACK)
			k.quad_out(d * a0, d * a1, d * a1 + q1, d * a0 + q0, CREAM.darkened(0.09 * (l % 2)), Vector3.FORWARD)
	_show(site, k, at, Scenery.moving(Scenery.Motion.ROTOR), false, Basis(Vector3.UP, turn))


static func _lantern(k: MeshKit, at: Vector3, color: Color, s: float) -> void:
	k.blob(at, Vector3(0.78, 1.0, 0.78) * s, MeshKit.glow(color, 0.84), 6, 10)
	for y: float in [-0.73, 0.71]:
		k.rod(at + Vector3.UP * (y - 0.12) * s, at + Vector3.UP * (y + 0.12) * s, s * 0.7, s * 0.63, 9, BARK)


static func _path_light(site: IsleSite, at: Vector3) -> void:
	var k := MeshKit.new()
	k.rod(Vector3.ZERO, Vector3.UP * 0.66, 0.093, 0.079, 7, BARK)
	_lantern(k, Vector3.UP * 0.77, Color("ffce92"), 0.20)
	_show(site, k, at, Scenery.material())
	_lamp(site, at + Vector3.UP * 0.78, Color("ffd094"), 5.6, 0.85)


static func _lamp(site: IsleSite, at: Vector3, color: Color, reach: float, energy: float) -> void:
	if Net.dedicated:
		return
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	light.distance_fade_enabled = true
	light.distance_fade_begin = 64.0
	light.distance_fade_length = 12.0
	site.add_child(light)


static func _haze(site: IsleSite, at: Vector3, color: Color, steam: bool) -> void:
	var k := MeshKit.new()
	k.parts = true
	for i in 11:
		var a := i * 2.399
		var p := Vector3(cos(a), 0, sin(a)) * (0.24 + i * (0.19 if steam else 0.43))
		var along := Vector3(cos(a + 0.7), 0, sin(a + 0.7))
		k.away = p
		k.part = a + 0.7
		k.quad_out(p - along, p + along, p + along + Vector3.UP * 2.0,
			p - along + Vector3.UP * 2.0, color, Vector3.BACK)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/isle_haze.gdshader")
	mat.set_shader_parameter("steam", steam)
	_show(site, k, at, mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _batch(site: IsleSite, mesh: Mesh, mat: Material, list: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for j in list.size():
		mm.set_instance_transform(j, list[j])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.extra_cull_margin = 1.2
	Settings.draw_until(node, 115.0)
	site.add_child(node)


static func _show(site: IsleSite, kit: MeshKit, at: Vector3, mat: Material, solid := false, turn := Basis.IDENTITY) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = kit.commit()
	node.material_override = mat
	node.transform = Transform3D(turn, at)
	node.extra_cull_margin = 2.0
	site.add_child(node)
	if solid:
		_solid(site, kit, at, turn)
	return node


static func _solid(site: IsleSite, kit: MeshKit, at: Vector3, turn := Basis.IDENTITY) -> void:
	var body := StaticBody3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(kit.verts)
	shape.backface_collision = true
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	body.transform = Transform3D(turn, at)
	site.add_child(body)


static func _block(site: IsleSite, at: Vector3, radius: float) -> void:
	site.blockers.append(Vector4(at.x, at.y, at.z, radius))
