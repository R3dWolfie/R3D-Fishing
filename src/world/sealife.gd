class_name Sealife
extends Node3D
## Wild animals use the world clock. Only a stingray's response to a swimmer is sent.

const KINDS := {"turtle": [1.7, 1.3, 1.6], "whale": [3.0, 24.0, 14.0]}
const REACH := 2.75
const SWARM := 110
const STING_START := 16
const SAMPLE_EVERY := 0.12


## The old routes for turtles and the whale.
class Way:
	var points := PackedVector3Array()
	var starts := PackedFloat32Array()
	var length := 0.0

	func close() -> void:
		for i in points.size():
			starts.append(length)
			length += points[i].distance_to(points[(i + 1) % points.size()])

	func at(d: float) -> Vector3:
		d = fposmod(d, length)
		var i := clampi(starts.bsearch(d, false) - 1, 0, points.size() - 1)
		var n := points.size()
		var seg := points[i].distance_to(points[(i + 1) % n])
		return points[i].cubic_interpolate(points[(i + 1) % n], points[posmod(i - 1, n)], points[(i + 2) % n], (d - starts[i]) / maxf(seg, 0.001))


class Beast:
	var id := 0
	var kind := ""
	var way: Way
	var track: RayRoutes.Track
	var other_track: RayRoutes.Track
	var look: RayLook
	var sting: StingRay
	var offset := 0.0
	var share := 0.0             # the same as a part of the whole tour
	var behind := 0.0
	var side := Vector3.ZERO
	var node := Node3D.new()
	var body: MeshInstance3D
	var company: Node3D
	var spin_at := 0.0
	var sound_after := -100.0
	var buried := false

	func span() -> float:
		return look.span if look != null else float(KINDS[kind][1]) * 2.0

	func can_ride() -> bool:
		return kind == "manta" or kind == "turtle" or kind == "stingray" and span() >= 2.7

	func installed() -> bool:
		return (track == null or track.valid or other_track != null and other_track.valid) \
			and (sting == null or not sting.loop.is_empty())


var world: World
var beasts: Array[Beast] = []
var gone: Dictionary = {}
var routes := RayRoutes.new()
var silver: Silver                # the big shoals, only where there's a picture
var _swarms: Array[MultiMeshInstance3D] = []
var _rng := RandomNumberGenerator.new()
var _song_left := 20.0
var _day := 0
var _left := 0.0
var _shown := false
var _watch: Dictionary = {}
var _swimmers: Dictionary = {}
var _rounds: Array = []
var call_at := Vector3.ZERO
var _called := -100.0


func _ready() -> void:
	_rng.seed = 90210
	_shown = DisplayServer.get_name() != "headless"
	routes.setup(world)
	for group in 3:
		var small := routes.tour(group, 4.0)
		var wide := routes.tour(group, 7.0)
		var small_outer := routes.tour(group, 4.0, true)
		var wide_outer := routes.tour(group, 7.0, true)
		for i in 3:
			var b := _animal("manta")
			b.track = wide if i == 2 else small
			b.other_track = wide_outer if i == 2 else small_outer
			# Friends share a stretch of water, then separate around the circuit.
			b.share = 0.08 + group * 0.27
			b.behind = i * 8.0
			b.side.x = (float(i) - 0.6) * 1.05
	for i in 2:
		var b := _animal("manta")
		b.track = routes.tour(3, 14.0) if i == 0 else routes.tour(3, 7.0)
		b.share = 0.025 + i * 0.42
	for plan: Array in [
		["turtle", [Vector2(10, 165), 80.0, 6.0], 4.0, 2],
		["turtle", [Vector2.ZERO, 50.0, 5.0], 3.5, 2],
		["whale", [Vector2(20, -270), 120.0, 30.0], 15.0, 1]]:
		var group: Array[Beast] = []
		for i: int in plan[3]:
			var b := _animal(plan[0])
			b.share = _rng.randf_range(0.0, 0.1)
			b.behind = i * 3.0
			b.side.x = 2.0 * i
			group.append(b)
		_rounds.append([plan, group])
	_walk_rounds()
	for i in RayRoutes.NURSERIES.size():
		var b := _animal("stingray")
		b.sting = StingRay.new()
		b.sting.setup(routes, i)
	_spread_out()
	_day_look(Clock.day())
	_sample(Clock.now)
	if _shown:
		_jellies()
		_clouds()
		silver = Silver.new()
		silver.life = self
		add_child(silver)


## Called when islands have come up, before anybody swims there.
func land_changed() -> void:
	if not is_node_ready():
		return
	routes.land_changed()
	_walk_rounds()
	_spread_out()
	if silver != null:
		silver.land_changed()
	for i in range(STING_START, beasts.size()):
		beasts[i].sting.setup(routes, i - STING_START)
	_sample(Clock.now)


## The turtles and the whale keep their old rounds, over the ground as it is now.
func _walk_rounds() -> void:
	for round_: Array in _rounds:
		var plan: Array = round_[0]
		var way := _way(_round.callv(plan[1]), plan[2], KINDS[plan[0]][2])
		for b: Beast in round_[1]:
			b.way = way


## Where on its tour each one is depends on how long the tour has become.
func _spread_out() -> void:
	for b: Beast in beasts:
		if b.track != null:
			b.offset = b.share * b.track.nominal - b.behind
		elif b.way != null:
			b.offset = b.share * b.way.length - b.behind


