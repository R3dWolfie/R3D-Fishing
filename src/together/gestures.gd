class_name Gestures
extends Node3D
## Waving, pointing, a paw held up for a high five, a hug, and holding up what you caught.
## The left paw does it, so whatever is in the right one stays there. The host passes on who does
## what and when it began, and every computer works the movement out from the shared world time.

enum { NONE, WAVE, POINT, PAW, CLAP, HUG, CHEER, HOORAY, DANCE, SIT, HEART, LAUGH }
const TIMES := {WAVE: 2.3, POINT: 6.0, PAW: 8.0, CLAP: 0.8, HUG: 2.8, CHEER: 3.4, HOORAY: 2.6, DANCE: 30.0, SIT: 2.8, HEART: 2.4, LAUGH: 2.8}
const EMOTES := [HOORAY, DANCE, SIT, HEART, LAUGH]      # the wheel's own, see Emotes. CritterMoods moves the body
const HOLD := 0.22                 # seconds a press may last and still be a short one
const JOIN := 9.0                  # islanders and guests this near do it too
const SIGHT := 45.0                # as far as you can point, and see somebody to wave at
const ARM := 1.68                  # what Critter.wave.x makes of 1
const CLOSE := 3.4                 # for a high five or a hug, on the host
const HUG_AT := Vector2(0.50, 0.86)    # where the other stands in a hug: past our right cheek, and ahead

var together: Together
var acts := {}                     # peer -> {kind, other, at, began}
var fish := {}                     # peer -> [species, kilos, until, Node3D]
var _eased := {}                   # peer -> [wave, right arm, lean, step]
var _marks := {}                   # peer -> Node3D over the spot they point at
var _bursts: Array = []            # [MultiMeshInstance3D, seconds]
var _when := {}                    # host: peer -> when they last did something
var _clock := 0.0
var _key_wait := 0.0
var _tip_wait := 6.0
var _down := -1.0                  # how long the key has been held, -1 when it's up
var wheel: Emotes                  # the HUD has it
var _joined := {}                  # body of an islander or a guest -> [who began it, what, when, for how long]

static var _drop_mesh: ArrayMesh
static var _heart_mesh: ArrayMesh
static var _star_mesh: ArrayMesh


func _ready() -> void:
	Net.ended.connect(func(_why: String) -> void: _clear())
	Net.roster_changed.connect(_forget_gone)


func _clear() -> void:
	acts.clear()
	_eased.clear()
	_when.clear()
	for peer: int in _marks:
		_marks[peer].queue_free()
	_marks.clear()
	for burst: Array in _bursts:
		burst[0].queue_free()
	_bursts.clear()
	fish.clear()


func _forget_gone() -> void:
	for peer: int in acts.keys():
		if not Net.roster.has(peer):
			acts.erase(peer)
	for list: Dictionary in [fish, _eased]:
		for peer: int in list.keys():
			if not Net.roster.has(peer):
				list.erase(peer)


func kind_of(peer: int) -> int:
	var act: Dictionary = acts.get(peer, {})
	return act.kind if not act.is_empty() and age(act) < float(TIMES[act.kind]) else NONE


static func age(act: Dictionary) -> float:
	return maxf(0.0, Clock.now - float(act.began))


# ------------------------------------------------------------------ asking

## One key. A short press waves or points, holding it opens the wheel.
func keys(p: Player, delta: float) -> void:
	if Controls.tapped("point") and _key_wait <= 0.0:
		_down = 0.0
	if _down < 0.0:
		return
	if Controls.menu_open:
		let_go()
	elif Controls.held("point"):
		_down += delta
		if wheel != null and not wheel.open and _down > HOLD and wheel.fits(p):
			wheel.show_wheel()
	else:
		_down = -1.0
		if wheel != null and wheel.open:
			wheel.choose()
		elif kind_of(p.id) in EMOTES and kind_of(p.id) != SIT:
			ask(NONE)
		else:
			_wave_or_point(p)


## Nothing comes of the key any more: asleep, in a film, in a window.
func let_go() -> void:
	_down = -1.0
	if wheel != null and wheel.open:
		wheel.shut()


## Our paws are in use, or the mouse is.
func busy(p: Player) -> bool:
	return kind_of(p.id) in EMOTES and not (kind_of(p.id) == SIT) or wheel != null and (wheel.open or wheel.watching())


