class_name NeighbourActor
extends Node3D

const RIDE := 0.14                # how high their boat sits on the water

var who: String
var look := {}                    # for somebody who isn't one of the neighbours
var world: World
var plan: Dictionary
var critter: Critter
var speech: Speech
var _boat: MeshInstance3D
var _oars: Array[MeshInstance3D] = []
var _gear := {}
var _tools := {}                  # an axe or a pickaxe, for whoever gathers for a chest
var _sack: MeshInstance3D
var _quilt: MeshInstance3D         # over somebody asleep in a bunk
var _boat_case: MeshInstance3D
var _stick: ToastStick
var _last_job := ""
var deck: Node3D                  # the deck of a ship: then the plan and we are in its space
var luggage := true               # somebody on a visit leaves the suitcase at home
var _shown := Vector3.INF         # where the body is drawn, a step behind any jump in the plan
var _catching := Vector3.ZERO     # what's left of such a jump
var _aside := Vector3.ZERO         # out of the way of a tractor
var _eye_on := Vector3.INF        # the nearest player's head, looked at
var _look_left := 0.0
var _wave_at := -100.0
var _waved := false
var _chat_slot := -1


func _ready() -> void:
	if Net.dedicated:
		set_process(false)
		return
	add_to_group(Tractor.FOLK)
	critter = Critter.new()
	critter.look = look if not look.is_empty() else NeighbourPeople.outfit(who)
	critter.scale = Vector3.ONE * 0.83
	critter.process_priority = 20      # after whoever tells it what to do with its paws
	critter.world_animation = true
	critter.animation_offset = float(NeighbourPeople.PEOPLE.keys().find(who)) * 0.83
	critter.born = who.hash()
	add_child(critter)
	speech = Speech.new()
	speech.compact = true
	speech.head = critter.head
	speech.critter = critter
	add_child(speech)
	var row: Dictionary = NeighbourPeople.PEOPLE.get(who, {"dye": 14})
	for key: String in ["case", "can", "broom", "rod", "hammer"]:
		var gear := NeighbourLooks.prop(key, row.dye if key == "case" else 0)
		critter.hand.add_child(gear)
		gear.hide()
		_gear[key] = gear
	for key: String in ["axe", "pick"]:
		var tool := NeighbourLooks.prop(key)
		tool.position = Vector3(0, 0.13, -0.06)
		tool.rotation.x = -0.3
		critter.hand.add_child(tool)
		tool.hide()
		_tools[key] = tool
	_boat = NeighbourLooks.prop("boat")
	add_child(_boat)
	_boat_case = NeighbourLooks.prop("case", row.dye)
	_boat_case.visible = luggage
	_boat_case.position = Vector3(0.17, 0.58, 0.88)
	_boat_case.rotation.y = 0.42
	_boat.add_child(_boat_case)
	for i in 2:
		var oar := NeighbourLooks.prop("oar")
		_boat.add_child(oar)
		_oars.append(oar)
	_boat.hide()
	_stick = ToastStick.new()
	add_child(_stick)


func show_near(near: bool) -> void:
	if critter == null or near == visible:
		return
	visible = near
	set_process(near)
	critter.set_process(near)


## `boxed`: the words are in our talk box already, so only the voice and the mouth.
func speak(words: String, boxed := false) -> void:
	if speech != null:
		speech.wordless = boxed
		speech.say(words, critter.look, -14.0)