func _animal(kind: String) -> Beast:
	var b := Beast.new()
	b.id = beasts.size()
	b.kind = kind
	b.spin_at = _rng.randf_range(0.0, 60.0)
	b.node.name = "%s%d" % [kind, b.id]
	b.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(b.node)
	beasts.append(b)
	if _shown:
		b.body = MeshInstance3D.new()
		b.node.add_child(b.body)
		if kind in KINDS:
			b.body.mesh = mesh_of(kind)
			b.body.material_override = skin()
			b.body.scale = Vector3.ONE * float(KINDS[kind][1])
			b.body.set_instance_shader_parameter("flap", 0.5 if kind == "turtle" else 0.06)
			b.body.set_instance_shader_parameter("wave", 0.09 if kind == "whale" else 0.0)
			b.body.set_instance_shader_parameter("swim_amount", 0.0)
			Settings.draw_until(b.body, 170.0 if kind == "whale" else 95.0)
	return b


func _day_look(day: int) -> void:
	_day = day
	for id: int in gone.keys():
		if int(gone[id]) != day:
			gone.erase(id)
	for b in beasts:
		if b.track == null and b.sting == null:
			continue
		b.look = RayLook.wild(b.id, day, b.sting != null)
		if not _shown:
			continue
		b.look.apply(b.body)
		Settings.draw_until(b.body, draw_distance(b))
		if b.id == 9 and b.company == null and b.look.giant:
			b.company = RayCompany.make(RayLook.mix(b.id, 1))
			b.node.add_child(b.company)
		if b.company != null:
			b.company.visible = b.look.giant
			b.company.scale = Vector3.ONE * b.span()


func draw_distance(b: Beast) -> float:
	if b.kind == "whale":
		return 170.0
	if b.look == null:
		return 95.0
	return 22.0 + b.span() * 9.0 if b.sting != null else 76.0 + b.span() * 11.5


static func skin() -> ShaderMaterial:
	return FishLook.skin(2.2)


# ------------------------------------------------------------------ ways

## A ring around a place, pushed out to where the water is at least this deep.
func _round(middle: Vector2, start: float, deep: float) -> PackedVector2Array:
	var n := 72
	var far := PackedFloat32Array()
	for i in n:
		var dir := Vector2.from_angle(TAU * i / n)
		var r := start
		var best := start
		var lowest := INF
		while r < start + 130.0:
			var p := (middle + dir * r).limit_length(SeaMap.EDGE - 12.0)
			var ground := world.terrain.height(p.x, p.y)
			if ground < lowest:
				lowest = ground
				best = r
			if ground < -deep:
				break
			r += 4.0
		far.append(best)
	# Smooth, but never cut back into the shallows.
	for pass_ in 3:
		var was := far.duplicate()
		for i in n:
			var sum := 0.0
			for j in range(-4, 5):
				sum += was[posmod(i + j, n)]
			far[i] = maxf(was[i], sum / 9.0)
	var out := PackedVector2Array()
	for i in n:
		var p := middle + Vector2.from_angle(TAU * i / n) * far[i]
		out.append(p.limit_length(SeaMap.EDGE - 12.0))
	return out


func _way(ring: PackedVector2Array, depth: float, clear: float) -> Way:
	var way := Way.new()
	var n := ring.size()
	var ys := PackedFloat32Array()
	for i in n:
		var ground := -INF
		for j in range(-2, 3):
			var q := ring[posmod(i + j, n)]
			ground = maxf(ground, world.terrain.height(q.x, q.y))
		ys.append(minf(maxf(ground + clear, -depth * (1.0 + 0.45 * sin(TAU * i / n * 3.0))), -minf(2.4, clear)))
	for pass_ in 2:
		var was := ys.duplicate()
		for i in n:
			ys[i] = maxf(ys[i], (was[posmod(i - 1, n)] + was[i] * 2.0 + was[(i + 1) % n]) * 0.25)
	for i in n:
		way.points.append(Vector3(ring[i].x, ys[i], ring[i].y))
	way.close()
	return way


## A change of route happens at the common end of the two loops.
func track_at(b: Beast, now: float) -> RayRoutes.Track:
	if b.other_track == null or not b.other_track.valid:
		return b.track
	if not b.track.valid:
		return b.other_track
	var lap_start := (floorf(distance_on(b, now) / b.track.nominal) * b.track.nominal - b.offset) / _pace(b)
	var start_day := _day_at(lap_start)
	return b.other_track if RayLook.mix(b.id / 3, start_day) % 2 == 0 else b.track


static func _pace(b: Beast) -> float:
	return 3.45 if b.id < 9 else 2.65


func distance_on(b: Beast, now: float) -> float:
	return b.offset + now * _pace(b)


func pose(b: Beast, now: float) -> Transform3D:
	var own := _own_pose(b, now)
	if CocoHull.afloat.is_empty() or b.sting != null and b.sting.stage(now) in ["buried", "settling"]:
		return own
	return CocoAside.part(own, 2.6 if b.kind == "whale" else b.span() * 0.5, 12.0 if b.kind == "whale" else 1.5, world)      # round the Coconut


