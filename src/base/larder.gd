class_name Larder
## Food that comes from animals and the shore, and how it looks in the hand and the pack.

const ITEMS := {
	"egg": {"name": "Duck egg", "food": 5},
	"honey": {"name": "Honey", "food": 12},
	"beeswax": {"name": "Beeswax"},
	"crab": {"name": "Crab", "about": "Cook it"},
	"shrimp": {"name": "Shrimps", "about": "Cook them"},
	"mussel": {"name": "Mussels", "about": "Cook them"},
}


static func shape(k: MeshKit, id: String) -> bool:
	match id:
		"egg":
			k.blob(Vector3(0, -0.04, 0), Vector3(0.28, 0.36, 0.28), Color("e6f0e4"), 8, 12)
			k.blob(Vector3(0, -0.12, 0), Vector3(0.287, 0.29, 0.287), Color("dbe9dd"), 6, 12)
		"honey":
			k.rod(Vector3(0, -0.34, 0), Vector3(0, 0.12, 0), 0.31, 0.31, 14, Color("f0a52e"))
			k.blob(Vector3(0, 0.1, 0), Vector3(0.31, 0.13, 0.31), Color("f7c150"), 5, 14)
			k.rod(Vector3(0, 0.19, 0), Vector3(0, 0.25, 0), 0.23, 0.23, 14, Color("f3ead8"))
			k.blob(Vector3(0, 0.27, 0), Vector3(0.29, 0.1, 0.29), Color("e2604f"), 5, 14)
			k.blob(Vector3(0, -0.1, 0.29), Vector3(0.15, 0.14, 0.04), Color("fff3d2"), 5, 10)
		"beeswax":
			for i in 2:
				var at := Vector3(-0.1 + 0.2 * i, -0.18 + 0.24 * i, 0.03 * i)
				k.rod(at - Vector3(0, 0.1, 0), at + Vector3(0, 0.1, 0), 0.34, 0.32, 6, Color("f2c45a").lightened(0.1 * i))
				k.rod(at + Vector3(0, 0.1, 0), at + Vector3(0, 0.12, 0), 0.23, 0.21, 6, Color("fbe09a"))
		"crab":
			var red := Color("e8694a")
			k.blob(Vector3(0, -0.06, 0), Vector3(0.34, 0.2, 0.26), red, 6, 12, 0.0, null, Color("f7c9a0"))
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(s * 0.08, 0.1, 0.16), Vector3(s * 0.1, 0.24, 0.2), 0.025, 0.025, 6, red)
				k.blob(Vector3(s * 0.1, 0.27, 0.2), Vector3.ONE * 0.065, Color("2a2233"), 5, 8)
				k.rod(Vector3(s * 0.27, -0.04, 0.14), Vector3(s * 0.4, 0.08, 0.28), 0.05, 0.05, 7, red)
				k.blob(Vector3(s * 0.41, 0.13, 0.31), Vector3(0.12, 0.14, 0.09), red.lightened(0.08), 5, 9)
				for i in 3:
					k.rod(Vector3(s * 0.26, -0.1, 0.08 - i * 0.12), Vector3(s * 0.45, -0.26, 0.12 - i * 0.17), 0.035, 0.018, 6, red.darkened(0.08))
		"shrimp":
			for n in 2:
				for i in 7:
					var a := 0.3 + i * 0.5
					var at := Vector3(-0.14 + 0.3 * n + cos(a) * 0.2, -0.1 + 0.18 * n + sin(a) * 0.22, 0.08 * n)
					k.blob(at, Vector3.ONE * (0.115 - i * 0.011), Color("f79a7c") if i % 2 else Color("fbb79a"), 5, 8)
		"mussel":
			for i in 3:
				var at := Vector3(-0.2 + 0.2 * i, -0.14 + 0.16 * (i % 2), 0.06 * i)
				k.blob(at, Vector3(0.14, 0.26, 0.09), Color("3c4468").lightened(0.05 * i), 6, 9, 0.0, null, Color("6f7aa8"))
				k.blob(at + Vector3(0.0, 0.02, 0.055), Vector3(0.09, 0.18, 0.05), Color("f3b06a"), 5, 8)
		_:
			return false
	return true
