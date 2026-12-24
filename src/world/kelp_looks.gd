class_name KelpLooks
## Kelp with broad soft leaves all the way up a stem that leans with the swell. There are
## fifteen hundred of them on the shelf, so every triangle counts: a leaf is one sheet, drawn
## from both sides by shaders/kelp.gdshader, and far away it's only a rough shape.

const STEM := Color("5d8240")
const LEAVES: Array[Color] = [Color("6f9f4a"), Color("86b150"), Color("5c9152")]
const FLOAT := Color("f2c455")
const NEAR := 60.0

static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/kelp.gdshader")
	return _material


## The wild kind: three strands of different heights.
static func wild(rough := false) -> ArrayMesh:
	var k := MeshKit.new()
	for i in 3:
		strand(k, Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 0.35, 5.25 + i * 1.5, i * 2.1, false, rough)
	return _light(k)


## Taller, for the kelp woods along the slopes: five strands that reach for the light.
static func tall(rough := false) -> ArrayMesh:
	var k := MeshKit.new()
	for i in 5:
		strand(k, Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (0.25 + 0.22 * i), 9.0 - i * 1.1, i * 2.4, i == 0, rough)
	return _light(k)


## The shader finds out itself which way a leaf faces, so its corners can be shared.
static func _light(k: MeshKit) -> ArrayMesh:
	k.norms.fill(Vector3.UP)
	return FishKit.shared(k.commit())


## One strand from `base`, `tall` metres high. The kind that can be cut is brighter and
## carries golden floats.
static func strand(k: MeshKit, base: Vector3, tall: float, turn: float, ripe := false, rough := false) -> void:
	var at := func(t: float) -> Vector3:
		return base + Vector3(sin(turn + t * 4.2) * 0.34 * t, tall * t, cos(turn * 1.3 + t * 3.4) * 0.34 * t)
	var parts := 3 if rough else maxi(4, roundi(tall / 1.2))
	for i in parts:
		var a: Vector3 = at.call(float(i) / parts)
		var b: Vector3 = at.call(float(i + 1) / parts)
		k.rod(a, b, lerpf(0.07, 0.03, float(i) / parts), lerpf(0.07, 0.03, float(i + 1) / parts), 3, STEM, false)
	var leaves := roundi(tall * 1.75)
	for i in leaves:
		var t := (i + 0.5) / leaves
		var way := turn + i * 2.4
		var size := lerpf(1.0, 0.5, t * t) * (0.55 if i == 0 else 1.0)
		var col := LEAVES[(i + roundi(turn)) % 3].lightened((0.2 if ripe else 0.06) + 0.12 * t)
		_leaf(k, at.call(t), Vector3(cos(way), 0, sin(way)), size, col, rough)
		if ripe and i % 2 == 0:
			_float(k, at.call(t) + Vector3(cos(way + 1.6), 0.3, sin(way + 1.6)) * 0.13, 0.085)
	_leaf(k, at.call(1.0), Vector3(cos(turn), 1.6, sin(turn)).normalized(), 0.6, LEAVES[1].lightened(0.3 if ripe else 0.18), rough)


## A broad leaf that rises and hangs over at its round end. It stands on edge, so there's a
## face to see from the side, and its hem goes in and out a little.
static func _leaf(k: MeshKit, from: Vector3, out: Vector3, size: float, col: Color, rough: bool) -> void:
	var level := out.cross(Vector3.UP).normalized()
	var wide := (level * 0.5 + (Vector3.UP - out * out.y).normalized() * 0.86).normalized()
	var tip := from + (out * 1.05 + Vector3.UP * 0.1) * size
	if rough:
		var middle := from + (out * 0.55 + Vector3.UP * 0.22) * size
		k.tri(from, middle + wide * 0.21 * size, middle - wide * 0.21 * size, col)
		k.tri(middle + wide * 0.21 * size, tip, middle - wide * 0.21 * size, col.lightened(0.07))
		return
	var hem := level * 0.05 * size
	var above := from
	var below := from
	var i := 0
	for r: Vector3 in [Vector3(0.26, 0.13, 0.165), Vector3(0.6, 0.23, 0.205), Vector3(0.91, 0.19, 0.135)]:
		var mid := from + (out * r.x + Vector3.UP * r.y) * size
		var up := mid + wide * r.z * size + hem * (1.0 if i % 2 else -1.0)
		var down := mid - wide * r.z * size
		var c := col.lightened(0.035 * i)
		k.tri(above, up, below, c) if i > 0 else k.tri(from, up, down, c)
		if i > 0:
			k.tri(up, down, below, c.darkened(0.05))
		above = up
		below = down
		i += 1
	k.tri(above, tip, below, col.lightened(0.12))


static func _float(k: MeshKit, at: Vector3, r: float) -> void:
	k.blob(at, Vector3(r, r * 1.2, r), FLOAT, 3, 5)
