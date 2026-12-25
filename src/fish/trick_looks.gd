class_name TrickLooks
## The small things round a fish that's up to something: stars, a knot, puffs of air, a hole.

static var _made := {}


static func _keep(name: String, make: Callable) -> Mesh:
	if not _made.has(name):
		_made[name] = make.call()
	return _made[name]


## Three small stars on a ring, for a fish that doesn't know which way is up.
static func stars() -> Mesh:
	return _keep("stars", func() -> Mesh:
		var s := Soft.new()
		for i in 3:
			var a := i * TAU / 3.0
			s.star(Vector3(cos(a), 0.10 * sin(i * 2.0), sin(a)), 0.34, MeshKit.glow(Color("ffe07a"), 0.55), Basis(Vector3.UP, -a + PI / 2))
		for i in 9:
			if i % 3:
				var a := i * TAU / 9.0
				s.ball(Vector3(cos(a), 0.0, sin(a)), Vector3.ONE * 0.055, MeshKit.glow(Color("fff4c8"), 0.6), Basis.IDENTITY, 5)
		return s.commit())


## Where the line goes in a knot of this size: over, under and through itself.
static func _loop(t: float) -> Vector3:
	var a := t * TAU
	return Vector3(sin(a) + 2.0 * sin(2.0 * a), cos(a) - 2.0 * cos(2.0 * a), -sin(3.0 * a) * 0.9) / 3.0


## A knot in the line, about 1 across.
static func knot() -> Mesh:
	return _keep("knot", func() -> Mesh:
		var s := Soft.new()
		var steps := 54
		for i in steps:
			var c := Color("fff3d6").lerp(Color("f2c063"), 0.5 + 0.5 * sin(i * TAU * 3.0 / steps))
			s.limb(_loop(float(i) / steps) * 0.5, _loop(float(i + 1) / steps) * 0.5, 0.085, 0.085, c, true, 8)
		return s.commit())


## One soft puff, tinted by whoever uses it.
static func puff() -> Mesh:
	return _keep("puff", func() -> Mesh:
		var s := Soft.new()
		s.ball(Vector3.ZERO, Vector3.ONE * 0.5, Color.WHITE, Basis.IDENTITY, 7)
		return s.commit())


## A bit of cord, one metre along -Z, to be stretched between two mouths.
static func cord() -> Mesh:
	return _keep("cord", func() -> Mesh:
		var s := Soft.new()
		s.limb(Vector3.ZERO, Vector3(0, 0, -1), 0.013, 0.013, Color("f3e6c8"), false, 6)
		return s.commit())


## A fat letter Z, one metre high, to be read from both sides.
static func zed() -> Mesh:
	return _keep("zed", func() -> Mesh:
		var s := Soft.new()
		var c := Color("9fb2f0")
		for bar: Array in [[Vector3(-0.32, 0.42, 0), Vector3(0.32, 0.42, 0)], [Vector3(0.32, 0.42, 0), Vector3(-0.32, -0.42, 0)], [Vector3(-0.32, -0.42, 0), Vector3(0.32, -0.42, 0)]]:
			s.limb(bar[0], bar[1], 0.135, 0.135, c, true, 10)
		return s.commit())


static var _film: StandardMaterial3D

## What a soap bubble is made of.
static func film() -> StandardMaterial3D:
	if _film == null:
		_film = StandardMaterial3D.new()
		_film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_film.albedo_color = Color(0.86, 0.95, 1.0, 0.42)
		_film.render_priority = 20             # after the sea, or the sea lies over it
		_film.roughness = 0.05
		_film.rim_enabled = true
		_film.rim = 1.0
		_film.rim_tint = 0.2
		_film.emission_enabled = true
		_film.emission = Color("cfe8ff")
		_film.emission_energy_multiplier = 0.12
	return _film


## A dark round hole with smooth stones round it, looking along -Z.
static func hole() -> Mesh:
	return _keep("hole", func() -> Mesh:
		var s := Soft.new()
		s.ball(Vector3(0, 0, 0.10), Vector3(0.46, 0.46, 0.05), Color("120d18"), Basis.IDENTITY, 12)
		for i in 9:
			var a := i * TAU / 9.0 + 0.2
			var big := 0.17 + 0.05 * sin(i * 2.3)
			s.ball(Vector3(cos(a) * 0.52, sin(a) * 0.50, 0.03 * sin(i * 1.7)), Vector3(big * 1.15, big, big * 0.95), Color("6f6478").lerp(Color("93849a"), 0.5 + 0.5 * sin(i * 1.9)), Basis(Vector3.BACK, a), 8)
		for i in 4:
			var a := i * 1.7 + 0.6
			s.ball(Vector3(cos(a) * 0.70, sin(a) * 0.66, -0.02), Vector3(0.075, 0.055, 0.05), Color("7fae6a").lerp(Color("c58fb4"), float(i % 2)), Basis(Vector3.BACK, a), 6)
		return s.commit())