func _own_pose(b: Beast, now: float) -> Transform3D:
	if b.track != null:
		return _manta_pose(b, now)
	if b.sting != null:
		var span := b.span() if _day == _day_at(now) else RayLook.wild(b.id, _day_at(now), true).span
		return b.sting.pose(now, span)
	var speed: float = KINDS[b.kind][0]
	var d := b.offset + now * speed
	var at := b.way.at(d)
	var dir := (b.way.at(d + speed * 1.2) - at).normalized()
	var basis := Basis.looking_at(dir)
	var place := at + basis * b.side
	place.y = minf(maxf(place.y, world.terrain.height(place.x, place.z) + 1.2), -1.4)
	return Transform3D(basis, world.base.reef.sea.over(place, 1.7 if b.kind == "turtle" else 13.0))


static func _day_at(now: float) -> int:
	return floori(maxf(0.0, now) / Clock.DAY) + 1


func _manta_pose(b: Beast, now: float) -> Transform3D:
	var track := track_at(b, now)
	var dist := distance_on(b, now)
	var lap := floori(dist / b.track.nominal)
	var d := fposmod(dist, b.track.nominal) * track.nominal / b.track.nominal
	var at := track.at(d)
	var lookahead := 3.1 if b.id < 9 else 7.3
	var across := track.at(d + lookahead) - track.at(d - lookahead)
	var dir := across.normalized()
	var turn := dir.cross((track.at(d + lookahead * 2.0) - at).normalized()).y
	var facing := Basis.looking_at(dir)
	var lane_weight := 0.0
	if track.arch != null and track.arch_open:
		var lane := track.passage * at
		lane_weight = (1.0 - smoothstep(1.0, 5.5, absf(lane.x))) * (1.0 - smoothstep(13.0, 28.0, absf(lane.z)))
	var roll := clampf(turn * 1.45, -0.28, 0.28) * (1.0 - lane_weight)
	if b.id < 9 and posmod(lap + b.id, 2) == 0 and absf(d - track.roll) < 11.0:
		roll += TAU * smoothstep(-11.0, 11.0, d - track.roll)
	# A smooth change in depth over the day, with room kept for the arch and surface.
	var part := fposmod(now, Clock.DAY) / Clock.DAY
	var lift := sin(part * PI) ** 2.0 * sin(_day_at(now) * 2.39996 + d / track.nominal * TAU)
	var up := absf(lift) * 2.7 * smoothstep(3.4, 10.0, -at.y) * (1.0 - lane_weight)
	at.y += up
	at += facing.x * b.side.x * (1.0 - lane_weight) * (0.44 + 0.56 * sin(now * 0.013 + b.spin_at))
	if b.id < 9 and posmod(lap + b.id, 3) == 0 and absf(d - track.crest) < 8.0:
		var crest := cos((d - track.crest) * PI / 16.0) ** 2.0
		at.y += crest * (1.5 - at.y)
		facing *= Basis(Vector3.RIGHT, -0.33 * sin((d - track.crest) * PI / 8.0))
	return Transform3D(facing * Basis(Vector3.BACK, roll), at)


# ------------------------------------------------------------------ time and reactions

func _physics_process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left += SAMPLE_EVERY
	if routes.refresh():
		for i in range(STING_START, beasts.size()):
			var sting := beasts[i].sting
			if not sting.clear_patch(routes):
				sting.setup(routes, i - STING_START)
	if Clock.day() != _day:
		_day_look(Clock.day())
	_sample(Clock.now)
	if Net.active and multiplayer.is_server():
		_startle()


func _sample(now: float) -> void:
	for b in beasts:
		var present := b.installed() and not gone.has(b.id)
		b.node.visible = present
		if present:
			b.node.transform = pose(b, now)


func _process(delta: float) -> void:
	if not _shown:
		return
	var cam := get_viewport().get_camera_3d()
	visible = Settings.now.wildlife or (world.me != null and world.me.riding != null)
	if cam == null or not visible:
		return
	var now := Clock.now
	var eye := cam.global_position
	var second := world.me.hook if HookGlass.looking and world.me != null else eye      # the hook glass looks from there
	for b in beasts:
		var far := draw_distance(b) * float(Settings.now.distance) + 10.0
		if not b.node.visible or b.node.position.distance_squared_to(eye) > far * far and b.node.position.distance_squared_to(second) > 1600.0:
			continue
		b.node.transform = pose(b, now)
		if b.look == null:
			b.body.set_instance_shader_parameter("swim_phase", now * (1.5 if b.kind == "whale" else 4.5) + b.spin_at)
		elif b.sting != null:
			_sting_picture(b, now, eye)
		elif b.look.giant and now > b.sound_after and b.node.position.distance_squared_to(eye) < 38.0 ** 2:
			b.sound_after = now + 43.0
			if eye.y < 0.0:
				Sfx.play_at("manta_call", b.node.position, -12.0, 1.0, 48.0)
	for s in _swarms:
		var d := s.position.distance_to(eye)
		if d < 30.0:
			var scare := clampf(1.0 - (d - 3.0) / 6.0, 0.0, 1.0)
			s.set_instance_shader_parameter("scare", lerpf(s.get_instance_shader_parameter("scare") if s.get_instance_shader_parameter("scare") != null else 0.0, scare, 1.0 - exp(-3.0 * delta)))
	_song_left -= delta
	if _song_left <= 0.0:
		_song_left = _rng.randf_range(35.0, 80.0)
		if world.mood.depth > 2.0:
			Sfx.play_at("song", beasts[15].node.global_position, -2.0, 0.42, 260.0)


