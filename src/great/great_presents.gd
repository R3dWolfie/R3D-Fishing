class_name GreatPresents
extends Node3D
## Some mornings after that night something odd lies on the pier, the way a cat brings things. It's dripping,
## there's seaweed on it, and the planks are wet from the end of the pier up to it. The host decides what and
## when, and it stays until somebody takes it. Four of the things can be put up at home (GreatThings).

enum Kind { SPRAT, SHELL, BOAT, FISH, TREE, BUOY, BONES }

const REACH := 3.6
const DRY := 0.30                    # by this part of the day the planks are dry
const SHY := 38.0                    # nobody sees her bring it: as long as somebody is this near she waits
const PIECES := 8                    # so many times one can cut something off the big fish
const FISH_LONG := 9.6
const FISH := "butterbelly"
const WOOD := 14
const NAMES := {Kind.SPRAT: "a very small fish", Kind.SHELL: "a giant shell", Kind.BOAT: "half a boat", Kind.FISH: "a fish as big as a house", Kind.TREE: "a whole tree", Kind.BUOY: "an old buoy", Kind.BONES: "big bones"}
const ITEMS := {Kind.SHELL: GreatThings.SHELL, Kind.BUOY: GreatThings.BUOY, Kind.BOAT: GreatThings.BOAT, Kind.BONES: GreatThings.BONES}
## Where on the pier: x, z, which way it lies. Beside the middle, so one can still get past.
const PLACES := [Vector3(0.45, -57.6, 0.25), Vector3(-0.45, -52.5, -0.3), Vector3(0.45, -46.0, 0.2), Vector3(-0.45, -39.5, 0.1)]
## The big ones lie in the shallows beside it.
const SHALLOWS := [Vector3(8.0, -36.0, 0.8), Vector3(-9.5, -36.0, -0.8), Vector3(14.5, -31.5, 1.2), Vector3(-16.0, -31.0, -1.1)]

var great: Great
var here: Array = []                 # what lies there: [kind, x, y, z, yaw, day, how much is left]
var many := 0                        # how many she has brought
var next_day := -1
var _look_left := 3.0
var _node: Node3D
var _wet: Node3D
var _drips: AudioStreamPlayer3D
var _wet_mat: ShaderMaterial
var _ask_left := {}
var _water: CPUParticles3D
var _dusk_left := 0.0


func _ready() -> void:
	name = "Presents"


func reset() -> void:
	many = 0
	next_day = -1
	_clear()


func save_state() -> Dictionary:
	return {"many": many, "next": next_day, "here": here}


func load_state(data: Variant) -> void:
	var state: Dictionary = data if data is Dictionary else {}
	many = GreatOutside._whole(state.get("many"), 0, 1000000, 0)
	next_day = GreatOutside._whole(state.get("next"), -1, Clock.day() + 12, -1)
	var row: Variant = state.get("here")
	_clear()
	if row is Array and row.size() == 7:
		row = [GreatOutside._whole(row[0], -1, 99, -1), row[1], row[2], row[3], row[4], GreatOutside._whole(row[5], 0, Clock.day() + 1, 0), GreatOutside._whole(row[6], 0, PIECES, 0)]
	if row_ok(row):
		_put_down(row)


static func row_ok(row: Variant) -> bool:
	if row is not Array or row.size() != 7 or row[0] is not int or row[0] < 0 or row[0] > Kind.BONES or row[5] is not int or row[6] is not int:
		return false
	for i in range(1, 5):
		if not (row[i] is float or row[i] is int) or not is_finite(row[i]) or absf(row[i]) > 200.0:
			return false
	return true


func send_to(peer: int) -> void:
	_lies.rpc_id(peer, here)


# ------------------------------------------------------------------ the host: what, when and where

func _process(delta: float) -> void:
	if not Net.active or great.world == null:
		return
	if multiplayer.is_server():
		_look_left -= delta
		if _look_left <= 0.0:
			_look_left = 2.0
			_think()
	if Net.dedicated:
		return
	if _node != null:
		_drip()
	_dusk_left -= delta
	if _dusk_left <= 0.0:
		_dusk_left = 1.0
		GreatThings.dusk()


