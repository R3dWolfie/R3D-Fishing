class_name Player
extends CharacterBody3D
## One player. The owner moves it; everyone else sees a smoothed copy.

signal surfaced(haul: int)
signal blacked_out(reason: String)

enum Line { NONE, OUT, BITE, FIGHT }

const ROD_OUT := Quaternion(0.34202014, 0.0, 0.0, 0.93969262)              # 40 degrees up, over the water
static var ROD_CARRIED := Basis.looking_at(Vector3(0.40, 0.90, -0.16).normalized(), Vector3.BACK).get_rotation_quaternion()
const EYE := 1.35
const WALK := 4.6
const RUN := 7.2
const SWIM := 3.5
const SWIM_FAST := 5.2
const JUMP := 6.2
const GRAVITY := 16.0
const FLOAT_AT := 1.0        # feet this far under the surface when floating
const ELBOWS := 0.68             # closer than this two drift apart: heads in heads, not side by side
const EDGE_MOST := 1.45          # how far above the water we can pull ourselves out
const PULL_TIME := 0.5
const CAN_HOLDS := 8

var id := 1
var local := false
var world: World

# Shared with everyone
var yaw := 0.0
var pitch := 0.0
var swimming := false
var lamp := false
var glow_bait := false
var line := Line.NONE
var bobber := Vector3.ZERO
var hook := Vector3.ZERO
var tension := 0.0
var held := "rod"            # a tool from Items.HOTBAR, "item" or "hand"
var held_item := ""          # what it is, for "item"
var swinging := false
var asleep := false
var sitting := false
var _homely_seat: Base.Piece
var net_hammock := false
var rod_id := Rods.FIRST
var fishing_bait := 0
var lure := false            # fishing with the printed one

# Owner only
var oxygen := 40.0
var haul := 0
var under := false           # eyes below the surface
var depth := 0.0             # metres from surface to eyes
var climbing := false
var _pull := 0.0                 # seconds left of pulling ourselves out of the water
var _pull_from := Vector3.ZERO
var _pull_to := Vector3.ZERO
var frozen := false
var riding: Sealife.Beast = null   # holding on to something big
var companion: Companion
var _ride_speed := 0.0
var _ride_up := -1.0
var _ride_tight := false
var _ride_roll := 0.0
var _ship_seat := -1
var _ship_in: Ship                   # the ship we were in, to notice a hop into another
var deck := DeckWalk.new()        # up and about in an open boat
var _seat_next := -1
var _deck_steps := 0.0
var _overboard := 0.0             # jumped, and the host hasn't heard yet
var _own_bite := ""               # a dish for guests that we eat ourselves once the button was down long enough
var _bite_held := 0.0
var _low := 0.0                   # sitting in a boat, our eyes are lower
var _exit := Vector3.INF          # where to stand up from a seat that is not a piece
var _ship_heading := 0.0
var shake := 0.0
var kick := Vector2.ZERO
var camera: Camera3D
var angler: Angler
var view_rod: RodModel
var hands: Hands
var can_water := 0          # the host also keeps the can level for each player
var can_salt: bool = false
var _room := CAN_HOLDS
var bed_id := 0
var last_hot := 0
var _slot := "?"                 # the hotbar entry we last took up

var net_position := Vector3.ZERO
var _told := Vector3.INF           # the last word from a friend about where they are, as they said it
var _told_pace := Vector3.ZERO     # how fast that makes them, evened out
var _since_told := 0.0
var last_heard := 0
var net_race_ray := 0
var _critter: Critter
var _tries := 0.0                 # seconds we've been trying to walk and got nowhere
var _tries_at := Vector3.ZERO
var _neck := 0.0            # how far the head of somebody else is up while they swim
var _rod: RodModel
var _lamp := SpotLight3D.new()
var _lamp_was := false
var _lamp_tier := -1
var _tackle_lamp: MeshInstance3D
var _tackle_net: MeshInstance3D
var _net_tier := -1
var _scoop_left := 0.0
var _rod_lift := 0.0
var _rod_aside := 0.0            # a big face comes close: the rod makes room
var _rod_up := 1.0               # others' rods, 1 carried upright
var _wake: FishingWater
var _hook_shape: Mesh
var _shown_bait := 0
var _name_tag: Label3D
var _speech: Speech
var _line_mesh := ImmediateMesh.new()
var _line_node := MeshInstance3D.new()
var _float := MeshInstance3D.new()
var _second_float: MeshInstance3D
var _hook_node := MeshInstance3D.new()
var _hook_glow := OmniLight3D.new()
var _bead := MeshInstance3D.new()        # the eye of the hook glass, on everybody's line
var _view_tool: MeshInstance3D
var _tool: MeshInstance3D
var _shown_tool := ""
var _swing := 0.0
var _stride := 0.0
var _grip: Node3D
var _paws: Paws
var _shadow: Critter
var _facing := 0.0               # which way our own body stands, a little behind the eyes
var _sway := HandSway.new()
var _elbow_room := 1.0           # below 1 when a wall or a counter is right in front of what we hold
var dive := DiveMotion.new(self)


func setup(peer: int, is_local: bool, in_world: World) -> void:
	id = peer
	local = is_local
	world = in_world
	name = "Player%d" % peer


func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.5
	var col := CollisionShape3D.new()
	col.shape = capsule
	col.position.y = 0.75
	add_child(col)
	collision_layer = 2 if local else 0
	collision_mask = World.SOLID
	floor_max_angle = deg_to_rad(55)
	floor_snap_length = 0.3

	_lamp.spot_range = 34.0
	_lamp.spot_angle = 44.0             # wider than it looks: the engine clips the very edge,
	_lamp.spot_angle_attenuation = 2.6   # so it has to have faded out by then
	_lamp.light_energy = 11.0
	_lamp.spot_attenuation = 0.7
	_lamp.light_color = Color("fff1cf")
	_lamp.light_volumetric_fog_energy = 0.7
	_lamp.visible = false

	if local:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		camera = Camera3D.new()
		camera.top_level = true
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		camera.fov = 78.0
		camera.near = 0.05
		camera.far = 900.0
		add_child(camera)
		camera.add_child(_lamp)
		_lamp.position = Vector3(0.25, -0.2, 0)
		_lamp.light_cull_mask = ~RodModel.HELD_LAYER
		view_rod = RodModel.new()
		view_rod.held = true
		view_rod.position = Vector3(0.34, -0.225, -0.54)
		view_rod.rotation_degrees = Vector3(21, 5, 0)
		_grip = Node3D.new()
		camera.add_child(_grip)
		_grip.add_child(view_rod)
		_view_tool = MeshInstance3D.new()
		_view_tool.layers = RodModel.HELD_LAYER
		_view_tool.material_override = Scenery.material()
		_view_tool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_view_tool.scale = Vector3.ONE * 0.55
		_grip.add_child(_view_tool)
		_paws = Paws.new()
		_grip.add_child(_paws)
		_critter = _myself(Critter.Seen.INSIDE)
		_shadow = _myself(Critter.Seen.SHADOW)
		_facing = yaw
		hands = Hands.new()
		hands.player = self
		add_child(hands)
		angler = Angler.new()
		angler.player = self
		add_child(angler)
		oxygen = Save.tank_seconds()
	else:
		_critter = Critter.new()
		_critter.born = id * 7919 + 1
		_critter.steered = true
		var character := Net.character_of(Net.roster.get(id, {}))
		_critter.look = character
		add_child(_critter)
		_rod = RodModel.new()
		_rod.rotation_degrees.x = 40
		_critter.hand.add_child(_rod)
		_tool = MeshInstance3D.new()
		_tool.material_override = Scenery.material()
		_tool.scale = Vector3.ONE * 0.75
		_tool.rotation_degrees = Vector3(-25, 90, 0)
		_critter.hand.add_child(_tool)
		_critter.head.add_child(_lamp)
		_lamp.position = Vector3(0, 0.4, -0.3)
		_name_tag = Label3D.new()
		_name_tag.text = Net.name_of(id)
		_name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name_tag.position.y = 2.0
		_name_tag.font_size = 56
		_name_tag.outline_size = 16
		_name_tag.pixel_size = 0.006
		add_child(_name_tag)
	_make_line()
	if DisplayServer.get_name() != "headless":
		_wake = FishingWater.new()
		add_child(_wake)
	if local:
		_make_tackle_view()
		Save.changed.connect(_dress_tackle)
		_dress_tackle()
	Net.roster_changed.connect(_dress_rod)
	if local:
		# Somebody new, or a bigger can: say again what we carry.
		Net.roster_changed.connect(_tell_held)
		Save.changed.connect(func() -> void:
			if can_room() != _room:
				_room = can_room()
				_tell_held())
	_dress_rod.call_deferred()


func _make_tackle_view() -> void:
	for item: String in ["lamp", "net"]:
		var model := MeshInstance3D.new()
		model.layers = RodModel.HELD_LAYER
		model.material_override = Scenery.material()
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.visible = false
		camera.add_child(model)
		if item == "lamp":
			_tackle_lamp = model
		else:
			_tackle_net = model


func _dress_tackle() -> void:
	_shown_tool = ""
	var tier := Save.gear_level("lamp")
	if tier != _lamp_tier:
		_lamp_tier = tier
		dive.light_mode = -1
		_lamp.spot_range = Save.gear_value("lamp")
		_lamp.spot_angle = 44.0 + 5.0 * tier
		_tackle_lamp.mesh = TackleLooks.lamp_mesh(tier)
	tier = Save.gear_level("net")
	if tier != _net_tier:
		_net_tier = tier
		_tackle_net.mesh = TackleLooks.net_mesh(tier)
	view_rod.gear(Save.gear_level("reel"), Save.gear_level("strength"))