## At a friend it waves, at anything else it points there, at the sky it waves to everyone.
func _wave_or_point(p: Player) -> void:
	_key_wait = 0.5
	var eye := p.eye()
	var look := p.look_basis() * Vector3.FORWARD
	var friend := 0
	var best := 0.985
	for q: Player in together.world.players.values():
		if q == p:
			continue
		var to := Together.chest(q) - eye
		if to.length() < SIGHT and to.normalized().dot(look) > best and together.world.diving.clear_between(eye, Together.chest(q)):
			best = to.normalized().dot(look)
			friend = q.id
	if friend != 0:
		ask(WAVE, friend)
		return
	var at := spot(p, eye, look)
	if at.is_finite():
		ask(POINT, 0, at)
	else:
		ask(WAVE, 0)


## What we look at: ground, a piece, or the top of the water when we're above it.
func spot(p: Player, eye: Vector3, look: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + look * SIGHT, p.collision_mask | 1)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
	var at: Vector3 = hit.position if not hit.is_empty() else Vector3.INF
	if eye.y > 0.1 and look.y < -0.01:
		var sea := eye + look * (eye.y / -look.y)
		if sea.distance_to(eye) < minf(SIGHT, at.distance_to(eye)) and together.world.base.is_wet(sea - Vector3.UP * 0.3):
			return sea
	return at


func ask(kind: int, other := 0, at := Vector3.ZERO) -> void:
	_ask.rpc_id(1, kind, other, at)


@rpc("any_peer", "reliable", "call_local")
func _ask(kind: int, other: int, at: Vector3) -> void:
	if not multiplayer.is_server() or not Net.active or kind not in [NONE, WAVE, POINT, PAW, CLAP, HUG] and kind not in EMOTES:
		return
	var peer := Net.sender()
	var p: Player = together.world.players.get(peer)
	if p == null or p.asleep or p.frozen or _clock < float(_when.get(peer, -1.0)) + 0.3:
		return
	var friend: Player = together.world.players.get(other)
	if kind == NONE:
		if kind_of(peer) in EMOTES:
			_show.rpc(peer, NONE, 0, Vector3.ZERO, Clock.now)
		return
	match kind:
		POINT:
			if not at.is_finite() or Together.where(p).distance_to(at) > SIGHT + 3.0:
				return
			other = 0
		CLAP, HUG:
			if friend == null or kind_of(other) != PAW or not together.close(p, friend, CLOSE):
				return
		_:
			if other == peer or other != 0 and friend == null:
				return
	_when[peer] = _clock
	if kind in [CLAP, HUG]:
		_show.rpc(other, kind, peer, Vector3.ZERO, Clock.now)
	if kind == PAW and kind_of(peer) == PAW:
		_show.rpc(peer, NONE, 0, Vector3.ZERO, Clock.now)      # and down again
		return
	_show.rpc(peer, kind, other, at if kind == POINT else Vector3.ZERO, Clock.now)


## Host: whoever asks for something else takes their paw down first.
func lower(peer: int) -> void:
	if kind_of(peer) == PAW:
		_show.rpc(peer, NONE, 0, Vector3.ZERO, Clock.now)


func send_to(peer: int) -> void:
	for other: int in acts:
		if kind_of(other) in [PAW, POINT, DANCE]:
			_show.rpc_id(peer, other, acts[other].kind, acts[other].other, acts[other].at, acts[other].began)


