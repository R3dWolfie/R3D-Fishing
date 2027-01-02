class_name Builder
extends Node
## Build mode. Looks at every free slot around you and offers the one closest to
## where you're looking, so pieces always land on the grid.

const REACH := 8.5
const NUDGES: Array[Vector2] = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2), Vector2(2, 1), Vector2(-2, 1), Vector2(1, 2), Vector2(1, -2), Vector2(2, -1), Vector2(-2, -1), Vector2(-1, 2), Vector2(-1, -2), Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2), Vector2(-2, -2), Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]

var player: Player
var kind := ""                   # what we're placing, "" for nothing
var chosen := ""                 # what the hammer itself is set to
var why := ""                    # why it can't go here
var target := 0                  # piece we're pointing at, for taking down
var _turns := 0
var _wire_from := 0
var _cell := Vector3i.ZERO
var _dir := 0
var _pos := Vector3.ZERO
var _yaw := 0.0
var _look_left := 0.0
var _ghost := Node3D.new()
var _ghost_mesh := MeshInstance3D.new()
var _ghost_kind := ""
var _door := -1                  # the side a new room under water brings its door on
var _mat := ShaderMaterial.new()
var _front := ShaderMaterial.new()
var _cable_look := CablePreview.new()


func _ready() -> void:
	_front.shader = preload("res://shaders/ghost_depth.gdshader")
	_mat.shader = preload("res://shaders/ghost.gdshader")
	_mat.render_priority = 1
	_front.next_pass = _mat
	_ghost.top_level = true
	_ghost.visible = false
	_ghost_mesh.material_override = _front
	_ghost_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(_ghost_mesh)
	add_child(_ghost)
	add_child(_cable_look)


## Picked in the window: the hammer keeps it.
func choose(piece: String) -> void:
	chosen = piece
	take(piece)
	# Out of a place for another piece and back to the hammer itself.
	if player.held != "hammer" or Hotbar.now() != "hammer":
		player.hold("hammer")


func take(piece: String) -> void:
	piece = DeckHands.as_last(piece)
	if piece == kind and _wire_from == 0:
		return
	kind = piece
	_wire_from = 0
	why = ""
	_turns = 0
	_look_left = 0.0


func _process(_delta: float) -> void:
	if not player.building() or player.frozen or player.asleep or kind.is_empty() or player.world.shipyard.aboard(player.id) != null and not kind in RacePieces.FLOATS:
		_ghost.visible = false
	if kind != "power_cable" or not player.building() or player.frozen or player.asleep:
		_cable_look.stop()


## Called every physics tick while the hammer is out.
func run(aimed: Base.Piece) -> void:
	var base := player.world.base
	target = aimed.id if aimed != null else 0
	if Controls.tapped("pick_piece"):
		_wire_from = 0
		player.hands.wants_panel.emit("build", 0)
		return
	if kind == "power_cable":
		_cable(aimed)
		return
	if kind.is_empty() and player.held == "hammer" and player.world.blueprint.hands(self, aimed):
		return
	if Controls.tapped("take_down"):
		if target == 0:
			player.hands._say("Look at the piece you want gone")
		else:
			var no := base.take_down(target)
			if no:
				player.hands._say(no)
			else:
				player.swing()
				if aimed.kind in Pieces.OLD:             # the menu doesn't have it, so this is how it moves
					choose(aimed.kind)
					player.hands._say("You can put it down somewhere else now")
		return
	if kind.is_empty():
		return
	if Controls.tapped("turn"):
		_turns += 1
		DeckHands.next_look(self)
		_look_left = 0.0
	_look_left -= get_physics_process_delta_time()
	if _look_left <= 0.0:
		_look_left = 0.06
		if Pieces.LIST[kind].slot == "free":
			_aim_free()
		else:
			_aim_slot()
	if DeckHands.rug(self):
		return
	_draw()
	if why.is_empty() and Pieces.role(kind) == "floor" and _cell.y >= 0:
		var deep := base.sinks(_cell)
		if deep > 0.4:
			player.hands.prompt = "Goes %.1f m deep into the ground here" % deep
	if why.is_empty() and Power.KINDS.has(kind):
		player.hands.power_hint = SeaWords.promise(base, kind, _pos)      # is this a good spot?
		if player.hands.power_hint:
			_mat.set_shader_parameter("tone", SeaWords.glance())
	if why.is_empty() and kind == SeaCrops.BED:
		player.hands.prompt = SeaPlaces.words(SeaPlaces.sunny_at(player.world.base, _pos + Garden.WET_OFFSET))
	if ReefHome.PIECES.has(kind) or kind in ReefHome.GLASS:
		player.hands.prompt = ReefHome.site_words(kind, _cell.y, why)       # how deep, what that takes, or why not
	if NightCards.is_card(kind):
		NightCards.tell(player.hands, kind)
	if DeckHands.laying(self) or Controls.tapped("reel"):
		player.swing()
		if why.is_empty():
			why = base.build(kind, _cell, _dir, _pos, _yaw)
			if why.is_empty() and player.held == "item":
				PieceItems.used_up(player, kind)
			if why.is_empty() and kind in Pieces.ONCE and Hotbar.now() == "hammer":
				choose("")
				return
		if why:
			player.hands._say(why)
			Sfx.play("tick", -4.0, 0.6)
		_look_left = 0.0