func scoop_motion(tier: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_scoop_left = 0.67
	if local:
		return
	if _tackle_net == null:
		_tackle_net = MeshInstance3D.new()
		_tackle_net.material_override = Scenery.material()
		_critter.hand.add_child(_tackle_net)
	if _net_tier != tier:
		_net_tier = tier
		_tackle_net.mesh = TackleLooks.net_mesh(tier)


func _scoop_seen(delta: float) -> void:
	if _tackle_net == null:
		return
	_scoop_left = maxf(0.0, _scoop_left - delta)
	_tackle_net.visible = _scoop_left > 0.0
	if _tackle_net.visible:
		var rise := sin(_scoop_left / 0.67 * PI)
		_tackle_net.position = Vector3(-0.08, 0.27 * rise, -0.14 - 0.18 * rise)
		_tackle_net.rotation_degrees = Vector3(-62 - 85 * rise, -35, -35 + 35 * rise)
		_tackle_net.scale = Vector3.ONE * 0.88 * FishFlight.net(id)


func _tackle_motion(delta: float) -> void:
	var fight := angler.fight
	_rod_lift = lerpf(_rod_lift, fight.lift if fight != null else 0.0, 1.0 - exp(-delta * 11.0))
	view_rod.rotation.x = deg_to_rad(21.0) + _rod_lift * 0.58
	_rod_aside = lerpf(_rod_aside, world.shoal.tricks.close_up(self), 1.0 - exp(-delta * 5.0))
	view_rod.rotation.x -= 0.10 * _rod_aside
	view_rod.rotation.y = deg_to_rad(5.0) - 0.62 * _rod_aside
	view_rod.position.x = 0.34 + 0.09 * _rod_aside
	_scoop_left = maxf(0.0, _scoop_left - delta)
	var ready := fight != null and (fight.move == FishFight.Move.NET or fight.move == FishFight.Move.LAST_RUN and fight.phase_left < 0.90)
	_tackle_net.visible = (ready or _scoop_left > 0.0) and not Controls.clean
	if _tackle_net.visible:
		var swing := sin(_scoop_left / 0.67 * PI)
		var sway := sin(Clock.now * 3.2) * 0.018
		_tackle_net.position = Vector3(-0.64 + swing * 0.37, -0.59 + swing * 0.5 + sway, -1.12 - swing * 0.47)
		_tackle_net.rotation_degrees = Vector3(-29 + swing * 67, -28, -37 + swing * 24)
		_tackle_net.scale = Vector3.ONE * 0.57
	_tackle_lamp.visible = lamp and (swimming or held != "rod") and not Controls.clean and not dive.worn & DiveGear.HEAD_LAMP and held != "sea_scooter"
	if _tackle_lamp.visible:
		_tackle_lamp.position = Vector3(-0.48, -0.34 + sin(Clock.now * 2.7) * 0.015, -0.90)
		_tackle_lamp.rotation_degrees = Vector3(17, 17, -14)
		_tackle_lamp.scale = Vector3.ONE * 0.47


## With no line out a rod is carried upright beside one, away from the face. With one it points at the water.
func _carry_rod(delta: float) -> void:
	_rod_up = move_toward(_rod_up, 0.0 if line != Line.NONE or swinging else 1.0, delta * 3.2)
	var s := smoothstep(0.0, 1.0, _rod_up)
	_rod.basis = Basis(ROD_OUT.slerp(ROD_CARRIED, s))


func _myself(seen: Critter.Seen) -> Critter:
	var c := Critter.new()
	c.seen = seen
	c.born = id * 7919 + 1
	c.steered = true
	c.look = Net.character_of(Net.roster.get(id, {}))
	c.top_level = true
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(c)
	return c


func _dress_rod() -> void:
	var card: Dictionary = Net.roster.get(id, {})
	var look: Dictionary = Save.look() if local else card.get("look", {})
	rod_id = look.get("rod", Rods.FIRST)
	(view_rod if local else _rod).dress(look)
	if Rods.LIST[rod_id].get("special", "") == "double" and _second_float == null:
		_second_float = MeshInstance3D.new()
		_second_float.mesh = _float.mesh
		_second_float.material_override = _float.material_override
		_second_float.scale = Vector3.ONE * 0.73
		_second_float.set_instance_shader_parameter("paint", Color("eed879"))
		_second_float.top_level = true
		_second_float.visible = false
		_second_float.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_second_float)
	var character := Net.character_of(card)
	if character != _critter.look:
		_critter.dress(character)
	if local:
		_paws.dress(character)
		_shadow.dress(character)


func _make_line() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("f4fbff")
	_line_node.mesh = _line_mesh
	_line_node.material_override = mat
	_line_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bob := MeshKit.new()
	bob.blob(Vector3.ZERO, Vector3(0.16, 0.16, 0.16), Color("ff4b3e"), 4, 7, 0.0, null, Color("ffffff"))
	bob.rod(Vector3(0, 0.12, 0), Vector3(0, 0.34, 0), 0.025, 0.025, 4, Color("2a2233"))
	_float.mesh = bob.commit()
	_hook_shape = TackleLooks.plain_hook()
	_hook_node.mesh = _hook_shape
	_hook_glow.light_color = Color("ffc34d")
	_hook_glow.omni_range = 5.0
	_hook_glow.light_energy = 1.6
	_hook_node.add_child(_hook_glow)
	_bead.mesh = HookView.bead()
	if local:
		_bead.layers = HookView.NOT_OURS     # it can't see itself
	for n: MeshInstance3D in [_float, _hook_node, _bead]:
		n.material_override = Scenery.material()
	for n: Node3D in [_line_node, _float, _hook_node, _bead]:
		n.top_level = true
		n.visible = false
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(n)


func rod_tip() -> Vector3:
	var standing: Variant = world.base.deck.rod_tip(id)
	if standing != null:
		return standing
	return (view_rod if local else _rod).tip.global_position


## The ship we're on. Null from the moment we jump.
func boat() -> Ship:
	return null if _overboard > 0.0 else world.shipyard.aboard(id)


func _boat_pose(ship: Ship, render := false) -> Transform3D:
	if not deck.up:
		return ship.seat_pose(ship.rider(id), render)
	var at := deck.at if local else deck._seen
	if sitting:
		at += CabinMoves.sway(ship, at)              # a hanging chair takes along whoever sits in it
	return ship.deck_pose(at, render)


func eye() -> Vector3:
	return global_position + Vector3(0, EYE, 0)


func look_basis() -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)


func teleport(to: Vector3) -> void:
	if local:
		var ship := boat()
		if ship != null:
			world.shipyard.order(ship.id, "detach")
	dismount()
	dive.put_away()
	if frozen or global_position.distance_squared_to(to) > 256.0:
		dive.line.clear()
	global_position = to
	velocity = Vector3.ZERO
	_pull = 0.0
	riding = null
	_sway.clear()
	reset_physics_interpolation()


func _unhandled_input(event: InputEvent) -> void:
	if not local or Controls.menu_open or event is not InputEventMouseMotion:
		return
	if hands.cooking.mouse(event.relative) or world.trade.hands.mouse(event.relative) or world.printers.hands.mouse(event.relative):
		return
	var k: float = (0.0006 + 0.0038 * Settings.now.sensitivity) * world.stars.slow()
	var down := -1.0 if Settings.now.invert else 1.0
	yaw = wrapf(yaw - event.relative.x * k, -PI, PI)
	pitch = clampf(pitch - event.relative.y * k * down, -1.5, 1.5)


func _physics_process(delta: float) -> void:
	if not local:
		return
	dive.prepare(delta)
	if not frozen and Controls.tapped("call"):
		call_all()
	var ship := boat()
	if ship != null and not frozen:
		dive.put_away()
		_ride_ship(ship, delta)
		return
	_ship_seat = -1
	_ship_in = null
	deck.sit()
	if not CocoHull.afloat.is_empty() and not frozen:
		CocoHands.outside(self, delta)
	if not frozen and not asleep and not sitting and riding == null:
		world.crumpet.outside(self)
	_overboard = maxf(0.0, _overboard - delta) if world.shipyard.aboard(id) != null else 0.0
	if riding != null:
		dive.put_away()
		_ride(delta)
		return
	if companion != null and companion.mounted:
		dive.put_away()
		_ride_companion(delta)
		return
	if world.base.reef.riding(self, delta):
		return
	if world.outings.riding(self, delta):          # on a tray, on a rope
		return
	if world.fair.holds(self, delta):              # both paws on an arcade cabinet
		return
	if asleep or sitting:
		if sitting and _homely_seat != null:
			if world.base.pieces.get(_homely_seat.id) != _homely_seat:
				stand_up()
			else:
				global_position = Homely.seat_pose(_homely_seat, world)
		world.together.snug.hold(self, delta)          # to one side, with a friend on the other
		if sitting and not frozen and Controls.tapped("lamp"):
			lamp = not lamp                              # to blink at the squid from the stone
			Sfx.play("click", -6.0)
		velocity = Vector3.ZERO
		_breathe(delta)
		_get_hungry(delta)
		return
	var surface := world.base.water_level(global_position)
	var sunk := surface - global_position.y
	var was := swimming
	swimming = sunk > (0.9 - Ocean.leeway(global_position) if swimming else 1.1) or dive.ring > 0 and sunk > 0.38
	if not swimming:
		dive.ring = 0
	if swimming and not was:
		dive.entry(surface)
		if velocity.y < -3.0 and not dive.entered_soft:
			Sfx.play("splash", -4.0)
		if dive.ring == 0:
			angler.cancel()
	var keys := Vector2.ZERO if frozen else Controls.move_vector()
	var move := world.together.sweet.steer(self, keys, delta) if not frozen else keys       # taken along by the paw
	move = world.outings.steer(self, move, delta)  # behind a big snowball
	if _pull > 0.0 or swimming and not frozen and not dive.weighted and dive.bell == 0 and _grab_edge(move, surface):
		_pull_up(delta)
		_breathe(delta)
		_get_hungry(delta)
		return
	climbing = not frozen and (not swimming or not dive.weighted) and dive.bell == 0 and _climb(keys)
	if climbing:
		pass
	elif swimming:
		if not world.together.sweet.tow(self, delta):
			_swim(move, sunk, delta)
		if dive.bell == 0 and not dive.weighted:
			velocity.y += world.deep.lift(self) * delta      # warm water over the smokers
			velocity.y += world.springs.lift(self) * delta
		velocity += world.base.reef.ways.shove(self, delta)      # out of a splash chute, over the sill of a sea door
		Great.carry(self)
		Ocean.carry(self)
	else:
		_walk(move, delta)
	var out := Vector2(global_position.x, global_position.z)
	var held := SeaMap.hold(out)
	if held != out:
		var back := (held - out) * 1.2
		velocity += Vector3(back.x, 0, back.y) * delta * 6.0
	_mind_the_rock()
	if is_on_floor() and not swimming and not climbing:
		_step_up(delta)
	var in_air := not is_on_floor() and not swimming and not climbing
	var fall_speed := velocity.y
	move_and_slide()
	if in_air and is_on_floor() and fall_speed < -2.2:
		_sway.land(-fall_speed)
	_get_free(keys, delta)
	lure = Save.tools.has("lure")
	fishing_bait = angler.cast_bait
	_choose_tool()
	_get_hungry(delta)
	if Controls.tapped("lamp") and not frozen:
		lamp = not lamp
		Sfx.play("click", -6.0)
	_breathe(delta)
	dive.after_move()


