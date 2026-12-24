class_name Bundles
extends Node
## One of what you hold, put down on the ground for somebody else or for later. A bundle is a
## piece like any other, so the host keeps it, it's saved, and only one of us gets it back:
## what lies in it is written down as what it cost.

const KIND := "bundle"
const PIECES := {KIND: {"name": "Bundle", "slot": "free", "cost": {}, "size": Vector3(0.36, 0.3, 0.36), "small": true}}
const MOST := 99
const BESIDE := 0.8              # this close it goes on the same heap
const AGAIN := 0.14              # holding the key puts down one after another

var base: Base
var _wait := 0.0


func _init() -> void:
	name = "Bundles"


func _physics_process(delta: float) -> void:
	_wait -= delta
	var me := base.world.me
	if me == null or me.frozen or me.asleep or not Controls.block() or not Controls.held("drop") or _wait > 0.0:
		return
	var first := Controls.tapped("drop")
	_wait = 0.35 if first else AGAIN
	var why := put_down(me)
	if why and first:
		me.angler.message.emit(why)


## What's in the paw, or why it stays there.
static func holding(p: Player) -> Array:
	if p.held != "item" or p.held_item.is_empty():
		return ["", "" if p.held == "hand" else "Your tools stay with you"]
	if p.held_item.begins_with("catch:") or p.held_item == "glow_bait":
		return ["", "That stays in your tackle box"]
	if Present.is_one(p.held_item) or p.held_item == SeaPower.POCKET:
		return ["", "Set it down with %s" % Controls.key("use")]
	return [p.held_item, ""]


func put_down(p: Player) -> String:
	var have := holding(p)
	var item: String = have[0]
	if item.is_empty():
		return have[1]
	if p.boat() != null:
		return "It would roll off the boat"
	if p.swimming or base.is_wet(p.global_position + Vector3.UP * 0.2):
		return "It would float away"
	var ahead := Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
	var near := p.global_position + ahead * 0.95
	if heap(item, near) != null:
		if Save.take({item: 1}):
			_ask.rpc_id(1, item, near, p.yaw)
			p.swing()
		return ""
	var spot := _spot(p, ahead)
	if not spot.is_finite():
		return "No room for it here"
	if Save.take({item: 1}):
		_ask.rpc_id(1, item, spot, p.yaw)
		p.swing()
	return ""


func _spot(p: Player, ahead: Vector3) -> Vector3:
	var space := p.get_world_3d().direct_space_state
	for far: float in [0.95, 0.6, 1.3]:
		for turn: float in [0.0, 0.6, -0.6]:
			var at := p.global_position + ahead.rotated(Vector3.UP, turn) * far
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.1, at + Vector3.DOWN * 1.4, p.collision_mask)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y < 0.7:
				continue
			if base.why_not(KIND, Vector3i.ZERO, 0, hit.position, 0.0).is_empty():
				return hit.position
	return Vector3.INF


func heap(item: String, at: Vector3) -> Base.Piece:
	for q: Base.Piece in base.pieces.values():
		if q.kind == KIND and q.data.get("item", "") == item and q.pos.distance_to(at) < BESIDE and int(q.data.build_cost[item]) < MOST:
			return q
	return null


@rpc("any_peer", "reliable", "call_local")
func _ask(item: String, at: Vector3, yaw: float) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var p: Player = base.world.players.get(peer)
	if p == null or not at.is_finite() or not is_finite(yaw) or item.length() > 64 or not Items.LIST.has(item) and not Items.mesh_of(item):
		return
	var why := ""
	if p.frozen or p.asleep or p.global_position.distance_to(at) > 3.0:
		why = "Too far away"
	elif not p.local and base.power.limited(peer, "bundle", 0.08):
		why = "Give it a moment"
	if why.is_empty():
		var q := heap(item, at)
		if q != null:
			var data := q.data.duplicate(true)
			data.build_cost[item] = int(data.build_cost[item]) + 1
			base._set_data.rpc(q.id, data)
			_landed.rpc(q.pos)
			return
		why = base.why_not(KIND, Vector3i.ZERO, 0, at, 0.0)
	if why.is_empty():
		var word: Variant = Net.ask_mods("on_build", [peer, KIND, at])
		why = word if word is String else ""
	if why:
		base._refund.rpc_id(peer, {item: 1}, why)
		return
	var id := base._next_id
	base._next_id += 1
	base._add.rpc(id, KIND, Vector3i.ZERO, 0, at, fposmod(yaw, TAU), {"item": item, "build_cost": {item: 1}}, false)
	_landed.rpc(at)


@rpc("authority", "reliable", "call_local")
func _landed(at: Vector3) -> void:
	Sfx.play_at("pickup", at, -8.0, 0.7)


## Looking at one.
static func hands(h: Hands, p: Base.Piece, go: bool) -> bool:
	var item: String = p.data.get("item", "")
	var cost: Dictionary = p.data.get("build_cost", {})
	h.prompt = "E  Take %s" % Items.list_text(cost)
	if go or Controls.block() and Controls.tapped("hit"):
		if not Save.room_for({item: int(cost.get(item, 0))}):
			h._say("Your pack is full")
		else:
			var why := h.player.world.base.take_down(p.id)
			if why:
				h._say(why)
			h.player.swing()
	return not h.player.building() or go


## Up to three of the thing itself, on a leaf.
static func dress(b: Base, p: Base.Piece) -> void:
	var root := p.node
	for old: Node in p.parts.get("things", []):
		old.queue_free()
	var item: String = p.data.get("item", "")
	var many := mini(3, int(p.data.get("build_cost", {}).get(item, 1)))
	var mesh := Items.mesh_of(item)
	var things: Array = []
	if mesh != null:
		var box := mesh.get_aabb()
		var fit := 0.27 / maxf(box.get_longest_axis_size(), 0.01)
		for i in many:
			var mi := b._mesh(root, mesh)
			mi.scale = Vector3.ONE * fit
			mi.rotation.y = 0.5 + i * 2.1
			var at := Vector3.ZERO if many == 1 else Vector3(0.1, 0, 0).rotated(Vector3.UP, i * TAU / many)
			mi.position = at + Vector3(0, 0.03 - box.position.y * fit, 0) - mi.basis * Vector3(box.get_center().x, 0, box.get_center().z)
			things.append(mi)
	p.parts["things"] = things


static func build(k: MeshKit, kind: String) -> bool:
	if kind != KIND:
		return false
	# A big soft leaf with its rim turned up a little.
	k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.018, 0), 0.17, 0.2, 14, Color("7fae5e"))
	k.rod(Vector3(0, 0.018, 0), Vector3(0, 0.024, 0), 0.2, 0.185, 14, Color("93c06c"))
	return true