@rpc("authority", "reliable", "call_local")
func _show(peer: int, kind: int, other: int, at: Vector3, began: float) -> void:
	if kind == NONE:
		acts.erase(peer)
		return
	acts[peer] = {"kind": kind, "other": other, "at": at, "began": began}
	var p: Player = together.world.players.get(peer)
	var me := together.world.me
	if p != null and not Net.dedicated and (kind in [WAVE, POINT] or kind in EMOTES):
		CritterLife.look_there(at if kind == POINT else p.global_position + Vector3.UP * 1.3, 2.2, 10.0)
	if p != null and kind == POINT:
		_mark(peer, at)
	if p != null and not Net.dedicated:
		_join(p, kind, began)
	if p == null or me == null or Clock.now - began > 2.0:
		return                          # somebody who just came sees it, without the words
	var who := Net.name_of(peer)
	var for_me := other == me.id
	var near := p.global_position.distance_to(me.global_position) < 30.0
	match kind:
		WAVE:
			if p == me:
				Save.tally_up("waved")
			elif for_me:
				var back: bool = kind_of(me.id) == WAVE and acts[me.id].other == peer
				together.noted.emit("%s waves back" % who if back else "%s waves at you" % who)
			if p.global_position.distance_to(me.global_position) < 30.0:
				p.speak("Hello" if (hash(peer) + int(began)) % 2 else "Hi there")
		HOORAY, LAUGH:
			if near:
				p.speak("Yay yay" if kind == HOORAY else "Ha ha ha", true)
		HEART:
			get_tree().create_timer(0.62, false).timeout.connect(func() -> void:
				if is_instance_valid(p) and kind_of(peer) == HEART and DisplayServer.get_name() != "headless":
					var mouth := p.global_position + Vector3.UP * (1.25 if not p.sitting else 0.95) + Vector3(0, 0, -0.75).rotated(Vector3.UP, p.yaw)
					Sfx.play_at("kiss", mouth, -6.0, 1.0, 16.0)
					burst(mouth, true))
		POINT:
			if p == me:
				Save.tally_up("waved")
			else:
				together.told.emit("%s points at something, %s" % [who, FriendView.far(me.global_position, at)])
			if p.global_position.distance_to(me.global_position) < 30.0:
				p.speak("Look here")
		PAW:
			if p != me and p.global_position.distance_to(me.global_position) < 7.0 and (for_me or other == 0):
				together.noted.emit("%s holds up a paw" % who)
		CLAP, HUG:
			if peer > other or DisplayServer.get_name() == "headless":
				return                  # the two of them make one sound
			var q: Player = together.world.players.get(other)
			if q == null:
				return
			var middle := (p.global_position + q.global_position) * 0.5 + Vector3.UP * (1.42 if kind == CLAP else 1.75)
			var wait := 0.16 if kind == CLAP else 0.5
			get_tree().create_timer(wait, false).timeout.connect(func() -> void:
				Sfx.play_at("paws" if kind == CLAP else "hug", middle, -2.0 if kind == CLAP else -5.0, 1.0, 22.0)
				burst(middle, kind == HUG))


# ------------------------------------------------------------------ little things in the air

static func drop_mesh() -> ArrayMesh:
	if _drop_mesh == null:
		var k := Soft.new()
		k.drop(Vector3(0, 0.62, 0), Vector3.ZERO, 0.19, 0.19, MeshKit.glow(Color.WHITE, 0.35))
		_drop_mesh = k.commit()
	return _drop_mesh


static func heart_mesh() -> ArrayMesh:
	if _heart_mesh == null:
		var k := Soft.new()
		CoupleLooks.heart(k, Vector3.ZERO, 0.052, MeshKit.glow(Color.WHITE, 0.25))
		_heart_mesh = k.commit()
	return _heart_mesh


static func star_mesh() -> ArrayMesh:
	if _star_mesh == null:
		var k := Soft.new()
		k.star(Vector3.ZERO, 0.040, MeshKit.glow(Color.WHITE, 0.4))
		k.star(Vector3(0, 0, 0.006), 0.040, MeshKit.glow(Color.WHITE, 0.4), Basis(Vector3.UP, PI))
		_star_mesh = k.commit()
	return _star_mesh


## Hearts or stars that rise and shrink away.
func burst(at: Vector3, hearts: bool) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = heart_mesh() if hearts else star_mesh()
	many.instance_count = 9
	var tones: Array = [Color("ff8fa3"), Color("ffb3a7"), Color("ff6f91")] if hearts else [Color("ffd25e"), Color("fff0b8"), Color("8fd9c8")]
	for i in many.instance_count:
		many.set_instance_color(i, tones[i % tones.size()])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_position = at
	_bursts.append([node, 0.0])


func _fly(burst_: Array, delta: float) -> bool:
	burst_[1] += delta
	var t := float(burst_[1]) / 1.25
	var node: MultiMeshInstance3D = burst_[0]
	if t >= 1.0:
		node.queue_free()
		return false
	var cam := get_viewport().get_camera_3d()
	var face := cam.global_basis if cam != null else Basis.IDENTITY
	for i in node.multimesh.instance_count:
		var a := i * 2.399
		var out := Vector3(cos(a), 0.55 + 0.32 * (i % 3), sin(a) * 0.8)
		var far := 0.42 * (1.0 - pow(1.0 - t, 2.4))
		var big := sin(minf(1.0, t * 5.0) * PI * 0.5) * (1.0 - smoothstep(0.55, 1.0, t)) * (0.75 + 0.25 * (i % 3))
		node.multimesh.set_instance_transform(i, Transform3D(face * Basis(Vector3.BACK, sin(a * 3.0 + t * 3.0) * 0.4).scaled(Vector3.ONE * maxf(big, 0.001)), out * far + Vector3.UP * t * 0.22))
	return true


