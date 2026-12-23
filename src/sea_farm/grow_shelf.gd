class_name GrowShelf
## A garden for small dry rooms: two mossy troughs on a copper frame, with a lamp over
## each. Land crops grow there like in any bed. On sparks the lamps make them half as
## fast again, day and night. It sips from a tank, barrel or filter within 9 m by itself.

const KIND := "grow_shelf"
const SIZE := Vector3(1.86, 2.12, 0.56)
const ROWS := [0.42, 1.31]
const LAMPS := [1.06, 1.96]
const SMALL := 0.64               # plants stay small enough for the shelf above
const LAMP_LIGHT := 1.28          # against 0.84 on an average day in the open
const DRAW := 1.5
const POWER := {"draw": DRAW}
const CLEAN_GLASS := 0.12         # what a snail's clean panes add
const PIECES := {
	"grow_shelf": {"name": "Shelf garden", "tab": "Garden", "slot": "free", "cost": {"copper": 5, "glass": 4, "rope": 2}, "size": SIZE, "dry": true,
		"about": "Six places for land crops in a small dry room. Sparks light its lamps and it grows faster"},
}


static func center(slot: int) -> Vector3:
	return Vector3((slot % 3 - 1) * 0.5, ROWS[0 if slot < 3 else 1] + 0.02, 0.0)


static func nearest(here: Vector3) -> int:
	return clampi(roundi(here.x / 0.5), -1, 1) + (1 if here.y < 1.08 else 4)


## Anything growing that the lamps would help? They rest over an empty shelf.
static func growing(p: Base.Piece) -> bool:
	for plot: Dictionary in p.data.get("plots", []):
		if Items.CROPS.has(plot.get("crop", "")) and float(plot.get("grown", 1.0)) < 1.0:
			return true
	return false


## x: how much of the lamp's sparks it gets, 0 to 1. y: light through clean glass.
static func light(base: Base, p: Base.Piece) -> Vector2:
	var lit := 0.0
	if p.kind == KIND:
		lit = served(base, p) if p.id < 0 else clampf(base.power._rate.get(p.id, 0.0), 0.0, 1.0) if base.multiplayer.is_server() else served(base, p)
	return Vector2(lit, CLEAN_GLASS if SeaAnimals.clean_glass(base, p.pos) else 0.0)


static func served(base: Base, p: Base.Piece) -> float:
	if p.id < 0:                            # aboard the Coconut
		return float(base.world.shipyard.things.served(p))
	return float(base.power._meters.get(p.id, Vector4i.ZERO).y) * 0.01


## The host tops up a thirsty shelf from the nearest fresh water with a hose to it.
static func sip(base: Base, p: Base.Piece) -> void:
	if not Garden.wants_water(p):
		return
	for source: Base.Piece in base.water.sprinkler_sources(p):
		if Waterworks.fills(source) > 0:
			source.data.water -= 1
			Garden.sprinkle(p)
			base._tell(source)
			base._tell(p)
			return


## Under the bed's own words: what waters it. The lamps speak through the power line.
static func words(base: Base, p: Base.Piece) -> String:
	if p.id < 0:
		return "Water it by hand" if served(base, p) > 0.0 or not growing(p) else "Water it by hand. Sparks would light its lamps"
	for source: Base.Piece in base.water.sprinkler_sources(p):
		if Waterworks.fills(source) > 0:
			return "It drinks through its hose"
	return "Water it by hand, or stand a tank or filter within 9 m"


## What PowerWords says about the lamps.
static func lamp_words(p: Base.Piece, supplied: bool, served: int, why: String) -> String:
	if served >= 95:
		return "Lamps on: it grows half as fast again, day and night"
	if served > 0:
		return "The lamps are dim, the grid is short of sparks"
	if not supplied:
		return "Sparks would light its lamps: half as fast again. Put a jar or cable post beside it"
	return why if why or growing(p) else "The lamps rest till something grows"


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	for y: float in ROWS:
		base._block(body, Vector3(0, y - 0.07, 0), Vector3(1.66, 0.2, 0.46))
	for x: float in [-0.86, 0.86]:
		base._block(body, Vector3(x, 1.03, 0), Vector3(0.08, 2.06, 0.46))
	var lamp := base._mesh(root, SeaFarmLooks.shelf_lamp(), SeaFarmLooks.material(SeaFarmLooks.Mode.LAMP))
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.parts["grow_lamp"] = lamp
	p.parts["grow_light"] = base._glow(root, Vector3(0, 1.2, 0.35), Color("ffd9b0"), 4.2, 0.0)
	glow(base, p)


## Called when the grid's reading changes, on every player's side.
static func glow(base: Base, p: Base.Piece) -> void:
	if not p.parts.has("grow_lamp"):
		return
	var on := served(base, p)
	p.parts.grow_lamp.set_instance_shader_parameter("sea", Vector4(on, 0, 0, 0))
	p.parts.grow_light.light_energy = 0.85 * on
	p.parts.grow_light.visible = on > 0.01
