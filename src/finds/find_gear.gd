class_name FindGear
## The host samples the water and keeps one spatial index for the active nets.

const REACH := 5.2
const NET_LENGTH := 12.0
const NET_HIGH := -0.34
const NET_LOW := -2.75
const CAPACITY := 8
const TILE := 12.0
const BAITS := ["weed", "spoiled_fish", "fish"]
const LIMITS := {"pot": 4, "net": 2}

var sea: SeaFinds
var _nets: Dictionary = {}


static func eye(world: World, p: Player) -> Vector3:
	var ship := world.shipyard.aboard(p.id)
	if ship != null and not p.local:
		return ship.seat_pose(ship.rider(p.id)).origin + Vector3.UP * Player.EYE
	return world.isles.player_pos(p) + Vector3.UP * Player.EYE


static func aim_water(world: World, p: Player) -> Vector3:
	var from := eye(world, p)
	var direction := -p.look_basis().z
	if absf(direction.y) < 0.03:
		return Vector3.INF
	var distance := (0.04 - from.y) / direction.y
	if distance < 0.0 or distance > REACH:
		return Vector3.INF
	return (from + direction * distance) * Vector3(1, 0, 1)


func valid_float(p: Player, at: Vector3, look := true) -> bool:
	if not at.is_finite() or absf(at.y) > 0.01 or Vector2(at.x, at.z).length() > SeaMap.EDGE:
		return false
	var ship := sea.world.shipyard.aboard(p.id)
	if ship != null and (not ship.at_surface() or not ship.can_fish(ship.rider(p.id))):
		return false
	if not sea.near(p, at + Vector3.UP * 0.08, REACH, 0.90 if look else -1.0):
		return false
	return sea.world.terrain.height(at.x, at.z) < -0.9 and sea.world.base.is_wet(at - Vector3.UP * 0.72)


func seabed(at: Vector3) -> Vector3:
	var world := sea.world
	var ray := PhysicsRayQueryParameters3D.create(at - Vector3.UP * 0.65, at - Vector3.UP * 55, World.SOLID)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.60 or hit.collider.has_meta("piece"):
		return Vector3.INF
	return hit.position


func floor_kind(at: Vector3) -> String:
	var world := sea.world
	var flat := Vector2(at.x, at.z)
	for arch: Reef.Arch in world.reef.arches:
		if flat.distance_squared_to(Vector2(arch.at.origin.x, arch.at.origin.z)) < (arch.radius + 5.0) ** 2:
			return "reef"
	if SeaMap.zone_at(at.x, at.z) == "Coral Steps":
		return "reef"
	if SeaMap.zone_at(at.x, at.z) == "Kelp Shelf" or flat.distance_squared_to(Vector2(-19, -51)) < 14.0 ** 2:
		return "weed"
	return "rock" if at.y < -14.0 or world.terrain.slope(at.x, at.z) > 0.24 else "sand"


func pot(at: Vector3, bottom: Vector3, bait: String, color: int) -> Dictionary:
	var ground := floor_kind(bottom)
	var duration := clampf(19.0 + -bottom.y * 0.7, 20.0, 62.0)
	return {"kind": "pot", "at": at, "floor": bottom, "bait": bait, "ground": ground, "color": color,
		"born": Clock.now, "ready": Clock.now + duration + 4.0, "catch": "", "pull": 0.0, "old_pull": 0.0, "pull_at": 0.0}


static func haul_work(r: Dictionary) -> float:
	return clampf(3.0 - r.floor.y * 0.24, 3.4, 11.0)


static func pot_position(r: Dictionary, now: float) -> Vector3:
	var top := SeaFinds.float_at(r.at, -0.29)
	var distance := top.distance_to(r.floor)
	var dropping := clampf((now - float(r.born)) * 2.6 / maxf(distance, 0.5), 0.0, 1.0)
	var pull := lerpf(r.old_pull, r.pull, smoothstep(0.0, 0.45, now - float(r.pull_at)))
	return top.lerp(r.floor + Vector3.UP * 0.10, dropping * (1.0 - pull))


static func pot_catch(r: Dictionary, sample: float) -> String:
	if sample < 0.028:
		return "octopus"
	if sample < 0.055:
		return "sea_boot"
	if sample < 0.095:
		return "bottle"
	var choices: Array = {
		"sand": ["crab", "crab", "shrimp", "mussel"],
		"rock": ["mussel", "mussel", "crab", "shrimp"],
		"reef": ["shrimp", "shrimp", "mussel", "crab"],
		"weed": ["shrimp", "crab", "crab", "mussel"],
	}[r.ground].duplicate()
	choices.append("shrimp" if r.bait == "weed" else ("crab" if r.bait == "fish" else "mussel"))
	choices.append("mussel" if r.floor.y < -12.0 else "crab")
	return choices[clampi(int((sample - 0.095) / 0.905 * choices.size()), 0, choices.size() - 1)]