## A round drop hanging over the spot, in the colour of whoever points.
func _mark(peer: int, at: Vector3) -> void:
	if Net.dedicated or DisplayServer.get_name() == "headless":
		return
	if not _marks.has(peer):
		var node := MeshInstance3D.new()
		node.mesh = drop_mesh()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_marks[peer] = node
	var paint := StandardMaterial3D.new()
	paint.albedo_color = FriendView.color(peer)
	paint.emission_enabled = true
	paint.emission = FriendView.color(peer)
	paint.emission_energy_multiplier = 0.45
	paint.roughness = 0.6
	_marks[peer].material_override = paint
	_marks[peer].global_position = at


## Whoever stands near and has their paws free waves back, laughs along or dances with us.
func _join(p: Player, kind: int, began: float) -> void:
	if kind == SIT or kind not in EMOTES and kind != WAVE:
		return
	var players := {}
	for q: Player in together.world.players.values():
		players[q._critter] = true
		if q._shadow != null:
			players[q._shadow] = true
	if wheel != null and wheel.body != null:
		players[wheel.body] = true
	var many := 0
	for c in CritterLife.everybody:
		if players.has(c) or c is not Critter or c.seen != Critter.Seen.WHOLE or not c.is_visible_in_tree() or c.asleep or c.dozing or c.swimming \
				or c.global_position.distance_to(p.global_position) > JOIN or c.get_viewport() != get_viewport():
			continue
		many += 1
		if many > 8:
			break
		var wait := 0.35 + 0.18 * (many % 4)
		_joined[c] = [p.id, kind, began + wait, float(TIMES[kind]) - wait]


func _dance_along() -> void:
	for c: Variant in _joined.keys():
		if not is_instance_valid(c):
			_joined.erase(c)
			continue
		var row: Array = _joined[c]
		var t := Clock.now - float(row[2])
		var over: bool = t > float(row[3]) or row[1] == DANCE and kind_of(row[0]) != DANCE
		if over or (c as Critter).asleep or (c as Critter).pace > 0.3:
			_joined.erase(c)
			continue
		if t < 0.0:
			continue
		var moods := CritterMoods.of(c)
		if row[1] == WAVE:
			(c as Critter).greet()
			_joined.erase(c)
		elif row[1] == HEART:
			moods.be_glad(1.6)
			_joined.erase(c)
		elif c.working != 0.0 or c.holding > 0.0 or c.gripping:
			moods.be_glad(0.2)                # their paws are full, they enjoy it all the same
		else:
			moods.perform(row[1], t)


func _process(delta: float) -> void:
	_clock += delta
	_dance_along()
	_key_wait -= delta
	for peer: int in acts.keys():
		if kind_of(peer) == NONE:
			acts.erase(peer)
	for peer: int in _marks.keys():
		var act: Dictionary = acts.get(peer, {})
		var node: MeshInstance3D = _marks[peer]
		if act.get("kind", NONE) != POINT:
			node.queue_free()
			_marks.erase(peer)
			continue
		var t := age(act)
		var cam := get_viewport().get_camera_3d()
		# Far away it's drawn bigger, so it stays something you can find.
		var far := clampf(cam.global_position.distance_to(act.at) / 8.0, 0.8, 4.5) if cam != null else 1.0
		var size := smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(float(TIMES[POINT]) - 0.5, float(TIMES[POINT]), t)) * far
		node.scale = Vector3.ONE * maxf(size, 0.001)
		node.global_position = act.at + Vector3.UP * (0.10 + 0.16 * absf(sin(t * 3.4))) * far
		node.rotation.y = t * 1.6
	_bursts = _bursts.filter(func(b: Array) -> bool: return _fly(b, delta))
	for peer: int in fish.keys():
		if Clock.now > float(fish[peer][2]) or not together.world.players.has(peer):
			if is_instance_valid(fish[peer][3]):
				fish[peer][3].queue_free()
			fish.erase(peer)