func _sting_picture(b: Beast, now: float, eye: Vector3) -> void:
	var stage := b.sting.stage(now)
	var still := stage in ["buried", "settling"]
	if b.buried != still:
		b.buried = still
		b.body.set_instance_shader_parameter("resting", float(still))
	var sand_at := now - b.sting.since
	if stage == "settling":
		sand_at = b.sting.progress(now) - StingRay.GLIDE - 1.0
	if sand_at >= 0.0 and sand_at < 1.4 and b.node.position.distance_squared_to(eye) < 20.0 ** 2 			and (stage == "startled" or stage == "settling") and now - b.sting.puff_at > 2.0:
		b.sting.puff_at = now
		RayCompany.sand_puff(self, b.node.position, b.span(), b.id)


func _startle() -> void:
	_swimmers.clear()
	for player: Player in world.players.values():
		if not player.swimming or player.frozen or player.riding != null:
			_watch.erase(player.id)
			continue
		var eye := player.eye() if player.local else player.net_position + Vector3.UP * Player.EYE
		var earlier: Vector3 = _watch.get(player.id, eye)
		_watch[player.id] = eye
		if eye.distance_squared_to(earlier) > (StingRay.FLEE_SPEED * SAMPLE_EVERY) ** 2:
			_swimmers[player.id] = eye
	for i in range(STING_START, beasts.size()):
		var b := beasts[i]
		if gone.has(b.id) or not b.installed():
			continue
		var sting := b.sting
		if sting.fed and Clock.now < sting.fed_until - 1.2 and Clock.now - sting.since > 2.7:
			_follow_gift(b)
		if _swimmers.is_empty() or Clock.now < sting.response_ends() + 9.0:
			continue
		var at := b.node.position
		var reach := 2.45 + b.span() * 0.53
		var closest := reach * reach
		var away := Vector3.ZERO
		for eye: Vector3 in _swimmers.values():
			var gap := at.distance_squared_to(eye)
			if gap < closest:
				closest = gap
				away = Vector3(at.x - eye.x, 0, at.z - eye.z)
		if closest < reach * reach:
			if away.length_squared() < 0.001:
				away = Vector3.FORWARD
			_sting_reply.rpc(i, at, b.sting.destination(routes, at, away.normalized(), b.span(), 8.0), Clock.now, 0.0, 0)


func feed_sting(b: Beast, player: Player, eye: Vector3) -> void:
	if b.sting == null:
		return
	var at := pose(b, Clock.now).origin
	var direction := Vector3(eye.x - at.x, 0, eye.z - at.z)
	var distance := clampf(direction.length() - 0.45, 0.8, 5.0)
	var end := b.sting.destination(routes, at, direction.normalized(), b.span(), distance)
	_sting_reply.rpc(b.id, at, end, Clock.now, Clock.now + StingRay.FOOD_TIME, player.id)


func _follow_gift(b: Beast) -> void:
	var sting := b.sting
	var player: Player = world.players.get(sting.fish_peer)
	if player == null or not player.swimming:
		return
	var eye := player.eye() if player.local else player.net_position + Vector3.UP * Player.EYE
	var at := b.node.position
	var gap := eye - at
	if gap.length_squared() > 64.0 or RayRoutes.flat(gap).length_squared() < 3.0:
		return
	gap.y = 0.0
	var end := sting.destination(routes, at, gap.normalized(), b.span(), minf(4.5, gap.length() - 0.7))
	if RayRoutes.flat(end - at).length_squared() > 0.64:
		_sting_reply.rpc(b.id, at, end, Clock.now, sting.fed_until, sting.fish_peer)


@rpc("authority", "reliable", "call_local")
func _sting_reply(id: int, at: Vector3, end: Vector3, when: float, finished: float, peer: int) -> void:
	var b := beasts[id]
	b.sting.respond(at, end, when, finished, peer)
	if peer != 0 and _shown and finished - when >= StingRay.FOOD_TIME - 0.01:
		Sfx.play_at("eat", at, -14.0)


func sync_stings(peer: int) -> void:
	for i in range(STING_START, beasts.size()):
		var sting := beasts[i].sting
		if Clock.now < sting.response_ends() + 8.0:
			_sting_reply.rpc_id(peer, i, sting.from, sting.to, sting.since, sting.fed_until, sting.fish_peer)


# ------------------------------------------------------------------ answering

## Somebody flicked their lamp under water. Everything that glows answers, outward.
func call_out(from: Vector3) -> void:
	if since_call() < 0.6:
		return
	call_at = from
	_called = world.ocean.clock
	RenderingServer.global_shader_parameter_set("lamp_call", Vector4(from.x, from.y, from.z, _called))
	Sfx.play_at("jingle", from, -13.0, 0.45, 60.0)


func since_call() -> float:
	return world.ocean.clock - _called


# ------------------------------------------------------------------ holding on

## Measure reach from the fins so a swimmer can approach a big ray from the side.
func near(eye: Vector3) -> Beast:
	var best: Beast = null
	var most := REACH
	for b in beasts:
		if b.kind == "whale" or gone.has(b.id) or not b.installed():
			continue
		var d := b.node.position.distance_to(eye) - reach_of(b)
		if d < most:
			most = d
			best = b
	return best


static func reach_of(b: Beast) -> float:
	return b.span() * (0.34 if b.sting == null else 0.32)


func set_gone(ids: Array) -> void:
	gone.clear()
	for id: int in ids:
		if id >= 0 and id < beasts.size() and beasts[id].kind != "whale":
			gone[id] = Clock.day()
	for b in beasts:
		b.node.visible = not gone.has(b.id) and b.installed()