## Dug rooms sit inside solid ground, so in one of those the ground itself is
## switched off and the room's own walls do the work.
func step_off_ship(at: Vector3) -> void:
	if frozen:
		return
	global_position = at
	velocity = Vector3.ZERO
	_clear_ship_seat()
	dive.departure()
	reset_physics_interpolation()


func _clear_ship_seat() -> void:
	_ship_seat = -1
	deck.sit()
	swimming = world.base.is_wet(global_position + Vector3.UP * 1.1)


func _ride_ship(ship: Ship, delta: float) -> void:
	var seat := ship.rider(id)
	if ship != _ship_in:                 # out of one and straight into another
		if _ship_in != null:
			_ship_seat = -1
			deck.sit()
		_ship_in = ship
	if seat != _ship_seat and deck.up and seat != _seat_next:
		_ship_seat = seat         # somebody took our place while we were up
	if seat != _ship_seat or deck.up and seat == _seat_next:
		deck.sit()
		_seat_next = -1
		riding = null
		dismount()
		asleep = false
		sitting = false
		climbing = false
		_pull = 0.0
		angler.cancel()
		_ship_seat = seat
		_ship_heading = ship.rotation.y
		yaw = ship.rotation.y
		pitch = -0.10
		if ship.has_room():
			CocoHands.arrive(self, ship)
		elif ship is Crumpet:
			(ship as Crumpet).arrive(self)
		elif ship is Balloon:
			BalloonHands.arrive(self, ship)
		elif ship is GreatRide:
			(ship as GreatRide).arrive(self)
	yaw = wrapf(yaw + angle_difference(_ship_heading, ship.rotation.y), -PI, PI)
	_ship_heading = ship.rotation.y
	if ship.has_deck():
		if _walk_deck(ship, delta):
			return
	elif deck.up:
		deck.sit()
	global_position = _boat_pose(ship).origin
	velocity = Vector3.ZERO
	swimming = not ship.in_cabin(seat) and not ship.has_room() and not ship.at_surface() and ship.berth != Ship.Berth.HELD
	lure = Save.tools.has("lure")
	_choose_tool()
	# Whoever steers has the ship's lantern on this key.
	if seat > 0 and not frozen and Controls.tapped("lamp"):
		lamp = not lamp
		Sfx.play("click", -6.0)
	_get_hungry(delta)
	_breathe(delta)


## Up from the bench, about on the boards, over the side. True when we jumped.
func _walk_deck(ship: Ship, delta: float) -> bool:
	var jump := Controls.tapped("up")
	if ship.has_room():
		CocoHands.mind_the_top(self, ship)
		# Under water this key takes the ship up, for whoever steers.
		jump = jump and (deck.up or _ship_seat != 0 or ship.at_surface())
	if not deck.up:
		if jump and ship is not Crumpet and ship is not Balloon:        # getting up from its head is the host's to say, and at the burner it's up
			deck.stand(ship.spec.seats[_ship_seat], ship)
			Sfx.play("step", -13.0, 0.8)
		return false
	var keys := world.together.sweet.steer_deck(self, ship, Controls.move_vector())
	var move := Basis(Vector3.UP, yaw - ship.rotation.y) * Vector3(keys.x, 0, keys.y) + Basis(Vector3.UP, -ship.rotation.y) * make_room() * 0.3
	var before := deck.landed
	if deck.step(move, jump, Controls.held("sprint"), delta, ship):
		if deck.fell:
			CocoHands.dive_out(self, ship, delta)
			return false
		_overboard = 1.5
		velocity = ship.motion + ship.basis * Vector3(deck.pace.x, 0, deck.pace.y) * 1.3 + Vector3.UP * 0.6
		deck.sit()
		angler.cancel()
		world.shipyard.order(ship.id, "detach")
		return true
	if deck.landed and not before:
		_sway.land(2.6)
		Sfx.play("step", -10.0, 0.75)
	_deck_steps += deck.pace.length() * delta if deck.landed else 0.0
	if _deck_steps > 0.85:
		_deck_steps = 0.0
		Sfx.play("step", -17.0, randf_range(0.7, 0.9))
	return false


func take_bench(ship: Ship, seat: int) -> void:
	_seat_next = seat
	if seat != ship.rider(id):
		world.shipyard.order(ship.id, "sit", {"seat": seat})


func _mind_the_rock() -> void:
	var dug := world.base.in_dug(global_position + Vector3(0, 0.1, 0))
	if not dug and not (collision_mask & World.ROCK):
		# Just stepped out: don't end up with our feet in the ground.
		var floor_y := world.ground_at(global_position + Vector3(0, 0.9, 0))
		if floor_y > global_position.y and floor_y < global_position.y + 1.0:
			global_position.y = floor_y + 0.02
	collision_mask = 1 if dug else World.SOLID


## Lifts us onto low edges: stairs from the side, pod sills, boat seats.
func _step_up(delta: float) -> void:
	var go := Vector3(velocity.x, 0, velocity.z)
	if go.length() < 0.5:
		return
	var ahead := go.normalized() * maxf(go.length() * delta, 0.2)
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, ahead, hit) or hit.get_normal().y > 0.4:
		return
	var lift := Vector3(0, 0.45, 0)
	if test_move(global_transform, lift) or test_move(global_transform.translated(lift), ahead):
		return
	if test_move(global_transform.translated(lift + ahead), -lift, hit) and hit.get_normal().y > 0.55:
		var rise := 0.45 - hit.get_travel().length()
		if rise > 0.02:
			global_position += Vector3(0, rise + 0.01, 0) + ahead * 0.3


## Wedged, under a low roof or between two edges: after a few seconds of trying to walk we stand
## in the nearest spot that has room. Leaning on a wall or in a corner isn't wedged.
func _get_free(keys: Vector2, delta: float) -> void:
	if keys == Vector2.ZERO or swimming or climbing or global_position.distance_to(_tries_at) > 0.15:
		if keys != Vector2.ZERO or swimming or climbing:
			_tries = 0.0
			_tries_at = global_position
		return
	_tries += delta
	if _tries < 2.5:
		return
	_tries = 0.0
	if is_on_floor() and not test_move(global_transform, Vector3.UP * 0.5):
		return                           # it can hop out
	for i in 8:
		if not test_move(global_transform, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * 0.3):
			return
	var middle := global_position + Vector3.UP * 0.75
	for far: float in [0.5, 0.8, 1.1, 1.5, 2.0]:
		for i in 36:                     # all round at this height, then a step lower, then higher
			var at := Homely.stands(self, global_position + Vector3.FORWARD.rotated(Vector3.UP, yaw + TAU * i / 12.0) * far + Vector3.UP * [0.0, -1.0, 0.8][i / 12])
			if at.is_finite() and Bedding._open(self, middle, at + Vector3.UP * 0.75):
				teleport(at)
				return


## At the surface, swimming against an edge that isn't too high: find where we'd stand.
func _grab_edge(move: Vector2, surface: float) -> bool:
	if move.y > -0.1 or surface - global_position.y > FLOAT_AT + 0.7:
		return false
	var dir := (Basis(Vector3.UP, yaw) * Vector3(move.x, 0, move.y)).normalized()
	if not test_move(global_transform, dir * 0.35):
		return false
	var hit := KinematicCollision3D.new()
	# An edge can stick out over the water, so also try from a little further back.
	for back: float in [0.0, 0.35, 0.7]:
		var from := global_transform
		if back > 0.0:
			if test_move(from, -dir * back):
				break
			from = from.translated_local(from.basis.inverse() * (-dir * back))
		var up := Vector3(0, surface + EDGE_MOST + 0.1 - global_position.y, 0)
		if test_move(from, up, hit):
			up = hit.get_travel()
		from.origin += up
		var over := dir * (0.75 + back)
		if test_move(from, over, hit):
			over = hit.get_travel()
		if over.length() < back + 0.4:
			continue
		from.origin += over
		if not test_move(from, -up, hit) or hit.get_normal().y < 0.5:
			continue
		var to := from.origin + hit.get_travel()
		if to.y < surface - 0.6 or to.y > surface + EDGE_MOST or to.y < global_position.y + 0.25:
			continue
		_pull = PULL_TIME
		_pull_from = global_position
		_pull_to = to + Vector3(0, 0.02, 0)
		angler.cancel()
		Sfx.play("splash", -12.0, 1.25)
		return true
	return false


