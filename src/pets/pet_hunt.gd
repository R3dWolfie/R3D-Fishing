class_name PetHunt
## The host chooses a route and a prize. Everyone samples the same route.

const DAILY := 4
const LAND_PACE := 2.1


static func sea_pose(job: Dictionary, now: float, coast := Vector3.INF, walk := 0.0) -> Transform3D:
	var from: Vector3 = coast if coast.is_finite() else job.from
	var to: Vector3 = job.to
	var leg := float(job.leg)
	var age := now - float(job.start) - walk
	var back := float(job.time) - walk * 2.0 - leg
	if age >= back:
		var home := from
		from = job.get("turn", to)
		to = home
		age -= back
	var share := clampf(age / leg, 0.0, 1.0)
	var at := from.lerp(to, share)
	at.y += sin(share * PI) * float(job.get("lift", 0.0))
	var way := to - from
	way.y += cos(share * PI) * PI * float(job.get("lift", 0.0))
	if way.length_squared() < 0.0001:
		way = Vector3.FORWARD
	var flat := Vector2(way.x, way.z).length()
	way.y = clampf(way.y, -flat * 0.48, flat * 0.48)
	if flat < 0.001:
		way = Vector3.FORWARD
	return Transform3D(Basis.looking_at(way.normalized()), at)


static func visible_at(job: Dictionary, now: float) -> bool:
	var age := now - float(job.start)
	var path := float(job.leg) + float(job.get("walk", 0.0))
	return age < path or age >= float(job.time) - path


static func ready(job: Dictionary, now: float) -> bool:
	return not job.is_empty() and now >= float(job.start) + float(job.time)


static func otter_pose(world: World, job: Dictionary, now: float) -> Transform3D:
	var coast: Vector3 = job.coast
	var den: Vector3 = job.from
	var walk: float = job.get("walk", den.distance_to(coast) / LAND_PACE)
	var age := now - float(job.start)
	if not job.get("turn_on_land", false) and age >= walk and age <= float(job.time) - walk:
		return sea_pose(job, now, coast, walk)
	var returning: bool = age >= walk or job.get("turn_on_land", false) and now >= float(job.get("recall_at", INF))
	var low: Vector3 = job.turn if job.get("turn_on_land", false) else coast
	var length := walk if not job.get("turn_on_land", false) else low.distance_to(den) / LAND_PACE
	var part := clampf((float(job.time) - age if returning else age) / maxf(0.1, length), 0.0, 1.0)
	var at := den.lerp(low, part)
	at.y = maxf(world.terrain.height(at.x, at.z) + 0.035, -0.12)
	at.y = lerpf(at.y, den.y, 1.0 - smoothstep(0.0, 0.22, part))
	var way := low - den
	way.y = 0.0
	if way.length_squared() < 0.0001:
		way = Vector3.FORWARD
	return Transform3D(Basis.looking_at(way.normalized() * (-1.0 if returning else 1.0)), at)


static func pose(world: World, job: Dictionary, now: float) -> Transform3D:
	return otter_pose(world, job, now) if job.has("coast") else sea_pose(job, now)


static func abort(world: World, job: Dictionary) -> void:
	if ready(job, Clock.now) or job.get("recalled", false):
		return
	job.recalled = true
	var age := maxf(0.0, Clock.now - float(job.start))
	if age >= float(job.time) - float(job.leg):
		return
	var at := pose(world, job, Clock.now).origin
	job.turn = at
	job.gift = {}
	job.lift = 0.0
	if job.has("coast"):
		var den: Vector3 = job.from
		var walk := den.distance_to(job.coast) / LAND_PACE
		if age < walk:
			job.turn_on_land = true
			job.recall_at = Clock.now
			job.leg = 0.1
			job.time = age + maxf(age, 0.2)
			return
		job.leg = clampf(age - walk, 0.4, float(job.leg))
		job.time = age + float(job.leg) + walk
	else:
		job.leg = clampf(age, 0.4, float(job.leg))
		job.time = age + float(job.leg)


