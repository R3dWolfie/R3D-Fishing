class_name RacePieces

const RIBBONS := ["gold_ribbon", "silver_ribbon", "shell_ribbon"]
const SHELVES := [0.39, 0.76, 1.23]
const CUP_RECIPE := {"at": "workbench", "gives": "race_cup", "cost": {"copper": 1, "wood": 1}, "seconds": 8.0}
const FLOATS := ["start_bell", "race_buoy"]
const LIBRARY := {
	"start_bell": {"name": "Start bell", "tab": "Docks", "slot": "free", "size": Vector3(2.48, 2.25, 1.65), "cost": {"plank": 3, "copper": 2, "rope": 1}, "about": "Place first. Nearby buoys belong to this bell"},
	"race_buoy": {"name": "Race buoy", "tab": "Docks", "slot": "free", "size": Vector3(1.14, 1.35, 1.14), "cost": {"wood": 2, "rope": 1}, "about": "Put 3 to 16 on the water. R turns the flag toward the way to pass"},
	"trophy_shelf": {"name": "Trophy shelf", "tab": "Home", "slot": "free", "size": Vector3(1.70, 1.5, 0.65), "top": 1.23, "cost": {"plank": 3}, "about": "A place for ribbons and cups"},
	"gold_ribbon": {"name": "Gold ribbon", "slot": "free", "size": Vector3(0.34, 0.48, 0.20), "small": true, "cost": {"gold_ribbon": 1}},
	"silver_ribbon": {"name": "Silver ribbon", "slot": "free", "size": Vector3(0.34, 0.48, 0.20), "small": true, "cost": {"silver_ribbon": 1}},
	"shell_ribbon": {"name": "Shell ribbon", "slot": "free", "size": Vector3(0.34, 0.48, 0.20), "small": true, "cost": {"shell_ribbon": 1}},
	"race_cup": {"name": "Little cup", "slot": "free", "size": Vector3(0.35, 0.34, 0.23), "small": true, "cost": {"race_cup": 1}},
}
const ITEMS := {
	"gold_ribbon": {"name": "Gold ribbon", "place": "gold_ribbon"},
	"silver_ribbon": {"name": "Silver ribbon", "place": "silver_ribbon"},
	"shell_ribbon": {"name": "Shell ribbon", "place": "shell_ribbon"},
	"race_cup": {"name": "Little cup", "place": "race_cup"},
}


static func why_not(base: Base, kind: String, at: Vector3, yaw: float) -> String:
	if kind == "start_bell" and base.world.racing.bells.size() >= RaceMeet.MAX_BELLS:
		return "This world has enough start bells"
	if kind == "start_bell" and at.y > 0.4:
		var ground := base.world.terrain.height(at.x, at.z)
		if at.y >= 3.0 or ground > 0.4 and Reef.pier_distance(Vector2(at.x, at.z)) > 5.5:
			return "Set the bell down near the water"
		return base._why_not_free(kind, at, yaw)
	if absf(at.y) > 0.05 or Vector2(at.x, at.z).length() >= SeaMap.EDGE - 4.0:
		return "Set it on open water"
	if base.world.terrain.height(at.x, at.z) > -1.45 or base.world.reef.blocks_build(at - Vector3.UP, Vector3(1.8, 3.0, 1.8), yaw):
		return "Needs deeper water"
	if Reef.pier_distance(Vector2(at.x, at.z)) < 2.5:
		return "Leave room beside the pier"
	if base.world.racing.mark_near(at, 2.7):
		return "Leave room between the markers"
	var cell := Pieces.cell_of(at)
	for y in [-1, 0, 1]:
		var c := Vector3i(cell.x, y, cell.z)
		if base.slots.has(Base.key(c, 0)) or base.slots.has(Base.key(c, 1)):
			return "A piece is in the way"
	if kind == "race_buoy":
		var bell := base.world.racing.nearest_bell(at)
		if bell == 0:
			return "Start with a bell"
		if base.world.racing.count_buoys(bell) >= RaceCourses.MAX_BUOYS:
			return "That bell has all 16 buoys"
	return ""


static func aim(builder: Builder, eye: Vector3, look: Vector3, hit: Dictionary) -> void:
	var at := eye + look * 4.5
	if absf(look.y) > 0.015:
		var across := -eye.y / look.y
		if across > 0.0 and across < Builder.REACH:
			at = eye + look * across
	at.y = 0.0
	if builder.kind == "start_bell" and not hit.is_empty() and hit.position.y > 0.4 and hit.normal.y > 0.64:
		at = hit.position
		at.y = builder.player.world.base._surface_under(at)
	builder._pos = Vector3(snappedf(at.x, 0.25), at.y, snappedf(at.z, 0.25))
	var facing := builder.player.yaw + (PI * 0.5 if builder.kind == "race_buoy" else 0.0)
	builder._yaw = snappedf(facing, PI / 4.0) + builder._turns * PI / 4.0
	builder.why = builder.player.world.base.why_not(builder.kind, Vector3i.ZERO, 0, builder._pos, builder._yaw)