func _process(delta: float) -> void:
	if critter == null or plan.is_empty():
		return
	var pose := NeighbourPose.read(plan)
	var at: Vector3 = pose.at
	var face: Vector3 = pose.face
	var face_xz := Vector2(face.x, face.z)
	var turn := atan2(-face.x, -face.z) if face_xz.length_squared() > 0.0001 else rotation.y
	var job: String = pose.job
	var rowing := job == NeighbourPose.BOAT
	var afloat := job == NeighbourPose.AFLOAT
	var sitting := job in [NeighbourPose.SIT, NeighbourPose.FISH]
	var sleeping := job == NeighbourPose.SLEEP
	var target: int = pose.target
	var furniture: Base.Piece = world.base.pieces.get(target) if (sitting or sleeping) and target > 0 else null
	var height := 0.0
	if furniture != null:
		var times: PackedFloat32Array = plan.times
		var settle := smoothstep(0.0, 0.48, NeighbourPose.elapsed(plan) - times[-1])
		at = at.lerp(NeighbourPose.rest_at(pose, world), settle)
		turn = lerp_angle(turn, furniture.yaw + (PI if sleeping else 0.0), settle)
	if sitting and plan.has("rest"):       # at a table: their own bit of the bench, turned to the plate
		var table_way: Vector3 = plan.face
		var times: PackedFloat32Array = plan.times
		at = (pose.at as Vector3).lerp(plan.rest, smoothstep(0.0, 0.48, NeighbourPose.elapsed(plan) - times[-1]))
		turn = atan2(-table_way.x, -table_way.z)
	if rowing or afloat:
		at.y = Ocean.rides(at.x, at.z) + RIDE
		height = 0.32
	at = _catch_up(at, delta)
	if deck == null and not rowing and not afloat and world.fields.tractor() != null:
		_aside = _aside.move_toward(Tractor.out_of_way(world, at, _aside), 3.6 * delta)
		at += _aside
	position = at
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = 0.22
		_look_around(job, pose.moving)
	if _catching.length_squared() > 0.06:
		turn = atan2(-_catching.x, -_catching.z)
	var idle: bool = _catching.length_squared() < 0.06 and not pose.moving and job in [NeighbourPose.WAIT, NeighbourPose.VISIT, NeighbourPose.FOLLOW, NeighbourPose.STRETCH, NeighbourPose.RAIN]
	# Somebody standing about turns to whoever comes close, not only the head.
	if idle and _eye_on.is_finite():
		turn = atan2(position.x - _eye_on.x, position.z - _eye_on.z)
	# This is only where they mean to face. Eyes, head, body and feet follow by themselves.
	rotation.y = lerp_angle(rotation.y, turn, 1.0 - exp(-18.0 * delta))
	critter.head.rotation.y = lerp_angle(critter.head.rotation.y, 0.0, 1.0 - exp(-5.0 * delta))
	critter.eye_on = _glance(job, pose.moving)
	critter.ground = deck
	critter.load = 0.0
	critter.tilt = Basis.IDENTITY
	if (rowing or afloat) and _boat.visible:
		var here := global_basis.orthonormalized()
		critter.tilt = here * Basis.from_euler(Vector3(_boat.rotation.x, 0.0, _boat.rotation.z)) * here.inverse()
	# On a visit ashore the boat waits where it was tied up.
	var moored: Vector3 = plan.get("moored", Vector3.INF)
	_boat.visible = rowing or afloat or moored.is_finite()
	_boat.top_level = moored.is_finite()
	if moored.is_finite():
		_boat.position = Vector3(moored.x, Ocean.rides(moored.x, moored.z) + RIDE, moored.z)
		_boat.rotation = Vector3(0, 0.12 * sin(Clock.now * 0.4), sin(Clock.now * 2.2) * 0.05)
	else:
		_boat.position = Vector3.ZERO
		_boat.rotation.y = 0.0
	if not rowing:
		for i in 2:
			_oars[i].position = Vector3((i * 2 - 1) * 0.34, 0.56, -0.55)
			_oars[i].rotation = Vector3(0.0, (i * 2 - 1) * -0.10, 0)
	if rowing or afloat:
		_boat.rotation.z = sin(Clock.now * 2.2) * 0.062
		_boat.rotation.x = sin(Clock.now * 1.58) * 0.043
	if rowing:
		for i in 2:
			var sign_ := -1.0 if i == 0 else 1.0
			var cycle := sin(Clock.now * 3.25)
			var lift := cos(Clock.now * 3.25)
			_oars[i].position = Vector3(sign_ * 0.63, 0.46, -0.18)
			_oars[i].rotation = Vector3(0.25 + lift * 0.29, sign_ * (1.39 + cycle * 0.47), 0)
	critter.position.y = height
	var hurry := float(plan.get("pace", NeighbourWalk.SPEED)) > NeighbourLead.BRISK - 0.1
	critter.pace = (5.6 if hurry else 3.4) if (pose.moving or _catching.length_squared() > 0.06) and not rowing else 0.0
	critter.sitting = sitting or rowing or afloat
	critter.lean_on(furniture.kind if sitting and furniture != null else (str(plan.get("chair", "")) if sitting else ""))
	critter.asleep = sleeping
	var small := sin(Clock.now * 2.8)
	critter.working = 0.34 + small * 0.26 if job in [NeighbourPose.WATER, NeighbourPose.SWEEP] else absf(sin(Clock.now * 4.4)) * 0.62 if job in [NeighbourPose.BUILD, NeighbourPose.WORK] else (0.45 if job == NeighbourPose.FISH or afloat else 0.0)
	if rowing:
		critter.working = 0.35 + 0.44 * sin(Clock.now * 3.25)
	var stretch := sin(Clock.now * 1.8) * 0.32 + 0.52
	critter.wave = Vector2(stretch, 0.36) if job == NeighbourPose.STRETCH else (Vector2(0.31, 0.13) if job == NeighbourPose.FIRE else Vector2.ZERO)
	if rowing:
		critter.wave = Vector2(critter.working * 0.62, -0.21)
	if Clock.now >= _wave_at and Clock.now < _wave_at + 0.2:
		critter.greet()
	var fire := Toasting.spot_of(world.base.pieces.get(target)) if job == NeighbourPose.FIRE and not pose.moving else Vector3.INF
	if fire.is_finite() and world.play.pastimes.of_neighbour(self).is_empty():
		Toasting.fireside(_stick, critter, fire, Clock.now + critter.animation_offset * 9.0, 0.42, delta)
	elif _stick.visible:
		_stick.hide()
	if job == NeighbourPose.FISH or afloat:
		_gear.rod.rotation.z = sin(Clock.now * 1.38) * 0.13
	for key: String in _tools:
		_tools[key].visible = plan.get("gear", "") == key and not rowing
	var load: bool = plan.has("load") and not rowing and not sleeping
	if load and _sack == null:
		_sack = NeighbourLooks.prop("sack")
		_sack.position = Vector3(0, 0.62, 0.36)
		critter.add_child(_sack)
	if _sack != null:
		_sack.visible = load
	var tucked := sleeping and furniture != null and furniture.kind == HiredData.BUNK
	if tucked and _quilt == null:
		_quilt = MeshInstance3D.new()
		_quilt.mesh = Bedding.quilt(false, true, false)
		_quilt.material_override = Scenery.material()
		_quilt.top_level = true
		add_child(_quilt)
	if _quilt != null:
		_quilt.visible = tucked
		if tucked:
			_quilt.global_transform = Transform3D(Basis(Vector3.UP, furniture.yaw), furniture.pos + Vector3.UP * HiredLooks.bed(int(plan.get("lie", 0))))
	if job != _last_job:
		_gear.case.visible = luggage and job in [NeighbourPose.ARRIVE, NeighbourPose.LEAVE]
		_gear.can.visible = job == NeighbourPose.WATER
		_gear.broom.visible = job == NeighbourPose.SWEEP
		_gear.hammer.visible = job == NeighbourPose.BUILD
		_gear.rod.visible = job == NeighbourPose.FISH or afloat
		_last_job = job


