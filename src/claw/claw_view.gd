class_name ClawView
extends Node3D
## Draws the claw machine on this computer: the claw on its rails, what lies in it, the thing on its way, lights, and
## whoever stands in front of it with a paw on the stick.

const NEAR := 30.0
const THINGS := 20.0
const LOOK_EVERY := 0.3

var claw: ClawMachine
var _rows := {}
var _slow := 0.0
var _seen := {}                      # peer -> where their claw is, and when we heard
var _felt := {}                      # visit -> [how it went, when]
var _leans := {}                     # Critter -> the frame they last leaned in


func _ready() -> void:
	process_priority = 64


func reset() -> void:
	_rows.clear()
	_seen.clear()
	_felt.clear()
	_leans.clear()


func busy(peer: int) -> bool:
	var had: Array = _seen.get(peer, [])
	return had.size() == 2 and absf(Clock.now - float(had[1])) < 0.6


func stick_at(p: Base.Piece) -> Vector3:
	return p.parts.stick.global_transform * Vector3(0, 0.135, 0.01) if p != null and p.parts.has("stick") else Vector3.INF


# ------------------------------------------------------------------ putting it together

func furnish(p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var base := claw.world.base
	base._mesh(root, ClawLooks.cached("body", ClawLooks.body))
	base._mesh(root, ClawLooks.cached("crab", ClawLooks.crab))
	p.parts["bulbs"] = base._mesh(root, ClawLooks.cached("bulbs", ClawLooks.bulbs), LivelyLooks.lamps())
	var panes := base._mesh(root, ClawLooks.cached("panes", ClawLooks.panes), ClawLooks.glass())
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.parts["stick"] = base._mesh(root, ClawLooks.cached("stick", ClawLooks.stick))
	p.parts.stick.position = ClawLooks.STICK
	for part: String in ["bar", "trolley", "cable"]:
		p.parts[part] = base._mesh(root, ClawLooks.cached(part, Callable(ClawLooks, part)))
	p.parts["claw"] = base._mesh(root, ClawLooks.cached("claw", ClawLooks.claw_body))
	var fingers: Array = []
	for i in 3:
		fingers.append(base._mesh(p.parts.claw, ClawLooks.cached("finger", ClawLooks.finger)))
		fingers[i].position = ClawLooks.finger_at(i)
	p.parts["fingers"] = fingers
	p.parts["glow"] = base._glow(root, Vector3(0, 1.26, 0.12), Color("fff0cf"), 2.3, 0.9)
	p.parts.glow.light_specular = 0.2
	var things := Node3D.new()
	root.add_child(things)
	p.parts["things"] = things
	p.parts["things_was"] = []
	p.parts["lit_now"] = 0.0
	base._block(body, Vector3(0, 0.30, 0.02), Vector3(1.24, 0.60, 1.0))
	base._block(body, Vector3(0, 1.10, 0), Vector3(1.20, 1.0, 0.92))
	_place(p, {"at": ClawData.HOME, "low": 0.0, "open": 0.3, "holds": false, "falls": -1.0}, Vector2.ZERO)


## What lies in it. Only the places that changed are made again.
func dress(p: Base.Piece) -> void:
	if Net.dedicated or not p.parts.has("things"):
		return
	var list := ClawData.slots(p)
	var was: Array = p.parts.things_was
	while was.size() < ClawData.MOST:
		was.append(["", null])
	for i in ClawData.MOST:
		var item: String = list[i].get("item", "")
		var key := "%s %.2f" % [item, float(list[i].get("r", 0.0))] if not item.is_empty() else ""
		if was[i][0] == key:
			continue
		if was[i][1] != null and is_instance_valid(was[i][1]):
			was[i][1].queue_free()
		was[i] = [key, null]
		if item.is_empty():
			continue
		var holder := Node3D.new()
		p.parts.things.add_child(holder)
		var m := PrintCounter.stand(holder, item, ClawData.SIZE, Vector3.ZERO, float(list[i].r))
		Settings.draw_until(m, THINGS)
		was[i][1] = holder
		_lay(holder, i)
	_slow = 0.0


func _lay(holder: Node3D, i: int) -> void:
	var at := ClawData.spot(i)
	holder.transform = Transform3D(Basis.from_euler(Vector3(0.10 * sin(i * 2.1), 0, 0.12 * sin(i * 3.7))), Vector3(at.x, ClawData.FLOOR, at.y))


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if Net.dedicated or not Net.active or claw.world.me == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_slow -= delta
	if _slow <= 0.0:
		_slow = LOOK_EVERY
		_look_around(cam.global_position)
	for c: Variant in _leans.keys():             # who is done stands up straight again
		if not is_instance_valid(c):
			_leans.erase(c)
		elif Engine.get_process_frames() > int(_leans[c]) + 1:
			c.rotation = Vector3.ZERO
			_leans.erase(c)
	for id: int in _rows:
		var p: Base.Piece = claw.world.base.pieces.get(id)
		if p != null and p.parts.has("claw") and is_instance_valid(p.parts.claw):
			_live(p, _rows[id], delta)


func _look_around(eye: Vector3) -> void:
	claw.world.neighbours.rooms.index()
	var seen := {}
	for p: Base.Piece in claw.world.neighbours.rooms.kinds.get(ClawData.KIND, []):
		if p.node != null and p.parts.has("claw") and p.pos.distance_to(eye) < NEAR:
			seen[p.id] = true
			if not _rows.has(p.id):
				_rows[p.id] = {"at": ClawData.HOME, "was": ClawData.HOME, "sway": Vector2.ZERO, "sway_v": Vector2.ZERO, "last": Vector2.ZERO, "low": 0.0, "open": 0.3, "sound": 0.0, "beat": "", "held": null}
	for id: int in _rows.keys():
		if not seen.has(id):
			_rows.erase(id)


func _live(p: Base.Piece, row: Dictionary, delta: float) -> void:
	var lit: bool = p.data.get("lit", false)
	p.parts.lit_now = move_toward(float(p.parts.lit_now), float(lit), delta * 2.5)
	var much := smoothstep(0.0, 1.0, float(p.parts.lit_now))
	p.parts.glow.visible = much > 0.01
	p.parts.glow.light_energy = 0.9 * much
	p.parts.bulbs.set_instance_shader_parameter("lit", 0.15 + 0.85 * much)
	var play := ClawData.play(p)
	var pose := {"at": ClawData.HOME, "low": 0.0, "open": 0.3, "holds": false, "falls": -1.0}
	var mine := claw.hands.using(p.id)
	var swings := true
	if mine:
		pose.at = claw.hands.at
		pose.open = 1.0
	elif play.get("phase", "") == "move":
		var had: Array = _seen.get(int(play.who), [])
		pose.at = had[0] if had.size() == 2 else ClawData.HOME
		pose.open = 1.0
	elif play.get("phase", "") == "drop":
		pose = ClawRules.pose(play, Clock.now)
		swings = float(pose.low) < 0.05
	# It goes where it should be, never with a jump.
	var was: Vector2 = row.at
	var quick := 40.0 if mine or play.get("phase", "") == "drop" else 9.0
	row.at = was.lerp(pose.at, 1.0 - exp(-quick * delta)) if was.distance_to(pose.at) > 0.0005 else pose.at
	row.low = lerpf(row.low, pose.low, 1.0 - exp(-24.0 * delta))
	row.open = lerpf(row.open, pose.open, 1.0 - exp(-18.0 * delta))
	var push: Vector2 = (row.at - was) / maxf(delta, 0.001)
	if mine:
		row.sway = claw.hands.sway
	else:
		var step := minf(delta, 0.03)
		row.sway_v += (-row.sway * 62.0 - row.sway_v * (2.6 if swings else 14.0)) * step - (push - row.last) * 0.8
		row.sway = ((row.sway as Vector2) + row.sway_v * step).limit_length(ClawData.SWAY)
	row.last = push
	_place(p, {"at": row.at, "low": row.low, "open": row.open}, row.sway)
	_thing(p, play, pose)
	# The stick leans the way it goes.
	var lean := (claw.hands.aim - claw.hands.at).limit_length(0.1) * 4.0 if mine else push.limit_length(0.5) * 0.7
	if play.get("phase", "") == "drop" and Clock.now > float(play.at) + float(play.get("go", 0.0)):
		lean = Vector2.ZERO
	p.parts.stick.basis = p.parts.stick.basis.slerp(Basis.from_euler(Vector3(lean.y, 0, -lean.x)), 1.0 - exp(-12.0 * delta)).orthonormalized()
	if play.get("phase", "") == "move" and not mine and int(play.who) > 0:
		var who: Player = claw.world.players.get(int(play.who))
		if who != null and not who.local and who._critter != null:
			ClosePose.arm_to(who._critter, 1, stick_at(p), 1.0)
	_sounds(p, row, play, pose, push.length(), delta)


func _place(p: Base.Piece, at: Dictionary, sway: Vector2) -> void:
	var top := Vector3(at.at.x, ClawLooks.RAIL, at.at.y)
	p.parts.bar.position = Vector3(top.x, top.y, 0)
	p.parts.trolley.position = top
	var tip := Vector3(top.x + sway.x, lerpf(ClawLooks.HANG, ClawLooks.LOW, at.low), top.z + sway.y)
	var from := tip + Vector3(0, 0.195, 0)
	p.parts.cable.transform = Transform3D(Basis(Quaternion(Vector3.UP, (top - from).normalized())) * Basis.from_scale(Vector3(1, top.distance_to(from), 1)), from)
	p.parts.claw.transform = Transform3D(Basis.from_euler(Vector3(sway.y * -3.0, 0, sway.x * 3.0)), tip)
	for i in 3:
		p.parts.fingers[i].basis = ClawLooks.finger_turn(i, at.open)


## The thing it has hold of, or that's falling.
func _thing(p: Base.Piece, play: Dictionary, pose: Dictionary) -> void:
	var was: Array = p.parts.things_was
	for i: int in was.size():
		if was[i][1] != null and is_instance_valid(was[i][1]) and (play.get("phase", "") != "drop" or i != int(play.hit)):
			_lay(was[i][1], i)
	if play.get("phase", "") != "drop" or int(play.hit) < 0 or int(play.hit) >= was.size() or was[play.hit][1] == null or not is_instance_valid(was[play.hit][1]):
		return
	var holder: Node3D = was[play.hit][1]
	var claw_at: Vector3 = p.parts.claw.position
	var tall := 0.135
	if pose.holds:
		holder.transform = Transform3D(p.parts.claw.basis * Basis(Vector3.BACK, 0.12 * sin(Clock.now * 7.0) * (1.0 - pose.low)), claw_at + Vector3(0, 0.02 - tall, 0))
		holder.position.y = maxf(holder.position.y, ClawData.FLOOR)
	elif float(pose.falls) >= 0.0:
		var t: float = pose.falls
		var win: bool = play.out == "win"
		var from := ClawRules.carried(Vector2(play.x, play.z), 1.0 if win else float(play.slip))
		var far := 1.0 if win else float(play.slip)
		var high := lerpf(ClawLooks.LOW, ClawLooks.HANG, smoothstep(0.0, 1.0, far * (ClawData.UP + ClawData.CARRY) / ClawData.UP)) + 0.02 - tall
		var drop := 4.9 * t * t
		if win:
			if high - drop > 0.20:
				holder.transform = Transform3D(Basis(Vector3.BACK, t * 2.0), Vector3(from.x, high - drop, from.y))
			else:                                # out at the front, into the tray
				holder.transform = Transform3D(Basis.IDENTITY, ClawLooks.TRAY + Vector3(0.0, -0.085, 0.095))
		else:
			var to := ClawData.spot(play.to)
			var k := clampf(t / sqrt(maxf(high - ClawData.FLOOR, 0.01) / 4.9), 0.0, 1.0)
			var lands := maxf(ClawData.FLOOR, high - drop)
			var hop := 0.05 * absf(sin(clampf((t - 0.3) * 9.0, 0.0, PI))) if k >= 1.0 else 0.0
			var at := from.lerp(to, k)
			holder.transform = Transform3D(Basis(Vector3.BACK, sin(k * PI) * 0.7), Vector3(at.x, lands + hop, at.y))
	else:
		_lay(holder, play.hit)


func _sounds(p: Base.Piece, row: Dictionary, play: Dictionary, pose: Dictionary, speed: float, delta: float) -> void:
	var at := p.pos + Vector3.UP
	row.sound -= delta
	if row.sound <= 0.0 and (speed > 0.06 or float(pose.low) > 0.02 and float(pose.low) < 0.98):
		row.sound = 0.30
		Sfx.play_at("claw_motor", at, -15.0, 1.0 + 0.25 * minf(speed, 0.5) - 0.15 * float(pose.low), 14.0)
	# One sound for each thing that happens.
	var beat := ""
	if play.get("phase", "") == "drop":
		beat = "%.2f " % float(play.at) + ("fell" if float(pose.falls) >= 0.0 else ("up" if pose.holds else ("shut" if float(pose.open) < 0.5 else "")))
	if beat == row.beat:
		return
	row.beat = beat
	if beat.ends_with("shut") or beat.ends_with("up") and int(play.hit) >= 0 and not row.get("clacked", false):
		Sfx.play_at("claw_clack", at, -8.0, randf_range(0.95, 1.05), 16.0)
	elif beat.ends_with("fell"):
		Sfx.play_at("goods_plop", at, -6.0, 0.9 if play.out == "win" else 1.3, 16.0)


# ------------------------------------------------------------------ news

func moved(_id: int, peer: int, at: Vector2) -> void:
	_seen[peer] = [at, Clock.now]


func coin(id: int, _visit: int) -> void:
	var p: Base.Piece = claw.world.base.pieces.get(id)
	if p != null and not Net.dedicated:
		Sfx.play_at("coin", p.pos + Vector3.UP * 0.5, -12.0, 1.2, 14.0)


func over(id: int, peer: int, visit: int, out: String, item: String) -> void:
	var p: Base.Piece = claw.world.base.pieces.get(id)
	_seen.erase(peer)
	if Net.dedicated or p == null or claw.world.me == null:
		return
	_felt[visit] = [out, Clock.now]
	if _felt.size() > 30:
		_felt.erase(_felt.keys()[0])
	var at := p.node.global_transform * Vector3(0, 1.0, 0.7) if p.node != null else p.pos
	if out == "win":
		Sfx.play_at("claw_win", at, -7.0, 1.0, 24.0)
		if at.distance_squared_to(claw.world.me.global_position) < 30.0 ** 2:
			claw.world.cafe.view.burst(at + Vector3.UP * 0.2, 2 + int(PrintData.read(item).stars))
	else:
		Sfx.play_at("claw_aww", at, -9.0, 1.0 if out == "slip" else 0.9, 18.0)


# ------------------------------------------------------------------ whoever tries

## From the print shop's view: they lean in, a paw on the stick, and watch it. Afterwards they're glad or a bit sad.
func perform(actor: NeighbourActor, v: Dictionary) -> void:
	var p: Base.Piece = claw.world.base.pieces.get(v.shop)
	if p == null or not p.parts.has("claw"):
		return
	var c := actor.critter
	var play := ClawData.play(p)
	var t := Clock.now
	if int(play.get("visit", -1)) == int(v.id):
		var hand := stick_at(p)
		var since := t - float(play.at) - float(play.get("go", 0.0))
		var pose := ClawRules.pose(play, t)
		if since < 0.3:
			ClosePose.arm_to(c, 1, hand, 1.0)
		else:                                    # nothing left to do but hope
			for i in 2:
				ClosePose.arm_to(c, i, actor.position + Vector3.UP * (0.62 + 0.02 * sin(t * 14.0)) + actor.basis * Vector3((i * 2 - 1) * 0.07, 0, -0.30), 1.0)
			c.position.y = 0.035 * absf(sin(t * 7.0)) if pose.holds else c.position.y
		_leans[c] = Engine.get_process_frames()
		c.rotation.x = -0.09
		c.rotation.z = clampf(-float(pose.at.x) * 0.22, -0.1, 0.1)
		c.head.rotation.x = lerpf(-0.06, 0.16, float(pose.low))
	elif _felt.has(v.id):
		var how: Array = _felt[v.id]
		var on := smoothstep(0.0, 0.3, t - float(how[1])) * (1.0 - smoothstep(1.7, 2.1, t - float(how[1])))
		if how[0] != "win":
			c.head.rotation.x = lerpf(c.head.rotation.x, 0.42, on)
			c.head.rotation.y = 0.16 * sin(t * 5.0) * on
