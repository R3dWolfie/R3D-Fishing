class_name IsleCraft
## Gifts and the shapes the islanders teach.

const NAMES := {
	"sailgrass": "Sailgrass", "kettle_mint": "Kettle mint", "wick_pearl": "Wick pearl",
	"velvet_cap": "Velvet cap", "bobbin_nut": "Bobbin nut",
	"seed_kettle_mint": "Kettle mint seeds", "seed_velvet_cap": "Velvet cap spores",
}
const PIECES := {
	"purl_chime": {"name": "Spool chime", "size": Vector3(0.64, 1.75, 0.64), "cost": {"wood": 2, "rope": 1, "sailgrass": 1}},
	"marm_kettle": {"name": "Low tea stand", "size": Vector3(0.96, 0.75, 0.96), "cost": {"wood": 2, "stone": 2}},
	"wick_globe": {"name": "Lagoon globe", "size": Vector3(0.68, 1.3, 0.68), "cost": {"wood": 2, "glass": 1, "wick_pearl": 1}},
	"moth_seat": {"name": "Velvet seat", "size": Vector3(0.88, 0.72, 0.88), "cost": {"wood": 2, "fibre": 2, "velvet_cap": 1}, "seat": 0.44},
	"tuck_bench": {"name": "Root bench", "size": Vector3(1.72, 0.95, 0.75), "cost": {"wood": 4, "bobbin_nut": 1}, "seat": 0.45},
}
const MAILBOX := {"name": "Mailbox", "size": Vector3(0.65, 1.38, 0.61), "cost": {"wood": 3, "fibre": 1}}

const CLOTHES := {
	"purl_cap": {"name": "Mill keeper's cap", "slot": "hat", "dye": 35, "islander": 0},
	"marm_apron": {"name": "Mint apron", "slot": "top", "dye": 30, "islander": 1},
	"wick_hood": {"name": "Wick hood", "slot": "hat", "dye": 13, "islander": 2},
	"moth_cape": {"name": "Velvet cape", "slot": "back", "dye": 26, "islander": 3},
	"tuck_beret": {"name": "Acorn beret", "slot": "hat", "dye": 12, "islander": 4},
}

const FISH := [
	["seam_fin", "Seamfin", "81775c", "fff2bb", "d5a158", 0.77],
	["brickback", "Brickback", "9d3949", "ffb57c", "eb5953", 1.12],
	["wickflash", "Wickflash", "296fb4", "bafce6", "50e2d2", 1.0],
	["velvet_dace", "Velvet dace", "605283", "efd9f5", "a77ebe", 0.78],
	["acorn_skate", "Acorn skate", "627950", "f1e09e", "b79458", 0.91],
]


static func install() -> void:
	for id: String in NAMES:
		Items.LIST[id] = {"name": NAMES[id]}
	Items.LIST.seed_kettle_mint.crop = "kettle_mint"
	Items.LIST.seed_velvet_cap.crop = "velvet_cap"
	Items.LIST.kettle_mint.food = 3.0
	Items.LIST.kettle_mint.hold = true
	Cookbook._register_cut(Items.LIST, "kettle_mint", "Kettle mint")
	Items.LIST.velvet_cap.food = 2.0
	Items.LIST.bobbin_nut.food = 4.0
	Items.CROPS.kettle_mint = {"name": "Kettle mint", "liking": "thirsty", "seconds": 220.0, "gives": {"kettle_mint": 4, "seed_kettle_mint": 1}}
	Items.CROPS.velvet_cap = {"name": "Velvet caps", "seconds": 280.0, "gives": {"velvet_cap": 4, "seed_velvet_cap": 1}}
	var builds := PIECES.duplicate()
	builds["isle_mailbox"] = MAILBOX
	for id: String in builds:
		var spec: Dictionary = builds[id].duplicate()
		spec.merge({"tab": "Home", "slot": "free", "dry": true})
		if id != "isle_mailbox":
			spec.about = "A plan from %s" % IsleStories.PEOPLE[PIECES.keys().find(id)].name
		Pieces.LIST[id] = spec
	for i in FISH.size():
		var f: Array = FISH[i]
		FishDB.LIST.append({"id": f[0], "name": f[1], "depth": Vector2(1.2, 10.0), "count": 0,
			"isle": i, "school": false, "glow": false, "length": f[5], "speed": 1.35 + i * 0.12,
			"top": Color(f[2]), "belly": Color(f[3]), "fin": Color(f[4]), "shine": Color(f[4]),
			"weight": Vector2(0.45, 2.2), "value": Vector2(17, 34), "strength": 0.5 + i * 0.08,
			"act": "night" if i == 2 else "scare"})
		FishDB.LIST[-1].merge(IsleFish.SWIM[i])


