class_name BeeHouse
## A stack of painted boxes for bees, with a little roof, a landing board and a door where
## bees queue to go in. Planks add a box on top, and every box holds two more combs.

const KIND := "bee_house"
const PIECE := {"name": "Bee house", "tab": "Garden", "slot": "free", "size": Vector3(1.04, 1.25, 1.14),
	"cost": {"plank": 10, "fibre": 4, "copper": 1}, "dry": true, "about": "Holds five combs. With a hammer in hand you can add boxes"}
const COMBS := 5
const PER_BOX := 2
const MAX_BOXES := 3
const BOX_COST := {"plank": 4}
const STAND := 0.34
const BOX := 0.3
## Where the bees go in and out, in the house's own space.
const DOOR := Vector3(0, 0.4, 0.4)
## Bees walking up the board to the door, before the ones that fly.
const QUEUE := 4
const PAINTS := [Color("bfe5d3"), Color("ffe39a"), Color("f6c4cc"), Color("bcd9f2"), Color("d6c8f0"), Color("f8d0a8")]
const PAINT_NAMES := ["Mint", "Butter", "Blush", "Sky", "Lilac", "Peach", "Patchwork"]
const OAK := Color("c8956a")
const CREAM := Color("fff4dc")
const ROOF := Color("f2e6cf")


static func room(p: Base.Piece) -> int:
	if p.kind != KIND:
		return 3
	return COMBS + PER_BOX * boxes(p)


static func boxes(p: Base.Piece) -> int:
	return clampi(int(p.data.get("boxes", 0)), 0, MAX_BOXES)


static func paint(p: Base.Piece) -> int:
	return posmod(int(p.data.get("paint", 0)), PAINT_NAMES.size())


static func height(extra: int) -> float:
	return STAND + BOX * (extra + 1)


static func mesh(extra: int, colour: int) -> ArrayMesh:
	return AnimalModels.mesh("bee_house_%d_%d" % [extra, colour], func(k: MeshKit) -> void: build(k, extra, colour))


static func build(k: MeshKit, extra: int, colour: int) -> void:
	var dark := AnimalModels.DARK
	# Four stubby legs on pebbles and a soft floor board.
	for x: float in [-0.33, 0.33]:
		for z: float in [-0.29, 0.29]:
			k.rod(Vector3(x, 0.03, z), Vector3(x, STAND - 0.03, z), 0.05, 0.046, 8, OAK.darkened(0.12))
			AnimalModels._blob(k, Vector3(x * 1.05, 0.03, z * 1.05), Vector3(0.085, 0.05, 0.08), Color("8f837a"))
	AnimalModels._rounded(k, Vector3(0, STAND - 0.02, 0.02), Vector3(0.9, 0.07, 0.82), OAK)
	# The landing board slopes down from the door.
	AnimalModels._rounded(k, Vector3(0, STAND + 0.005, 0.5), Vector3(0.5, 0.04, 0.26), OAK.lightened(0.1), Basis(Vector3.RIGHT, 0.12))
	for i in 3:
		AnimalModels._blob(k, Vector3(-0.16 + 0.16 * i, STAND + 0.03, 0.6), Vector3(0.03, 0.012, 0.012), OAK.darkened(0.1))
	for n in extra + 1:
		var tint: Color = PAINTS[(colour + n) % PAINTS.size()] if colour >= PAINTS.size() else PAINTS[colour].lightened(0.06 * (n % 2))
		var y := STAND + BOX * n + BOX * 0.5
		AnimalModels._rounded(k, Vector3(0, y, 0), Vector3(0.78, BOX - 0.03, 0.7), tint)
		# A lighter lip where each box sits on the one below.
		AnimalModels._rounded(k, Vector3(0, y - BOX * 0.5 + 0.012, 0), Vector3(0.82, 0.03, 0.74), tint.lightened(0.28))
		for s: float in [-1.0, 1.0]:
			AnimalModels._blob(k, Vector3(s * 0.393, y + 0.03, 0), Vector3(0.012, 0.03, 0.09), tint.darkened(0.3))
		if n > 0:
			# Little painted dots so every box looks a bit different.
			for i in 3:
				AnimalModels._blob(k, Vector3(-0.2 + 0.2 * i, y + 0.02 * ((i + n) % 2), 0.352), Vector3(0.026, 0.026, 0.008), CREAM.lerp(tint, 0.25))
	# The door: a round opening with a painted arch.
	AnimalModels._blob(k, DOOR + Vector3(0, 0.02, -0.03), Vector3(0.11, 0.075, 0.03), dark.darkened(0.45))
	AnimalModels._ring(k, DOOR + Vector3(0, 0.02, -0.03), 0.1, 0.018, CREAM, Basis(Vector3.RIGHT, PI / 2))
	# A daisy painted on the bottom box.
	var flower := Vector3(0.25, STAND + BOX * 0.3, 0.353)
	for i in 6:
		var a := i * TAU / 6.0
		AnimalModels._blob(k, flower + Vector3(cos(a) * 0.035, sin(a) * 0.035, 0), Vector3(0.026, 0.026, 0.006), CREAM)
	AnimalModels._blob(k, flower + Vector3(0, 0, 0.004), Vector3(0.022, 0.022, 0.006), Color("f2c14e"))
	# The roof: two soft slopes and a round ridge.
	var top := STAND + BOX * (extra + 1)
	AnimalModels._rounded(k, Vector3(0, top + 0.03, 0), Vector3(0.86, 0.06, 0.78), ROOF.darkened(0.04))
	for s: float in [-1.0, 1.0]:
		var tilt := Basis(Vector3.BACK, s * -0.42)
		AnimalModels._rounded(k, Vector3(s * 0.235, top + 0.15, 0), Vector3(0.54, 0.07, 0.9), ROOF, tilt)
		AnimalModels._blob(k, Vector3(s * 0.46, top + 0.055, 0.45), Vector3(0.03, 0.03, 0.03), ROOF.darkened(0.1))
	k.rod(Vector3(0, top + 0.255, -0.47), Vector3(0, top + 0.255, 0.47), 0.045, 0.045, 10, Color("f2c14e"))
	AnimalModels._blob(k, Vector3(0, top + 0.3, 0.47), Vector3(0.05, 0.05, 0.04), Color("f2c14e"))


## The amber window for a full comb, `n` counting from the bottom box.
static func comb_spot(n: int) -> Vector3:
	var box := 0 if n < COMBS else 1 + (n - COMBS) / PER_BOX
	var col := n if n < COMBS else (n - COMBS) % PER_BOX
	var across := COMBS if box == 0 else PER_BOX
	var x := (col - (across - 1) * 0.5) * (0.115 if box == 0 else 0.3)
	var y := STAND + BOX * box + (0.21 if box == 0 else 0.15)
	return Vector3(x, y, 0.355)


static func prompt(p: Base.Piece, item: String) -> String:
	var line := ""
	if item == "plank":
		if boxes(p) >= MAX_BOXES:
			line = "\nThe house is as tall as it goes"
		else:
			line = "\nLMB  Add a box for %d planks" % BOX_COST.plank
	return line


## On the host, after the planks were checked.
static func change(p: Base.Piece, action: String) -> String:
	if p.kind != KIND:
		return "Look at a bee house"
	match action:
		"add_box":
			if boxes(p) >= MAX_BOXES:
				return "The house is as tall as it goes"
			p.data["boxes"] = boxes(p) + 1
		"paint":
			p.data["paint"] = (paint(p) + 1) % PAINT_NAMES.size()
	return ""