func _think() -> void:
	if not great.done or great.showing():
		return
	var day := Clock.day()
	if next_day < 0:
		next_day = day + 2                    # not the very next morning
		return
	if not here.is_empty():
		# The big fish doesn't keep. What's left the next day is worth having too.
		if here[0] == Kind.FISH and (day > int(here[5]) + 1 or int(here[6]) <= 0) and _nobody_near(_at(here)):
			bring(Kind.BONES, _at(here), here[4], here[5])
		return
	if great.outside.brought >= 0 and day > great.outside.brought:
		next_day = mini(next_day, day)        # the buoy she had on her nose
	if day < next_day or Clock.part() > 0.22:
		return
	var kind := next_kind()
	var spot := place_for(kind)
	if spot.is_finite() and _nobody_near(spot):
		bring(kind, Vector3(spot.x, INF, spot.y), spot.z, day)


## First of all a very small one, laid exactly in the middle. Then each of the others once before any comes again.
func next_kind() -> int:
	if great.outside.brought >= 0 and Clock.day() > great.outside.brought:
		return Kind.BUOY
	if many == 0:
		return Kind.SPRAT
	var bag := [Kind.SHELL, Kind.FISH, Kind.BOAT, Kind.TREE, Kind.BUOY, Kind.SPRAT]
	return bag[(many - 1) % bag.size()]


## x, z and which way it lies, or infinite when everything is built over.
func place_for(kind: int) -> Vector3:
	var list: Array = SHALLOWS if kind in [Kind.FISH, Kind.TREE] else PLACES
	if kind == Kind.SPRAT:
		list = [Vector3(0.0, -58.4, 0.0), Vector3(0.0, -54.0, 0.0), Vector3(0.0, -48.0, 0.0)]
	var room := 5.2 if list == SHALLOWS else 1.9
	for spot: Vector3 in list:
		if _free(Vector2(spot.x, spot.y), room):
			return spot
	return Vector3.INF


func _free(at: Vector2, room: float) -> bool:
	for p: Base.Piece in great.world.base.pieces.values():
		if Vector2(p.pos.x, p.pos.z).distance_to(at) < room + 1.3 and p.pos.y < 6.0:
			return false
	for ship: Ship in great.world.shipyard.ships.values():
		if Vector2(ship.global_position.x, ship.global_position.z).distance_to(at) < room + 2.5:
			return false
	return true


func _nobody_near(spot: Vector3) -> bool:
	for p: Player in great.world.players.values():
		if not p.asleep and Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(spot.x, spot.z if absf(spot.z) > 4.0 else spot.y)) < SHY:
			return false
	return true


static func _at(row: Array) -> Vector3:
	return Vector3(row[1], row[2], row[3])


## Host: there it lies.
func bring(kind: int, at: Vector3, yaw: float, day: int) -> void:
	var y := at.y
	if not is_finite(y):
		y = Scenery.DECK if kind not in [Kind.FISH, Kind.TREE] else maxf(great.world.terrain.height(at.x, at.z), -0.45)
	if kind == Kind.BUOY:
		great.outside.brought = -99
	if kind != Kind.BONES:
		many += 1
	next_day = Clock.day() + 2 + posmod(hash("next %d" % many), 3)
	_lies.rpc([kind, at.x, y, at.z, yaw, day, PIECES if kind == Kind.FISH else 1])
	_thud.rpc(Vector3(at.x, y, at.z))
	great.world.save_world()


# ------------------------------------------------------------------ everybody

@rpc("authority", "reliable", "call_local")
func _lies(row: Array) -> void:
	if row.is_empty():
		_clear()
	elif row_ok(row):
		if not here.is_empty() and here[0] == row[0] and here[5] == row[5] and _at(here) == _at(row):
			here = row                        # only a piece less of it
			return
		_clear()
		_put_down(row)


## Whoever is still in the house hears that something bumped against the pier.
@rpc("authority", "reliable", "call_local")
func _thud(at: Vector3) -> void:
	if Net.dedicated or great.world.me == null or great.world.me.global_position.distance_to(at) > 170.0:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://assets/sounds/great_water.wav")
	p.bus = "Effects"
	p.pitch_scale = 1.25
	p.volume_db = -10.0
	p.unit_size = 22.0
	p.max_distance = 180.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = at
	p.play()
	great.write_down("a splash by the pier")


func _clear() -> void:
	here = []
	for node: Node in [_node, _wet, _drips]:
		if node != null:
			node.queue_free()
	_node = null
	_wet = null
	_drips = null
	_water = null