## Up first, then over the edge.
func _pull_up(delta: float) -> void:
	_pull = maxf(0.0, _pull - delta)
	var t := 1.0 - _pull / PULL_TIME
	var at := _pull_from.lerp(_pull_to, smoothstep(0.45, 1.0, t))
	at.y = lerpf(_pull_from.y, _pull_to.y, smoothstep(0.0, 0.7, t))
	global_position = at
	velocity = Vector3.ZERO
	if _pull <= 0.0:
		swimming = false


func hold_on(b: Sealife.Beast) -> void:
	if not b.can_ride() or test_move(global_transform, world.sealife.seat(b) - global_position):
		return
	angler.cancel()
	riding = b


func let_go() -> void:
	if riding == null:
		return
	riding = null
	swimming = true
	# Up and away from under its wings, and with some of its speed.
	velocity = look_basis() * Vector3.FORWARD * 2.5 + Vector3(0, 1.5, 0)


## Being carried. Holding on costs no air.
func _ride(delta: float) -> void:
	var to := world.sealife.seat(riding)
	if frozen or world.sealife.gone.has(riding.id) or to.distance_to(global_position) > 12.0 or not riding.installed() or world.is_rock(to) or test_move(global_transform, to - global_position):
		let_go()
		return
	global_position = global_position.lerp(to, 1.0 - exp(-7.0 * delta))
	velocity = Vector3.ZERO
	swimming = true
	_breathe(delta)
	_get_hungry(delta)


func set_companion(details: Dictionary, at: Vector3, forward: Vector3) -> void:
	if details.is_empty():
		if companion != null:
			dismount()
			companion.queue_free()
			companion = null
		return
	if companion != null:
		companion.dress(details)
		return
	companion = Companion.new()
	companion.player = self
	companion.data = details
	companion.top_level = true
	companion.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	companion.position = at
	companion.net_at = at
	companion.heading = forward
	companion.net_heading = forward
	add_child(companion)


func mount() -> void:
	if companion == null or not companion.can_ride() or companion.mounted or not swimming:
		return
	var to := companion.global_position + Vector3.UP * companion.drop()
	if companion.tight(companion.global_position, companion.heading) or test_move(global_transform, to - global_position):
		angler.message.emit("Too tight in here for it")
		return
	teleport(to)
	angler.cancel()
	companion.mounted = true
	companion.calling = false
	companion.bank = 0.0
	_ride_speed = 0.0
	_ride_up = -1.0
	_ride_tight = false
	swimming = true
	climbing = false
	collision_mask = World.SOLID


func dismount(jump := false) -> void:
	if companion == null or not companion.mounted:
		return
	companion.mounted = false
	companion.airborne = false
	companion.sit_under(global_position)
	if jump:
		velocity += Vector3.UP * 3.0


func _ride_companion(delta: float) -> void:
	if frozen:
		dismount()
		return
	if Controls.tapped("up"):
		_ride_up = 0.0
	if _ride_up >= 0.0:
		if Controls.held("up"):
			_ride_up += delta
		else:
			if _ride_up < 0.2 and not Controls.menu_open:
				dismount(true)
				return
			_ride_up = -1.0
	var at := global_position - Vector3.UP * companion.drop()
	var sunk := Ocean.height(at.x, at.z) - at.y
	if companion.airborne:
		velocity.y -= GRAVITY * delta
		move_and_slide()
		if velocity.length_squared() > 0.1:
			companion.heading = companion.heading.slerp(velocity.normalized(), 1.0 - exp(-6.0 * delta)).normalized()
		if is_on_floor():
			dismount()
		elif velocity.y < 0.0 and sunk >= 0.1:
			companion.splash(at)
			companion.airborne = false
			velocity.y = 0.0
		_finish_ride(delta)
		return

	var steer := float(Controls.held("right")) - float(Controls.held("left"))
	var thrust := float(Controls.held("forward"))
	var brake := Controls.held("back")
	var lift := float(_ride_up >= 0.2) - float(Controls.held("down"))
	var glider: bool = companion.data.kind == "manta"
	var fast := can_rush()
	var top := (12.0 if fast else 7.0) if glider else (7.0 if fast else 4.0)
	var power := 0.0 if brake else maxf(thrust, absf(lift))
	var change := 8.0 if brake else (4.7 if power > 0.0 else 2.3)
	_ride_speed = move_toward(_ride_speed, top * power, change * delta)
	yaw = wrapf(yaw - steer * delta * 0.65, -PI, PI)
	var aim := yaw - steer * 0.55
	var old := companion.heading
	var angle := atan2(-old.x, -old.z)
	var turn := angle_difference(angle, aim)
	angle = rotate_toward(angle, aim, (0.75 + absf(steer) * 0.6) * delta * companion.steering())
	var incline := clampf(pitch * thrust + lift * 0.85, -1.1, 1.1)
	incline = move_toward(asin(clampf(old.y, -1.0, 1.0)), incline, delta * 1.3)
	companion.heading = Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, incline) * Vector3.FORWARD
	var lean := clampf(turn * 1.2, -0.52, 0.52)
	companion.bank = lerpf(companion.bank, lean, 1.0 - exp(-4.0 * delta))
	velocity = companion.heading * _ride_speed

	var toward := velocity.normalized()
	var ahead := at + toward * (0.55 + _ride_speed * 0.15)
	var flat_ahead := Vector3(ahead.x, at.y, ahead.z)
	var tall := _ride_speed > 0.0 and companion.tight_ahead(at, ahead, companion.heading)
	if tall:
		if not _ride_tight:
			angler.message.emit("Too tight in here for it")
		_ride_tight = true
		velocity = Vector3.ZERO
		_ride_speed = 0.0
	else:
		_ride_tight = false
		var floor_y := maxf(world.terrain.height(at.x, at.z), world.terrain.height(flat_ahead.x, flat_ahead.z)) + companion.clearance()
		if floor_y > ahead.y:
			velocity.y = maxf(velocity.y, (floor_y - at.y) * 2.5)
			if floor_y > at.y + 0.25:
				velocity = Vector3.ZERO
				_ride_speed = 0.0
		var crest := companion.surface_gap()
		if sunk < crest + 0.25 and velocity.y > 0.0:
			var leap := glider and fast and _ride_speed >= 7.0 and velocity.y > 3.0
			if leap and not test_move(global_transform, Vector3.UP * 2.8):
				companion.airborne = true
				velocity.y = 10.2
				companion.splash(at)
			else:
				velocity.y = minf(velocity.y, maxf(sunk - crest, 0.0) / delta)
		var edge := Vector2(ahead.x, ahead.z)
		var back := edge - SeaMap.hold(edge)
		if back != Vector2.ZERO and velocity.dot(Vector3(back.x, 0.0, back.y)) > 0.0:
			velocity.x = 0.0
			velocity.z = 0.0
	move_and_slide()
	_finish_ride(delta)


func _finish_ride(delta: float) -> void:
	companion.sit_under(global_position)
	swimming = companion.mounted
	_get_hungry(delta)
	if Controls.tapped("lamp"):
		lamp = not lamp
		Sfx.play("click", -6.0)
	_breathe(delta)


func _climb(move: Vector2) -> bool:
	var standing := is_on_floor() and not swimming
	for ladder: Array in Scenery.LADDERS:
		var at: Vector2 = ladder[0]
		var under_it: bool = (global_position.x - at.x) * ladder[1].x + (global_position.z - at.y) * ladder[1].z > 0.12
		var near := Vector2(global_position.x, global_position.z).distance_to(at) < (1.6 if under_it else 1.2)
		if not near or global_position.y > Scenery.DECK + 0.1 or global_position.y < -3.5 or (standing and global_position.y > Scenery.DECK - 0.1):
			continue
		var inward: Vector3 = ladder[1]
		if _stepped_off(at, inward, Scenery.DECK):
			continue
		if move.y < -0.1 or Controls.held("up"):
			if global_position.y > Scenery.DECK - 0.1:
				velocity = Vector3(0, 3.4, 0) + inward * 3.0
			elif not under_it:
				velocity = Vector3(0, 3.4, 0) + inward * 0.3
			else:
				# From under the pier first out to the rungs, or the planks are in the way.
				var to := at - Vector2(inward.x, inward.z) * 0.34 - Vector2(global_position.x, global_position.z)
				velocity = Vector3(to.x * 5.0, 3.4 if to.length() < 0.5 else 0.5, to.y * 5.0)
			return true
	for ladder: Array in world.base.ladders_near(global_position):
		var to: Vector2 = ladder[0] - Vector2(global_position.x, global_position.z)
		var inward: Vector3 = ladder[2]
		var foot: float = ladder[3] - 0.9 if ladder.size() > 3 else ladder[1] - 3.4
		if to.length() > 0.95 or global_position.y > ladder[1] + 0.1 or global_position.y < foot or (standing and global_position.y > ladder[1] - 0.1):
			continue
		if _stepped_off(ladder[0], inward, ladder[1]):
			continue
		var facing := (Basis(Vector3.UP, yaw) * Vector3.FORWARD).dot(inward) > 0.2
		if Controls.held("up") or (move.y < -0.1 and facing):
			if global_position.y > ladder[1] - 0.1:
				velocity = Vector3(0, 3.4, 0) + inward * 3.0
			else:
				velocity = Vector3(to.x * 5.0, 3.2, to.y * 5.0)
			return true
	for ladder: Array in world.isles.ladders_near(global_position):
		var foot: Vector3 = ladder[0]
		var top: Vector3 = ladder[1]
		var inward: Vector3 = ladder[2]
		var line := foot.lerp(top, clampf(inverse_lerp(foot.y, top.y, global_position.y), 0.0, 1.0)) - inward * 0.32
		var to := Vector2(line.x - global_position.x, line.z - global_position.z)
		if to.length() > 0.95 or global_position.y > top.y + 0.1 or global_position.y < foot.y - 0.6 or (standing and global_position.y > top.y - 0.1):
			continue
		if _stepped_off(Vector2(top.x, top.z), inward, top.y):
			continue
		var facing := (Basis(Vector3.UP, yaw) * Vector3.FORWARD).dot(inward) > 0.2
		if Controls.held("up") or (move.y < -0.1 and facing):
			if global_position.y > top.y - 0.1:
				velocity = Vector3(0, 3.4, 0) + inward * 3.0
			else:
				velocity = Vector3(to.x * 5.0, 3.2, to.y * 5.0)
			return true
	return false


