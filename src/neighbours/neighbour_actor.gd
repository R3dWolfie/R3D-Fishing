class_name NeighbourActor
extends Node3D

var who: String
var world: World
var plan: Dictionary
var critter: Critter
var speech: Speech
var _boat: MeshInstance3D
var _oars: Array[MeshInstance3D] = []
var _gear := {}
var _boat_case: MeshInstance3D
var _last_job := ""


func _ready() -> void:
	if Net.dedicated:
		set_process(false)
		return
	critter = Critter.new()
	critter.look = NeighbourPeople.outfit(who)
	critter.scale = Vector3.ONE * 0.83
	critter.world_animation = true
	critter.animation_offset = float(NeighbourPeople.PEOPLE.keys().find(who)) * 0.83
	add_child(critter)
	speech = Speech.new()
	speech.compact = true
	speech.head = critter.head
	speech.critter = critter
	add_child(speech)
	var row: Dictionary = NeighbourPeople.PEOPLE[who]
	for key: String in ["case", "can", "broom", "rod"]:
		var gear := NeighbourLooks.prop(key, row.dye if key == "case" else 0)
		critter.hand.add_child(gear)
		gear.hide()
		_gear[key] = gear
	_boat = NeighbourLooks.prop("boat")
	add_child(_boat)
	_boat_case = NeighbourLooks.prop("case", row.dye)
	_boat_case.position = Vector3(0.17, 0.58, 0.88)
	_boat_case.rotation.y = 0.42
	_boat.add_child(_boat_case)
	for i in 2:
		var oar := NeighbourLooks.prop("oar")
		_boat.add_child(oar)
		_oars.append(oar)
	_boat.hide()


func show_near(near: bool) -> void:
	if critter == null or near == visible:
		return
	visible = near
	set_process(near)
	critter.set_process(near)


func speak(words: String) -> void:
	if speech != null:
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
	if rowing:
		at.y += sin(Clock.now * 2.2) * 0.065
		height = 0.32
	position = at
	rotation.y = lerp_angle(rotation.y, turn, 1.0 - exp(-9.0 * delta))
	_boat.visible = rowing
	if rowing:
		_boat.rotation.z = sin(Clock.now * 2.2) * 0.062
		_boat.rotation.x = sin(Clock.now * 1.58) * 0.043
		for i in 2:
			var sign_ := -1.0 if i == 0 else 1.0
			var cycle := sin(Clock.now * 3.25)
			var lift := cos(Clock.now * 3.25)
			_oars[i].position = Vector3(sign_ * 0.63, 0.46, -0.18)
			_oars[i].rotation = Vector3(0.25 + lift * 0.29, sign_ * (1.39 + cycle * 0.47), 0)
	critter.position.y = height
	critter.pace = 3.4 if pose.moving and not rowing else 0.0
	critter.sitting = sitting or rowing
	critter.asleep = sleeping
	var small := sin(Clock.now * 2.8)
	critter.working = 0.34 + small * 0.26 if job in [NeighbourPose.WATER, NeighbourPose.SWEEP] else (0.45 if job == NeighbourPose.FISH else 0.0)
	if rowing:
		critter.working = 0.35 + 0.44 * sin(Clock.now * 3.25)
	var stretch := sin(Clock.now * 1.8) * 0.32 + 0.52
	critter.wave = Vector2(stretch, 0.36) if job == NeighbourPose.STRETCH else (Vector2(0.31, 0.13) if job == NeighbourPose.FIRE else Vector2.ZERO)
	if rowing:
		critter.wave = Vector2(critter.working * 0.62, -0.21)
	if job == NeighbourPose.FISH:
		_gear.rod.rotation.z = sin(Clock.now * 1.38) * 0.13
	if job != _last_job:
		_gear.case.visible = job in [NeighbourPose.ARRIVE, NeighbourPose.LEAVE]
		_gear.can.visible = job == NeighbourPose.WATER
		_gear.broom.visible = job == NeighbourPose.SWEEP
		_gear.rod.visible = job == NeighbourPose.FISH
		_last_job = job