## Half a Twain, -1 the left one.
static func half(side: float) -> Mesh:
	return _keep("half%d" % side, func() -> Mesh:
		var s := FishDB.get_species(FishDB.ids().find("twain"))
		var k := FishKit.new()
		BayFish._twain(k, s.top, s.belly, s.fin, side)
		return k.commit())


## A Beadle that has its tail in its mouth: a wheel of beads, rolling round X. 1 is as long as it was.
static func wheel() -> Mesh:
	return _keep("wheel", func() -> Mesh:
		var d := FishDB.get_species(FishDB.ids().find("beadle"))
		var top: Color = d.top
		var s := Soft.new()
		for i in 9:
			var t := i / 8.0
			var a := i * TAU / 9.0
			var big := lerpf(0.112, 0.066, t)
			var out := Vector3(0, cos(a), sin(a))
			var at := out * 0.265
			var turn := Basis(Vector3.RIGHT, a)
			s.ball(at, Vector3.ONE * big * 0.94, MeshKit.glow((d.belly as Color).lerp(d.fin, t), 0.7), Basis.IDENTITY, 9)
			s.ball(at + out * big * 0.30, Vector3(big * 1.08, big * 0.80, big * 1.08), top.lightened(0.05 + 0.16 * (i % 2)), turn, 9)
			s.ball(at + out * big * 1.07, Vector3.ONE * big * 0.2, top.lightened(0.35), Basis.IDENTITY, 5)
			for x: float in [-1.0, 1.0]:
				s.drop(at + Vector3(x * big * 0.8, 0, 0), at + Vector3(x * big * 2.1, 0, 0) - out * big * 0.4, big * 0.8, 0.014, (d.fin as Color).lightened(0.1), true, out)
			if i == 0:
				# Its eyes are tight shut. It didn't think there'd be this much hill.
				for x: float in [-1.0, 1.0]:
					var from := at + out * big * 0.72 + Vector3(x * 0.052, 0, -0.085)
					s.limb(from + Vector3(x * -0.018, 0.014, 0), from + Vector3(x * 0.016, 0.0, -0.004), 0.010, 0.010, Color("16222a"), true, 6)
					s.limb(from + Vector3(x * -0.018, -0.014, 0), from + Vector3(x * 0.016, 0.0, -0.004), 0.010, 0.010, Color("16222a"), true, 6)
		return s.commit())


static func soft_paint() -> StandardMaterial3D:
	if not _made.has("paint"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.9
		m.emission_enabled = true
		m.emission = Color("ffffff")
		m.emission_energy_multiplier = 0.10
		_made.paint = m
	return _made.paint


static func light_paint() -> StandardMaterial3D:
	if not _made.has("light"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("bff2ff")
		_made.light = m
	return _made.light


## A handful of puffs, drops or bits of light that fly for a moment. Few enough to move by hand,
## and only there while a fish is up to something.
class Bits extends MultiMeshInstance3D:
	var _most := 40
	var _all: Array = []         # [at, way, size, age, life, colour, falls, grows]

	func _init(most := 40) -> void:
		_most = most
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = TrickLooks.puff()
		many.instance_count = _most
		many.visible_instance_count = 0
		multimesh = many
		material_override = TrickLooks.soft_paint()
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		top_level = true
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)

	## `falls`: metres a second faster every second, below zero it rises.
	## One that `grows` comes out small and is a cloud by the time it's gone.
	func add(at: Vector3, way: Vector3, size: float, life: float, c: Color, falls := 0.0, grows := false) -> void:
		if _all.size() >= _most:
			_all.pop_front()
		_all.append([at, way, size, 0.0, life, c, falls, grows])

	func step(delta: float) -> void:
		if not _all.is_empty():
			global_position = _all[0][0]
		var n := 0
		for b: Array in _all.duplicate():
			b[3] += delta
			if b[3] >= b[4]:
				_all.erase(b)
				continue
			b[1] = (b[1] as Vector3) * exp(-delta * (0.2 if b[6] > 0.0 else 2.4)) - Vector3.UP * float(b[6]) * delta
			b[0] += (b[1] as Vector3) * delta
			var t: float = b[3] / b[4]
			var big: float = b[2] * (1.0 - t if b[6] > 0.0 else sin(PI * pow(t, 0.55)))
			if b[7]:
				big = b[2] * (0.30 + 1.0 * sqrt(t)) * (1.0 - smoothstep(0.55, 1.0, t))
			multimesh.set_instance_transform(n, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * maxf(big, 0.001)), (b[0] as Vector3) - global_position))
			multimesh.set_instance_color(n, b[5])
			n += 1
		multimesh.visible_instance_count = n

	func empty() -> bool:
		return _all.is_empty()


