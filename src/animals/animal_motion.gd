class_name AnimalMotion
## One slow waypoint per home. Both ends know how to turn it into a walk or a swim.

enum Mode { WALK, SEA, POND, SLEEP, SHAKE, FLOAT, SHELL, PEBBLE, SLIDE, WAIT }

const STEP := 2.4
const FOLLOW := 15.0
const STOOP := Vector3(0, 0.02, 1.48)
const DEN_WATER := Vector3(0, 0.220, 0.59)
const SEA_DEPTH := 0.30


static func sample(p: Base.Piece, now: float) -> Vector3:
	var path: Dictionary = p.data.get("trail", {})
	if path.is_empty():
		return p.pos + (STOOP if p.kind == "duck_house" else DEN_WATER).rotated(Vector3.UP, p.yaw)
	var f := clampf((now - float(path.at)) / float(path.span), 0.0, 1.0)
	return (path.from as Vector3).lerp(path.to, f)


static func pose(p: Base.Piece, i: int, now: float) -> Transform3D:
	var trail: Dictionary = p.data.get("trail", {})
	var mode: int = trail.get("mode", Mode.WAIT)
	var at := sample(p, now)
	var yaw: float = trail.get("yaw", p.yaw)
	var delay := now - float(trail.get("at", now))
	yaw = lerp_angle(trail.get("turn_from", yaw), yaw, smoothstep(0.0, 0.54, delay))
	var ducks := p.kind == "duck_house"
	if ducks and mode == Mode.SLEEP:
		at += Vector3((i % 3 - 1) * 0.39, 0, -float(i / 3) * 0.43).rotated(Vector3.UP, p.yaw)
		yaw = p.yaw + (0.41 if i % 2 == 0 else -0.54)
	elif ducks and mode == Mode.POND:
		var a := now * 0.69 - i * TAU / 6.0
		at += Vector3(sin(a) * 0.49, 0, cos(a) * 0.43)
		yaw = a + PI / 2.0
	elif ducks:
		var spacing := -0.43 * i
		var side := sin(i * 8.91 + now * 1.6) * 0.044
		at += Vector3(side, 0, spacing).rotated(Vector3.UP, yaw)
	if mode == Mode.SEA:
		at.y = Ocean.height(at.x, at.z) - (0.15 if ducks else 0.20)
	elif mode == Mode.SHAKE:
		yaw += sin(delay * 28.0 + i * 0.45) * 0.15 * (1.0 - clampf(delay / 1.4, 0.0, 1.0))
	elif mode == Mode.POND:
		at.y -= 0.13
	var job: Dictionary = p.data.get("pet_hunt", {})
	if not job.is_empty():
		var trip := PetHunt.pose(p.node.get_parent().world, job, now)
		# The home animals face +Z in their mesh.
		trip.basis *= Basis(Vector3.UP, PI)
		return trip
	var seen: Vector2 = p.parts.get("touch_%d" % i, Vector2(-100.0, 0.0))
	if not ducks and now >= seen.x and now < seen.x + 1.45:
		var roll := smoothstep(0.0, 0.29, now - seen.x) * (1.0 - smoothstep(0.89, 1.45, now - seen.x))
		var turn_over := PI * (1.0 if mode not in [Mode.FLOAT, Mode.SHELL] else -1.0)
		return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, turn_over * roll)
			* Basis(Vector3.FORWARD, PI if mode in [Mode.FLOAT, Mode.SHELL] else 0.0), at + Vector3.UP * roll * 0.11)
	var turn := Basis(Vector3.UP, yaw)
	if mode in [Mode.FLOAT, Mode.SHELL]:
		turn *= Basis(Vector3.FORWARD, PI - 0.10 * sin(now * 1.7))
	return Transform3D(turn, at)


static func mode(p: Base.Piece) -> int:
	if p.data.has("pet_hunt"):
		var job: Dictionary = p.data.pet_hunt
		var at := PetHunt.pose(p.node.get_parent().world, job, Clock.now).origin
		return Mode.SEA if at.y < -0.1 else Mode.WALK
	return p.data.get("trail", {}).get("mode", Mode.WAIT)


