class_name FieldLooks
extends RefCounted
## What the field things share: colours, and one door to the models of all of them.

const CORAL := Color("e2705c")
const CREAM := Color("fbeed6")
const HONEY := Color("e9b872")
const WOOD := Color("c08c61")
const BARK := Color("7a5140")
const INK := Color("43353c")
const MINT := Color("86b9a4")
const BRASS := Color("d9a658")
const STEEL := Color("93a9ae")
const RUBBER := Color("4b4349")
const LEAF := Color("7fae58")

static var _mesh := {}


static func cached(key: String, build_it: Callable, soft := true) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		if soft:
			k.soften()
		_mesh[key] = k.commit()
	return _mesh[key]


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		FieldData.ROW: FieldRow.build(k)
		FieldData.SHED:
			ShedLooks.build(k)
		FieldData.TABLE:
			BoxLooks.build(k)
		_:
			return false
	return true


static func join(k: MeshKit, part: MeshKit, at: Transform3D) -> void:
	for v in part.verts:
		k.verts.append(at * v)
	for n in part.norms:
		k.norms.append(at.basis * n)
	k.cols.append_array(part.cols)
