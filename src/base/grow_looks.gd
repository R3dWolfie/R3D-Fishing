class_name GrowLooks
## Little garden things that react: the feather a gull leaves where it ate a seedling.

const FEATHER := "garden_feather"


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		FEATHER:
			_feather(k)
		_:
			return false
	return true


## Two soft gull feathers lying on the earth, white with the gull's dark wing tip, one across the other.
static func _feather(k: MeshKit) -> void:
	var white := Color("fbf6ee")
	var grey := Color("3f454d")
	for f: Array in [[Vector3(-0.07, 0.0, -0.02), 0.15, 1.0], [Vector3(0.0, 0.006, 0.06), -0.9, 0.72]]:
		var foot: Vector3 = f[0]
		var b := Basis(Vector3.UP, -float(f[1]))
		var size: float = f[2]
		# A rounded vane, widest near the quill and soft at the tip.
		var widths := [0.03, 0.044, 0.046, 0.04, 0.03, 0.018]
		for i in widths.size():
			var along := (0.03 + i * 0.034) * size
			var at := foot + b * Vector3(along, 0.008 + 0.004 * i, 0.0)
			var tint: Color = white if i < 4 else grey.lightened(0.1 * (5 - i))
			k.blob(at, Vector3(0.026, 0.007, widths[i]) * size, tint, 4, 9)
		k.blob(foot + b * Vector3(0.165 * size, 0.03, 0.0), Vector3(0.012, 0.004, 0.01) * size, white, 3, 6)   # the little white spot
		k.rod(foot, foot + b * Vector3(0.21 * size, 0.024, 0.0), 0.007 * size, 0.003, 5, Color("e2d3ba"))


## Host data says a gull ate the seedling here; the feather stays until something is planted.
static func feather(base: Base, p: Base.Piece, plot: Dictionary, i: int) -> void:
	var all: Dictionary = p.parts.get_or_add("garden_feathers", {})
	var node: MeshInstance3D = all.get(i)
	var show: bool = plot.get("pecked", false) and not plot.has("crop")
	if not show:
		if node != null:
			node.queue_free()
			all.erase(i)
		return
	if node != null:
		return
	node = base._mesh(p.node, GardenLooks.mesh(FEATHER))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(node, 40.0)
	node.position = Garden.center(i, p.kind) + Vector3(0.05, 0.004, 0.03)
	node.rotation.y = 0.9 + 1.3 * i
	node.scale = Vector3.ONE * 1.4
	all[i] = node
