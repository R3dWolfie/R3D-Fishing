class_name Sealife
extends Node3D
## The big and the many: manta rays you can hold on to, turtles, a whale far out,
## jellyfish and clouds of tiny fish. They only follow the clock, so everybody in a
## world sees the same ones in the same place without sending anything.

## kind: [how many per way, metres a second, size, metres above the ground at least]
const KINDS := {
	"manta": [3, 3.4, 2.6, 4.5],
	"giant": [1, 2.8, 5.0, 8.0],
	"turtle": [2, 1.7, 1.3, 1.6],
	"whale": [1, 3.0, 24.0, 14.0],
}
const REACH := 3.4               # how close you have to be to hold on
const SWARM := 110               # tiny fish in one cloud


## A closed way through the water, with a height for every step.
class Way:
	var points := PackedVector3Array()
	var starts := PackedFloat32Array()
	var length := 0.0

	func close() -> void:
		starts.clear()
		length = 0.0
		for i in points.size():
			starts.append(length)
			length += points[i].distance_to(points[(i + 1) % points.size()])

	func at(d: float) -> Vector3:
		d = fposmod(d, length)
		var i := clampi(starts.bsearch(d, false) - 1, 0, points.size() - 1)
		var n := points.size()
		var seg := points[i].distance_to(points[(i + 1) % n])
		return points[i].cubic_interpolate(points[(i + 1) % n], points[posmod(i - 1, n)], points[(i + 2) % n], (d - starts[i]) / maxf(seg, 0.001))


## One big animal.
class Beast:
	var id := 0
	var kind := ""
	var way: Way
	var offset := 0.0
	var side := Vector3.ZERO       # its place in the group
	var node := Node3D.new()
	var body: MeshInstance3D
	var spin_at := 0.0             # when it feels like a barrel roll

var world: World
var beasts: Array[Beast] = []
var gone: Dictionary = {}
var _swarms: Array[MultiMeshInstance3D] = []
var _rng := RandomNumberGenerator.new()
var _song_left := 20.0
var call_at := Vector3.ZERO      # where a lamp was last flicked
var _called := -100.0


func _ready() -> void:
	_rng.seed = 90210
	var shown := DisplayServer.get_name() != "headless"
	for plan: Array in [
		["manta", _round(Vector2.ZERO, 62.0, 9.0), 6.0], ["manta", _round(Vector2(215, -15), 70.0, 12.0), 10.0], ["manta", _round(Vector2(-285, -35), 88.0, 12.0), 9.0],
		["giant", _round(Vector2(0, -105), 60.0, 30.0), 26.0], ["giant", _round(Vector2(245, -285), 60.0, 40.0), 45.0],
		["turtle", _round(Vector2(10, 165), 80.0, 6.0), 4.0], ["turtle", _round(Vector2.ZERO, 50.0, 5.0), 3.5],
		["whale", _round(Vector2(20, -270), 120.0, 30.0), 15.0]]:
		var way := _way(plan[1], plan[2], KINDS[plan[0]][3])
		for i: int in KINDS[plan[0]][0]:
			var b := Beast.new()
			b.id = beasts.size()
			b.kind = plan[0]
			b.way = way
			b.offset = way.length * _rng.randf_range(0.0, 0.1) - i * KINDS[b.kind][2] * 1.5
			b.side = Vector3((i % 2) * 2.0 - 1.0, sin(i * 2.0) * 0.4, 0) * KINDS[b.kind][2] * (0.9 if i else 0.0)
			b.spin_at = _rng.randf_range(0.0, 60.0)
			add_child(b.node)
			b.node.name = "%s%d" % [b.kind, beasts.size()]
			if shown:
				b.body = MeshInstance3D.new()
				b.body.mesh = mesh_of("manta" if b.kind == "giant" else b.kind)
				b.body.material_override = skin()
				b.body.scale = Vector3.ONE * float(KINDS[b.kind][2])
				b.body.set_instance_shader_parameter("flap", {"manta": 0.42, "giant": 0.36, "turtle": 0.5, "whale": 0.06}[b.kind])
				b.body.set_instance_shader_parameter("wave", {"manta": 0.02, "giant": 0.02, "turtle": 0.0, "whale": 0.09}[b.kind])
				b.body.set_instance_shader_parameter("swim_amount", 0.0)
				Settings.draw_until(b.body, 170.0 if b.kind == "whale" else 95.0)
				b.node.add_child(b.body)
			beasts.append(b)
	if shown:
		_jellies()
		_clouds()


