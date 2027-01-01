class_name PrintShopView
extends Node3D
## Draws whoever comes to the print shop on this computer: their body, what they'd like in a bubble, the print in their
## paws and how they look at it. And the print and the apron of whoever works there.

const NEAR := 56.0
const LOOK_EVERY := 0.25
const HOLD := Vector3(0, 0.60, -0.44)

var shop: PrintShop
var actors := {}                    # visit id -> their body, for people from outside
var _bubbles := {}                  # visit id -> {root, key}
var _held := {}                     # visit id -> MeshInstance3D
var _aprons := {}                   # home id -> {root, item}
var _took := {}                     # visit id -> when they reached out
var _slow := 0.0


func _ready() -> void:
	process_priority = 63              # after the bodies have moved: paws come last


func reset() -> void:
	for n: Node in actors.values() + _held.values():
		if is_instance_valid(n):
			n.queue_free()
	for row: Dictionary in _bubbles.values() + _aprons.values():
		if is_instance_valid(row.root):
			row.root.queue_free()
	for list: Dictionary in [actors, _held, _bubbles, _aprons, _took]:
		list.clear()


func _body(v: Dictionary) -> NeighbourActor:
	return shop.world.neighbours.actors.get(v.home) if int(v.get("home", 0)) > 0 else actors.get(v.id)


# ------------------------------------------------------------------ news from the host

func changed(id: int, row: Dictionary) -> void:
	if Net.dedicated:
		return
	if row.is_empty():
		if actors.has(id):
			actors[id].queue_free()
		if _bubbles.has(id):
			_bubbles[id].root.queue_free()
		if _held.has(id) and is_instance_valid(_held[id]):
			_held[id].queue_free()
		for list: Dictionary in [actors, _bubbles, _held, _took]:
			list.erase(id)
		return
	if int(row.home) == 0:
		var actor: NeighbourActor = actors.get(id)
		if actor == null:
			actor = NeighbourActor.new()
			actor.who = row.who
			actor.look = CafePeople.look(row.who)
			actor.world = shop.world
			actor.luggage = false
			actor.plan = row.plan
			actor.position = NeighbourPose.read(row.plan).at
			add_child(actor)
			actors[id] = actor
		actor.plan = row.plan
	var body := _body(row)
	if not String(row.got).is_empty() and not _held.has(id) and body != null and body.critter != null:
		var root := Node3D.new()
		body.critter.sway.add_child(root)
		root.position = HOLD
		if row.kind == "big":
			var box := PrintCounter._part(root, PrintCounter.box_mesh())
			box.scale = Vector3.ONE * 0.95
			box.position.y = -0.08
			for i in 3:
				PrintCounter.stand(root, row.got, 0.15, Vector3(-0.12 + 0.12 * i, -0.05, 0.02 * (i % 2)), 0.5 * i)
		else:
			PrintCounter.stand(root, row.got, 0.36, Vector3(0, -0.12, 0), 0.0)
		_held[id] = root


func says(id: int, words: String) -> void:
	var v: Dictionary = shop.visits.get(id, {})
	if Net.dedicated or v.is_empty() or shop.world.me == null:
		return
	var actor := _body(v)
	if actor != null and shop.world.me.global_position.distance_squared_to(actor.global_position) < 13.0 ** 2:
		actor.speak(words)


func sold(id: int, item: String) -> void:
	var v: Dictionary = shop.visits.get(id, {})
	if Net.dedicated or v.is_empty() or _body(v) == null:
		return
	var at := _body(v).position
	shop.world.cafe.view.burst(at + Vector3.UP * 1.25, int(PrintData.read(item).stars) + 1)
	Sfx.play_at("coin", at, -10.0, 1.05, 18.0)
	Sfx.play_at("cafe_bell", at, -14.0, 1.35, 18.0)


func news(words: String, at: Vector3) -> void:
	if not Net.dedicated and shop.world.me != null and shop.world.me.global_position.distance_to(at) < 90.0:
		shop.world.cafe.stock.side.emit(words)


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if Net.dedicated or not Net.active or shop.world.me == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_slow -= delta
	if _slow <= 0.0:
		_slow = LOOK_EVERY
		for id: int in actors:
			actors[id].show_near(NeighbourPose.read(actors[id].plan).at.distance_squared_to(cam.global_position) < NEAR * NEAR)
		_look_for_helpers()
	for v: Dictionary in shop.visits.values():
		var actor := _body(v)
		if actor != null and actor.critter != null and actor.visible:
			_perform(actor, v, cam)
	for home: int in _aprons:
		var actor: NeighbourActor = shop.world.neighbours.actors.get(home)
		if actor == null or actor.critter == null or not actor.visible:
			continue
		if not String(_aprons[home].item).is_empty():
			_hold(actor.critter, _aprons[home].root, 0.17)
		else:
			_hand_over(actor)


## Both paws at the sides of what they carry.
func _hold(c: Critter, root: Node3D, wide: float) -> void:
	for i in 2:
		ClosePose.arm_to(c, i, root.global_transform * Vector3((i * 2 - 1) * wide, -0.02, 0.04), 1.0)


