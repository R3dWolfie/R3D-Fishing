class_name SeaPlaces
## The water at a spot on the sea floor is sunny or dark, and that's all a sea crop asks.
## Dark is deep, in a cave, or in the shade under something you built.

const SUNNY_TO := 9.0             # metres down where the full sun still reaches
const DARK_FROM := 24.0

static var _seen := {}            # base -> [stamp, {id: [spot, sunny]}]


## Is this bed in the sun? Looked at again only when something was built.
static func sunny(base: Base, p: Base.Piece) -> bool:
	var key := base.get_instance_id()
	var stamp := Vector2i(base.pieces.size(), base._next_id)
	var kept: Array = _seen.get(key, [Vector2i(-1, -1), {}])
	if kept[0] != stamp:
		kept = [stamp, {}]
		_seen[key] = kept
	var here: Array = kept[1].get(p.id, [])
	if here.is_empty() or here[0] != p.pos:
		here = [p.pos, sunny_at(base, p.pos + Garden.WET_OFFSET)]
		kept[1][p.id] = here
	return here[1]


static func sunny_at(base: Base, spot: Vector3) -> bool:
	var light := (1.0 - smoothstep(SUNNY_TO, DARK_FROM, -spot.y)) * (1.0 - clampf(base.world.cover_at(spot), 0.0, 1.0))
	return light > 0.5 and base.under_sky(spot)


## "Sunny water, good for noodle kelp"
static func words(sun: bool) -> String:
	return "Sunny water, good for noodle kelp" if sun else "Dark water, good for pearl barley"