## The key for it, said once, the first time a friend is near enough to see it.
func _tip(delta: float, me: Player) -> void:
	_tip_wait -= delta
	if _tip_wait > 0.0:
		return
	_tip_wait = 3.0
	if not Settings.now.tips or float(Save.tally.get("waved", 0)) > 0.0:
		_tip_wait = 600.0
		return
	var others := FriendView.others(together.world)
	if not others.is_empty() and others[0].global_position.distance_to(me.global_position) < 14.0 and me.angler.state == Angler.State.IDLE and not me.frozen:
		_tip_wait = 600.0
		together.noted.emit("Z  Wave to a friend, hold it for more")


func _physics_process(delta: float) -> void:
	var me := together.world.me
	if me == null:
		return
	_tip(delta, me)
	var act: Dictionary = acts.get(me.id, {})
	if not act.is_empty() and act.kind in EMOTES and act.kind != SIT and age(act) > 0.3 and not Controls.menu_open \
			and (["forward", "back", "left", "right", "up"].any(func(way: String) -> bool: return Controls.held(way)) or me.swimming):
		ask(NONE)
		acts.erase(me.id)
		act = {}
	if act.is_empty() or act.kind not in [CLAP, HUG] or age(act) > 0.9 or me.frozen:
		return
	var q: Player = together.world.players.get(act.other)
	if q == null:
		return
	# Turn to each other, and for a hug take the last step, cheek beside cheek.
	var to := q.global_position - me.global_position
	var flat := Vector3(to.x, 0, to.z)
	if flat.length() < 0.05:
		return
	if act.kind == CLAP:
		me.yaw = lerp_angle(me.yaw, atan2(-flat.x, -flat.z), 1.0 - exp(-7.0 * delta))
	if act.kind == HUG and me.boat() == null and not me.sitting and not me.swimming:
		var dir: Vector3 = act.get_or_add("dir", flat.normalized())
		var beside := hug_at(me, q)
		var from := dir.cross(Vector3.UP) * beside.x + dir * beside.y
		me.yaw = lerp_angle(me.yaw, atan2(-dir.x, -dir.z), 1.0 - exp(-12.0 * delta))
		var step := (flat - from).limit_length(1.4) * (1.0 - exp(-4.0 * delta))
		if not me.test_move(me.global_transform, step):
			me.global_position += step


# ------------------------------------------------------------------ bodies

## A body at rest: left arm [round, sideways, how much longer], right arm [round, outward, how much
## bigger], then how far the body leans back, a step ahead, and how far the head tips.
## The left arm hangs and the right one is held forward, as Critter leaves them.
const REST := [Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, 0.0]


## What a gesture looks like after `t` seconds. Heads are big and arms are short, so a raised arm
## stretches a little: that's what brings the paw up beside the ears. `up` is how high to point.
static func shape(kind: int, t: float, up := 0.0) -> Array:
	var out := REST.duplicate()
	match kind:
		WAVE:
			var on := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(2.0, 2.3, t))
			out[0] = Vector3(-0.12, -2.15 + 0.42 * sin(t * 11.0), 1.15) * on
			out[4] = -0.10 * on
		POINT:
			var on := 1.0 - smoothstep(2.6, 3.0, t)
			out[0] = Vector3(1.29 + up, 0.40, 0.65) * on
		PAW:
			out[0] = Vector3(-0.38, -2.28 + 0.05 * sin(t * 4.0), 1.25)
			out[2] = 0.04
			out[4] = -0.08
		CLAP:
			var hit := sin(clampf(t / 0.32, 0.0, 1.0) * PI)
			out[0] = Vector3(-0.38 - 0.85 * hit, -2.25 + 0.35 * hit, 1.3)
			out[3] = 0.12 * hit
		HUG:
			var on := smoothstep(0.1, 0.55, t) * (1.0 - smoothstep(2.3, 2.8, t))
			out[0] = Vector3(1.35, 0.55, 0.55) * on
			out[1] = Vector3(0.38, 0.22, 0.18) * on
			out[2] = (-0.06 + 0.03 * sin(t * 5.0)) * on
			out[4] = 0.22 * on
		CHEER:
			out[0] = Vector3(-0.10, -2.12, 1.35)
			out[1] = Vector3(1.55, -0.95, 0.55)
			out[2] = 0.05
	return out