static func skin() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/fish.gdshader")
	m.set_shader_parameter("glow_strength", 2.2)
	return m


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


## Where an animal is at this moment of the world's time, and how it lies in the water.
func pose(b: Beast, now: float) -> Transform3D:
	var speed: float = KINDS[b.kind][1]
	var d := b.offset + now * speed
	var at := b.way.at(d)
	var ahead := b.way.at(d + speed * 1.2)
	var later := b.way.at(d + speed * 3.0)
	var dir := (ahead - at).normalized()
	var flat := Basis.looking_at(dir)
	# Leans into its turns, and now and then rolls all the way around.
	var turn := dir.cross((later - ahead).normalized()).y
	var roll := clampf(turn * 2.6, -0.8, 0.8)
	if b.kind in ["manta", "giant"]:
		var t := fposmod(now + b.spin_at, 61.0)
		if t < 4.0:
			roll += TAU * smoothstep(0.0, 4.0, t)
	var place := at + flat * (b.side + Vector3(0, sin(now * 0.5 + b.spin_at) * 0.25, 0))
	place.y = minf(maxf(place.y, world.terrain.height(place.x, place.z) + minf(1.2, KINDS[b.kind][3])), Ocean.height(place.x, place.z) - 1.2)
	return Transform3D(flat * Basis(Vector3.BACK, roll), place)


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	visible = Settings.now.wildlife or (world.me != null and world.me.riding != null)
	var now := Clock.now
	var eye := cam.global_position if cam != null else Vector3.ZERO
	for b in beasts:
		if gone.has(b.id):
			continue
		b.node.transform = pose(b, now)
		if b.body != null:
			b.body.set_instance_shader_parameter("swim_phase", now * {"manta": 3.4, "giant": 2.2, "turtle": 4.5, "whale": 1.5}[b.kind] + b.spin_at)
	if cam == null or not visible:
		return
	for s in _swarms:
		# They part when someone swims into them.
		var d := s.position.distance_to(eye)
		if d < 30.0:
			var scare := clampf(1.0 - (d - 3.0) / 6.0, 0.0, 1.0)
			s.set_instance_shader_parameter("scare", lerpf(s.get_instance_shader_parameter("scare") if s.get_instance_shader_parameter("scare") != null else 0.0, scare, 1.0 - exp(-3.0 * delta)))
	_song_left -= delta
	if _song_left <= 0.0:
		_song_left = _rng.randf_range(35.0, 80.0)
		for b in beasts:
			if b.kind == "whale" and world.mood.depth > 2.0:
				Sfx.play_at("song", b.node.global_position, -2.0, 0.42, 260.0)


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

## The animal a player could grab right now, or null.
func near(eye: Vector3) -> Beast:
	var best: Beast = null
	var most := REACH
	for b in beasts:
		if b.kind == "whale" or gone.has(b.id):
			continue
		var d := b.node.global_position.distance_to(eye) - float(KINDS[b.kind][2]) * 0.35
		if d < most:
			most = d
			best = b
	return best


func set_gone(ids: Array) -> void:
	gone.clear()
	for id: int in ids:
		if id >= 0 and id < beasts.size() and beasts[id].kind != "whale":
			gone[id] = true
	for b in beasts:
		b.node.visible = not gone.has(b.id)


static func name_of(b: Beast) -> String:
	return {"manta": "manta ray", "giant": "old manta ray", "turtle": "turtle"}[b.kind]


## Where someone holding on is.
func seat(b: Beast) -> Vector3:
	var t := b.node.global_transform
	var size: float = KINDS[b.kind][2]
	# Lying on its back, without being turned under it when it rolls.
	return t.origin + Vector3(0, 0.13 * size - 0.35, 0) + t.basis.z * size * 0.12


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