static func plan(world: World, kind: String, from: Vector3, wide: float, bond: int, scene: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = scene
	var coast := from
	var walk := 0.0
	if kind == "otter":
		coast = _shore(world, from)
		if not coast.is_finite():
			return {}
		walk = coast.distance_to(from) / LAND_PACE
	var desired := 6.0 if kind in ["otter", "turtle"] else (9.0 if kind == "stingray" else clampf(wide * 3.5, 5.0, 41.0))
	var clearance := maxf(0.62, wide * 0.24) if kind != "otter" else 0.55
	var best := Vector3.INF
	var score := -INF
	var bend := 0.0
	var bearing := rng.randf() * TAU
	for i in 28:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, bearing + i * 2.39996)
		var distance := lerpf(17.0, 55.0, float(i % 7) / 6.0)
		var to := coast + dir * distance
		var floor_y := world.terrain.height(to.x, to.z)
		if Vector2(to.x, to.z).length() >= SeaMap.EDGE - 3.0 or floor_y > -2.0:
			continue
		to.y = maxf(floor_y + clearance, -desired - rng.randf_range(-1.4, 1.4))
		if kind == "stingray":
			to.y = maxf(floor_y + clearance, -16.0)
		var lift := maxf(0.0, (coast.y - to.y) * 0.27)
		if to.y > -0.55 or not _open(world, coast, to, lift):
			continue
		var quality := -absf(-to.y - desired) * 0.4 + rng.randf_range(0.0, 2.8)
		if quality > score:
			score = quality
			best = to
			bend = lift
	if not best.is_finite():
		return {}
	var pace := 4.8 if kind in ["turtle", "otter"] else 8.5
	var leg := maxf(3.0, coast.distance_to(best) / pace)
	var job := {"from": from, "to": best, "lift": bend, "start": Clock.now, "leg": leg,
		"time": clampf(lerpf(162.0, 76.0, bond / 100.0) + rng.randf_range(-14.0, 14.0), 60.0, 180.0)}
	if kind == "otter":
		job.coast = coast
		job.walk = walk
		job.time = maxf(float(job.time), (walk + leg) * 2.0 + 4.0)
	job.gift = _find(world, kind, best, bond, rng)
	return job


static func _shore(world: World, from: Vector3) -> Vector3:
	if from.y < -0.35:
		return from
	for distance: float in [2.0, 4.0, 7.0, 11.0, 16.0, 22.0, 28.0]:
		for i in 12:
			var spot := from + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12.0) * distance
			if world.terrain.height(spot.x, spot.z) > -0.8:
				continue
			spot.y = -0.16
			var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.52, spot + Vector3.UP * 0.52, World.SOLID)
			var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty() or hit.position.distance_squared_to(from) < 2.0:
				return spot
	return Vector3.INF


static func _open(world: World, from: Vector3, to: Vector3, lift: float) -> bool:
	var before := from
	for i in range(1, 9):
		var share := i / 8.0
		var at := from.lerp(to, share)
		at.y += sin(share * PI) * lift
		at.y = minf(at.y, -0.18)
		if world.terrain.height(at.x, at.z) + 0.36 > at.y or world.sheltered(at):
			return false
		var ray := PhysicsRayQueryParameters3D.create(before, at, World.SOLID)
		if not world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return false
		before = at
	return true


static func _find(world: World, kind: String, at: Vector3, bond: int, rng: RandomNumberGenerator) -> Dictionary:
	var roll := rng.randf()
	var luck := bond / 100.0
	if roll < 0.019 + luck * 0.031:
		return {"items": {"charm_compass": 1}}
	if kind == "stingray":
		if roll < 0.10 + luck * 0.04 and not world.finds.sites.points.is_empty():
			var points := world.finds.sites.points
			var first := rng.randi_range(0, points.size() - 1)
			for i in 5:
				var other := rng.randi_range(0, points.size() - 1)
				if points[other].distance_squared_to(at) < points[first].distance_squared_to(at):
					first = other
			return {"items": {FindData.chart(first): 1}}
		if roll < 0.55:
			var item: String = "charm_shell" if roll < 0.29 else "sea_glass_" + FindData.GLASS[rng.randi_range(0, FindData.GLASS.size() - 1)]
			return {"items": {item: 1}}
	var depth := maxf(0.0, -at.y)
	var choices: Array[Dictionary] = []
	for f: Dictionary in FishDB.LIST:
		var band: Vector2 = f.depth
		if depth < band.x or depth > band.y or f.get("cave", false) or f.get("act", "") == "night" and not Clock.is_night():
			continue
		if f.has("isle"):
			var site: IsleSite = world.isles.sites.get(f.isle)
			if site == null or site.secret.distance_squared_to(at) > 32.0 ** 2:
				continue
		if f.has("zone") and SeaMap.zone_at(at.x, at.z) != f.zone or f.has("shade") and not world.crumpet.in_shade(at):
			continue
		choices.append(f)
	if choices.is_empty():
		return {"items": {"charm_shell": 1}}
	var caught := choices[rng.randi_range(0, choices.size() - 1)]
	var weights: Vector2 = caught.weight
	var weight := lerpf(weights.x, weights.y, rng.randf_range(0.08, 0.34 + luck * 0.15))
	weight = clampf(snappedf(weight, 0.01), weights.x, (weights.x + weights.y) * 0.5)
	var species := FishDB.ids().find(caught.id)
	return {"pet": true, "fish": [{"id": caught.id, "weight": weight, "value": FishDB.value_of(species, weight)}]}


static func prize_name(gift: Dictionary) -> String:
	var fish: Array = gift.get("fish", [])
	if not fish.is_empty():
		var species := FishDB.ids().find(fish[0].id)
		return FishDB.get_species(species).name if species >= 0 else "fish"
	var items: Dictionary = gift.get("items", {})
	return Items.name_of(items.keys().front()) if not items.is_empty() else ""