## Plans can jump when the host changes its mind. Walk the gap instead of popping,
## unless it is too far to be a step.
func _catch_up(at: Vector3, delta: float) -> Vector3:
	if ZipLines.flies(plan) or not _shown.is_finite() or _shown.distance_squared_to(at) > 7.0 ** 2:
		_shown = at
		_catching = Vector3.ZERO
		return at
	# Nobody starts or stops walking in no time.
	_shown = _shown.move_toward(at, _shown.distance_to(at) * (1.0 - exp(-13.0 * delta)) if _shown.distance_squared_to(at) < 0.16 else maxf(4.6, _shown.distance_to(at) * 3.0) * delta)
	_catching = (at - _shown).slide(Vector3.UP)
	return _shown


## The nearest player within a few steps, and a wave for this one when they first come near.
func _look_around(job: String, moving: bool) -> void:
	_eye_on = Vector3.INF
	if job in [NeighbourPose.SLEEP, NeighbourPose.BOAT, NeighbourPose.LEAVE] or world == null or plan.get("minds", false):      # or they have eyes for what they do
		return
	var best := 5.5 ** 2
	for p: Player in world.players.values():
		var head := _in_our_space(world.isles.player_pos(p) + Vector3.UP * (Player.EYE - 0.1))
		var gap := head.distance_squared_to(position)
		if gap < best and not p.asleep:
			best = gap
			_eye_on = head
	var me := world.me
	var my_feet := _in_our_space(me.global_position) if me != null else Vector3.INF
	var near := me != null and my_feet.distance_squared_to(position) < 4.8 ** 2
	if near and not _waved and not moving and job not in [NeighbourPose.SIT, NeighbourPose.FISH, NeighbourPose.AFLOAT]:
		_wave_at = Clock.now
	_waved = near or (_waved and me != null and my_feet.distance_squared_to(position) < 9.0 ** 2)
	_chat_with_neighbour(job, moving)


func _in_our_space(at: Vector3) -> Vector3:
	return deck.to_local(at) if is_instance_valid(deck) else at


## The head of whoever they're looking at, in the world, or nowhere.
func _glance(job: String, moving: bool) -> Vector3:
	if not _eye_on.is_finite() or job in [NeighbourPose.SLEEP, NeighbourPose.BOAT] or moving and _eye_on.distance_squared_to(position) > 3.2 ** 2:
		return Vector3.INF
	return deck.to_global(_eye_on) if is_instance_valid(deck) else _eye_on


## Two neighbours standing together pass the time, one line each in turn, on the shared clock.
func _chat_with_neighbour(job: String, moving: bool) -> void:
	if moving or job != NeighbourPose.VISIT or speech == null or world.me == null \
		or world.me.global_position.distance_squared_to(position) > 11.0 ** 2:
		return
	var names := NeighbourPeople.PEOPLE.keys()
	for other: NeighbourActor in get_parent().get_children().filter(func(n: Node) -> bool: return n is NeighbourActor):
		if other == self or other.plan.is_empty() or other.position.distance_squared_to(position) > 2.3 ** 2:
			continue
		var pose := NeighbourPose.read(other.plan)
		if pose.moving or pose.job not in [NeighbourPose.VISIT, NeighbourPose.WAIT]:
			continue
		var mine := names.find(who)
		var theirs := names.find(other.who)
		var slot := floori((Clock.now + (mine + theirs) * 3.1) / 6.5)
		if slot != _chat_slot and (slot % 2 == 0) == (mine < theirs):
			_chat_slot = slot
			speech.wordless = false
			speech.say(NeighbourWords.line(who, ["idle", "work", "day"][posmod(slot, 3)], "", slot / 3), critter.look, -21.0)
		return