func adopted(id: int, day: int) -> void:
	gone[id] = day
	beasts[id].node.hide()


func gone_today() -> Array:
	var ids := []
	var day := Clock.day()
	for id: int in gone:
		if int(gone[id]) == day:
			ids.append(id)
	return ids


func clear_reactions() -> void:
	_watch.clear()
	beasts[9].sound_after = -100.0
	for i in range(STING_START, beasts.size()):
		beasts[i].sting.since = -100.0
		beasts[i].sting.fed_until = -100.0
		beasts[i].sting.puff_at = -100.0


static func name_of(b: Beast) -> String:
	return "old manta ray" if b.look != null and b.look.giant else ("manta ray" if b.kind == "manta" else b.kind)


## Stay on top as the ray banks or rolls. The same grip works for every wingspan.
func seat(b: Beast) -> Vector3:
	var t := pose(b, Clock.now)
	if b.look == null:
		return t.origin + Vector3.UP * 0.05 + t.basis.z * 0.15
	var forward := Vector3(t.basis.z.x, 0, t.basis.z.z).normalized()
	return t.origin + Vector3.UP * (0.13 + b.span() * 0.086) - forward * b.span() * 0.055


# ------------------------------------------------------------------ the small ones

func _spots(zone: Array, n: int, low: float, high: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for attempt in n * 30:
		if out.size() >= n:
			break
		var p := Vector3(zone[0] + _rng.randf_range(-1, 1) * zone[2], 0, zone[1] + _rng.randf_range(-1, 1) * zone[3])
		var ground := world.terrain.height(p.x, p.z)
		p.y = _rng.randf_range(low, high)
		if ground < p.y - 3.5:
			out.append(p)
	return out


func _jellies() -> void:
	var kit := MeshKit.new()
	_jelly(kit)
	kit.soften(0.9)
	var mesh := kit.commit()
	for plan: Array in [[[0, -105, 80, 40], 16, -34.0, -9.0, Color("ffb7d8")], [[-165, -250, 100, 80], 18, -45.0, -14.0, Color("b9a7ff")], [[10, -395, 70, 60], 16, -130.0, -30.0, Color("7dffe0")], [[245, -285, 100, 90], 16, -70.0, -20.0, Color("ffc98a")], [[10, 165, 180, 110], 10, -12.0, -5.0, Color("d9f3ff")]]:
		var spots := _spots(plan[0], plan[1], plan[2], plan[3])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(1.0, 2.6)), spots[i]))
			mm.set_instance_color(i, plan[4].lerp(Color.WHITE, _rng.randf() * 0.3))
			mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), 0, 0))
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/jelly.gdshader")
		_many(mm, mat, 200.0)
		var turns: Array = []
		for i in spots.size():
			turns.append(mm.get_instance_transform(i) if mm.get_instance_transform(i).origin == spots[i] else Transform3D(Basis.IDENTITY, spots[i]))
		world.base.reef.sea.add_field(mm, turns, 2.4, 2.2, 2.6)


func _clouds() -> void:
	var kit := MeshKit.new()
	_fry(kit)
	var mesh := kit.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/swarm.gdshader")
	for plan: Array in [[[0, 0, 85, 85], 7, -9.0, -3.5, [Color("ffd45c"), Color("ff9a5c"), Color("8fe3ff")]], [[215, -15, 110, 140], 9, -24.0, -5.0, [Color("ff7fa8"), Color("ffd45c"), Color("9a8cff")]], [[10, 165, 190, 120], 7, -13.0, -4.0, [Color("c8ffb0"), Color("fff0b8")]], [[0, -105, 85, 38], 4, -40.0, -12.0, [Color("8fe3ff"), Color("b9a7ff")]], [[-165, -250, 100, 75], 4, -45.0, -18.0, [Color("8fe3ff"), Color("ffb7d8")]]]:
		for p in _spots(plan[0], plan[1], plan[2], plan[3]):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = mesh
			mm.instance_count = SWARM
			var c: Color = plan[4][_rng.randi() % plan[4].size()]
			var wide := _rng.randf_range(1.6, 3.6)
			for i in SWARM:
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * _rng.randf_range(0.26, 0.46)), Vector3.ZERO))
				mm.set_instance_color(i, c.lerp(Color.WHITE, _rng.randf() * 0.25))
				# Start, distance from the middle, height, speed.
				mm.set_instance_custom_data(i, Color(_rng.randf(), wide * sqrt(_rng.randf_range(0.08, 1.0)), _rng.randf_range(-1, 1) * wide * 0.5, _rng.randf_range(0.7, 1.3)))
			mm.custom_aabb = AABB(Vector3(-8, -5, -8), Vector3(16, 10, 16))
			var mi := _many(mm, mat, 60.0)
			mi.position = p
			_swarms.append(mi)
			world.base.reef.sea.clouds.append([mi, p, wide])


