class_name DeliveryView
extends Node3D
## Draws the delivery boat on this computer. The host sent where it goes and when, nothing in between.

const FAR := 95.0
const HOP := 0.75                  # seconds one parcel is in the air
const NEAR := 17.0                 # from further away nothing is thrown over

var delivery: Delivery
var _boat: Node3D
var _who: Critter
var _speech: Speech
var _oars: Array[MeshInstance3D] = []
var _parcels: Array[MeshInstance3D] = []


func reset() -> void:
	if _boat != null:
		_boat.queue_free()
	_boat = null
	_oars.clear()
	_parcels.clear()


func changed() -> void:
	if Net.dedicated:
		return
	if delivery.boat.is_empty():
		reset()
	elif _boat == null:
		_launch()


func _drawn(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Scenery.material()
	parent.add_child(m)
	return m


func _launch() -> void:
	_boat = Node3D.new()
	add_child(_boat)
	_drawn(_boat, DeliveryLooks.boat())
	_drawn(_boat, DeliveryLooks.lamp())
	for i in 2:
		var oar := NeighbourLooks.prop("oar")
		oar.scale = Vector3.ONE * 1.1
		_boat.add_child(oar)
		_oars.append(oar)
	for i in DeliveryLooks.PARCELS.size():
		_parcels.append(_drawn(_boat, DeliveryLooks.parcel(i)))
	_who = Critter.new()
	_who.look = DeliveryLooks.skipper()
	_who.scale = Vector3.ONE * 0.88
	_who.world_animation = true
	_who.animation_offset = 1.9
	_who.process_priority = 20
	_who.sitting = true
	_who.position = DeliveryLooks.SEAT - Vector3.UP * 0.24
	_boat.add_child(_who)
	_speech = Speech.new()
	_speech.compact = true
	_speech.head = _who.head
	_speech.critter = _who
	_boat.add_child(_speech)
	_process(0.0)


func _process(delta: float) -> void:
	if _boat == null or delivery.boat.is_empty() or delivery.world.me == null:
		return
	var row := delivery.boat
	var pose := NeighbourPose.read(row.plan)
	var times: PackedFloat32Array = row.plan.times
	var gone := NeighbourPose.elapsed(row.plan)
	var t := Clock.now
	var at: Vector3 = pose.at
	var out: Vector3 = row.out
	var along: Vector3 = row.along
	var travel: Vector3 = ((row.sea as Vector3) - row.dock) * (1.0 if row.phase == "out" else -1.0)
	var yaw_go := atan2(-travel.x, -travel.z)
	var yaw_dock := atan2(along.x, along.z)
	var turned := smoothstep(6.0, 0.5, times[-1] - gone) if row.phase == "in" else (1.0 if row.phase == "moored" else 1.0 - smoothstep(0.5, 5.5, gone))
	var cam := get_viewport().get_camera_3d()
	_boat.visible = cam != null and cam.global_position.distance_squared_to(at) < FAR * FAR
	_boat.position = Vector3(at.x, Ocean.rides(at.x, at.z) * (0.8 if Ocean.level.x > -0.5 else 1.0) + DeliveryLooks.DRAFT, at.z)
	_boat.rotation = Vector3(sin(t * 1.2) * 0.022, lerp_angle(yaw_go, yaw_dock, turned), sin(t * 1.5) * 0.034)
	if not _boat.visible:
		return
	var moving: bool = pose.moving
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		if moving:
			_oars[i].position = Vector3(side * 1.02, 0.70, 0.22)
			_oars[i].rotation = Vector3(0.30 + cos(t * 2.7) * 0.24, side * (1.35 + sin(t * 2.7) * 0.42), 0)
		else:
			_oars[i].position = Vector3(side * 0.74, 0.66, 0.05)
			_oars[i].rotation = Vector3(0.02, side * 0.10, 0)
	_who.working = -0.45 + 0.30 * sin(t * 2.7) if moving else 0.0
	_who.wave = Vector2(-0.45 + 0.22 * sin(t * 2.7), 0.0) if moving else Vector2.ZERO
	var since := t - float(row.since)
	if row.phase == "moored" and since < 2.2:
		_who.wave = Vector2(-1.5, -0.3 + 0.32 * sin(t * 11.0))
	var to := _boat.global_transform.affine_inverse() * delivery.world.me.eye() - _who.position
	var look := clampf(atan2(-to.x, -to.z), -1.1, 1.1) if not moving and to.length_squared() < 64.0 else 0.0
	_who.head.rotation.y = lerp_angle(_who.head.rotation.y, look, 1.0 - exp(-4.0 * delta))
	_stow(row, since)


## Parcels hop over from the crate one after another, and lie there until the boat is gone.
func _stow(row: Dictionary, since: float) -> void:
	var p: Base.Piece = delivery.world.base.pieces.get(row.crate)
	var hops: bool = row.phase == "moored" and row.has("loaded") and p != null and p.pos.y > -0.5 and p.pos.distance_to(row.dock) < NEAR
	var n := _parcels.size() if row.full else 0
	for i in _parcels.size():
		var spot: Array = DeliveryLooks.PARCELS[i]
		var go := clampf((since - DeliveryData.LOAD - i * 0.30) / HOP, 0.0, 1.0) if hops else 1.0
		_parcels[i].visible = i < n and go > 0.0
		if not _parcels[i].visible:
			continue
		var at: Vector3 = spot[0]
		if go < 1.0:
			var from := _boat.global_transform.affine_inverse() * (p.pos + Vector3.UP * 0.9)
			at = from.lerp(at, go) + Vector3.UP * 1.5 * sin(PI * go)
		_parcels[i].position = at
		_parcels[i].scale = Vector3.ONE * float(spot[1])
		_parcels[i].rotation = Vector3(0, float(spot[2]) + go * TAU, 0)


func _by() -> float:
	return delivery.world.me.global_position.distance_to(delivery.boat.dock) if delivery.world.me != null and not delivery.boat.is_empty() else INF


func bell(sum: int) -> void:
	if Net.dedicated or _by() > 60.0:
		return
	Sfx.play_at("market_bell", delivery.boat.dock + Vector3.UP * 1.5, -6.0, 1.28, 46.0)
	delivery.world.cafe.stock.side.emit("The delivery boat is back with $%d" % sum if sum > 0 else "The delivery boat is here")


func says(words: String) -> void:
	if _speech != null and is_instance_valid(_speech) and _boat != null and _by() < 14.0:
		_speech.say(words, _who.look, -14.0)