func valid_span(a: Vector3, b: Vector3) -> bool:
	var d := a.distance_squared_to(b)
	if d < 2.5 ** 2 or d > NET_LENGTH ** 2:
		return false
	for i in 9:
		var at := a.lerp(b, i / 8.0)
		if sea.world.terrain.height(at.x, at.z) > NET_LOW - 0.25 or not sea.world.base.is_wet(at + Vector3.UP * NET_LOW):
			return false
		var cell := Pieces.cell_of(at + Vector3.UP * NET_LOW)
		if sea.world.base.slots.has(Vector4i(cell.x, cell.y, cell.z, 1)):
			return false
	return sea.world.isles.open_view(a + Vector3.UP * (NET_HIGH - 0.8), b + Vector3.UP * (NET_HIGH - 0.8))


static func _tile(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / TILE), floori(at.z / TILE))


func index(id: int, r: Dictionary, add: bool) -> void:
	if r.kind != "net":
		return
	var a := _tile(r.at)
	var b := _tile(r.end)
	for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		for z in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			var key := Vector2i(x, z)
			if add:
				var ids: Array = _nets.get_or_add(key, [])
				if not ids.has(id):
					ids.append(id)
			elif _nets.has(key):
				_nets[key].erase(id)
				if _nets[key].is_empty():
					_nets.erase(key)


func has_nets() -> bool:
	return not _nets.is_empty()


func clear() -> void:
	_nets.clear()


func fish_crossed(f: Shoal.Fish, before: Vector3) -> bool:
	if _nets.is_empty() or f.mode not in [Shoal.Mode.SWIM, Shoal.Mode.FLEE] or before.y > 0.2 or before.y < NET_LOW - 0.5 or not FindData.is_small_fish(f.species, f.weight):
		return false
	var from := Vector2(before.x, before.z)
	var to := Vector2(f.pos.x, f.pos.z)
	var a := _tile(before)
	var b := _tile(f.pos)
	if _check_nets(_nets.get(a), f, before, from, to):
		return true
	return b != a and _check_nets(_nets.get(b), f, before, from, to)


func _check_nets(ids: Variant, f: Shoal.Fish, before: Vector3, from: Vector2, to: Vector2) -> bool:
	if ids == null:
		return false
	for id: int in ids:
		var r: Dictionary = sea.records[id]
		if r.fish.size() >= CAPACITY or Clock.now < float(r.get("catch_after", 0.0)):
			continue
		var a := Vector2(r.at.x, r.at.z)
		var b := Vector2(r.end.x, r.end.z)
		var span := a.distance_to(b)
		var along := (b - a) / span
		var across := Vector2(-along.y, along.x)
		var u0 := (from - a).dot(along) / span
		var u1 := (to - a).dot(along) / span
		var d0 := (from - a).dot(across) - net_offset(r, u0, before.y, Clock.now)
		var d1 := (to - a).dot(across) - net_offset(r, u1, f.pos.y, Clock.now)
		if d0 * d1 > 0.0 or is_equal_approx(d0, d1):
			continue
		var step := d0 / (d0 - d1)
		var u := lerpf(u0, u1, step)
		if u <= 0.0 or u >= 1.0:
			continue
		var y := lerpf(before.y, f.pos.y, step)
		var top := net_y(r, u, Clock.now)
		if y > top or y < top + NET_LOW - NET_HIGH:
			continue
		r.fish.append({"id": FishDB.LIST[f.species].id, "weight": f.weight, "u": u, "y": y - top})
		r.catch_after = Clock.now + 7.0
		sea.publish(id, r)
		return true
	return false


static func net_y(r: Dictionary, fraction: float, now: float) -> float:
	var a := Ocean.height(r.at.x, r.at.z)
	var b := Ocean.height(r.end.x, r.end.z)
	var center := sin(PI * fraction)
	var lift := float(r.get("lift", -100.0))
	var up := 0.64 * sin(PI * clampf((now - lift) / 3.2, 0.0, 1.0))
	return lerpf(a, b, fraction) + NET_HIGH - (0.16 - up) * center



static func net_offset(r: Dictionary, fraction: float, y: float, now: float) -> float:
	var u := clampf(fraction, 0.0, 1.0)
	var local_y := y - net_y(r, u, now) + NET_HIGH
	return sin(PI * u) * (0.11 + 0.07 * sin(now * 0.84 + u * 5.0)) * maxf(-local_y, 0.0)