## Past the top rung and over the edge: the ladder is done with us.
func _stepped_off(at: Vector2, inward: Vector3, top: float) -> bool:
	var past := (global_position.x - at.x) * inward.x + (global_position.z - at.y) * inward.z
	return past > 0.45 and global_position.y > top - 0.4


func near_ladder() -> bool:
	for ladder: Array in Scenery.LADDERS:
		if Vector2(global_position.x, global_position.z).distance_to(ladder[0]) < 1.6 and global_position.y < Scenery.DECK - 0.3:
			return true
	for ladder: Array in world.base.ladders_near(global_position):
		if Vector2(global_position.x, global_position.z).distance_to(ladder[0]) < 1.1 and global_position.y < ladder[1] - 0.3 and global_position.y > (ladder[3] - 0.9 if ladder.size() > 3 else ladder[1] - 3.4):
			return true
	for ladder: Array in world.isles.ladders_near(global_position):
		var foot: Vector3 = ladder[0]
		var top: Vector3 = ladder[1]
		var line := foot.lerp(top, clampf(inverse_lerp(foot.y, top.y, global_position.y), 0.0, 1.0))
		if Vector2(global_position.x - line.x, global_position.z - line.z).length() < 1.2 and global_position.y < top.y - 0.3 and global_position.y > foot.y - 0.6:
			return true
	return false


func speed_up() -> float:
	# Being thirsty makes you a little slow, nothing worse.
	return (1.18 if Save.buffs.has("legs") else 1.0) * (1.0 if not parched() else (0.95 if swimming else 0.86))


func parched() -> bool:
	return Save.drink <= 0.0 and Rules.much("thirst") > 0.0


func can_rush() -> bool:
	return Save.food > 0.0 and Controls.held("sprint")


func _swim(move: Vector2, sunk: float, delta: float) -> void:
	var wish := look_basis() * Vector3(move.x, 0, move.y)
	if not frozen:
		wish.y += float(Controls.held("up")) - float(Controls.held("down"))
	wish = wish.limit_length(1.0)
	var fast := not frozen and can_rush()
	var cold := smoothstep(23.0, 73.0, sunk) * 0.18
	if cold > 0.0:
		# Rock overhead shelters the old cave routes from the open-water chill.
		cold *= 1.0 - world.cover_at(eye()) * 0.78
	var warm := maxf(Save.gear_value("suit") * 0.01, 0.95 if Save.buffs.has("warm") else 0.0)      # a warm supper: SeaFood
	var top := (SWIM_FAST if fast else SWIM) * speed_up() * Save.gear_value("fins") * 0.01
	top *= 1.0 - cold * (1.0 - warm)
	if dive.speed(move, wish, sunk, top, delta):
		return
	velocity = velocity.lerp(wish * top, 1.0 - exp(-3.5 * delta))
	if sunk < FLOAT_AT + 0.6:
		# Near the top: drift up to floating height, never leap out.
		if wish.y > -0.2:
			velocity.y = lerpf(velocity.y, (sunk - FLOAT_AT) * 3.0, 1.0 - exp(-8.0 * delta))


func _walk(move: Vector2, delta: float) -> void:
	var wish := Basis(Vector3.UP, yaw) * Vector3(move.x, 0, move.y) * (RUN if can_rush() else WALK) * speed_up() * Save.gear_value("boots") * 0.01
	wish = world.together.heavy.steer(self, wish) + make_room()
	var grip := 12.0 if is_on_floor() else 3.0
	var flat := Vector3(velocity.x, 0, velocity.z).lerp(wish, 1.0 - exp(-grip * delta))
	velocity.x = flat.x
	velocity.z = flat.z
	if not is_on_floor():
		velocity.y = maxf(velocity.y - GRAVITY * delta, Great.fall_limit)
		if ReefRooms.on_ladder(world.base, global_position):
			velocity.y = maxf(velocity.y, -4.2)          # down a tower with a paw on the rail
		world.aloft.float_down(self, delta)
	elif Controls.tapped("up") and not frozen:
		velocity.y = JUMP
	if is_on_floor() and flat.length() > 1.0:
		_stride += flat.length() * delta
		if _stride > 2.1:
			_stride = 0.0
			Sfx.play("step", -14.0, randf_range(0.85, 1.15))


## Two in the same spot see each other's eyes from behind, so they drift a step apart by themselves.
## Not out of a hug or a dance, and not over an edge.
func make_room() -> Vector3:
	if world.together.sweet.tie_of(id) != null or not world.together.idle(id):
		return Vector3.ZERO
	var push := Vector3.ZERO
	for other: Player in world.players.values():
		if other == self or other.asleep or other.swimming or absf(other.global_position.y - global_position.y) > 0.9:
			continue
		var gap := global_position - other.global_position
		gap.y = 0.0
		var far := gap.length()
		if far < ELBOWS:
			var way := gap / far if far > 0.03 else Vector3.RIGHT.rotated(Vector3.UP, 0.0 if id < other.id else PI)
			push += way * (1.0 - far / ELBOWS) * 1.9
	# Side by side in a doorway there is no room to either side: then one goes on and the other back.
	if push != Vector3.ZERO and boat() == null and not ahead_free(push.normalized() * 0.12):
		var along := push.normalized().cross(Vector3.UP)
		push = along * push.length() * (1.0 if ahead_free(along * 0.2) else -1.0)
	if boat() == null and world.fields.tractor() != null:
		push += Tractor.aside(self)
	if push == Vector3.ZERO or boat() != null:
		return push
	var ahead := global_position + push.normalized() * 0.45 + Vector3.UP * 0.5
	var down := PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 1.3, collision_mask)
	return push if not get_world_3d().direct_space_state.intersect_ray(down).is_empty() else Vector3.ZERO


## Could we step there, or is there a wall?
func ahead_free(step: Vector3) -> bool:
	return not test_move(global_transform.translated(Vector3.UP * 0.03), step)


func can_fish_in_water() -> bool:
	return (not swimming or dive.ring > 0) and not Band.at_piano(self)


func can_fish_aboard() -> bool:
	var ship := boat()
	return ship == null or ship.can_fish(ship.rider(id))


func _breathe(delta: float) -> void:
	var at := eye()
	depth = Ocean.height(at.x, at.z) - at.y
	var ship := boat()
	var in_cabin := ship != null and ship.in_cabin(ship.rider(id))
	var now_under := world.base.is_wet(at) and not in_cabin and not world.base.reef.bell_air(self)
	if now_under != under:
		under = now_under
		Sfx.play("plop" if under else "gasp", -6.0)
		if not under:
			surfaced.emit(haul)
			haul = 0
	var full := Save.tank_seconds()
	if under and not frozen:
		Save.tally_most("depth", depth)
		var rate := DepthWords.air_rate(depth)
		if can_rush() and velocity.length() > 2.0 and not dive.motor and not dive.weighted:
			rate *= 1.4
		if dive.bell != 0 and Clock.now < dive.resting_air_until:
			rate = minf(rate, 0.65)
		# Holding on to a big friend takes no breath at all.
		if companion != null and companion.mounted or riding != null:
			rate = 0.0
		if dive.snorkels():
			dive.give_air(delta * 14.0)
		elif world.air.fills(self, delta):
			pass                                             # in a stream of bubbles
		elif world.lurker.gives_air(at) or world.little.gives_air(self) or world.shipyard.fittings.gives_air(at):
			oxygen = minf(full, oxygen + delta * 4.0)
		else:
			oxygen = maxf(0.0, oxygen - rate * delta / Rules.much("air"))
		if oxygen <= 0.0:
			black_out("You ran out of air" if Rules.on("scary") else "You dozed off. Someone carried you home")
	elif not under:
		oxygen = minf(full, oxygen + delta * maxf(25.0, full * 0.5) * world.base.reef.air_pace(self))


func _choose_tool() -> void:
	if frozen or world.dawn.bare:
		return
	for i in Hotbar.SIZE:
		if Controls.tapped("slot%d" % (i + 1)):
			pick(i)
	if Controls.tapped("last_tool"):
		pick(last_hot)
	if Controls.tapped("pick"):
		Handy.pick(self)
	# With a line in the water the wheel moves the hook instead.
	var turn := Controls.scrolled()
	if turn != 0 and (angler.state == Angler.State.IDLE or angler.parked != 0) and not world.play.holds_wheel(self) and not world.printers.hands.wheel(turn):
		pick(posmod(Save.hot + turn, Hotbar.SIZE))
	if not Hotbar.have(Hotbar.now()):
		HotbarRefill.ran_out()          # the next seed packet or snack takes the place, then the rest is tidied
	if Hotbar.now() != _slot:
		_take_up()


## Takes out whatever is in a place of the hotbar.
func pick(at: int) -> void:
	if at != Save.hot:
		last_hot = Save.hot
		Save.hot = at
	Hotbar.give_back(at)               # planks only borrow their place
	_take_up()


func _take_up() -> void:
	var was := held + held_item
	_slot = Hotbar.now()
	held_item = ""
	var build := ""
	if _slot.is_empty() or not Hotbar.have(_slot):
		held = "hand"
	elif _slot.begins_with("piece:") and not Controls.block():
		held = "hammer"
		build = _slot.trim_prefix("piece:")
		if Save.tool_for("hammer").is_empty():
			held = "hand"
			angler.message.emit("You need a hammer to build")
	elif _slot in Items.HOTBAR:
		held = _slot
		build = hands.builder.chosen
	else:
		held = "item"
		held_item = _slot
		build = Items.LIST.get(_slot, {}).get("place", "")
	if building():
		hands.builder.take(build)
	if held + held_item != was:
		angler.cancel()
		Sfx.play("click", -10.0)
		_tell_held()


