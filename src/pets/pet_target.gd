class_name PetTarget
## A key names a specific animal even if its home redraws or the flock grows.

enum { NONE, SEA, HOME, GLASS, LITTLE }


static func read(world: World, key: Vector3i) -> Dictionary:
	if key.x == LITTLE:
		return world.little.target(key)
	if key.x == SEA:
		var player: Player = world.players.get(key.y)
		if player != null and player.companion != null and key.z == 0:
			var animal := player.companion
			return {"animal": animal, "record": animal.care, "kind": animal.data.kind,
				"name": animal.data.name, "owner": key.y, "job": animal.trip}
		return {}
	var p: Base.Piece = world.base.pieces.get(key.y)
	if p == null or key.z < 0:
		return {}
	if key.x == HOME and p.kind in ["duck_house", "otter_den"]:
		var pets: Array = p.data.get("pets", [])
		for i in pets.size():
			var pet: Dictionary = pets[i]
			if pet.seed == key.z:
				return {"piece": p, "slot": i, "record": pet, "name": AnimalHome.label(p.kind, pet),
					"kind": "duck" if p.kind == "duck_house" else "otter", "job": p.data.get("pet_hunt", {})}
	elif key.x == GLASS and PetFish.is_display(p):
		var fish := PetFish.records(p)
		for i in fish.size():
			var record: Dictionary = fish[i]
			if record.get("id", p.data.get("pet_fish_serial", 0)) == key.z:
				var species := FishDB.get_species(int(record.species))
				return {"piece": p, "slot": i, "record": record,
					"name": record.get("name", species.name), "kind": "fish", "job": {}}
	return {}


static func owns(pet: Dictionary, peer: int, token: String) -> bool:
	if pet.has("animal"):
		return pet.owner == peer
	if pet.has("little"):
		return true                        # they're everybody's
	var p: Base.Piece = pet.piece
	var owner: String = pet.record.get("pet_owner", p.data.get("pet_owner", ""))
	return not token.is_empty() and (owner.is_empty() or _mark(token) == owner)


static func claim(pet: Dictionary, token: String) -> void:
	if not pet.has("animal") and not pet.has("little") and not token.is_empty():
		pet.record["pet_owner"] = _mark(token)


static func _mark(token: String) -> String:
	return token.sha256_text().left(24)


static func mark_home(p: Dictionary, peer: int) -> void:
	var token := Pets.owner_token(peer)
	if not token.is_empty():
		p["pet_owner"] = _mark(token)


static func eye(who: Player) -> Vector3:
	return who.eye() if who.local else who.net_position + Vector3.UP * Player.EYE


static func origin(pet: Dictionary, host := false) -> Vector3:
	if pet.has("little"):
		return pet.little.little.origin(pet)
	if pet.has("animal"):
		var animal: Companion = pet.animal
		var world := animal.player.world
		if animal.on_trip_route():
			return PetHunt.pose(world, animal.trip, Clock.now).origin
		return animal.net_at if host and not animal.player.local else animal.global_position
	var p: Base.Piece = pet.piece
	if pet.kind == "fish":
		var record: Dictionary = pet.record
		var touch: Dictionary = p.parts.get("pet_touches", {}).get(record.get("id", p.data.get("pet_fish_serial", 0)), {})
		var at := PetFish.pose(p, pet.slot, PetFish.size(p, record), Clock.now, touch).origin
		return p.pos + at.rotated(Vector3.UP, p.yaw)
	var job: Dictionary = pet.job
	if pet.kind == "otter" and not job.is_empty():
		return PetHunt.pose(p.node.get_parent().world, job, Clock.now).origin + Vector3.UP * 0.26
	return AnimalMotion.pose(p, pet.slot, Clock.now).origin + Vector3.UP * (0.39 if pet.kind == "duck" and not AnimalHome.young(pet.record) else 0.26)


static func available(pet: Dictionary) -> bool:
	return pet.job.is_empty() or PetHunt.ready(pet.job, Clock.now)


