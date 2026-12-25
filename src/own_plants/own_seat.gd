class_name OwnSeat
## A fruit as big as a chair can be set down like one, and sat on. What it is stands in the
## piece's data, and taken away it goes back into the pack.

const KIND := "own_seat"
const HIGH := 0.47
const PIECES := {
	"own_seat": {"name": "Something to sit on", "slot": "free", "cost": {}, "size": Vector3(0.62, 0.5, 0.62), "seat": HIGH, "dry": true},
}

static var held := ""                # the one in the paw, for the picture of where it'll stand


static func fresh(id: String) -> Dictionary:
	return {"plant": id, "build_cost": {id: 1}}


static func takes(id: Variant) -> bool:
	return OwnPlants.is_own(id) and OwnPlants.genes(id).shape == OwnPlants.Shape.CHAIR


static func sample() -> ArrayMesh:
	return OwnPlantLooks.big(held if takes(held) else "own_%d" % (1 + 40 * OwnPlants.Shape.CHAIR))


static func model(base: Base, p: Base.Piece, root: Node3D) -> void:
	var id: Variant = p.data.get("plant")
	if not takes(id):
		return
	OwnPlants.learn(id)
	var node := base._mesh(root, OwnPlantLooks.big(id), OwnPlantLooks.material())
	node.set_instance_shader_parameter("wind_shelter", true)
	node.extra_cull_margin = 0.5
	if OwnPlants.glows(id):
		OwnPlantDress._light(p, Vector3.UP * 0.1, 1, OwnPlants.color(id).lerp(Color.WHITE, 0.25))


static func solid(body: StaticBody3D) -> void:
	var col := CollisionShape3D.new()
	var round_ := CylinderShape3D.new()
	round_.radius = 0.28
	round_.height = HIGH
	col.shape = round_
	col.position.y = HIGH * 0.5
	body.add_child(col)


static func words(p: Base.Piece) -> String:
	return "%s\nE  Sit" % OwnPlants.title(p.data.get("plant", ""))