## One of the tiny ones, 1 long and round enough to swim right past your window. The swarm
## tints it, so white is its own colour. Kept to about a hundred faces: thousands are drawn.
static func _fry(k: MeshKit) -> void:
	var white := Color.WHITE
	k.loft([[-0.47, 0.055, 0.045, -0.01], [-0.41, 0.125, 0.095, -0.005], [-0.27, 0.195, 0.14, 0.0], [-0.06, 0.225, 0.155, 0.0], [0.14, 0.13, 0.085, 0.01], [0.29, 0.045, 0.03, 0.015]], 7, white, white.lerp(Color("fff6e4"), 0.5).darkened(0.1))
	k.soften(1.2)
	for s: float in [-1.0, 1.0]:
		# A round tail in two halves, and paddles that stick out.
		k.fin(Vector3(0, 0.015, 0.25), Vector3(0, 0.19 * s + 0.01, 0.45), Vector3(0, 0.11 * s, 0.52), white.darkened(0.1))
		k.fin(Vector3(0, 0.015, 0.25), Vector3(0, 0.11 * s, 0.52), Vector3(0, 0.01, 0.42), white.darkened(0.06))
		k.fin(Vector3(0.13 * s, -0.04, -0.14), Vector3(0.27 * s, -0.10, 0.03), Vector3(0.13 * s, -0.08, -0.03), white.darkened(0.12))
		k.rod(Vector3(0.09 * s, 0.045, -0.30), Vector3(0.138 * s, 0.05, -0.32), 0.062, 0.05, 7, Color("1c2430"))
		k.rod(Vector3(0.12 * s, 0.072, -0.335), Vector3(0.143 * s, 0.073, -0.337), 0.02, 0.018, 4, Color("fffdf2"))
	k.fin(Vector3(0, 0.20, -0.16), Vector3(0, 0.33, 0.06), Vector3(0, 0.14, 0.12), white.darkened(0.1))


func _many(mm: MultiMesh, mat: Material, far: float) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(mi, far)
	add_child(mi)
	return mi


# ------------------------------------------------------------------ models, 1 long, nose to -Z

static var _made := {}


static func mesh_of(kind: String, body := 0, lights := -1) -> ArrayMesh:
	var key := "%s:%d:%d" % [kind, body, lights]
	if not _made.has(key):
		var k := FishKit.new()
		match kind:
			"manta": _manta(k, body, lights)
			"turtle":
				k.parts = true
				_turtle(k, body, lights)
			"whale": _whale(k)
		_made[key] = k.commit()
	return _made[key]


static func _manta(k: MeshKit, body: int, lights: int) -> void:
	var back: Color = Companion.BODY[body]
	var dark := Color("16293d") if body == 0 else back.darkened(0.4)
	var pale := Color("cfe2ec") if body == 0 else back.lerp(Color.WHITE, 0.72)
	var under := Color("f1f6f4")
	var light := MeshKit.glow(Companion.LIGHTS[maxi(0, lights)], 0.75)
	var spans := 9
	# How far forward and back the wing reaches, from the middle (0) to the tip (1).
	var front := func(s: float) -> float: return lerpf(-0.4, 0.2, pow(s, 1.5)) + 0.05 * sin(s * PI)
	var rear := func(s: float) -> float: return 0.36 - 0.2 * sin(s * PI * 0.85) + 0.02 * s
	var thick := func(s: float, c: float) -> float: return (0.115 * pow(1.0 - s, 1.7) + 0.006) * sin(PI * clampf(0.08 + c * 0.88, 0.0, 1.0))
	var chords := [0.0, 0.12, 0.34, 0.62, 1.0]
	for side: float in [-1.0, 1.0]:
		for i in spans:
			var s0 := float(i) / spans
			var s1 := float(i + 1) / spans
			for j in chords.size() - 1:
				var corner := func(s: float, c: float, up: float) -> Vector3:
					return Vector3(side * s * 1.12, up * thick.call(s, c) + 0.1 * s * s, lerpf(front.call(s), rear.call(s), c))
				var mid := (s0 + s1) * 0.5
				var c := back.darkened(0.07 * ((i + j) % 2))
				# White shoulders, like a pair of commas.
				if mid > 0.12 and mid < 0.5 and j in [1, 2] and mid + j * 0.12 < 0.62:
					c = pale.darkened(0.05 * (i % 2))
				elif mid > 0.82 or j == 0:
					c = dark
				var inside := Vector3(side * mid * 1.12, 0.1 * mid * mid, (front.call(mid) + rear.call(mid)) * 0.5)
				k.quad_out(corner.call(s0, chords[j], 1.0), corner.call(s1, chords[j], 1.0), corner.call(s1, chords[j + 1], 1.0), corner.call(s0, chords[j + 1], 1.0), c, inside - Vector3(0, 1, 0))
				var b := under if mid < 0.72 else Color("8fa6b5")
				k.quad_out(corner.call(s0, chords[j], -0.8), corner.call(s1, chords[j], -0.8), corner.call(s1, chords[j + 1], -0.8), corner.call(s0, chords[j + 1], -0.8), b.darkened(0.03 * ((i + j) % 2)), inside + Vector3(0, 1, 0))
			# A row of lights along the back edge.
			if i > 1 and i < 8:
				var s := (s0 + s1) * 0.5
				var z := lerpf(front.call(s), rear.call(s), 0.82)
				k.blob(Vector3(side * s * 1.12, thick.call(s, 0.82) + 0.1 * s * s, z), Vector3(0.014, 0.008, 0.014), light, 3, 6)
		# The horns, curled a little, and an eye beside each.
		FishMesh.blade(k, Vector3(0.1 * side, 0.02, -0.37), Vector3(0.17 * side, 0.015, -0.34), Vector3(0.1 * side, -0.035, -0.6), Vector3(0.05 * side, 0.02, 0.0), dark, pale, 4)
		k.blob(Vector3(0.185 * side, 0.03, -0.33), Vector3(0.026, 0.03, 0.034), dark, 4, 7)
		k.blob(Vector3(0.203 * side, 0.035, -0.338), Vector3(0.013, 0.016, 0.018), MeshKit.glow(Color("ffe6a0"), 0.5), 4, 6)
		# Gills on the pale side.
		for g in 5:
			k.box(Vector3((0.09 + 0.008 * g) * side, -0.094 + 0.004 * g, -0.2 + g * 0.045), Vector3(0.09, 0.006, 0.012), Color("9fb4c0"), Basis(Vector3.UP, 0.35 * side))
	k.box(Vector3(0, -0.012, -0.392), Vector3(0.2, 0.034, 0.03), Color("0d1824"))
	for i in 6:
		k.blob(Vector3([-0.1, 0.07, 0.15, -0.16, 0.02, -0.05][i], -0.088 + 0.018 * absf([-0.1, 0.07, 0.15, -0.16, 0.02, -0.05][i]) * 3.0, [0.06, 0.1, 0.02, 0.0, 0.18, 0.16][i]), Vector3(0.022, 0.006, 0.018), Color("6f8494"), 3, 6)
	FishMesh.blade(k, Vector3(0, 0.05, 0.24), Vector3(0, 0.03, 0.34), Vector3(0, 0.13, 0.4), Vector3(0, 0.02, -0.02), dark, back, 3)
	var tail := [Vector3(0, 0.02, 0.32), Vector3(0, 0.015, 0.6), Vector3(0, 0.03, 0.95), Vector3(0, 0.02, 1.35)]
	for i in 3:
		k.rod(tail[i], tail[i + 1], 0.022 - i * 0.007, 0.015 - i * 0.006, 5, dark)