## Whoever hung on behind comes out of the water after it, still in a row. They flap about on
## the planks for a moment, and hop into the box.
class Row extends Node3D:
	const FLIGHT := 0.55
	const APART := 0.10
	const FLAPS := 1.35
	const HOME := 0.40
	var who: Player
	var from := Vector3.ZERO
	var _t := 0.0
	var _fish: Array[MeshInstance3D] = []
	var _spots: Array[Vector3] = []
	var _heard: Array = []           # how many sounds each has made
	var _sizes: Array = []

	func fill(species: int, weights: PackedFloat32Array) -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		for i in weights.size():
			var one := MeshInstance3D.new()
			one.mesh = FishMesh.get_mesh(species)
			one.material_override = FishLook.wild(false)
			_sizes.append(float(FishDB.get_species(species).length) * FishDB.scale_of(species, weights[i]))
			one.visible = false
			add_child(one)
			FishMesh.animate(one, species)
			_fish.append(one)
			_spots.append(_floor_at(i, weights.size()))
			_heard.append(0)

	## A free bit of floor in front of whoever caught them, or right at their feet.
	func _floor_at(i: int, many: int) -> Vector3:
		var ahead := from - who.global_position
		ahead = Vector3(ahead.x, 0, ahead.z).normalized()
		var space := who.get_world_3d().direct_space_state
		for far: float in [1.55, 1.25, 0.95, 0.65]:
			var at := who.global_position + ahead * (far + 0.22 * (i % 2)) + ahead.cross(Vector3.UP) * (i - (many - 1) * 0.5) * 0.46
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at - Vector3.UP * 0.5, World.SOLID, [who.get_rid()])
			var hit := space.intersect_ray(ray)
			if not hit.is_empty():
				return (hit.position as Vector3) + Vector3.UP * 0.07
		return who.global_position + ahead * 0.35 + Vector3.UP * 0.07

	func _process(delta: float) -> void:
		_t += delta
		if not is_instance_valid(who) or _t > FLIGHT + FLAPS + HOME + APART * _fish.size() + 0.2:
			queue_free()
			return
		for i in _fish.size():
			var t := _t - APART * i
			var one := _fish[i]
			var size: float = _sizes[i]
			one.visible = t > 0.0 and t < FLIGHT + FLAPS + HOME
			if not one.visible:
				continue
			one.set_instance_shader_parameter("swim_phase", _t * 42.0 + i)
			one.set_instance_shader_parameter("swim_amount", 0.26)
			var on_side := Basis(Vector3.BACK, 1.45 * (1.0 if i % 2 else -1.0))
			var way := Vector3(cos(i * 2.3), 0, sin(i * 2.3))
			if t < FLIGHT:
				var s := t / FLIGHT
				var high := 1.25 + 0.15 * (i % 2)
				var ahead := (_spots[i] - from) + Vector3.UP * high * 4.0 * (1.0 - 2.0 * s)
				one.global_transform = Transform3D(Basis.looking_at(ahead.normalized()).scaled(Vector3.ONE * size), from.lerp(_spots[i], s) + Vector3.UP * high * 4.0 * s * (1.0 - s))
			elif t < FLIGHT + FLAPS:
				# Flat on its side, up in the air, and flat on the other.
				var s := t - FLIGHT
				var each := 0.27 + 0.03 * (i % 3)
				var n := floori(s / each)
				var f := fposmod(s / each, 1.0)
				_say(i, n + 1, "trick_flap", _spots[i], 0.9 + 0.12 * i)
				var up := 0.34 * pow(0.86, n) * 4.0 * f * (1.0 - f)
				var turn := on_side * Basis(Vector3.BACK, PI * (n + smoothstep(0.0, 1.0, f)))
				one.global_transform = Transform3D((Basis.looking_at(way.rotated(Vector3.UP, 0.7 * n + 0.7 * f)) * turn).scaled(Vector3.ONE * size), _spots[i] + Vector3.UP * up)
			else:
				var s := (t - FLIGHT - FLAPS) / HOME
				_say(i, 9, "plop", who.global_position, 1.1 + 0.14 * i)
				var box := who.global_position + Vector3.UP * (0.62 if who.local else 0.7) - Basis(Vector3.UP, who.yaw) * Vector3(0.45, 0, 0.1)
				var ahead := (box - _spots[i]) + Vector3.UP * 2.6 * (1.0 - 2.0 * s)
				one.global_transform = Transform3D(Basis.looking_at(ahead.normalized() + Vector3(0.001, 0, 0)).scaled(Vector3.ONE * size * (1.0 - 0.5 * s)), _spots[i].lerp(box, s) + Vector3.UP * 0.65 * 4.0 * s * (1.0 - s))
				if s > 0.97:
					one.visible = false

	func _say(i: int, n: int, what: String, at: Vector3, pitch: float) -> void:
		if _heard[i] < n:
			_heard[i] = n
			Sfx.play_at(what, at, -7.0, pitch, 20.0)
