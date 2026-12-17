class_name Plants
## Flower shapes, shared by the meadow, planters, pots and vases.


static func flower(k: MeshKit, id: String, at: Vector3, size := 1.0, turn := 0.0) -> void:
	if id in GardenLooks.NEW_FLOWERS:
		GardenLooks.flower(k, id, at, size, turn)
		return
	var c: Color = Items.LIST[id].flower
	var green := Color("5f9c48")
	var tall: float = {"daisy": 0.3, "poppy": 0.36, "tulip": 0.36, "sunflower": 0.72, "bluebell": 0.34, "lavender": 0.42}[id] * size
	var lean := Vector3(cos(turn), 0, sin(turn)) * 0.05 * size
	var top := at + lean + Vector3(0, tall, 0)
	k.rod(at, top, 0.014 * size, 0.012 * size, 4, green)
	for i in 2:
		var a := turn + i * PI
		var leaf := Vector3(cos(a), 0.6, sin(a)) * 0.11 * size
		var low := at + Vector3(0, tall * 0.2, 0)
		k.fin(low, low + leaf + Vector3(0.02, 0, 0.02), low + leaf * 0.5 + Vector3(0, -0.03, 0) * size, green.lightened(0.1))
	match id:
		"daisy", "sunflower":
			var big := (0.1 if id == "daisy" else 0.17) * size
			var n := 7 if id == "daisy" else 10
			var face := Vector3(cos(turn) * 0.3, 1, sin(turn) * 0.3).normalized() if id == "daisy" else Vector3(cos(turn), 0.55, sin(turn)).normalized()
			var u := face.cross(Vector3(0.3, 0.1, 1)).normalized()
			var v := face.cross(u)
			for i in n:
				var a := TAU * i / n
				var out := u * cos(a) + v * sin(a)
				var side := face.cross(out) * big * 0.36
				k.fin(top + out * big * 0.3 + side * 0.4, top + out * big * 1.25, top + out * big * 0.8 + side, c.darkened(0.05 * (i % 2)))
				k.fin(top + out * big * 0.3 - side * 0.4, top + out * big * 1.25, top + out * big * 0.8 - side, c.darkened(0.05 * (i % 2)))
			k.rod(top - face * 0.01, top + face * 0.03 * size, big * 0.48, big * 0.36, 7, Color("ffcf5c") if id == "daisy" else Color("6e4a30"))
		"poppy":
			k.rod(top, top + Vector3(0, 0.07, 0) * size, 0.03 * size, 0.1 * size, 7, c)
			k.blob(top + Vector3(0, 0.05, 0) * size, Vector3.ONE * 0.03 * size, Color("2a2233"), 4, 5)
		"tulip":
			k.rod(top, top + Vector3(0, 0.06, 0) * size, 0.03 * size, 0.07 * size, 6, c)
			for i in 3:
				var a := turn + TAU * i / 3.0
				var p := top + Vector3(cos(a), 0, sin(a)) * 0.055 * size + Vector3(0, 0.05, 0) * size
				k.rod(p, p + Vector3(0, 0.08, 0) * size, 0.045 * size, 0.0, 4, c.lightened(0.08 * i))
		"bluebell":
			for i in 4:
				var p := at + lean * (0.5 + 0.17 * i) + Vector3(0, tall * (0.62 + 0.13 * i), 0)
				var out := Vector3(cos(turn + i * 2.2), 0, sin(turn + i * 2.2)) * 0.05 * size
				k.rod(p + out, p + out * 1.3 - Vector3(0, 0.06, 0) * size, 0.018 * size, 0.036 * size, 5, c.lightened(0.06 * i))
		"lavender":
			for i in 6:
				var p := at + lean * (0.55 + 0.1 * i) + Vector3(0, tall * (0.5 + 0.1 * i), 0)
				k.blob(p, Vector3(0.03, 0.028, 0.03) * size * (1.15 - 0.12 * i), c.lightened(0.05 * (i % 2)), 3, 5)


## A little clump of one kind, for growing wild.
static func clump(id: String) -> ArrayMesh:
	var k := MeshKit.new()
	for i in 5:
		var a := i * 2.4
		flower(k, id, Vector3(cos(a), 0, sin(a)) * 0.09 * sqrt(i), 0.95 + 0.12 * (i % 3), a)
	return k.commit()