static func _surface(base: Base, p: Base.Piece, point: Vector3, allow_sea: bool) -> Vector3:
	var ground := base._surface_under(Vector3(point.x, p.pos.y, point.z))
	var at := Vector3(point.x, ground, point.z)
	if absf(ground - p.pos.y) > 2.3 or base.world.is_rock(at + Vector3.UP * 0.45):
		return Vector3.INF
	if ground < 0.0 and base._still_water(at) >= 0.0 and is_nan(base.world.caves.air_line(at)):
		return Vector3(point.x, -0.06, point.z) if allow_sea else Vector3.INF
	return at


static func _towards(base: Base, p: Base.Piece, start: Vector3, target: Vector3, allow_sea: bool, speed: float) -> Vector3:
	var gap := target - start
	gap.y = 0.0
	var length := minf(gap.length(), speed * STEP)
	if length < 0.035:
		return Vector3(start.x, target.y, start.z)
	var direction := gap.normalized()
	for turn: float in [0.0, 0.63, -0.63, 1.25, -1.25]:
		var forward := direction.rotated(Vector3.UP, turn)
		var to := _surface(base, p, start + forward * length, allow_sea)
		if to == Vector3.INF or absf(to.y - start.y) > maxf(length * 0.77, 0.45):
			continue
		var middle := _surface(base, p, start + forward * length * 0.5, allow_sea)
		if middle == Vector3.INF or absf(middle.y - lerpf(start.y, to.y, 0.5)) > 0.42:
			continue
		var ray := PhysicsRayQueryParameters3D.create(start + Vector3.UP * 0.28, to + Vector3.UP * 0.28, World.SOLID)
		var hit := base.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.collider.get_meta("piece", 0) == p.id:
			return to
	return start


static func _near_home(p: Base.Piece, at: Vector3, limit: float) -> bool:
	return p.pos.distance_squared_to(at) < limit * limit and absf(at.y - p.pos.y) < 2.6


static func _water_goal(base: Base, p: Base.Piece, ponds: Array[Base.Piece], cycle: int) -> Vector3:
	for q: Base.Piece in ponds:
		var at := q.pos + (DEN_WATER.rotated(Vector3.UP, q.yaw) if q.kind == "otter_den" else Vector3.UP * 0.229)
		if _near_home(p, at, 9.0):
			return at
	var phase := AnimalHome.roll(p.id, cycle) * TAU
	for i in 12:
		var a := phase + i * TAU / 12.0
		var to := p.pos + Vector3(cos(a), 0, sin(a)) * (6.0 + float(cycle % 3))
		if base.world.terrain.height(to.x, to.z) < -SEA_DEPTH:
			to = _surface(base, p, to, true)
			if to != Vector3.INF and to.y < 0.0:
				return to
	return Vector3.INF


static func _follow(pl: Player, p: Base.Piece, start: Vector3) -> Vector3:
	var at := pl.global_position
	if not _near_home(p, at, FOLLOW):
		return Vector3.INF
	var away := start - at
	away.y = 0.0
	var to := at + away.normalized() * 1.15
	return Vector3(to.x, 0.0 if pl.swimming else at.y, to.z)