## Behind the counter while somebody takes theirs: a paw goes out to them.
func _hand_over(actor: NeighbourActor) -> void:
	for v: Dictionary in shop.visits.values():
		var body := _body(v)
		if v.phase != "taking" or body == null or body.position.distance_squared_to(actor.position) > 2.6 ** 2:
			continue
		var on := smoothstep(0.0, 0.35, Clock.now - float(_took.get_or_add(v.id, Clock.now)))
		ClosePose.arm_to(actor.critter, 1, actor.position.lerp(body.position, 0.42) + Vector3.UP * 0.98, on)
		return


func _perform(actor: NeighbourActor, v: Dictionary, cam: Camera3D) -> void:
	var c := actor.critter
	var t := Clock.now + float(int(v.id) % 17) * 1.31
	shop.world.cafe.view._swim_down(actor, v)
	if _held.has(v.id):
		# Held up to have a look, turned about, and a small wiggle.
		var since := Clock.now - float(v.at)
		var up: float = smoothstep(0.7, 1.4, since) * (1.0 - smoothstep(4.3, 5.0, since)) if v.phase == "holding" and v.kind != "big" else 0.0
		_held[v.id].position = HOLD + Vector3(0, 0.26 * up, -0.07 * up)
		_held[v.id].rotation.y = sin(since * 1.6) * 0.9 * up
		c.head.rotation.x = -0.10 * up
		c.rotation.z = sin(t * 8.0) * 0.05 * up
		_hold(c, _held[v.id], 0.21 if v.kind == "big" else 0.17)
	elif v.phase == "taking":
		var p: Base.Piece = shop.world.base.pieces.get(v.shop)
		if p != null:
			ClosePose.arm_to(c, 1, actor.position.lerp(p.pos, 0.55) + Vector3.UP * 0.98, 1.0)
	elif v.kind == "claw" and v.phase == "playing":
		shop.world.claw.view.perform(actor, v)
	elif v.phase in ["asking", "looking"]:
		c.head.rotation.x = 0.06 * sin(t * 2.0)
	var slip := shop.slip_of(v)
	_bubble(v, slip if v.phase in ["asking", "waiting"] and String(v.got).is_empty() else {})
	if _bubbles.has(v.id):
		var root: Node3D = _bubbles[v.id].root
		root.position = c.head.global_position + Vector3(0, (1.34 if CafePeople.look(v.who).get("animal", "") == "rabbit" else 1.10) + 0.02 * sin(t * 1.7), 0)
		var to := cam.global_position - root.position
		root.rotation.y = atan2(to.x, to.z)
		root.visible = to.length_squared() < 24.0 ** 2 and not Controls.clean and not (actor.speech != null and actor.speech.bubble != null and actor.speech.bubble.visible and actor.speech.voicing())


## What they'd like, over their head.
func _bubble(v: Dictionary, slip: Dictionary) -> void:
	var key := PrintData.id(slip.model, 1, slip.colors) if not slip.is_empty() else ""
	if _bubbles.get(v.id, {}).get("key", "") == key:
		return
	if _bubbles.has(v.id):
		_bubbles[v.id].root.queue_free()
		_bubbles.erase(v.id)
	if key.is_empty():
		return
	var root := Node3D.new()
	add_child(root)
	PrintCounter._part(root, CafeLooks.bubble()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	PrintCounter.picture(root, key, 0.32, Vector3(0, 0, 0.03))
	root.scale = Vector3.ONE * 0.01
	root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bubbles[v.id] = {"root": root, "key": key}


## Whoever works here wears an apron and carries what they took off a printer.
func _look_for_helpers() -> void:
	var on := {}
	for p: Base.Piece in shop.world.neighbours.rooms.kinds.get(PrintData.COUNTER, []):
		var row: Dictionary = p.data.get("hired", {})
		var actor: NeighbourActor = shop.world.neighbours.actors.get(int(row.get("home", 0)))
		if actor != null and actor.critter != null and actor.plan.get("shop", false):
			on[int(row.home)] = str(row.get("print", {}).get("item", ""))
	for home: int in on:
		var actor: NeighbourActor = shop.world.neighbours.actors[home]
		if not _aprons.has(home) or not is_instance_valid(_aprons[home].root):
			var root := Node3D.new()
			actor.critter.sway.add_child(root)
			root.position = HOLD
			_aprons[home] = {"root": root, "item": ""}
			actor.critter.dress(CafePeople.apron(actor.who))
		var had: Dictionary = _aprons[home]
		if had.item != on[home]:
			had.item = on[home]
			UiKit.clear(had.root)
			if not String(had.item).is_empty():
				PrintCounter.stand(had.root, had.item, 0.30, Vector3(0, -0.10, 0))
	for home: int in _aprons.keys():
		if not on.has(home):
			if is_instance_valid(_aprons[home].root):
				_aprons[home].root.queue_free()
			_aprons.erase(home)
			var actor: NeighbourActor = shop.world.neighbours.actors.get(home)
			if actor != null and actor.critter != null:
				actor.critter.dress(NeighbourPeople.outfit(actor.who))