func _cable(aimed: Base.Piece) -> void:
	_ghost.visible = false
	var base := player.world.base
	if Controls.tapped("take_down"):
		_wire_from = 0
	if _wire_from > 0 and not base.pieces.has(_wire_from):
		_wire_from = 0
	var hands := player.hands
	hands.prompt = "LMB  Pick one of the glowing ends" if _wire_from == 0 else "LMB  Pick the other end"
	var eye := player.eye()
	var aim: Vector3 = hands._piece_hit.get("position", eye + player.look_basis() * Vector3.FORWARD * 6.0)
	var said := _cable_look.run(base, _wire_from, aimed, aim, eye, get_physics_process_delta_time())
	if said:
		hands.prompt = said
	if not Controls.tapped("reel"):
		return
	if not Power.is_port(aimed):
		hands._say(PowerWords.not_an_end(aimed))
	elif _wire_from == 0:
		_wire_from = aimed.id
		Sfx.play("click", -6.0)
	else:
		var no: String = PieceItems.pay_with(kind, base.power.connect_ends.bind(_wire_from, aimed.id))
		if no:
			hands._say(no)
		else:
			_wire_from = 0
			player.swing()
			Sfx.play("build", -7.0)
			if player.held == "item":
				PieceItems.used_up(player, kind)


func _facing() -> int:
	## The grid direction we're looking in.
	var f := Basis(Vector3.UP, player.yaw) * Vector3.FORWARD
	if absf(f.x) > absf(f.z):
		return 0 if f.x > 0.0 else 2
	return 1 if f.z > 0.0 else 3


func _aim_slot() -> void:
	var base := player.world.base
	var slot: String = Pieces.LIST[kind].slot
	var eye := player.eye()
	var look := player.look_basis() * Vector3.FORWARD
	var here := Pieces.cell_of(eye)
	var options: Array = []
	var facing := _facing() + (2 if ShipDock.on_surface(kind) or ReefHome.is_room(kind) else 0)
	for dl in range(-2, 3):
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				var c := here + Vector3i(dx, dl, dz)
				var mid := Pieces.center(c)
				for d: int in ([0, 1] if slot == "edge" else [_dock_side(c, posmod(facing + _turns, 4))]):
					var k := Base.slot_key(kind, c, d)
					if base.slots.has(k):
						continue
					var at := mid
					if slot == "edge":
						at = Base._edge_mid(k) + Vector3(0, 1.0, 0)
					elif slot == "volume":
						at.y += 1.0
					var to := at - eye
					var far := to.length()
					if far > REACH:
						continue
					var angle := look.angle_to(to) if far > 0.2 else 0.0
					if angle < 0.7:
						options.append([angle + far * 0.03, c, d])
	ReefRooms.prefer(base, kind, options)
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	why = "Nowhere to put it"
	for i in mini(options.size(), 26):
		var no := base.why_not(kind, options[i][1], options[i][2])
		if i == 0:
			why = no
			_cell = options[0][1]
			_dir = options[0][2]
		if no.is_empty():
			why = ""
			_cell = options[i][1]
			_dir = options[i][2]
			break
	if ReefHome.is_room(kind):
		_door = ReefRooms.door_side(base, kind, _cell, _dir) if why.is_empty() else -1