## The same for these two: as far apart as their heads are wide, so cheek lies on cheek.
func hug_at(a: Player, b: Player) -> Vector2:
	var ca := Sweet.body_of(a)
	var cb := Sweet.body_of(b)
	var way := Vector3(HUG_AT.x, 0, -HUG_AT.y).normalized()
	var near := 0.90
	var head := ClosePose.head_place(Vector3(0.06, 0, 0), Vector3(0, 0, 0.22))
	var there := Transform3D(Basis(Vector3.UP, PI), way * near) * head
	return HUG_AT.normalized() * minf(near + ClosePose.room_for(ca, head, cb, there, -way, 0.05), 1.5)


func _want(p: Player) -> Array:
	var kind := kind_of(p.id)
	var out := REST
	if kind != NONE:
		var act: Dictionary = acts[p.id]
		var up := 0.0
		if kind == POINT:
			var to: Vector3 = act.at - (Together.where(p) + Vector3.UP * 0.8)
			up = atan2(to.y, Vector2(to.x, to.z).length())
		out = shape(kind, age(act), up)
	elif together.signs.kind_of(p.id) == BusySigns.CRANKING or p.local and absf(Clock.now - together.signs.turned) < 0.5:
		var round_ := Clock.now * 7.0 + p.id % 7
		out = [Vector3(1.15 + 0.30 * sin(round_), 0.45, 0.35), Vector3(-0.10 + 0.30 * sin(round_ + 0.4), 0.0, 0.1), -0.08 + 0.05 * cos(round_), 0.0, 0.0]
	if kind == NONE and together.sweet.asking(p.id) != Sweet.NONE:
		out = Sweet.ask_shape(together.sweet.asking(p.id), age(together.sweet.asks[p.id]))
	if together.hand_over.arm(p.id):
		out = out.duplicate()
		out[1] = Vector3(0.34, 0.12, 0.35)
	if fish.has(p.id):
		out = shape(CHEER, 0.0)
	if together.landing.pulling(p.id):
		var tug := together.landing.tug(p.id)
		out = [Vector3(1.28, 0.50, 0.60), Vector3(0.12, 0.15, 0.25), 0.12 + 0.20 * tug, -0.05 * tug, 0.0]
	return out


## Puts a body in a pose. The critter turns its own arms after this, from wave and working.
static func apply(c: Critter, now: Array) -> void:
	var left: Vector3 = now[0]
	var right: Vector3 = now[1]
	c.wave = Vector2(-left.x / ARM, left.y)
	c.working = -right.x
	c._arms[0].scale = Vector3(1.0 + 0.5 * left.z, 1.0 + 0.85 * left.z, 1.0 + 0.5 * left.z)
	c._arms[1].scale = Vector3.ONE * (1.0 + right.z)
	c._arms[1].rotation.y = right.y
	c.head.rotation.z = now[4]
	c.rotation.x = now[2]


## Each frame, after everything else has had its say about the body.
func pose(p: Player, critter: Critter, delta: float) -> void:
	if not p.local:
		# Somebody right in front of you doesn't need their name in letters as big as their head.
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			p._name_tag.scale = Vector3.ONE * clampf(cam.global_position.distance_to(p._name_tag.global_position) / 5.0, 0.42, 1.0)
	var does := kind_of(p.id)
	var ours: Critter = wheel.body if p.local and wheel != null and is_instance_valid(wheel.body) else null
	if does in EMOTES:
		for one: Critter in [p._shadow if p.local else critter, ours]:
			if one != null:
				CritterMoods.of(one).perform(does, age(acts[p.id]))
	if not _eased.has(p.id) and not acts.has(p.id) and not fish.has(p.id) and together.idle(p.id):
		return
	var want := _want(p)
	var now: Array = _eased.get(p.id, REST)
	if now == REST and want == REST:
		return
	now = now.duplicate()
	var k := 1.0 - exp(-16.0 * delta)
	for i in now.size():
		now[i] = lerp(now[i], want[i], k)
	if want == REST and (now[0] as Vector3).length() < 0.02 and (now[1] as Vector3).length() < 0.02 and absf(now[2]) < 0.004 and absf(now[4]) < 0.004:
		now = REST
		_eased.erase(p.id)
	else:
		_eased[p.id] = now
	# Of ourselves only the shadow has arms and a head.
	var body: Critter = p._shadow if p.local else critter
	apply(body, now)
	if ours != null:
		apply(ours, now)
		if does == WAVE:
			CritterMoods.of(ours).be_glad(0.12)
	if fish.has(p.id) or kind_of(p.id) in [CLAP, HUG]:
		body.sure_paws()
	if fish.has(p.id) or kind_of(p.id) in [WAVE, CLAP, HUG]:
		CritterMoods.of(body).be_glad(0.12)
	if not p.local:
		body.position.z = -float(now[3])
	if fish.has(p.id):
		_hold_fish(p, critter)