static func next(base: Base, p: Base.Piece, feeder: Player, swimmer: Player, ponds: Array[Base.Piece], now: float) -> Dictionary:
	var old: Dictionary = p.data.get("trail", {})
	var start := sample(p, now)
	var cycle := floori(now / 24.0) + p.id * 11
	var old_mode := mode(p)
	var goal := Vector3.INF
	var pace := 0.92
	var permits_sea := false
	var mood := Mode.WALK
	var steer := p.kind == "duck_house"
	var front := Vector3.BACK.rotated(Vector3.UP, p.yaw)
	if Clock.is_night() or steer and p.data.get("duck_order") == "stay":
		var door := p.pos + front * (1.26 if steer else 1.46)
		var bed := p.pos + (Vector3(0, 0.23, 0.34) if steer else Vector3(0, 0.19, -0.62)).rotated(Vector3.UP, p.yaw)
		var inside := (start - p.pos).dot(front) < 1.38 and absf((start - p.pos).dot(front.cross(Vector3.UP))) < 0.7
		goal = bed if inside or start.distance_to(door) < 0.49 else door
		var after_dusk := (Clock.part() - Clock.NIGHT_AT) * Clock.DAY
		if start.distance_to(bed) < 0.36 or after_dusk >= 28.0:
			return _trail(bed, bed, now, Mode.SLEEP, p.yaw, STEP)
		if goal == bed:
			return _trail(start, bed, now, Mode.WALK if start.distance_to(bed) > 0.32 else Mode.SLEEP, p.yaw + PI, STEP)
		return _route(base, p, start, goal, now, Mode.WALK, false, 1.1)
	if not steer:
		var basin := p.pos + DEN_WATER.rotated(Vector3.UP, p.yaw)
		var lot := fposmod(now + p.id * 7.0, 31.0)
		if swimmer != null:
			goal = _follow(swimmer, p, start)
			permits_sea = goal != Vector3.INF
			pace = 1.95
		if goal == Vector3.INF:
			if old_mode == Mode.SEA and start.distance_squared_to(basin) > 4.0:
				return _route(base, p, start, basin, now, Mode.SLIDE, true, 1.89)
			if lot < 17.5:
				mood = Mode.FLOAT if lot < 10.0 else Mode.SHELL
				var a := now * 0.26 + p.id
				var swim := basin + Vector3(cos(a) * 0.27, (0.325 if mood == Mode.SHELL else 0.285), sin(a) * 0.29)
				var flip := a + 0.65 if mood == Mode.FLOAT else p.yaw + 0.68
				return _trail(start, swim, now, mood, flip, STEP)
			var bank := p.pos + Vector3(0.67, 0.22, 0.34).rotated(Vector3.UP, p.yaw)
			if lot < 26.0:
				return _trail(start, bank, now, Mode.PEBBLE, p.yaw + 0.42, STEP)
			return _trail(start, basin, now, Mode.SLIDE, p.yaw - 0.58, STEP)
	else:
		if feeder != null:
			goal = _follow(feeder, p, start)
			permits_sea = feeder.swimming and goal != Vector3.INF
			pace = 1.33
		if goal == Vector3.INF and (cycle % 4 in [1, 2] or Weather.intensity(now) > 0.12):
			goal = _water_goal(base, p, ponds, floori(cycle / 2.0))
			if goal != Vector3.INF:
				if goal.y >= 0.0 and start.distance_to(goal) < 0.76:
					return _trail(start, goal, now, Mode.POND, p.yaw, STEP)
				permits_sea = goal.y < 0.0
		if goal == Vector3.INF:
			var a := AnimalHome.roll(p.id, cycle) * TAU
			var offset := Vector3(cos(a), 0, sin(a)) * (2.8 + 2.6 * AnimalHome.roll(p.id, cycle + 937))
			goal = p.pos + offset
	var route := _route(base, p, start, goal, now, mood, permits_sea, pace)
	if steer and old_mode in [Mode.SEA, Mode.POND] and route.mode != Mode.SEA:
		if route.to.y >= 0.02 and route.to != start:
			route.mode = Mode.SHAKE
	return route


static func _route(base: Base, p: Base.Piece, start: Vector3, goal: Vector3, now: float, mood: int, permits_sea: bool, speed: float) -> Dictionary:
	var to := _towards(base, p, start, goal, permits_sea or start.y < 0.0, speed)
	var gap := to - start
	var old: Dictionary = p.data.get("trail", {})
	var yaw: float = old.get("yaw", p.yaw)
	if Vector2(gap.x, gap.z).length_squared() > 0.012:
		yaw = atan2(gap.x, gap.z)
	elif mood == Mode.WALK:
		mood = Mode.WAIT
	if to.y < -0.03 and absf(to.y) < 0.14:
		mood = Mode.SEA
	var path := _trail(start, to, now, mood, yaw, STEP)
	path["turn_from"] = old.get("yaw", yaw)
	return path


static func _trail(from: Vector3, to: Vector3, at: float, mood: int, yaw: float, span: float) -> Dictionary:
	return {"from": from, "to": to, "at": at, "span": span, "mode": mood, "yaw": yaw}