## A dock on the water turns its back to a walkway by itself. R picks another one.
func _dock_side(c: Vector3i, dir: int) -> int:
	if ShipDock.on_surface(kind):
		for i in 4:
			var d := posmod(dir + i, 4)
			if Pieces.role(player.world.base.kind_in(Base.key(c + Pieces.DIRS[d], 0))) == "floor":
				return d
	return dir


func _aim_free() -> void:
	var eye := player.eye()
	var look := player.look_basis() * Vector3.FORWARD
	var space := player.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + look * 6.0, player.collision_mask))
	if SeaPower.PIECES.has(kind) and SeaPower.aim(self, eye, look, hit):
		return
	if RoomFurniture.mounted(kind):
		var base := player.world.base
		var site := RoomFurniture.aim(base, kind, hit, eye)
		if site.is_empty():
			_pos = eye + look * 3.0
			_yaw = snappedf(player.yaw + PI, PI / 2)
			why = "Aim underneath a ceiling" if kind == "paper_lamp" else "Aim at a wall or window"
		else:
			_pos = site[0]
			_yaw = site[1]
			why = base.why_not(kind, Vector3i.ZERO, 0, _pos, _yaw)
		return
	if kind == GrandData.CHANDELIER:
		GrandLooks.aim(self, eye, look, hit)
		return
	if NightCards.hangs(kind) and NightCards.aim(self, eye, look, hit):
		return
	if kind.begins_with(NeighbourPeople.PORTRAIT) and not hit.is_empty() and NeighbourLooks.hang_picture(self, hit):
		why = player.world.base.why_not(kind, Vector3i.ZERO, 0, _pos, _yaw)
		return
	var at: Vector3 = hit.position if not hit.is_empty() else eye + look * 4.0
	if kind == "wax_lily":
		var distance := -eye.y / look.y if look.y < -0.001 else -1.0
		if distance > 0.0 and distance < 7.35:
			_pos = eye + look * distance
		else:
			_pos = Vector3(at.x, 0, at.z)
		_yaw = _turns * PI / 4.0
		why = player.world.base.why_not(kind, Vector3i.ZERO, 0, _pos, _yaw)
		return
	if kind in RacePieces.FLOATS or kind == LittleCare.RAFT:
		RacePieces.aim(self, eye, look, hit)
		return
	if kind in RacePieces.RIBBONS and not hit.is_empty() and absf(hit.normal.y) < 0.18 and hit.collider.has_meta("piece"):
		var wall: Base.Piece = player.world.base.pieces.get(hit.collider.get_meta("piece"))
		if wall != null and Pieces.role(wall.kind) == "wall":
			_pos = at + hit.normal * 0.09 - Vector3.UP * 0.25
			_yaw = atan2(hit.normal.x, hit.normal.z)
			why = player.world.base.why_not(kind, Vector3i.ZERO, 0, _pos, _yaw)
			return
	if Trees.SECONDS.has(kind):
		_aim_tree(hit, at)
		return
	if hit.is_empty() or hit.normal.y < 0.6:
		# Looking past the floor or at a wall: drop straight down from there.
		if not hit.is_empty():
			at += hit.normal * 0.6
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at - Vector3(0, 5, 0), player.collision_mask))
		if not down.is_empty():
			at = down.position
	_pos = Vector3(snappedf(at.x, 0.25), at.y, snappedf(at.z, 0.25))
	_pos.y = player.world.base._surface_under(Vector3(_pos.x, at.y, _pos.z))
	if Pieces.LIST[kind].get("small", false):
		_pos.x = snappedf(at.x, 0.1)
		_pos.z = snappedf(at.z, 0.1)
		var table := player.world.base.table_at(Vector3(_pos.x, at.y, _pos.z))
		if table != null:
			_pos.y = RacePieces.shelf_level(table, at.y) if table.kind == "trophy_shelf" else Base.top_of(table)
		if table != null and table.kind == ElectricData.BAR and CoffeeBar.lay(self, table):
			return
	if kind in TidyData.TOYS and TidyHands.stand_by(self, at):
		return
	if kind == CafeLoft.KIND:
		CafeLoft.aim(self)
		why = player.world.base.why_not(kind, Vector3i.ZERO, 0, _pos, _yaw)
		return
	if kind in LivelyData.RAILS:
		var tile := RailTrack.lay(player.world.base, kind, _pos, player.yaw, _turns)
		_pos = tile[0]
		_yaw = tile[1]
		why = player.world.base.why_not(kind, Vector3i.ZERO, 0, _pos, _yaw)
		return
	if kind == FieldData.ROW:
		var strip := FieldRow.lay(player.world.base, _pos, player.yaw, _turns)
		_pos = strip[0]
		_yaw = strip[1]
		why = player.world.base.why_not(kind, Vector3i.ZERO, 0, _pos, _yaw)
		return
	if WallSnap.place(self, kind, at) or DeckHands.at_edge(self, kind, at):
		return
	var facing := player.yaw if kind in RacePieces.RIBBONS or GiftThings.fronts(kind) or kind in [GrandData.PIANO, PrintLooks.KIND, PrintData.PRINTER] else player.yaw + PI
	_yaw = snappedf(facing, PI / 4) + _turns * PI / 4
	why = player.world.trade.not_yet(FarmStand.my_key(), kind)
	if not why.is_empty():
		return
	var base := player.world.base
	why = base.why_not(kind, Vector3i.ZERO, 0, _pos, _yaw)
	if why.is_empty() or DeckSets.LIST.has(kind):
		return
	# Nudge it clear of walls and neighbours before giving up.
	for step: Vector2 in NUDGES:
		var p := _pos + Vector3(step.x, 0, step.y) * 0.25
		p.y = base._surface_under(p)
		if absf(p.y - _pos.y) < 0.3 and base.why_not(kind, Vector3i.ZERO, 0, p, _yaw).is_empty():
			_pos = p
			why = ""
			return