static func _turtle(k: MeshKit, body: int, lights: int) -> void:
	var shell := [Color("7a8b3f"), Color("96a24b"), Color("6a7a38")]
	var skin := Color("8fb58a")
	if body > 0:
		var tint: Color = Companion.BODY[body]
		shell = [tint, tint.lightened(0.12), tint.darkened(0.13)]
		skin = tint.lerp(Color("c4dba0"), 0.5)
	# A dome of plates with light gaps between them.
	k.blob(Vector3(0, 0.02, 0.05), Vector3(0.3, 0.15, 0.39), Color("e3d79a"), 6, 12)
	for ring in 3:
		var n: int = [1, 6, 11][ring]
		for i in n:
			var a := TAU * i / n
			var tilt: float = [0.0, 0.62, 1.12][ring]
			var d := Vector3(sin(tilt) * cos(a), cos(tilt), sin(tilt) * sin(a))
			var at := Vector3(0, 0.02, 0.05) + d * Vector3(0.3, 0.15, 0.39)
			var n_ := (d / Vector3(0.3, 0.15, 0.39)).normalized()
			k.rod(at - n_ * 0.02, at + n_ * 0.016, [0.125, 0.1, 0.085][ring], [0.1, 0.08, 0.066][ring], 6, shell[(i + ring) % 3])
			if lights >= 0 and ring == 2:
				k.blob(at + n_ * 0.018, Vector3(0.018, 0.008, 0.018), MeshKit.glow(Companion.LIGHTS[lights], 0.65), 3, 6)
	k.blob(Vector3(0, -0.04, 0.05), Vector3(0.27, 0.07, 0.35), Color("f1e6b4"), 4, 10)
	var neck := MeshKit.new()
	neck.rod(Vector3(0, 0.0, -0.28), Vector3(0, 0.035, -0.42), 0.075, 0.065, 11, skin, false)
	neck.blob(Vector3(0, 0.045, -0.47), Vector3(0.082, 0.072, 0.1), skin.lightened(0.06), 8, 14)
	neck.soften(1.2)
	for i in range(0, neck.verts.size(), 3):
		var from := k.verts.size()
		k.tri(neck.verts[i], neck.verts[i + 1], neck.verts[i + 2], neck.cols[i])
		for j in 3:
			k.norms[from + j] = neck.norms[i + j]
	k.rod(Vector3(0, 0.03, -0.55), Vector3(0, 0.015, -0.59), 0.035, 0.012, 6, Color("d9c98a"))
	k.part = 0.99
	FishMesh.eye(k, Vector3(0.062, 0.065, -0.5), Vector3(1, 0.2, -0.5), 0.026, Color("5b3a22"), skin.darkened(0.25), 0.0)
	k.part = 0.0
	var edge := Color("c9dba0")
	FishMesh.blades(k, Vector3(0.2, 0.0, -0.22), Vector3(0.24, -0.01, -0.06), Vector3(0.68, 0.02, 0.08), Vector3(0.06, 0.02, -0.16), skin, edge, 6)
	FishMesh.blades(k, Vector3(0.17, -0.01, 0.3), Vector3(0.11, -0.01, 0.38), Vector3(0.32, -0.01, 0.56), Vector3(0.05, 0.0, 0.0), skin, edge, 4)
	if k is FishKit:
		(k as FishKit).gloss(0)
		(k as FishKit).leather(0)


