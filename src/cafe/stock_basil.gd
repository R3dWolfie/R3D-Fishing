class_name StockBasil
## Basil, who rows the market boat over in the morning: the name, the look and everything Basil says,
## all in this one file. Friendly, a little scatterbrained, a big hat, and always one more lemon to
## sell.
##
## How the lines sound: about things (lemons, a rope, the crates), wanting something, a little
## wrong. Nothing wise, nothing poetic, no clever end. One breath each.

const NAME := "Basil"
## Nobody else in the game wears this colour. Keep it that way: it isn't in Wardrobe.COLORS.
const SCARF := Color("c4169c")

## Nine lines, no more: the ninth is for the crates of src/trade. %s is something the kitchen is out of.
const HELLO := ["Eleven crates. No, six.", "Is that my rope? It looks like it.", "Did I tie the boat up? Good. Lemon?"]
const OUT_OF := "No %s? I've got lemons."
const RAIN := "The spice is wet. Got a lid?"
const ONE_MORE := "And one more lemon?"
const LAST := "That's the last. Want the crate?"
const CRATE := "Heavy. Is it stones?"
const NOON := "Noon already? I need breakfast."

static var _mesh := {}


static func lines() -> Array:
	return HELLO + [CRATE, OUT_OF, RAIN, ONE_MORE, LAST, NOON]


static func look() -> Dictionary:
	var out := Wardrobe.of_animal("dog")
	out.fur = 21
	out.mark = 23
	out.inner = 18
	out.body = "ball"
	out.pattern = "belly"
	out.ears = "round"
	out.tail = "squirrel"
	out.eye_style = "button"
	out.cheeks = "blush"
	out.mouth = "smile"
	out.voice = -1
	out.wear = {"top": ["overalls", 14]}
	return out


## Puts the hat and the scarf on somebody who has this look.
static func dress(who: Critter) -> void:
	var hat := MeshInstance3D.new()
	hat.mesh = big_hat()
	hat.material_override = Scenery.material()
	hat.position = Vector3(0, 0.07, -0.03)
	hat.rotation.x = 0.36                  # pushed back, or nobody on the pier would ever see the face
	who.head.add_child(hat)
	var wool := MeshInstance3D.new()
	wool.mesh = scarf(who.fig)
	wool.material_override = Critter.felt()
	who._body.add_child(wool)


## A hat you could keep the rain off a whole basket with.
static func big_hat() -> ArrayMesh:
	if not _mesh.has("hat"):
		var k := MeshKit.new()
		var straw := Color("eec873")
		var at := Vector3(0, 0.46, 0.02)
		KitchenLooks.profile(k, at, [Vector2(0.30, -0.02), Vector2(0.47, -0.030), Vector2(0.62, -0.070), Vector2(0.665, -0.082), Vector2(0.67, -0.067), Vector2(0.62, -0.040), Vector2(0.47, 0.002), Vector2(0.395, 0.02), Vector2(0.390, 0.10), Vector2(0.35, 0.215), Vector2(0.25, 0.295), Vector2(0.11, 0.33), Vector2(0.001, 0.335)], straw, 1.0, 34)
		Homely._hoop(k, at + Vector3(0, -0.075, 0), 0.665, 0.017, straw.darkened(0.14), Basis.IDENTITY, 34)
		Homely._hoop(k, at + Vector3(0, 0.055, 0), 0.394, 0.028, StockLooks.BARK, Basis.IDENTITY, 28)
		for i in 26:
			var a := TAU * i / 26.0
			k.rod(at + Vector3(cos(a) * 0.42, 0.018, sin(a) * 0.42), at + Vector3(cos(a) * 0.62, -0.037, sin(a) * 0.62), 0.0045, 0.0045, 4, straw.darkened(0.12))
		# A lemon stuck in the band.
		k.blob(at + Vector3(-0.31, 0.10, -0.26), Vector3(0.095, 0.070, 0.070), Color("f8d84c"), 8, 14)
		k.blob(at + Vector3(-0.395, 0.105, -0.295), Vector3(0.022, 0.020, 0.020), Color("f8d84c"), 5, 9)
		for s: float in [-1.0, 1.0]:
			k.blob(at + Vector3(-0.20 + s * 0.03, 0.065, -0.355 + s * 0.02), Vector3(0.080, 0.012, 0.038), Color("6fae5c").lightened(0.08 * s), 4, 10)
		_mesh["hat"] = k.commit()
	return _mesh["hat"]


## Twice round the neck, with one end a good deal longer than the other, and fringes.
static func scarf(fig: Figure) -> ArrayMesh:
	var k := Soft.new()
	var dark := SCARF.darkened(0.16)
	var r := fig.girth(0.6) + Vector2.ONE * 0.02
	k.ring(Vector3(0, 0.605, 0), r, 0.062, SCARF)
	k.ring(Vector3(0, 0.555, -0.012), r + Vector2.ONE * 0.014, 0.054, dark)
	k.ball(fig.body_at(0.44, 0.565, 0.075), Vector3(0.068, 0.062, 0.046), SCARF)
	for row: Array in [[0.36, 0.30, 0.066], [0.60, 0.42, 0.058]]:
		var end: float = row[1]
		k.limb(fig.body_at(0.44, 0.555, 0.062), fig.body_at(row[0], end, 0.068), 0.050, row[2], SCARF if row[0] < 0.5 else dark)
		for i in 4:
			var x: float = row[0] - 0.105 + 0.07 * i
			k.limb(fig.body_at(x, end - 0.015, 0.082), fig.body_at(x, end - 0.095, 0.084), 0.017, 0.012, dark if row[0] < 0.5 else SCARF, true, 6)
	return k.commit()