static func sea_contact(animal: Companion, eye_: Vector3, ray: Vector3, center: Vector3, host := false) -> Dictionary:
	var forward := animal.net_heading if host and not animal.player.local and not animal.on_trip_route() else animal.heading
	if absf(forward.y) > 0.985:
		forward = (forward + Vector3.FORWARD * 0.2).normalized()
	var roll := animal.net_bank if host and not animal.player.local and not animal.on_trip_route() else animal.visual_bank()
	var frame := Basis.looking_at(forward) * Basis(Vector3.BACK, roll)
	var wide := animal.fin_reach()
	var local_eye := frame.inverse() * (eye_ - center)
	var go := frame.inverse() * ray
	var best := INF
	var mount := false
	var tank: bool = animal.data.kind == "turtle"
	var sting: bool = animal.data.kind == "stingray"
	var chord := animal._look.chord if animal._look != null else 1.0
	var head := (wide * (0.43 if sting else 0.30) * chord) if not tank else 1.05
	var z := wide * (0.66 if sting else 0.39) * chord
	var bulk := Vector3(wide * 0.52, maxf(0.19, wide * 0.17), z) if not tank else Vector3(0.67, 0.38, 0.83)
	var back := -head * 0.05
	var surface := _ellipsoid(local_eye, go, Vector3(0, 0, back), bulk)
	if surface < best:
		best = surface
		var spot := local_eye + go * best
		mount = spot.y > -0.08 and absf(spot.x) <= (0.64 if tank else wide * 0.31) and spot.z > -head * 0.46
	var nose := _ellipsoid(local_eye, go, Vector3(0, 0.01, -head), Vector3(maxf(0.24, wide * 0.24), maxf(0.19, wide * 0.10), maxf(0.25, head * 0.49)))
	if nose < best:
		best = nose
		mount = false
	if not tank:
		var fin := _wings(animal, local_eye, go, wide, z)
		if fin < best:
			best = fin
			mount = false
	# The saddle stays under the rider even when the ray banks or rolls.
	var offset := eye_ - center
	var flat := Vector3(forward.x, 0.0, forward.z).normalized()
	var along := offset.dot(flat)
	var across := offset.dot(flat.cross(Vector3.UP))
	var looking_out := absf(ray.y) < 0.43 or ray.dot(forward) > 0.98
	if best > Hands.ARM and absf(across) < 0.78 and along > -0.78 and along < 0.41 \
			and offset.y > 0.38 and offset.y < 2.93 and looking_out:
		return {"distance": offset.y, "at": center + Vector3.UP * 0.16, "mount": true}
	if best > Hands.ARM:
		return {}
	return {"distance": best, "at": eye_ + ray * best, "mount": mount}


static func _wings(animal: Companion, eye_: Vector3, go: Vector3, wide: float, chord: float) -> float:
	var best := INF
	var look := animal._look
	for side: float in [-1.0, 1.0]:
		for out: float in [0.36, 0.59, 0.79, 0.93]:
			var at := Vector3(side * out * wide, 0.26 * out * out, chord * out * 0.16)
			var length := chord * (1.02 - out * 0.67)
			var high := maxf(0.145, wide * 0.09)
			if look != null:
				var front := look._point(out, 0.0, side, 1.0)
				var rear := look._point(out, 1.0, side, 1.0)
				at = (front + rear) * 0.5
				length = (rear.z - front.z) * look.span * 0.5
				var edge := maxf(0.0, out - 0.12)
				var flow := Clock.now * look.beat + float(look.seed % 71) - 1.9 * edge - at.z * (8.0 if look.sting else 1.8)
				at.y += sin(flow) * edge * edge * look.flap
				at *= look.span
			best = minf(best, _ellipsoid(eye_, go, at, Vector3(wide * 0.155, high, maxf(0.15, length))))
	return best


static func _ellipsoid(eye_: Vector3, ray: Vector3, at: Vector3, radii: Vector3) -> float:
	var start := (eye_ - at) / radii
	var d := ray / radii
	var a := d.length_squared()
	var b := start.dot(d)
	var c := start.length_squared() - 1.0
	var discriminant := b * b - a * c
	if discriminant < 0.0:
		return INF
	if c <= 0.0:
		return 0.0
	var t := (-b - sqrt(discriminant)) / a
	return t if t >= 0.0 else INF


static func clear(world: World, eye_: Vector3, at: Vector3, piece := 0) -> bool:
	var query := PhysicsRayQueryParameters3D.create(eye_, at, World.SOLID)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or piece > 0 and hit.collider.get_meta("piece", 0) == piece


static func reachable(world: World, who: Player, pet: Dictionary) -> bool:
	if not available(pet) or who.asleep or who.frozen:
		return false
	if pet.has("little"):
		return world.little.reachable(who, pet)
	var eye_ := eye(who)
	var at := origin(pet, true)
	if pet.has("animal"):
		var animal: Companion = pet.animal
		if at.distance_squared_to(eye_) <= Hands.ARM ** 2 and clear(world, eye_, at):
			return true
		var aimed := sea_contact(animal, eye_, who.look_basis() * Vector3.FORWARD, at, true)
		return not aimed.is_empty() and clear(world, eye_, aimed.at)
	var p: Base.Piece = pet.piece
	return eye_.distance_squared_to(at) < (Hands.ARM + (1.3 if pet.kind == "fish" else 0.45)) ** 2 and clear(world, eye_, at, p.id)