## Both paws are busy, so the rod waits.
func full(peer: int) -> bool:
	return fish.has(peer) or kind_of(peer) in [HUG, HOORAY, DANCE, LAUGH, HEART] or together.landing.pulling(peer) or peer == Net.my_id() and together.landing.mine != 0


## Our own left paw, or both for a hug.
func paws(_view: Paws, who: Player, want: Array[Vector3], _sure: Array) -> void:
	var kind := kind_of(who.id)
	if kind == NONE:
		return
	var t := age(acts[who.id])
	match kind:
		WAVE:
			if t < 2.0:
				want[0] = Vector3(-0.30 + 0.09 * sin(t * 11.0), 0.01, -0.62)
		POINT:
			if t < 2.4:
				want[0] = Vector3(-0.10, -0.12, -0.80)
		PAW:
			want[0] = Vector3(-0.23, -0.01 + 0.008 * sin(t * 4.0), -0.62)
		CLAP:
			var hit := sin(clampf(t / 0.32, 0.0, 1.0) * PI)
			want[0] = Vector3(-0.23, 0.0, -0.62).lerp(Vector3(-0.02, 0.10, -0.80), hit)
		HUG:
			var on := smoothstep(0.1, 0.5, t) * (1.0 - smoothstep(2.3, 2.7, t))
			want[0] = Paws.AWAY[0].lerp(Vector3(-0.20, -0.17, -0.66), on)
			want[1] = Paws.AWAY[1].lerp(Vector3(0.22, -0.19, -0.66), on)


# ------------------------------------------------------------------ what was caught

func show_fish(peer: int, species: int, weight: float) -> void:
	if species < 0 or species >= FishDB.LIST.size():
		return
	if fish.has(peer) and is_instance_valid(fish[peer][3]):
		fish[peer][3].queue_free()
	var from := FishFlight.start(peer)            # it comes flying first
	if together.world.players.has(peer) and not Net.dedicated:
		CritterLife.look_there(together.world.players[peer].global_position + Vector3.UP * 1.9, 3.0, 9.0)
	fish[peer] = [species, weight, Clock.now + float(TIMES[CHEER]) + (FishFlight.TIME if from.is_finite() else 0.0), null, from]


## Over their head in both paws, as big as it really is, up to what two paws can lift.
func _hold_fish(p: Player, critter: Critter) -> void:
	var it: Array = fish[p.id]
	if p.local or DisplayServer.get_name() == "headless":
		return
	if it[3] == null:
		var node := MeshInstance3D.new()
		node.mesh = FishMesh.get_mesh(it[0])
		node.material_override = FishLook.wild(true)
		critter.sway.add_child(node)
		FishMesh.animate(node, it[0])
		it[3] = node
	var show: MeshInstance3D = it[3]
	critter.load = smoothstep(2.0, 40.0, float(it[1]))
	var left := float(it[2]) - Clock.now
	if left < float(TIMES[CHEER]) and not show.has_meta("caught"):        # it lands in their arms with a thump
		show.set_meta("caught", true)
		critter.jolt(0.5 + critter.load)
	var grow := smoothstep(0.0, 0.3, float(TIMES[CHEER]) - left) * smoothstep(0.0, 0.3, left)
	var box := show.mesh.get_aabb()
	var long := maxf(box.get_longest_axis_size(), 0.1)
	var size := clampf(float(FishDB.get_species(it[0]).length) * FishDB.scale_of(it[0], it[1]), 0.30 / long, 1.9 / long)
	show.scale = Vector3.ONE * maxf(size * grow, 0.001)
	show.set_instance_shader_parameter("swim_phase", Clock.now * 15.0)
	show.rotation = Vector3(0.0, PI * 0.5 + 0.12 * sin(Clock.now * 9.0), 0.10 * sin(Clock.now * 7.0))
	show.position = Vector3(0, 1.60 - box.position.y * size * 0.6 + 0.03 * sin(Clock.now * 6.0), -0.08)
	if (it[4] as Vector3).is_finite():
		FishFlight.fly(show, critter, it[4], float(TIMES[CHEER]) + FishFlight.TIME - left, left, size)