## Both paws free for somebody else's. What was in them comes out again afterwards.
func rest_paws() -> void:
	if held + held_item != "hand":
		held = "hand"
		held_item = ""
		angler.cancel()
		_tell_held()


func take_up_again() -> void:
	if held == "hand" and _slot == Hotbar.now():
		_take_up()


## With a hammer, or with something in hand that can be put down.
func building() -> bool:
	return held == "hammer" or held == "item" and Items.LIST.get(held_item, {}).has("place")


## Whoever belongs to us and is out somewhere comes back.
func call_all() -> void:
	world.pets.request(Vector3i.ZERO, "recall")
	world.shipyard.company.whistle(self)
	world.little.whistle(self)
	if companion != null:
		companion.call_over()


## Takes a tool in hand. Says no if we don't own one.
func hold(tool: String) -> bool:
	return _hold(tool) if not Save.tool_for(tool).is_empty() else false


## The same for anything in the pack that can be held.
func hold_item(item: String) -> bool:
	var borrowed := Hotbar.lend(item)
	if borrowed >= 0:
		pick(borrowed)
		return true
	return _hold(item) if Hotbar.fits(item) and Hotbar.have(item) else false


func _hold(entry: String) -> bool:
	var at := Hotbar.add(entry)
	if at < 0:
		at = Hotbar.gives_way()
		Save.hotbar[at] = entry
	Save.touch()
	if at != Save.hot or _slot != entry:
		pick(at)
	return true


## Others see what's in our paws. Tools go with our movements, this is for the rest.
func _tell_held() -> void:
	if local and Net.active and multiplayer.get_peers().size() > 0:
		_holds.rpc(held_item, can_room())


@rpc("any_peer", "reliable")
func _holds(item: String, room: int) -> void:
	if multiplayer.get_remote_sender_id() == id and item.length() <= 64:
		held_item = item if Present.known(item) or item.begins_with("catch:") and Cookbook.fresh(item) else ""
		_room = clampi(room, CAN_HOLDS, int(GearSteps.steps("can").back()[0]))


## How much fits in this player's watering can.
func can_room() -> int:
	return int(Save.gear_value("can")) if local else _room


## One number for what's held, for the packet that says where we are.
func held_code() -> int:
	if local and world.toasting.seconds >= 0.0:
		return world.toasting.code()
	return Items.HOTBAR.find(held) if held in Items.HOTBAR else (62 if held == "item" else 63)


func see_held(code: int) -> void:
	code = world.toasting.seen(self, code)
	held = Items.HOTBAR[code] if code >= 0 and code < Items.HOTBAR.size() else ("item" if code == 62 else "hand")


func eat_held() -> void:
	var info: Dictionary = Items.LIST.get(held_item, {})
	if not info.has("food"):
		return
	var guests := world.cafe.hands.waits_for(self, held_item)
	if Save.food > 97.0 and not info.has("buff"):
		angler.message.emit("You're full")
	elif not guests.is_empty():
		_own_bite = held_item                                 # a click beside the guest or the sign had their dinner
		_bite_held = 0.0
		angler.message.emit("%s. Hold %s to eat it yourself" % [guests, Controls.key("reel")])
	else:
		_bite()


func _bite() -> void:
	var info: Dictionary = Items.LIST.get(held_item, {})
	if Save.eat(held_item):
		swing()
		Sfx.play("sip" if info.has("treat") and info.food < 5 or info.has("cup") else "eat", -4.0)       # a glass of juice


func _hold_to_eat(delta: float) -> void:
	if _own_bite.is_empty():
		return
	if not Controls.held("reel") or held_item != _own_bite:
		_own_bite = ""
		return
	_bite_held += delta
	if _bite_held > 0.9:
		_own_bite = ""
		_bite()


## `quiet` is only the voice, with no words over the head.
func speak(text: String, quiet := false) -> void:
	if not Talk.chat_on() or not Talk.nearby(world, self) or quiet and _speech != null and _speech.is_processing():
		return
	if _speech == null:
		_speech = Speech.new()
		_speech.speaker = self
		_speech.critter = _critter
		_speech.head = self if local else _critter.head
		add_child(_speech)
	var look := Save.look_of_me if local else _critter.look
	_speech.wordless = quiet
	_speech.say(text, look, -24.0 if local else -17.0)


func in_hammock() -> bool:
	return sitting and (net_hammock or _homely_seat != null and _homely_seat.kind == "hammock") and not world.together.snug.shared(id)


## Sitting where nothing was built: a log by an island fire, a warm spring.
func sit_at(at: Vector3, turn: float, exit: Vector3) -> void:
	_homely_seat = null
	_exit = exit
	sitting = true
	angler.cancel()
	teleport(at)
	yaw = turn
	_facing = yaw
	pitch = 0.0


func sit(p: Base.Piece) -> void:
	_exit = Vector3.INF
	var homely := p.kind in Homely.SEAT_IN or p.kind in RoomFurniture.SEAT_IN
	if homely and not Homely.exit_at(self, p).is_finite():
		angler.message.emit("Needs room to stand up")
		return
	if not world.together.snug.take(self, p):
		return
	_homely_seat = p if homely else null
	sitting = true
	angler.cancel()
	var old_seat := Vector3(0, float(Pieces.LIST[p.kind].get("seat", FairWheel.SEAT)) - 0.34, 0.02).rotated(Vector3.UP, p.yaw)
	teleport(Homely.seat_pose(p, world) if homely else p.pos + old_seat)
	yaw = world.together.snug.my_turn(p) if homely else p.yaw
	if homely:
		_facing = yaw
	pitch = 0.0


func stand_up() -> void:
	if world.fair.keeps(self):                     # high up in the ferris wheel: it stops for us at the bottom
		return
	var at := Homely.exit_at(self, _homely_seat) if _homely_seat != null else global_position + Vector3(0, 0.36, -0.65).rotated(Vector3.UP, yaw)
	if _homely_seat == null and _exit.is_finite():
		at = _exit
	if at.is_finite():
		_exit = Vector3.INF
		_homely_seat = null
		sitting = false
		net_hammock = false
		world.together.snug.stood()
		teleport(at)


func swing() -> void:
	_swing = 1.0
	swinging = true


func _get_hungry(delta: float) -> void:
	var rate := 100.0 / 1500.0 * Rules.much("hunger")
	if rate <= 0.0:
		Save.food = maxf(Save.food, 60.0)
	if Save.buffs.has("full"):
		rate *= 0.5
	rate *= Cosy.pace()
	var ship := boat()
	if can_rush() and (velocity.length() > 2.0 or ship != null and ship.crew[0] == id and ship.motion.length() > 2.0):
		rate *= 1.3
	Save.food = maxf(0.0, Save.food - rate * delta)
	Save.drink = maxf(0.0, Save.drink - 100.0 / 1300.0 * Rules.much("thirst") * Cosy.pace() * (ScoopData.COOL_THIRST if Save.buffs.has(ScoopData.COOL) else 1.0) * delta)
	for b: String in Save.buffs.keys():
		Save.buffs[b] -= delta
		if Save.buffs[b] <= 0.0:
			Save.buffs.erase(b)


func black_out(reason: String) -> void:
	if frozen:
		return
	asleep = false
	sitting = false
	frozen = true
	dismount()
	haul = 0
	var ship := boat()
	if ship != null:
		world.shipyard.order(ship.id, "detach")
	angler.cancel()
	blacked_out.emit(reason)


## A friend's own word about where they are.
func hear(at: Vector3) -> void:
	var gone := at - _told if _told.is_finite() else Vector3.INF
	if gone.is_finite() and gone.length() < 3.0:
		var pace := gone / clampf(_since_told, 0.03, 0.3)
		_told_pace = _told_pace.lerp(pace, 0.4) if gone.length() > 0.004 else Vector3.ZERO
	else:
		_told_pace = Vector3.ZERO
	_told = at
	_since_told = 0.0
	net_position = at