func _put_down(row: Array) -> void:
	here = row
	var kind: int = row[0]
	_node = Node3D.new()
	_node.name = "Lies"
	add_child(_node)
	_node.transform = Transform3D(Basis(Vector3.UP, row[4]), _at(row))
	_solid(kind)
	if Net.dedicated:
		return
	var weed := Vector3.ZERO                  # wide, high, long
	match kind:
		Kind.SPRAT:
			_fish(0, 0.34, Vector3(0, 0.05, 0))
		Kind.FISH:
			_fish(FishDB.ids().find(FISH), FISH_LONG, Vector3(0, 1.35, 0))
			weed = Vector3(3.2, 3.3, 7.0)
		Kind.SHELL:
			# Open towards whoever comes out onto the pier.
			var shell := GreatThings.model(GreatThings.SHELL)
			shell.rotation.y = PI
			_node.add_child(shell)
			weed = Vector3(2.4, 0.55, 1.6)
		Kind.BUOY:
			# It has fallen over, and lies on its lamp's cage and the fat part.
			var buoy := GreatThings.model(GreatThings.BUOY)
			buoy.transform = Transform3D(Basis(Vector3.RIGHT, 1.90), Vector3(0, 1.46, -1.6))
			_node.add_child(buoy)
			weed = Vector3(1.7, 1.9, 2.0)
		Kind.BOAT:
			# On its keel, the bow towards home.
			var boat := GreatThings.model(GreatThings.BOAT)
			boat.transform = Transform3D(Basis(Vector3.BACK, 0.10) * Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.44, -1.4))
			_node.add_child(boat)
			weed = Vector3(1.7, 0.75, 2.2)
		Kind.TREE:
			_node.add_child(GreatThings.tree())
			weed = Vector3(1.0, 0.85, 5.0)
		Kind.BONES:
			var bones := GreatThings.model(GreatThings.BONES)
			bones.transform = Transform3D(Basis(Vector3.BACK, 0.30), Vector3(0, -0.35, 0))
			_node.add_child(bones)
	if weed != Vector3.ZERO:
		_node.add_child(GreatThings.weed(weed.x, weed.y, weed.z, int(row[5]) * 7 + kind, 2 if kind == Kind.SHELL else 4 if kind == Kind.BOAT else 9))
	if kind != Kind.BONES:
		_wet_trail(row)