static func _whale(k: FishKit) -> void:
	var back := Color("35546e")
	var pale := Color("dbe6ea")
	var rings := FishMesh.smooth([[-0.5, 0.035, 0.055, -0.01], [-0.44, 0.085, 0.095, 0.0], [-0.3, 0.128, 0.124, 0.0], [-0.1, 0.132, 0.128, 0.0], [0.12, 0.095, 0.09, 0.005], [0.32, 0.042, 0.036, 0.015], [0.44, 0.018, 0.02, 0.02]], 4)
	k.skin(rings, 28, func(t: float, h: float) -> Color:
		var c := pale.lerp(back, smoothstep(-0.52, -0.12, h + 0.55 * smoothstep(0.45, 0.8, t)))
		return c.lerp(back.darkened(0.22), smoothstep(0.35, 1.0, h)), 0.0)
	# Long folds down the throat, and barnacles where they like to sit.
	for i in 9:
		var a := -PI / 2 + (i - 4) * 0.17
		var fold: Array = []
		var thin: Array = []
		for j in 9:
			fold.append(FishMesh.on_skin(rings, -0.445 + j * (0.052 - absf(i - 4) * 0.004), a, -0.0004))
			thin.append(0.0026 * sin(PI * (j + 0.6) / 9.2))
		k.tube(fold, thin, Color("9fb6c2"), 4)
	for i in 14:
		var at := FishMesh.on_skin(rings, [-0.47, -0.45, -0.3, -0.12][i % 4] + 0.012 * sin(i * 2.7), 0.35 + 0.16 * (i % 7), 0.0) * Vector3(1.0 if i % 2 else -1.0, 1, 1)
		k.lump(at, Vector3.ONE * (0.005 + 0.002 * (i % 3)), Color("c9d2cf"), Color(0, 0, 0, 0), Basis.IDENTITY, 4)
	k.webs([Vector3(0.115, -0.05, -0.23), Vector3(0.12, -0.06, -0.13)], [Vector3(0.22, -0.10, -0.16), Vector3(0.36, -0.15, 0.00), Vector3(0.34, -0.155, 0.045), Vector3(0.21, -0.11, -0.02)], back.darkened(0.08), pale, 5.0, Vector3(0, 0.012, 0), 10, 5)
	k.webs([Vector3(0.008, 0.02, 0.415), Vector3(0.008, 0.02, 0.45)], [Vector3(0.10, 0.025, 0.43), Vector3(0.18, 0.03, 0.515), Vector3(0.10, 0.02, 0.505), Vector3(0.012, 0.02, 0.485)], back, back.lightened(0.15), 6.0, Vector3.ZERO, 11, 5)
	FishMesh.blade(k, Vector3(0, 0.095, 0.09), Vector3(0, 0.07, 0.18), Vector3(0, 0.135, 0.205), Vector3.ZERO, back, back.lightened(0.1), 2)
	# A calm eye low on the side, and the line of its mouth.
	k.eyes(Vector3(0.104, -0.024, -0.355), Vector3(1, 0.05, -0.15), 0.0125, Color("e8c67a"), 0.2)
	for s: float in [-1.0, 1.0]:
		k.tube([Vector3(0.004 * s, -0.012, -0.512), Vector3(0.058 * s, -0.016, -0.488), Vector3(0.093 * s, -0.028, -0.435), Vector3(0.108 * s, -0.046, -0.375)], [0.002, 0.003, 0.003, 0.001], back.darkened(0.45), 5)
	var light := MeshKit.glow(Color("a9e8ff"), 0.7)
	for i in 9:
		BayFish.spots(k, rings, [[-0.28 + i * 0.06, 0.35 + 0.12 * sin(i * 1.7), 1.0 - 0.06 * i]], 0.0065, light)


static func _jelly(k: MeshKit) -> void:
	# The bell, open below. White here: every one gets its own colour.
	var soft := Color(1, 1, 1, 0.55)
	var n := 10
	var rows := [[0.0, 0.42], [0.2, 0.39], [0.36, 0.27], [0.44, 0.1], [0.45, 0.0]]
	for r in rows.size() - 1:
		for i in n:
			var a := TAU * i / n
			var b := TAU * (i + 1) / n
			var p := Vector3(cos(a) * rows[r][1], rows[r][0], sin(a) * rows[r][1])
			var q := Vector3(cos(b) * rows[r][1], rows[r][0], sin(b) * rows[r][1])
			var p1 := Vector3(cos(a) * rows[r + 1][1], rows[r + 1][0], sin(a) * rows[r + 1][1])
			var q1 := Vector3(cos(b) * rows[r + 1][1], rows[r + 1][0], sin(b) * rows[r + 1][1])
			var c := soft.darkened(0.1 * (i % 2))
			k.fin(p, q, q1, c)
			k.fin(p, q1, p1, c)
	k.blob(Vector3(0, 0.2, 0), Vector3(0.14, 0.12, 0.14), Color(1, 1, 1, 0.15), 4, 7)
	for i in 8:
		var a := TAU * i / 8.0
		var root := Vector3(cos(a) * 0.34, 0.02, sin(a) * 0.34)
		for s in 5:
			var y0 := -0.24 * s
			var y1 := -0.24 * (s + 1)
			k.fin(root + Vector3(0.018, y0, 0), root + Vector3(0, y1, 0.01), root + Vector3(-0.018, y0, 0), Color(1, 1, 1, 0.5))
	for i in 4:
		var a := TAU * i / 4.0 + 0.3
		for s in 4:
			var root := Vector3(cos(a) * 0.1, 0.05, sin(a) * 0.1)
			k.fin(root + Vector3(0.06, -0.16 * s, 0), root + Vector3(0, -0.16 * (s + 1.2), 0.03), root + Vector3(-0.06, -0.16 * s, 0), Color(1, 1, 1, 0.35))