static func dress_float(p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	body.collision_layer = 0
	if Net.dedicated:
		return
	_pick(root, p.id, p.kind)
	if p.kind == "start_bell":
		p.parts["race_times"] = RaceLooks.bell(root, p.pos.y <= 0.4)
	else:
		p.parts["race_number"] = RaceLooks.buoy(root, false)


static func _pick(root: Node3D, id: int, kind: String) -> void:
	var area := Area3D.new()
	area.monitoring = false
	area.monitorable = false
	area.collision_mask = 0
	area.collision_layer = Trees.PICK_LAYER
	area.set_meta("piece", id)
	var body := CollisionShape3D.new()
	var volume := CapsuleShape3D.new()
	volume.radius = 0.52 if kind == "race_buoy" else 0.79
	volume.height = 1.55 if kind == "race_buoy" else 2.42
	body.shape = volume
	body.position.y = volume.height * 0.5
	area.add_child(body)
	root.add_child(area)


static func holds(p: Base.Piece, at: Vector3) -> bool:
	var local := (at - p.pos).rotated(Vector3.UP, -p.yaw)
	if absf(local.x) > 0.73 or absf(local.z) > 0.26:
		return false
	for level: float in SHELVES:
		if absf(local.y - level) <= 0.16:
			return true
	return false


static func shelf_level(p: Base.Piece, height: float) -> float:
	var nearest := p.pos.y + float(SHELVES[0])
	for level: float in SHELVES:
		var top := p.pos.y + level
		if absf(top - height) < absf(nearest - height):
			nearest = top
	return nearest


static func wall_at(base: Base, at: Vector3, yaw: float) -> int:
	var normal := Vector3.BACK.rotated(Vector3.UP, yaw)
	var middle := at + Vector3.UP * 0.26
	var ray := PhysicsRayQueryParameters3D.create(middle + normal * 0.18, middle - normal * 0.24, World.SOLID)
	var hit := base.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.dot(normal) < 0.82:
		return 0
	var id: int = hit.collider.get_meta("piece", 0)
	var wall: Base.Piece = base.pieces.get(id)
	return id if wall != null and Pieces.role(wall.kind) == "wall" else 0


static func why_ribbon(base: Base, kind: String, at: Vector3, yaw: float) -> String:
	if wall_at(base, at, yaw) == 0:
		return base._why_not_free(kind, at, yaw)
	for p: Base.Piece in base.pieces.values():
		if Pieces.LIST[p.kind].slot == "free" and p.pos.distance_squared_to(at) < 0.32 ** 2:
			return "Leave room around the ribbon"
	return ""


static func fit_shelf(base: Base, body: StaticBody3D) -> void:
	base._block(body, Vector3(0, 0.72, -0.19), Vector3(1.48, 1.39, 0.13))
	for y: float in SHELVES:
		base._block(body, Vector3(0, y - 0.047, 0), Vector3(1.50, 0.094, 0.56))


static func ribbon_label(root: Node3D, words: String) -> void:
	var label := RaceLooks.text(root, Vector3(0, 0.048, 0.153), 0.00125, RaceLooks.INK, 25)
	label.text = words.replace(" / ", "\n")
	label.width = 228.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART



static func inscription(kind: String) -> String:
	var ribbons: Array = Save.contest_ribbons.get(kind, [])
	return str(ribbons[0]) if not ribbons.is_empty() else ""


static func build_on_host(meet: RaceMeet, peer: int, kind: String, at: Vector3, yaw: float, paid: Dictionary, from: Dictionary, label: String) -> String:
	if not LIBRARY.has(kind) or not at.is_finite() or not is_finite(yaw):
		return "Choose a piece"
	var world := meet.world
	var base := world.base
	var cost := Base.price(kind, 0)
	if not Power.paid_for(cost, paid, from) or kind in RIBBONS and not from.is_empty():
		return "Check the materials"
	if not meet.piece_near(peer, at):
		return "Stand close to where you want to build"
	if base.power.limited(peer, "race build"):
		return "Give it a moment"
	var turn := fposmod(yaw, TAU)
	var why := base.why_not(kind, Vector3i.ZERO, 0, at, turn)
	if not why.is_empty():
		return why
	var word: Variant = Net.ask_mods("on_build", [peer, kind, at])
	if word is String and not word.is_empty():
		return word
	if not base._pull(from, RaceMeet.position_of(world.players[peer])):
		return "Someone else just used those materials"
	var data := {"build_cost": cost}
	if kind == "race_buoy":
		data.race_bell = meet.nearest_bell(at)
	if kind in RIBBONS:
		data.inscription = _valid_inscription(label)
		var support := wall_at(base, at, turn)
		if support > 0:
			data.race_wall = support
	base._add.rpc(base._next_id, kind, Vector3i.ZERO, 0, at, turn, data, true)
	return ""


static func _valid_inscription(label: String) -> String:
	var lines := label.split("\n", false, 1)
	if lines.size() != 2 or not lines[0].begins_with("Day "):
		return ""
	var numeral := lines[0].trim_prefix("Day ")
	if not numeral.is_valid_int() or numeral.length() > 9 or numeral.to_int() <= 0:
		return ""
	var day := numeral.to_int()
	var name := FishingContest.title(FishingContest.event_for(day))
	return "Day %d\n%s" % [day, name] if name == lines[1] else ""