func _process(delta: float) -> void:
	var ship := boat()
	if local:
		var pace := Basis(Vector3.UP, -yaw) * velocity
		var afoot := ship != null and deck.up
		if afoot:
			pace = Basis(Vector3.UP, ship.rotation.y - yaw) * Vector3(deck.pace.x, 0, deck.pace.y)
		var moving := not asleep and not sitting and riding == null and (companion == null or not companion.mounted)
		_sway.step(delta, Vector2(yaw, pitch), pace if moving else Vector3.ZERO, moving and (deck.landed if afoot else is_on_floor()), moving and swimming)
		var much: float = Settings.now.sway
		_elbow_room = lerpf(_elbow_room, _hand_room(), 1.0 - exp(-14.0 * delta))
		if absf(_elbow_room - 1.0) < 0.002:
			_elbow_room = 1.0
		_grip.position = _sway.offset.value.limit_length(0.14) * much * _elbow_room
		_grip.rotation = _sway.tilt.value.limit_length(0.36) * much
		_grip.scale = Vector3.ONE * _elbow_room
		_hold_to_eat(delta)
		_camera(delta)
		view_rod.visible = angler.parked == 0 and not hands.finds.pulling and not LandedFish.both_paws() and not world.trade.draw(self) and not world.printers.draw(self) and held_item.is_empty() and can_fish_in_water() and held == "rod" and not asleep and not Controls.clean and can_fish_aboard()
		_show_tool(delta)
		_paws.visible = not asleep and not Controls.clean and not world.fair.draw(self)
		_paws.reach(delta, self, view_rod, _view_tool)
		_stand(delta, ship)
		_tackle_motion(delta)
		view_rod.bend = minf(1.12, tension + _rod_lift * 0.23) if line == Line.FIGHT else (0.35 if line == Line.BITE else 0.05)
		view_rod.flex(delta, _sway.rod_nod, _sway.turn, much)
	else:
		var before := global_position
		if ship != null:
			deck.fit(ship)
			if deck.up:
				deck.follow(delta)
			global_position = _seat_drawn(ship)
		else:
			Ocean.bring(self)
			# Their word comes 20 times a second. They go on in between, or they'd move in little hops.
			_since_told += delta
			var ahead := _told_pace * minf(_since_told, 0.1) if riding == null and net_position.is_equal_approx(_told) else Vector3.ZERO
			global_position = global_position.lerp(net_position + ahead, 1.0 - exp(-14.0 * delta))
			if global_position.distance_to(net_position) > 12.0:
				global_position = net_position
			world.fair.carry(self)
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-14.0 * delta))
		_critter.riding = companion != null and companion.mounted
		_critter.rotation.z = companion.bank * 0.55 if _critter.riding else (1.22 if in_hammock() else dive.body_bank())
		_critter.swimming = swimming and not _critter.riding and not dive.weighted and dive.ring == 0 and not dive.resting
		_critter.floating = dive.ring > 0
		_critter.gripping = dive.gripping
		_critter.recline = smoothstep(0.12, 1.17, pitch) if held != "rod" else 0.0
		_critter.pace = lerpf(_critter.pace, (global_position - before).length() / maxf(delta, 0.001), 1.0 - exp(-8.0 * delta))
		if ship != null and deck.up:
			_critter.pace = deck.pace.length()
		# Lying down to swim takes the body a moment, and the head comes up just as fast.
		_neck = lerpf(_neck, 1.15 if _critter.swimming else 0.0, 1.0 - exp(-8.0 * delta))
		_critter.head.rotation.x = clampf(pitch, -0.9, 0.9) + _neck
		_rod.visible = can_fish_in_water() and held == "rod" and not world.base.deck.parked.has(id) and can_fish_aboard() and not world.trade.draw(self) and not world.printers.draw(self)
		_critter.asleep = asleep
		_bear(_critter, ship)
		if world.me != null:
			_name_tag.position = _critter.name_spot(world.me.eye(), 0.22).rotated(Vector3.UP, -rotation.y)
			_name_tag.position.y = maxf(_name_tag.position.y, 2.0)
		_name_tag.visible = Settings.now.names and not Controls.clean and Great.words > 0.5
		_name_tag.modulate = Color("9dffcf") if Voice.is_speaking(id) else Color.WHITE
		var inside := ship != null and ship.in_cabin(ship.rider(id))
		_critter.sitting = sitting or dive.ring > 0 or dive.resting or ship != null and not deck.up and ship.sits(ship.rider(id))
		_critter.lean_on(_seat_kind())
		_critter.scale = Vector3.ONE * (ship.size_of(ship.rider(id)) if ship != null else 1.0)
		_critter.position.y = Ship.CUSHION if inside else (0.37 if in_hammock() else 0.0)
		if ship is LittleRide:
			(ship as LittleRide).settle(_critter, ship.rider(id), yaw, pitch)
		elif ship != null and ship.snug():
			SubSnug.settle(_critter, ship, ship.rider(id), yaw, pitch)
		elif ship != null and ship.kind == Ship.ACORN and _critter.sitting:
			SubSnug.in_acorn(_critter, ship.rider(id))
		else:
			SubSnug.rise(_critter)
			if ship is GreatRide:
				(ship as GreatRide).settle(_critter)
		Balloon.lean(self, _critter)
		_show_tool(delta)
		_carry_rod(delta)
		_rod.bend = tension if line == Line.FIGHT else 0.05
		_rod.flex(delta)
		_scoop_seen(delta)
	dive.render(delta, _critter, _shadow, _view_tool if local else _tool)
	_lamp.visible = lamp
	DiveView.light(self)
	if lamp != _lamp_was:
		_lamp_was = lamp
		if swimming and global_position.y < -1.5:
			world.sealife.call_out(eye())
	_draw_line()


## What the body needs to know to move like one: what it stands on, and whether it aims at something.
func _bear(c: Critter, ship: Ship) -> void:
	c.ground = ship
	c.aims = line != Line.NONE or swinging or _swing > 0.0
	c.load = 0.0                     # whoever gives them something heavy says so after this
	c.tilt = Basis.IDENTITY
	if ship is Tractor and ship.rider(id) >= 0:
		c.tilt = (ship as Tractor).seat_lean(ship.rider(id))
	elif ship != null and _on_a_bench(ship):
		c.tilt = ship.drawn().basis.orthonormalized() * ship.get_global_transform_interpolated().basis.orthonormalized().inverse()
	elif ship is DawnBoat and not deck.up and ship.rider(id) >= 0:
		c.tilt = (ship as DawnBoat)._pose_of(ship.rider(id), true).basis.orthonormalized() * ship.seat_pose(ship.rider(id), true).basis.orthonormalized().inverse()


func _on_a_bench(ship: Ship) -> bool:
	return not deck.up and ship.kind in [Ship.ACORN, Ship.WILLOW] and ship.rider(id) >= 0


## Where a body is drawn aboard: on the seat as the waves have it now, bow up or down with the hull.
func _seat_drawn(ship: Ship) -> Vector3:
	if not _on_a_bench(ship):
		return _boat_pose(ship, true).origin
	return ship.drawn() * (ship.spec.seats[ship.rider(id)] as Vector3)


## What we're sitting on, as everybody knows it.
func _seat_kind() -> String:
	if not sitting:
		return ""
	var on: Base.Piece = world.base.pieces.get(world.together.snug.row_of(id))
	return on.kind if on != null else GiftsAboard.seat_kind(self)


## A tool in front of a counter went right into it. Closer to the eye and as much smaller it looks
## the same and fits in between. The rod keeps its size: its line starts at the tip.
func _hand_room() -> float:
	if held == "rod" or asleep or riding != null or not is_inside_tree():
		return 1.0
	var space := get_world_3d().direct_space_state
	var room := 1.0
	var in_ship := boat()
	for reach: Vector3 in [Vector3(0.30, -0.34, -0.86), Vector3(0.22, -0.02, -0.92)]:
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_transform * reach, World.SOLID, [get_rid()])
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			room = minf(room, maxf(0.3, camera.global_position.distance_to(hit.position) / reach.length() * 0.92))
		if in_ship != null and in_ship.has_room():
			room = minf(room, CocoWalk.elbow(in_ship, camera.global_position, camera.global_basis * reach))
	return room


## Our own body under our own eyes, for when we look down, and the shadow it throws.
func _stand(delta: float, ship: Ship) -> void:
	var inside := ship != null and ship.in_cabin(ship.rider(id))
	var afoot := ship != null and deck.up
	var seated := sitting or ship != null and not afoot and ship.sits(ship.rider(id))
	var mounted := companion != null and companion.mounted
	var at := world.fair.drawn(self, get_global_transform_interpolated().origin)
	if ship != null:
		at = _seat_drawn(ship) + (Vector3.UP * Ship.CUSHION if inside else Vector3.ZERO)
		_facing = lerp_angle(_facing, yaw, 1.0 - exp(-11.0 * delta)) if afoot else ship.rotation.y + ship.seat_turn(ship.rider(id))
	elif swimming or mounted:
		_facing = yaw
	elif not sitting:
		_facing = lerp_angle(_facing, yaw, 1.0 - exp(-11.0 * delta))
	var turn := Basis(Vector3.UP, _facing)
	if in_hammock():
		turn *= Basis(Vector3.BACK, 1.22)
		at += Vector3.UP * 0.37
	var pace := Vector2(velocity.x, velocity.z).length() if is_on_floor() and not mounted and ship == null else 0.0
	if afoot:
		pace = deck.pace.length()
	for c: Critter in [_critter, _shadow]:
		if ship != null and (ship.snug() or ship is LittleRide):
			continue                     # settled below, once the rest is set
		if ship != null and ship.kind == Ship.ACORN and c.sitting:
			SubSnug.in_acorn(c, ship.rider(id))
		else:
			SubSnug.rise(c)
		c.global_transform = Transform3D(turn, at)
		c.pace = pace
	if ship != null and _on_a_bench(ship):         # it may sink away under our eyes, but not come up at them
		_critter.global_position.y = minf(at.y, _boat_pose(ship, true).origin.y)
	_critter.visible = not (swimming and not dive.weighted and dive.ring == 0 and dive.bell == 0 or asleep or Controls.clean or riding != null or ship != null and not seated and not afoot)
	_critter.sitting = seated or mounted or dive.ring > 0 or dive.bell != 0
	_shadow.sitting = _critter.sitting
	for c: Critter in [_critter, _shadow]:
		c.lean_on(_seat_kind())
	_shadow.floating = dive.ring > 0
	_shadow.gripping = dive.friend_ring != 0
	_critter.floating = _shadow.floating
	_critter.recline = smoothstep(0.12, 1.17, pitch) if held != "rod" else 0.0
	_shadow.recline = _critter.recline
	_shadow.riding = mounted
	_shadow.swimming = swimming and not mounted and not dive.weighted and dive.ring == 0 and dive.bell == 0
	_shadow.asleep = asleep
	_bear(_critter, ship)
	_bear(_shadow, ship)
	if ship is LittleRide:
		for c: Critter in [_critter, _shadow]:
			(ship as LittleRide).settle(c, ship.rider(id), yaw, pitch)
	elif ship != null and ship.snug():
		for c: Critter in [_critter, _shadow]:
			SubSnug.settle(c, ship, ship.rider(id), yaw, pitch)