func _aim_tree(hit: Dictionary, at: Vector3) -> void:
	var world := player.world
	_pos = at
	_yaw = snappedf(player.yaw + PI, PI / 4) + _turns * PI / 4
	why = "Trees need soil"
	if hit.is_empty():
		return
	if hit.collider == world.terrain:
		_pos.y = world.terrain.height(at.x, at.z)
		why = world.base.why_not(kind, Vector3i.ZERO, 0, _pos, _yaw)
	elif hit.collider.has_meta("tree"):
		why = "Too close to another tree"


## Where the model of a piece stands.
static func stand(kind: String, cell: Vector3i, dir: int, pos: Vector3, yaw: float) -> Transform3D:
	match Pieces.LIST[kind].slot:
		"free":
			return Transform3D(Basis(Vector3.UP, yaw), pos)
		"edge":
			var k := Base.slot_key(kind, cell, dir)
			return Transform3D(Basis(Vector3.UP, PI / 2 if k.w == 2 else 0.0), Base._edge_mid(k))
	var turned := Pieces.role(kind) in ["stairs", "hatch"] or ShipDock.is_dock(kind)
	return Transform3D(Pieces.dir_basis(dir) if turned else Basis.IDENTITY, Pieces.center(cell))


func _draw() -> void:
	var look := "%s%d" % [kind, _door] if ReefHome.is_room(kind) else kind
	if kind == OwnSeat.KIND:
		OwnSeat.held = player.held_item
		look = player.held_item
	elif kind == PrintLooks.KIND:
		PrintLooks.held = player.held_item
		look = player.held_item
	if _ghost_kind != look:
		_ghost_kind = look
		_ghost_mesh.mesh = ReefFittings.ghost(kind, _door) if ReefHome.is_room(kind) else Pieces.sample(kind)
	_ghost.visible = true
	_mat.set_shader_parameter("tone", Color(0.45, 1.0, 0.85) if why.is_empty() else Color(1.0, 0.4, 0.35))
	_ghost_mesh.basis = Basis.IDENTITY
	if kind == "deck_rug":
		_ghost_kind = ""               # it stretches while you drag it
	match Pieces.LIST[kind].slot:
		"free":
			_ghost.global_transform = Transform3D(Basis(Vector3.UP, _yaw), _pos)
		"edge":
			var k := Base.slot_key(kind, _cell, _dir)
			_ghost.global_transform = Transform3D(Basis(Vector3.UP, PI / 2 if k.w == 2 else 0.0), Base._edge_mid(k))
		_:
			_ghost.global_transform = Transform3D(Basis.IDENTITY, Pieces.center(_cell))
			if Pieces.role(kind) in ["stairs", "hatch"] or ShipDock.is_dock(kind):
				_ghost_mesh.basis = Pieces.dir_basis(_dir)
	DeckHands.ghost(self)
