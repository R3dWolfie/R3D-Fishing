class_name FishTraps
## What goes into a fish trap: small fish, for the kitchen, the compost and the bait hut.
## Bigger ones are for the rod.

const ROOM := 4
const EVERY := Vector2(220, 300)             # seconds between fish, half that with a fish feeder near


## The kinds that can swim into a trap here. This season's own come twice, so they are caught
## more. A festival's fish, island fish and those of one place never do.
static func kinds(world: World, at: Vector3, day := 0) -> Array[int]:
	var depth := -at.y
	var caved := world.caves.is_inside(at + Vector3(0, 0.5, 0))
	var out: Array[int] = []
	for i in FishDB.LIST.size():
		var s := FishDB.get_species(i)
		if s.has("isle") or s.has("zone") or s.has("shade") or s.get("festival", false) or s.glow or not Garden.fish_scrap(i):
			continue
		if s.get("cave", false) == caved and depth > s.depth.x - 1.0 and depth < s.depth.y + 4.0:
			out.append(i)
			if Seasons.fish_pull(str(s.id), day if day > 0 else Clock.day()) > 0.0:
				out.append(i)
	return out


static func catch_one(world: World, at: Vector3) -> Dictionary:
	var able := kinds(world, at)
	if able.is_empty():
		return {}
	var kind: int = able.pick_random()
	var w: Vector2 = FishDB.get_species(kind).weight
	return {"species": kind, "weight": snappedf(lerpf(w.x, w.y, randf() * 0.4), 0.01)}


## What the trap says while there's nothing in it.
static func empty_line(world: World, at: Vector3) -> String:
	if not kinds(world, at).is_empty():
		return "Fish trap, empty so far\nSmall fish for the kitchen and the bait hut"
	return "Fish trap\nNo small fish live in this cave" if world.caves.is_inside(at + Vector3(0, 0.5, 0)) else "Fish trap\nToo deep here. Small fish live above %d m" % deepest()


static func deepest() -> int:
	var most := 0.0
	for i in FishDB.LIST.size():
		var s := FishDB.get_species(i)
		if Garden.fish_scrap(i) and not s.glow and not s.has("isle") and not s.has("zone") and not s.has("shade") and not s.get("festival", false) and not s.get("cave", false):
			most = maxf(most, s.depth.y + 4.0)
	return int(most)