static func crop(k: MeshKit, id: String, at: Vector3, size := 1.0) -> bool:
	var i := NAMES.keys().find(id)
	if i < 0:
		return false
	if i > 4:
		i = 1 if i == 5 else 3
	for j in 5:
		var a := j * 2.399
		var side := Vector3(cos(a), 0, sin(a))
		var p := at + side * (0.05 + j * 0.035) * size
		var up := Vector3.UP * (0.15 + 0.025 * j) * size
		match i:
			0:
				var tip := p + up * 2.5 + side * 0.15 * size
				k.rod(p, tip, 0.015 * size, 0.009 * size, 5, Color("8d9c44"))
				for n in 5:
					k.blob(tip - up * n * 0.16 + side * (0.021 * (-1 if n % 2 else 1)) * size,
						Vector3(0.04, 0.055, 0.035) * size, Color("edc988"), 3, 5)
			1:
				k.rod(p, p + up * 1.6, 0.014 * size, 0.01 * size, 5, Color("675a51"))
				for n in 3:
					var d := side.rotated(Vector3.UP, n * 2.1)
					k.blob(p + up * (0.65 + n * 0.33) + d * 0.075 * size, Vector3(0.10, 0.032, 0.085) * size, Color("75b886").lightened(n * 0.08), 4, 6)
				k.blob(p + up * 1.65, Vector3(0.04, 0.058, 0.04) * size, Color("d4b8e6"), 3, 5)
			2:
				k.blob(p + up * 0.19, Vector3(0.135, 0.06, 0.11) * size, Color("627990"), 4, 7)
				k.blob(p + up * 0.49, Vector3(0.058, 0.06, 0.056) * size, MeshKit.glow(Color("a9f8ed"), 0.7), 5, 8)
			3:
				mushroom(k, p, up.length() * 1.5, Color("a16abd").lightened(j * 0.035))
			4:
				k.blob(p + up * 0.44, Vector3(0.084, 0.10, 0.085) * size, Color("b67c48"), 4, 7)
				k.blob(p + up * 0.65, Vector3(0.089, 0.06, 0.089) * size, Color("6e6445"), 3, 7)
	return true


static func mushroom(k: MeshKit, at: Vector3, height: float, cap: Color) -> void:
	var up := Vector3.UP * height
	k.rod(at - up * 0.18, at + up * 0.82, height * 0.19, height * 0.11, 9, Color("f3d2b2"))
	k.blob(at + up * 0.78, Vector3(0.65, 0.13, 0.6) * height, Color("e3b6a0"), 4, 12)
	k.blob(at + up * 0.94, Vector3(0.67, 0.29, 0.62) * height, cap, 7, 14)
	for j in 8:
		var a := j * 2.399
		var r := 0.29 + 0.14 * sin(j * 2.4)
		var pos := at + Vector3(r * cos(a), 1.2 - r * r * 0.4, r * sin(a)) * height
		k.blob(pos, Vector3(0.076, 0.018, 0.066) * height, Color("ecd5ba"), 3, 6)


static func build(k: MeshKit, id: String) -> bool:
	var wood := Color("9b684b")
	var trim := Color("efc58c")
	match id:
		"isle_mailbox":
			k.rod(Vector3.ZERO, Vector3.UP * 1.02, 0.09, 0.07, 8, wood)
			k.loft([[-0.30, 0.11, 0.21, 1.09], [-0.24, 0.23, 0.31, 1.10],
				[0.22, 0.23, 0.31, 1.10], [0.30, 0.17, 0.25, 1.10]], 12, Color("497d7c"), trim)
			k.blob(Vector3(0, 1.17, 0.307), Vector3(0.15, 0.031, 0.013), Color("2f4754"), 4, 9)
			k.blob(Vector3(0.33, 1.24, -0.1), Vector3(0.04, 0.15, 0.06), Color("ea8269"), 4, 8)
		"purl_chime":
			k.rod(Vector3.ZERO, Vector3.UP * 1.65, 0.09, 0.05, 7, wood)
			k.rod(Vector3(0, 1.64, 0), Vector3(0.46, 1.7, 0), 0.05, 0.045, 6, wood)
			for j in 3:
				var p := Vector3(0.18 + 0.12 * j, 1.11 + 0.11 * j, 0)
				k.rod(p, Vector3(p.x, 1.65, 0), 0.012, 0.012, 4, trim)
				k.rod(p, p + Vector3.UP * 0.23, 0.056, 0.048, 8, Color("c99858").lightened(j * 0.10))
		"marm_kettle":
			k.rod(Vector3(0, 0.12, 0), Vector3.UP * 0.27, 0.43, 0.45, 14, wood)
			k.blob(Vector3.UP * 0.47, Vector3(0.26, 0.23, 0.25), Color("a8b180"), 7, 12)
			k.blob(Vector3.UP * 0.70, Vector3(0.072, 0.05, 0.068), trim, 4, 8)
			k.rod(Vector3(0.18, 0.44, 0), Vector3(0.37, 0.61, 0), 0.09, 0.045, 8, Color("83945e"))
			k.rod(Vector3(-0.28, 0.38, 0), Vector3(-0.29, 0.59, 0), 0.055, 0.055, 7, wood)
		"wick_globe":
			k.rod(Vector3.ZERO, Vector3.UP * 0.88, 0.18, 0.07, 8, wood)
			k.blob(Vector3.UP * 1.02, Vector3(0.26, 0.24, 0.26), MeshKit.glow(Color("7ddfc6"), 0.84), 7, 12)
			k.rod(Vector3.UP * 1.19, Vector3.UP * 1.3, 0.16, 0.078, 10, wood)
		"moth_seat":
			mushroom(k, Vector3.ZERO, 0.47, Color("a276b2"))
			k.blob(Vector3.UP * 0.45, Vector3(0.42, 0.09, 0.39), Color("bf8ba4"), 6, 12)
		"tuck_bench":
			for x: float in [-0.55, 0.55]:
				k.rod(Vector3(x * 1.17, 0, 0), Vector3(x, 0.47, 0), 0.105, 0.11, 8, wood)
			k.blob(Vector3(0, 0.44, 0), Vector3(0.85, 0.065, 0.34), trim, 6, 14)
			k.blob(Vector3(0, 0.68, 0.23), Vector3(0.80, 0.15, 0.09), wood, 5, 14)      # behind you: you look along -Z
			for x: float in [-0.54, 0.54]:
				k.rod(Vector3(x, 0.4, 0.1), Vector3(x, 0.69, 0.23), 0.07, 0.06, 7, wood)
		_: return false
	return true
