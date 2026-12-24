class_name LittleSpots
extends RefCounted
## Where in the water there's room for one of them: along a pier for somebody to walk onto its
## back, or out of sight near whoever whistled.

const TURNS := [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]


## Along the edge somebody stands at, its back within a step: [where its head goes, which way it
## looks], or [] when there's no room.
static func beside(little: Little, one: LittleOne, who: Player) -> Array:
	var feet := Together.where(who)
	var shape := one.shape
	var h := shape.h
	var long := shape.back + shape.fan
	for turn: float in TURNS:
		var out := Vector3.FORWARD.rotated(Vector3.UP, who.yaw + turn)
		var along := out.rotated(Vector3.UP, PI * 0.5)
		for far: float in [h + 0.75, h + 1.2, h + 1.8, h + 2.6]:
			for flip: float in [1.0, -1.0]:
				for shift: float in [0.0, 1.8, -1.8, 3.6, -3.6]:
					var ahead := along * flip
					var head := feet + out * far + ahead * (long * 0.42 + shift)
					head.y = h * LittleOne.LYING
					if fits(little, one, head, ahead, long):
						return [head, atan2(-ahead.x, -ahead.z)]
	return []


## Open water from its nose to its tail, with nothing over it and nobody else in it.
static func fits(little: Little, one: LittleOne, head: Vector3, ahead: Vector3, long: float) -> bool:
	var h := one.shape.h
	var side := ahead.rotated(Vector3.UP, PI * 0.5) * h * 0.95
	var s := -one.shape.snout * h
	while s < long:
		var p := head - ahead * s
		for q: Vector3 in [p, p + side, p - side]:
			if not little.world.base.is_wet(Vector3(q.x, -0.4, q.z)) or little.world.terrain.height(q.x, q.z) > -h * 1.25:
				return false
			if little.world.base.slots.has(Base.key(Pieces.cell_of(Vector3(q.x, Scenery.DECK + 0.2, q.z)), 0)) or Reef.pier_distance(Vector2(q.x, q.z)) < 0.15:
				return false
		if little._under_a_ship(p, h * 0.8) or little.world.crumpet.gap(p) < h:
			return false
		for other in little.ones:
			if other != one and not other.small() and other.at.y > -3.0 and other.at.distance_to(p) < h + other.shape.h + 0.6:
				return false
		s += 0.9
	return LittleOne._sees(little, head + Vector3.UP * h * 0.5, head - ahead * long * 0.8 + Vector3.UP * h * 0.5)


## Under water, some way off somebody, with a clear way to them. INF when there's none.
static func near(little: Little, one: LittleOne, who: Player) -> Vector3:
	var to := Together.where(who)
	var h := one.shape.h
	for far: float in [36.0, 30.0, 24.0, 18.0]:
		for turn: float in TURNS:
			var way := Vector3.FORWARD.rotated(Vector3.UP, who.yaw + turn)
			var at := to + way * far
			at.y = -h * 2.2 - 1.6
			var clear := Vector2(at.x, at.z).length() < SeaMap.EDGE - 6.0
			for i in 6:
				var p := to + way * (4.0 + (far - 4.0) * i / 5.0)
				clear = clear and little.world.terrain.height(p.x, p.z) < -h * 2.0 - 0.6
			if clear and little.world.terrain.height(at.x, at.z) < at.y - h * 1.3:
				return at
	return Vector3.INF
