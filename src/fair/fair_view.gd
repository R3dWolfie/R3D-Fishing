class_name FairView
extends ScoopView
## Draws whoever comes to the wheel and to the cabinets. They swim, walk and drip as at the ice cream
## counter. In an acorn they sit where it is right now, and their swim ring waits on a post.

const TOSS := 0.7

var _posted := {}                   # swimmer id -> {node, at, from, up}: their ring on its way to the post, or on it
var _waves := {}


func reset() -> void:
	super()
	for row: Dictionary in _posted.values():
		if is_instance_valid(row.node):
			row.node.queue_free()
	_posted.clear()
	_waves.clear()


func changed(id: int, row: Dictionary) -> void:
	super(id, row)
	if Net.dedicated:
		return
	if row.is_empty() or not _rings.has(id):
		if _posted.has(id):
			_posted[id].node.queue_free()
			_posted.erase(id)
		_waves.erase(id)
		return
	var off: bool = row.phase in FairCrowd.OURS and int(row.seat) >= 0
	if off and not _posted.has(id):
		var node := _drawn(self, (_rings[id] as MeshInstance3D).mesh, Critter.felt())
		_posted[id] = {"node": node, "at": Clock.now, "bar": row.bar, "up": true}
	elif not off and _posted.has(id) and _posted[id].up:
		_posted[id].up = false
		_posted[id].at = Clock.now


## The counters have parts to draw here, and ours do that themselves.
func _dress_bar(_p: Base.Piece) -> void:
	pass


func _dress(id: int, v: Dictionary) -> void:
	var wants: bool = v.phase == "queue" and not String(v.want).is_empty()
	if _bubbles.has(id) and not wants:
		_bubbles[id].root.queue_free()
		_bubbles.erase(id)
	if wants and not _bubbles.has(id):
		var root := Node3D.new()
		add_child(root)
		_drawn(root, CafeLooks.bubble(), null, false)
		var pic := _drawn(root, WheelLooks.small() if v.want == "ride" else ArcadeLooks.stick(), null, false)
		var box := pic.mesh.get_aabb()
		var k := 0.335 / maxf(box.get_longest_axis_size(), 0.01)
		pic.scale = Vector3(k, k, k * 0.35)
		pic.position = Vector3(0, 0, 0.055) - box.get_center() * pic.scale
		root.scale = Vector3.ONE * 0.01
		root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		root.set_meta("pic", pic)
		_bubbles[id] = {"root": root, "item": v.want}


func liked(id: int, n: int) -> void:
	if not Net.dedicated and actors.has(id) and n > 0:
		scoop.world.cafe.view.burst(actors[id].position + Vector3.UP * 1.25, n + 1)


func _process(delta: float) -> void:
	super(delta)
	if Net.dedicated or not Net.active or scoop.world.me == null:
		return
	_post()
	_busy_paws()


## Everybody who isn't one of our swimmers: players at a cabinet or at the small wheel of an acorn,
## and guests of the restaurant who stopped for a game.
func _busy_paws() -> void:
	var fair: Fair = scoop.world.fair
	for id: int in fair.arcade.sessions:
		var p: Base.Piece = scoop.world.base.pieces.get(id)
		var who: Array = fair.arcade.sessions[id].who
		for slot in who.size() if p != null else 0:
			var c: Critter
			if who[slot].has("peer"):
				var player: Player = scoop.world.players.get(who[slot].peer)
				c = Sweet.body_of(player) if player != null else null
			elif String(who[slot].get("visit", "")).begins_with("v"):
				var v: Dictionary = scoop.world.cafe.visits.get(String(who[slot].visit).to_int(), {})
				var actor: NeighbourActor = scoop.world.cafe.view._body(v) if not v.is_empty() else null
				c = actor.critter if actor != null else null
			if c != null:
				ArcadeLooks.paws_on(fair.arcade, c, p, slot)
	for w: Base.Piece in fair.pieces(FairData.WHEEL):
		if w.data.get("low", false) and FairWheel.at_deck(w) < 0:
			for row: Array in fair.wheel.riders(w):
				var player: Player = scoop.world.players.get(row[1])
				if player != null:
					WheelLooks.paws_on(Sweet.body_of(player), w, row[0])


## Rings fly to the post and lie on each other there, and fly back.
func _post() -> void:
	var high := {}
	for id: int in _posted.keys():
		var row: Dictionary = _posted[id]
		var p: Base.Piece = scoop.world.base.pieces.get(row.bar)
		var actor: NeighbourActor = actors.get(id)
		if p == null or actor == null or actor.critter == null:
			row.node.queue_free()
			_posted.erase(id)
			if _rings.has(id):
				_rings[id].show()
			continue
		var n: int = high.get(row.bar, 0)
		high[row.bar] = n + 1
		var there := FairWheel.out(p, WheelLooks.POST + Vector3.UP * (0.16 + 0.235 * (n % 7)))
		var t := clampf((Clock.now - float(row.at)) / TOSS, 0.0, 1.0)
		var body := actor.position + Vector3.UP * 0.34
		var a := body if row.up else there
		var b := there if row.up else body
		var node: MeshInstance3D = row.node
		node.position = a.lerp(b, smoothstep(0.0, 1.0, t)) + Vector3.UP * 5.2 * t * (1.0 - t)
		node.rotation = Vector3(sin(t * PI) * 0.7, t * 4.0, 0)
		node.scale = Vector3.ONE * (1.0 if not row.up and t > 0.99 else lerpf(0.83, 0.80, t))
		_rings[id].visible = not row.up and t >= 1.0
		if not row.up and t >= 1.0:
			node.queue_free()
			_posted.erase(id)


func _swim(id: int, actor: NeighbourActor, v: Dictionary, cam: Camera3D, delta: float) -> void:
	var ours: bool = v.phase in FairCrowd.OURS
	if not ours or v.phase == "playing":
		super(id, actor, v, cam, delta)
		if v.phase != "playing":
			return
	var c := actor.critter
	var p: Base.Piece = scoop.world.base.pieces.get(v.bar)
	if p == null:
		return
	if v.phase == "playing":
		if NeighbourPose.finished(v.plan):
			actor.rotation.y = p.yaw
			ArcadeLooks.paws_on(scoop.world.fair.arcade, c, p, int(v.slot))
		return
	_drip(id, actor, false)
	c.rotation = Vector3.ZERO
	if v.phase == "boarding":
		return
	# In their acorn, wherever that is now.
	actor.position = FairWheel.seat(p, int(v.seat))
	actor.rotation.y = p.yaw + PI
	ClosePose.feet_out(c)
	if p.data.get("low", false) and FairWheel.at_deck(p) < 0:
		WheelLooks.paws_on(c, p, int(v.seat))
		return
	# Up there they look about, and wave at whoever is down below.
	var up := (actor.position.y - p.pos.y) / (FairWheel.HUB.y + FairWheel.R)
	if up > 0.62 and Clock.now > float(_waves.get(id, 0.0)):
		_waves[id] = Clock.now + randf_range(4.0, 9.0)
		c.greet()