func _clouds() -> void:
	var kit := MeshKit.new()
	var white := Color.WHITE
	for s: float in [-1.0, 1.0]:
		kit.fin(Vector3(0, 0, -0.5), Vector3(0.0, 0.17, -0.05), Vector3(0.1 * s, 0.0, -0.1), white)
		kit.fin(Vector3(0, 0, -0.5), Vector3(0.0, -0.17, -0.05), Vector3(0.1 * s, 0.0, -0.1), white.darkened(0.15))
		kit.fin(Vector3(0, 0.17, -0.05), Vector3(0, 0, 0.3), Vector3(0.1 * s, 0, -0.1), white)
		kit.fin(Vector3(0, -0.17, -0.05), Vector3(0, 0, 0.3), Vector3(0.1 * s, 0, -0.1), white.darkened(0.15))
		kit.fin(Vector3(0, 0, 0.24), Vector3(0, 0.16 * s, 0.5), Vector3(0, 0, 0.4), white)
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
		var k := MeshKit.new()
		match kind:
			"manta": _manta(k, body, lights)
			"turtle": _turtle(k, body, lights)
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
	k.rod(Vector3(0, 0.0, -0.28), Vector3(0, 0.035, -0.42), 0.075, 0.065, 7, skin)
	k.blob(Vector3(0, 0.045, -0.47), Vector3(0.082, 0.072, 0.1), skin.lightened(0.06), 5, 9)
	k.rod(Vector3(0, 0.03, -0.55), Vector3(0, 0.015, -0.59), 0.035, 0.012, 6, Color("d9c98a"))
	FishMesh.eye(k, Vector3(0.062, 0.065, -0.5), Vector3(1, 0.2, -0.5), 0.026, Color("5b3a22"), skin.darkened(0.25), 0.0)
	var edge := Color("c9dba0")
	FishMesh.blades(k, Vector3(0.2, 0.0, -0.22), Vector3(0.24, -0.01, -0.06), Vector3(0.68, 0.02, 0.08), Vector3(0.06, 0.02, -0.16), skin, edge, 6)
	FishMesh.blades(k, Vector3(0.17, -0.01, 0.3), Vector3(0.11, -0.01, 0.38), Vector3(0.32, -0.01, 0.56), Vector3(0.05, 0.0, 0.0), skin, edge, 4)


static func _whale(k: MeshKit) -> void:
	var back := Color("35546e")
	var rings := FishMesh.smooth([[-0.5, 0.03, 0.05, -0.01], [-0.44, 0.075, 0.085, 0.0], [-0.3, 0.12, 0.115, 0.0], [-0.1, 0.125, 0.12, 0.0], [0.12, 0.09, 0.085, 0.005], [0.32, 0.04, 0.035, 0.015], [0.44, 0.018, 0.02, 0.02]], 2)
	FishMesh.skin(k, rings, 12, func(t: float, h: float) -> Color:
		if h < -0.3 and t < 0.6:
			return Color("dbe6ea") if int(t * 60.0) % 2 else Color("c3d2da")
		return back.lightened(0.06) if h > 0.7 else back)
	FishMesh.blades(k, Vector3(0.1, -0.05, -0.2), Vector3(0.1, -0.06, -0.1), Vector3(0.34, -0.14, 0.04), Vector3(0.05, 0.02, -0.05), back.darkened(0.08), Color("dbe6ea"), 5)
	FishMesh.blades(k, Vector3(0.01, 0.02, 0.41), Vector3(0.01, 0.02, 0.45), Vector3(0.17, 0.02, 0.54), Vector3(0.03, 0.0, -0.03), back, back.lightened(0.2), 5)
	FishMesh.blade(k, Vector3(0, 0.1, 0.1), Vector3(0, 0.075, 0.18), Vector3(0, 0.14, 0.21), Vector3.ZERO, back, back.lightened(0.1), 2)
	FishMesh.eye(k, Vector3(0.093, -0.02, -0.36), Vector3(1, 0.0, -0.2), 0.011, Color("e8c67a"), back.darkened(0.3), 0.2)
	var light := MeshKit.glow(Color("a9e8ff"), 0.7)
	for i in 7:
		FishMesh.dots(k, rings, [[-0.28 + i * 0.07, 0.35 + 0.12 * sin(i * 1.7)]], 0.012, light)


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