func _fish(species: int, long: float, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = FishMesh.get_mesh(species)
	mi.material_override = FishLook.skin(0.6)
	mi.set_instance_shader_parameter("swim_amount", 0.0)
	var box := mi.mesh.get_aabb()
	var size := long / maxf(box.size.z, 0.01)
	# The small one on its side, as fish lie; the big one on its belly, leaning over.
	mi.transform = Transform3D(Basis(Vector3.BACK, 1.42 if long < 1.0 else 0.30).scaled(Vector3.ONE * size), at) * Transform3D(Basis.IDENTITY, -box.get_center())
	mi.extra_cull_margin = 2.0
	_node.add_child(mi)


func _solid(kind: int) -> void:
	var body := StaticBody3D.new()
	var parts: Array = []
	match kind:
		Kind.SHELL: parts = [[Vector3(0, 0.25, -0.1), Vector3(1.9, 0.5, 1.6)], [Vector3(0, 1.0, 0.75), Vector3(1.8, 1.3, 0.3)]]
		Kind.BUOY: parts = [[Vector3(0, 1.1, -0.7), Vector3(1.9, 2.0, 1.4)], [Vector3(0, 0.95, 1.0), Vector3(0.7, 0.7, 2.2)]]
		Kind.BOAT: parts = [[Vector3(0, 0.45, 0.0), Vector3(1.5, 0.8, 2.6)]]
		Kind.FISH: parts = [[Vector3(0, 1.0, 0.2), Vector3(3.4, 2.4, 6.6)], [Vector3(0, 0.8, 3.9), Vector3(1.2, 1.0, 1.6)]]
		Kind.TREE: parts = [[Vector3(0, 0.42, 0), Vector3(0.7, 0.75, 6.4)], [Vector3(0, 0.6, 3.3), Vector3(1.7, 1.2, 0.6)]]
		Kind.BONES: parts = [[Vector3(-1.2, 0.8, 0), Vector3(0.3, 1.6, 3.2)], [Vector3(1.2, 1.1, 0), Vector3(0.3, 1.6, 3.2)]]
	for part: Array in parts:
		var shape := BoxShape3D.new()
		shape.size = part[1]
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = part[0]
		body.add_child(col)
	_node.add_child(body)


## Wet planks from the end of the pier up to it, a wisp of weed here and there, and it drips.
func _wet_trail(row: Array) -> void:
	_wet = Node3D.new()
	_wet.name = "Wet"
	add_child(_wet)
	_wet_mat = ShaderMaterial.new()
	_wet_mat.shader = preload("res://shaders/great_trail.gdshader")
	var on_pier := absf(float(row[1])) < 2.0
	if on_pier:
		var end := minf(float(row[3]) + 1.9, Scenery.PIER_START)
		var long := end - Scenery.PIER_END
		var plane := PlaneMesh.new()
		plane.size = Vector2(Scenery.PIER_HALF * 2.0 - 0.06, long)
		var film := MeshInstance3D.new()
		film.mesh = plane
		film.material_override = _wet_mat
		film.position = Vector3(0, Scenery.DECK + 0.014, Scenery.PIER_END + long * 0.5)
		film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wet.add_child(film)
		_wet_mat.set_shader_parameter("ends", Vector2(Scenery.PIER_END, end))
		var rng := RandomNumberGenerator.new()
		rng.seed = int(row[5]) * 31 + 5
		for i in 4:
			var wisp := GreatThings.wisp(rng.randi())
			wisp.position = Vector3(rng.randf_range(0.55, 1.15) * (1.0 if i % 2 == 0 else -1.0), Scenery.DECK + 0.01, lerpf(Scenery.PIER_END + 0.6, end - 1.2, (i + rng.randf()) / 4.0))
			_wet.add_child(wisp)
	if row[0] == Kind.SPRAT:
		return
	_water = CPUParticles3D.new()
	_water.amount = 22
	_water.lifetime = 0.55
	_water.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_water.emission_box_extents = Vector3(0.9, 0.05, 1.1) if on_pier else Vector3(1.6, 0.1, 3.0)
	_water.direction = Vector3.DOWN
	_water.spread = 4.0
	_water.initial_velocity_min = 0.2
	_water.initial_velocity_max = 0.6
	_water.gravity = Vector3(0, -9.8, 0)
	_water.scale_amount_min = 0.7
	_water.scale_amount_max = 1.3
	var drop := SphereMesh.new()
	drop.radius = 0.016
	drop.height = 0.075
	drop.radial_segments = 5
	drop.rings = 3
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.72, 0.88, 0.95, 0.75)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.roughness = 0.1
	drop.material = look
	_water.mesh = drop
	_water.position = Vector3(0, 0.75 if on_pier else 1.4, 0)
	_node.add_child(_water)
	_drips = AudioStreamPlayer3D.new()
	var s: AudioStreamWAV = load("res://assets/sounds/great_drips.wav").duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	_drips.stream = s
	_drips.bus = "Effects"
	_drips.unit_size = 2.6
	_drips.max_distance = 26.0
	add_child(_drips)
	_drips.global_position = _node.global_position + Vector3.UP


## How wet it all still is: 1 as she leaves it, 0 once the sun has been on it for a while, or the next day.
func wet() -> float:
	if here.is_empty() or Clock.day() != int(here[5]):
		return 0.0
	return 1.0 - smoothstep(0.10, DRY, Clock.part())


func _drip() -> void:
	var much := wet()
	if _wet != null:
		_wet.visible = much > 0.01
		_wet_mat.set_shader_parameter("wet", much)
	if _water != null:
		_water.emitting = much > 0.12
		_water.speed_scale = lerpf(0.5, 1.0, much)
	if _drips != null:
		_drips.volume_db = linear_to_db(clampf(much * 0.5, 0.0001, 1.0))
		if much > 0.12 and not _drips.playing:
			_drips.play()
		elif much <= 0.12 and _drips.playing:
			_drips.stop()


# ------------------------------------------------------------------ taking it

## How far that is from it, about.
func _gap(at: Vector3) -> float:
	var p := _node.global_transform.affine_inverse() * at
	var half := Vector3(1.7, 1.3, 4.6) if here[0] == Kind.FISH else Vector3(0.8, 0.7, 3.2) if here[0] == Kind.TREE else Vector3(1.1, 1.2, 1.4)
	if here[0] == Kind.SPRAT:
		half = Vector3(0.1, 0.1, 0.1)
	return (p - Vector3(clampf(p.x, -half.x, half.x), clampf(p.y, 0.0, half.y * 2.0), clampf(p.z, -half.z, half.z))).length()


