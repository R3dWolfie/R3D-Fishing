class_name LivelyLooks
extends RefCounted
## What the evening things share: colours, a material whose lamps come up slowly, and one door to
## the models of all of them.

const CREAM := Color("ffe9c6")
const MINT := Color("8fc4b4")
const CORAL := Color("ee8f74")
const HONEY := Color("f2bd5c")
const TEAL := Color("5fa8a0")
const INK := Color("473541")
const BRASS := Color("dba658")
const COPPER := Color("d98a5c")
const WOOD := Color("c08c61")
const BARK := Color("6d463b")
const PLUM := Color("8a5a78")

static var _mesh := {}
static var _lamps: ShaderMaterial
static var _glass: StandardMaterial3D


static func cached(key: String, build_it: Callable, soft := true) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		if soft:
			k.soften()
		_mesh[key] = k.commit()
	return _mesh[key]


## Paint with less alpha is a lamp. `lit` on the instance says how bright.
static func lamps() -> ShaderMaterial:
	if _lamps == null:
		_lamps = ShaderMaterial.new()
		_lamps.shader = preload("res://shaders/lively_lamps.gdshader")
	return _lamps


static func glass() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.86, 0.96, 0.98, 0.17)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.roughness = 0.12
		_glass.metallic_specular = 0.7
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		LivelyData.STATION, LivelyData.RAIL, LivelyData.CORNER:
			TrainLooks.build(k, kind)
		LivelyData.POPCORN:
			PopcornLooks.build(k)
		LivelyData.NEON, LivelyData.NEON + "_hung":
			NeonLooks.build(k, kind == LivelyData.NEON)
		LivelyData.JUKEBOX:
			JukeboxLooks.build(k)
		LivelyData.WASHER:
			WasherLooks.build(k)
		LivelyData.FRIDGE:
			FridgeLooks.build(k)
		_:
			return false
	return true
