class_name TractorShed
extends RefCounted
## Where the tractor lives: a round roof on four posts, open at both ends so nobody has to back out with a trailer.
## For the yard it's a dock. The tractor belongs to it, comes back when it's rung for, charges and fills up here.
##   data.sold  {day, item: n}  what the market boat took today

const CONSOLE := Vector3(1.34, 0.95, 1.30)
const LEVEL := 0.30                  # metres the ground may rise or fall under it


static func held_at(shed: Base.Piece) -> Vector3:
	var at := shed.pos
	if FieldRow.land != null and is_instance_valid(FieldRow.land) and absf(FieldRow.land.height(at.x, at.z) - at.y) < 0.6:
		at.y = FieldRow.land.height(at.x, at.z)
	return at


static func turn(shed: Base.Piece) -> Basis:
	return Basis(Vector3.UP, shed.yaw)


static func why_not(base: Base, pos: Vector3, yaw: float) -> String:
	if not base.world.fields.sheds().is_empty():
		return "You have a shed already. There's one tractor in this world"
	var land := base.world.terrain
	if absf(land.height(pos.x, pos.z) - pos.y) > 0.2 or pos.y < 0.4:
		return "Put it on open ground, the tractor wants out"
	var low := INF
	var high := -INF
	for z: float in [-3.2, -1.5, 0.0, 1.5, 3.2]:
		for x: float in [-0.9, 0.9]:
			var at := pos + Vector3(x, 0, z).rotated(Vector3.UP, yaw)
			var y := land.height(at.x, at.z)
			if absf(z) < 2.0:
				low = minf(low, y)
				high = maxf(high, y)
			elif absf(y - pos.y) > 1.1 or y < 0.1:
				return "Leave the tractor a way in and out"
	if high - low > LEVEL * 2.4:
		return "Too steep for the shed"
	return ""


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, FieldLooks.cached("shed_body", ShedLooks.shed))
	var vane := base._mesh(root, FieldLooks.cached("shed_vane", ShedLooks.vane))
	vane.position = ShedLooks.VANE
	var bulb := base._mesh(root, FieldLooks.cached("shed_bulb", ShedLooks.bulb), LivelyLooks.lamps())
	bulb.position = ShedLooks.BULB
	p.parts.merge({"vane": vane, "bulb": bulb, "light": base._glow(root, ShedLooks.BULB - Vector3.UP * 0.1, Color("ffd79a"), 6.0, 0.0)})
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			base._block(body, Vector3(x * 1.30, 1.1, z * 1.45), Vector3(0.18, 2.6, 0.18))
		base._block(body, Vector3(x * 1.32, 0.35, 0), Vector3(0.10, 0.9, 2.9))
		base._block(body, Vector3(x * 0.80, 2.80, 0), Vector3(1.55, 0.14, 3.3), Basis(Vector3.BACK, -x * 0.42))
	base._block(body, CONSOLE - Vector3.UP * 0.4, Vector3(0.22, 1.1, 0.22))


# ------------------------------------------------------------------ the market boat's share

## What they give for one, less than a stand does but for a whole load at once.
static func price(item: String) -> int:
	if not takes(item):
		return 0
	return maxi(2, roundi(FarmStand.price_of(item) * SHARE))


const SHARE := 0.5
const OF_EACH := 30                  # a day
const IN_ALL := 160


## Food out of a bed. Not flowers, not what somebody grew for the first time, and nothing bought.
static func takes(item: String) -> bool:
	if item.begins_with("seed_") or OwnPlants.is_item(item) or Items.SEED_PRICES.has(item) or not Items.LIST.get(item, {}).has("food"):
		return false
	for id: String in Items.CROPS:
		if Items.CROPS[id].gives.has(item) and not SeaCrops.is_sea(Items.CROPS[id]):
			return true
	return false


static func sold_today(p: Base.Piece) -> Dictionary:
	var d: Variant = p.data.get("sold")
	return d if d is Dictionary and int(d.get("day", 0)) == Clock.day() else {"day": Clock.day()}


## What would go of a load today: {item: n}.
static func load_of(p: Base.Piece, items: Dictionary) -> Dictionary:
	var sold := sold_today(p)
	var left := IN_ALL
	for item: String in sold:
		if item != "day":
			left -= int(sold[item])
	var out := {}
	var list := items.keys().filter(takes)
	list.sort_custom(func(a: String, b: String) -> bool: return price(a) > price(b) or price(a) == price(b) and a < b)
	for item: String in list:
		var n := mini(mini(int(items[item]), OF_EACH - int(sold.get(item, 0))), left)
		if n > 0:
			out[item] = n
			left -= n
	return out


static func worth(list: Dictionary) -> int:
	var sum := 0
	for item: String in list:
		sum += price(item) * int(list[item])
	return sum


static func count(list: Dictionary) -> int:
	var n := 0
	for item: String in list:
		n += int(list[item])
	return n