func _show_tool(delta: float) -> void:
	var mi := _view_tool if local else _tool
	mi.visible = (boat() == null or deck.up) and not held in ["rod", "hand"] and not asleep and not (companion != null and companion.mounted) and not (local and Controls.clean) and not (swimming and held not in ["pick", "hammer"])
	var sea_gear := held == "item" and held_item in FindData.KITS
	if local and (sea_gear or hands.finds.digging):
		mi.visible = not asleep and not Controls.clean and not frozen
	if local and held == "item" and (held_item in PetCatalogue.HATS or held_item == PetCatalogue.TREAT or held_item.begins_with("catch:")):
		mi.visible = not asleep and not Controls.clean and not frozen
	if local and (hands.finds.drawing or hands.finds.pulling):
		mi.visible = false
	if _shown_tool != held + held_item and held not in ["rod", "hand"] and (held != "item" or held_item):
		_shown_tool = held + held_item
		var id := held_item if held == "item" else held
		if local and held != "item":
			id = Save.tool_for(held)
		mi.mesh = Items.mesh_of(id if id else held)
	if swinging and not local and _swing <= 0.0:
		_swing = 1.0
	_swing = maxf(0.0, _swing - delta * 2.6)
	if local:
		swinging = _swing > 0.0
	# Up a little, then down hard, then back.
	var s := sin(pow(1.0 - _swing, 0.6) * PI) if _swing > 0.0 else 0.0
	if local:
		mi.position = Vector3(0.44 - s * 0.16, -0.34 + s * 0.05, -0.75 - s * 0.16)
		mi.rotation_degrees = Vector3(-8 - s * 72, 78, 14 if held != "can" else 0)
		mi.scale = Vector3.ONE * (0.34 if held == "can" else 0.55)
		if held == "can":
			mi.position = Vector3(0.42, -0.4, -0.8)
			mi.rotation_degrees = Vector3(0, 100, s * 45.0)
		elif held == "item":
			# Whatever it is, it sits in the paw at about the same size.
			var box := mi.mesh.get_aabb()
			var fit := 0.30 / maxf(box.get_longest_axis_size(), 0.01)
			mi.scale = Vector3.ONE * fit
			mi.rotation_degrees = Vector3(4 - s * 30, 28 if not Goods.is_one(held_item) else -27, 0)        # a label looks at us
			mi.position = Vector3(0.40 - s * 0.12, -0.27 + s * 0.05, -0.70 - s * 0.10) - mi.basis * box.get_center()
			if held_item.begins_with("piece:"):
				mi.position.y -= maxf(0.0, 0.085 - box.size.y * fit * 0.5)      # a flat one lies in the paw, not over it
	else:
		mi.rotation_degrees.x = -25 - s * 80
		mi.scale = Vector3.ONE * (0.75 if held != "item" or mi.mesh == null else 0.42 / maxf(mi.mesh.get_aabb().get_longest_axis_size(), 0.01))

	DiveView.tool_pose(self, mi)
	if world.toasting.draw(self, _critter, delta):
		mi.visible = false
	if world.play.draw(self):
		mi.visible = false
	if world.outings.draw(self) or world.fair.draw(self) or world.trade.draw(self) or world.printers.draw(self):
		mi.visible = false
	if world.together.draw(self, _critter, delta):
		mi.visible = false
	NightCards.hold(self, mi, delta)


func _camera(delta: float) -> void:
	var base := world.fair.drawn(self, get_global_transform_interpolated().origin) + Vector3(0, 0.55 if asleep else EYE, 0)
	var ship := boat()
	if ship != null and not frozen:
		_low = lerpf(_low, ship.eye_drop(deck.up, asleep), 1.0 - exp(-9.0 * delta))
		base = ship.eye_at(ship.rider(id), EYE - _low) if ship.snug() or ship is LittleRide else _boat_pose(ship, true).origin + Vector3.UP * (EYE - _low) + Balloon.eyes_out(self)
	if dive.ring > 0 and ship == null:
		base.y += 0.03 - 0.22 * smoothstep(0.0, 1.1, pitch)
	var drift := _sway.view.value.limit_length(0.014) * float(Settings.now.sway)
	if ship == null or frozen:
		base += Vector3(drift.x, 0.0, 0.0).rotated(Vector3.UP, yaw) + Vector3.UP * drift.y
	shake = move_toward(shake, 0.0, delta * 1.5)
	kick = kick.lerp(Vector2.ZERO, 1.0 - exp(-4.0 * delta))
	var target_roll := companion.bank * 0.34 if companion != null and companion.mounted else dive.tilt() + world.together.snug.tilt(self)
	_ride_roll = lerpf(_ride_roll, target_roll, 1.0 - exp(-6.0 * delta))
	var lean := ship.view_lean() if ship != null and not frozen else Basis.IDENTITY
	var much: float = Settings.now.shake
	var s := shake * shake * 0.06 * much
	camera.fov = Settings.now.fov + (ship.view_push(delta) * much if ship != null else 0.0)
	camera.global_position = base + Vector3(randf_range(-s, s), randf_range(-s, s), 0) * 2.0
	camera.global_basis = lean * look_basis() * Basis(Vector3.RIGHT, kick.x * much + randf_range(-s, s)) * Basis(Vector3.BACK, (kick.y + _ride_roll) * much + drift.z + randf_range(-s, s))
	world.outings.view(self, delta)
	world.fair.view(self, delta)
	world.stars.through(self)
	world.printers.hands.lean(self, delta)
	world.dawn.eyes(self, delta)


## A fish right below the pier: the line goes over the edge of the planks, not through them.
static func pier_edge(tip: Vector3, end: Vector3) -> Vector3:
	var top := Scenery.DECK + 0.02
	if tip.y <= top or end.y >= top:
		return Vector3.INF
	var half := Scenery.PIER_HALF + 0.09
	var planks := Rect2(-half, Scenery.PIER_END - 0.1, half * 2.0, Scenery.PIER_START - Scenery.PIER_END + 0.1)
	var through := tip.lerp(end, (tip.y - top) / (tip.y - end.y))
	if not planks.has_point(Vector2(through.x, through.z)):
		return Vector3.INF
	if planks.has_point(Vector2(end.x, end.z)):      # right under us
		return Vector3(half * (1.0 if end.x > 0.0 else -1.0), top, through.z)
	var u := 1.0
	if absf(end.x) > half:
		u = minf(u, (half * signf(end.x) - through.x) / (end.x - through.x))
	if end.z < planks.position.y:
		u = minf(u, (planks.position.y - through.z) / (end.z - through.z))
	var out := through.lerp(end, u)
	return Vector3(out.x, top, out.z)


func _draw_line() -> void:
	var out := line != Line.NONE
	_line_node.visible = out
	_float.visible = out and line != Line.FIGHT
	if _second_float != null:
		_second_float.visible = _float.visible and Rods.LIST[rod_id].get("special", "") == "double"
	_hook_node.visible = out
	_bead.visible = out and bobber.y - hook.y > 0.6
	_line_mesh.clear_surfaces()
	if _wake != null:
		_wake.visible = false
	if not out:
		return
	var end := world.shoal.tricks.line_end(self) if line == Line.FIGHT else hook
	_hook_node.global_position = end
	var bait := angler.cast_bait if local else fishing_bait
	var shown := -1 if bait == 0 and glow_bait else bait      # glow bait looks like glow bait
	if shown != _shown_bait:
		_shown_bait = shown
		var id := Baits.item(bait)
		_hook_node.mesh = TackleLooks.plain_hook(shown < 0) if id.is_empty() else Items.mesh_of(id)
		_hook_node.scale = Vector3.ONE * (1.0 if id.is_empty() else 0.42)
	if bait > 0:
		_hook_node.rotation.z = sin(Clock.now * 4.3) * 0.32
		_hook_node.rotation.y = Clock.now * 1.8
	else:
		_hook_node.rotation.z = sin(Clock.now * 1.9) * 0.2
		_hook_node.rotation.y = Clock.now * 0.6
	_hook_glow.visible = glow_bait or Baits.item(bait) == DeepData.LURE
	var dunk := 0.0
	if line == Line.BITE:
		dunk = 0.35 + 0.12 * sin(Time.get_ticks_msec() * 0.03)
	_float.global_position = bobber - Vector3(0, dunk, 0)
	var tip := rod_tip()
	_bead.global_position = hook + (Vector3.UP * 0.45 if line != Line.FIGHT else (tip - hook).normalized() * 0.6)
	_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	if line == Line.FIGHT:
		var slack := 1.0 - smoothstep(0.12, 0.52, tension)
		var sag := minf(1.8, tip.distance_to(end) * 0.065) * slack
		var round_ := world.together.heavy.way(self, tip, end)
		for at in round_:
			_line_mesh.surface_add_vertex(at)
		var edge := pier_edge(tip, end)
		for i in 13 if round_.is_empty() else 0:
			var t := i / 12.0
			var twitch := sin(Clock.now * 18.0 - t * 23.0) * tension * 0.034
			if not edge.is_finite():
				_line_mesh.surface_add_vertex(tip.lerp(end, t) + Vector3(twitch, -sag, 0) * sin(PI * t))
			elif t <= 0.5:
				_line_mesh.surface_add_vertex(tip.lerp(edge, t * 2.0))
			else:
				_line_mesh.surface_add_vertex(edge.lerp(end, t * 2.0 - 1.0) + Vector3(twitch, -sag * 0.4, 0) * sin(TAU * (t - 0.5)))
		if _wake != null:
			var window: Array = world.shoal.landings.get(id, [])
			var ready: bool = angler.can_scoop() if local else not window.is_empty() and Clock.now <= window[1]
			_wake.follow(self, tip, hook, ready)
	else:
		var sag := clampf(tip.distance_to(bobber) * 0.12, 0.0, 1.6)
		for i in 13:
			var t := i / 12.0
			_line_mesh.surface_add_vertex(tip.lerp(_float.global_position, t) - Vector3(0, sin(PI * t) * sag, 0))
		_line_mesh.surface_add_vertex(hook)
	_line_mesh.surface_end()
	if _second_float != null and _second_float.visible:
		_second_float.global_position = _float.global_position + Rods.SECOND_FLOAT
		_line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		_line_mesh.surface_add_vertex(_float.global_position)
		_line_mesh.surface_add_vertex(_second_float.global_position)
		_line_mesh.surface_end()