func hands(h: Hands) -> bool:
	var who := h.player
	if here.is_empty() or _node == null or _gap(who.eye()) > (REACH if here[0] != Kind.SPRAT else 2.6):
		return false
	var to := _node.global_position + Vector3.UP * (0.5 if here[0] != Kind.SPRAT else 0.0) - who.eye()
	if to.normalized().dot(who.look_basis() * Vector3.FORWARD) < (0.35 if here[0] in [Kind.FISH, Kind.TREE] else 0.72):
		return false
	match here[0]:
		Kind.FISH: h.prompt = "E  Cut off a piece"
		Kind.TREE: h.prompt = "E  Break it up for wood"
		_: h.prompt = "E  Take " + str(NAMES[here[0]])
	if Controls.tapped("interact") and h._cooldown <= 0.0:
		h._cooldown = 0.5
		if here[0] in [Kind.SPRAT, Kind.FISH]:
			if Save.fish_room() <= 0:
				h._say("Your fish box is full")
				return true
		elif not Save.room_for(_gives(here[0])):
			h._say("Your pack is full")
			return true
		who.swing()
		_take.rpc_id(1)
	return true


static func _gives(kind: int) -> Dictionary:
	return {"wood": WOOD} if kind == Kind.TREE else {ITEMS[kind]: 1} if ITEMS.has(kind) else {}


@rpc("any_peer", "reliable", "call_local")
func _take() -> void:
	if not multiplayer.is_server() or here.is_empty():
		return
	var peer := Net.sender()
	var p: Player = great.world.players.get(peer)
	if p == null or p.asleep or _gap(great._where(p) + Vector3.UP * Player.EYE) > REACH + 1.2 or float(_ask_left.get(peer, -9.0)) > Clock.now - 0.3 and float(_ask_left.get(peer, -9.0)) <= Clock.now:
		return
	_ask_left[peer] = Clock.now
	var kind: int = here[0]
	if kind == Kind.FISH:
		var left := int(here[6]) - 1
		if left < 0:
			return
		_yours.rpc_id(peer, kind)
		var row := here.duplicate()
		row[6] = left
		if left > 0:
			_lies.rpc(row)
		else:
			bring(Kind.BONES, _at(here), here[4], here[5])
	else:
		_yours.rpc_id(peer, kind)
		_lies.rpc([])
	great.world.save_world()


@rpc("authority", "reliable", "call_local")
func _yours(kind: int) -> void:
	if kind == Kind.SPRAT:
		Save.receive_fish(0, 0.05)
	elif kind == Kind.FISH:
		Save.receive_fish(FishDB.ids().find(FISH), 3.0)
	else:
		great.world.base.gave.emit(_gives(kind))
	Sfx.play("pickup", -6.0)


# ------------------------------------------------------------------ the old buoy, put up at home

func ring(h: Hands, p: Base.Piece, go: bool) -> bool:
	h.prompt = "E  Ring"
	if go:
		_ring.rpc_id(1, p.id)
	return not h.player.building() or go


@rpc("any_peer", "reliable", "call_local")
func _ring(id: int) -> void:
	if not multiplayer.is_server():
		return
	var p: Base.Piece = great.world.base.pieces.get(id)
	var who: Player = great.world.players.get(Net.sender())
	if p == null or p.kind != GreatThings.BUOY or who == null or who.global_position.distance_to(p.pos) > 6.5 or Clock.now - float(_rung.get(id, -9.0)) < 0.4 and Clock.now >= float(_rung.get(id, -9.0)):
		return
	_rung[id] = Clock.now
	_rings.rpc(p.pos)


var _rung := {}

@rpc("authority", "reliable", "call_local")
func _rings(at: Vector3) -> void:
	if Net.dedicated:
		return
	var s := AudioStreamPlayer3D.new()
	s.stream = load("res://assets/sounds/pier_bell.wav")
	s.bus = "Effects"
	s.pitch_scale = 1.22
	s.unit_size = 9.0
	s.max_distance = 130.0
	s.finished.connect(s.queue_free)
	add_child(s)
	s.global_position = at + Vector3.UP * 2.6
	s.play()
