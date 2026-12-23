class_name NightScene
extends Node3D
## One of the six places, built when somebody comes near and gone when they've left. The
## shaders know the clock, so all this does is tell them how far the round has got, how shy
## everybody is, and move two real lights along. Each thing there is lots of is one MultiMesh.

const FAR := 95.0                    # drawn within this, like the warm springs
const SOLID_FAR := 62.0              # the haze hides everything that isn't a light long before that
const LIGHTS := [Color("ff9a86"), Color("8fd8c0"), Color("ffc06a"), Color("b9a2ff"), Color("7fd4ee"), Color("dfe6ff")]
const BEST := [1.5, 1.1, 1.9, 1.7, 1.2, 1.3]
const SNOWFLAKES := 4600
const SEEDS := 400                   # of light in one burst
const TRAIL := 150                   # specks behind each squid
const STARS := 420

var index := 0
var place: Dictionary
var world: World
var high := 0.0                      # from the sand to the waves
var front := Vector3.BACK            # towards the stone
var _mats: Array[ShaderMaterial] = []
var _dots: Array[MultiMeshInstance3D] = []
var _light := OmniLight3D.new()
var _low := OmniLight3D.new()
var _shy_was := -1.0
var _long := 0.0
var _rng := RandomNumberGenerator.new()
var _bursts: Array[Vector4] = []


static func make(of: World, i: int, at: Vector3) -> NightScene:
	var scene := NightScene.new()
	scene.world = of
	scene.index = i
	scene.place = NightPlaces.LIST[i]
	scene.position = at
	scene.high = -at.y
	return scene


## What has to be modelled for it, one thing at a time: a swimmer on the way there never
## notices, where all of it at once would hold up a frame or two.
static func shapes(i: int) -> Array[Callable]:
	var out: Array[Callable] = [NightLooks.pebble, NightLooks.seat]
	match i:
		NightPlaces.SNOW:
			for n in NightLooks.CORALS.size():
				out.append(NightLooks.coral.bind(n))
		NightPlaces.CHOIR: out.append_array([NightLooks.eel, NightLooks.mound])
		NightPlaces.TREE:
			out.append(NightLooks.tree)
			for n in NightLooks.HOUSES.size():
				out.append(NightLooks.snail.bind(n))
		NightPlaces.BURST:
			out.append_array([NightLooks.feather, NightLooks.perch])
			for n in NightLooks.FLOWERS.size():
				out.append(NightLooks.flower.bind(n))
		NightPlaces.SCHOOL: out.append_array([NightLooks.squid, NightLooks.mound])
		NightPlaces.SKY: out.append(NightLooks.perch)
	return out


func _ready() -> void:
	_rng.seed = 4100 + index
	front = Vector3.RIGHT.rotated(Vector3.UP, -seat_way(position, place))
	_pebbles()
	match index:
		NightPlaces.SNOW: _snow()
		NightPlaces.CHOIR: _choir()
		NightPlaces.TREE: _tree()
		NightPlaces.BURST: _fireworks()
		NightPlaces.SCHOOL: _school()
		NightPlaces.SKY: _sky()
	for light: OmniLight3D in [_light, _low]:
		light.light_color = LIGHTS[index]
		light.light_energy = 0.0
		light.light_volumetric_fog_energy = 0.0      # it lights the haze in square blocks
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = 55.0
		light.distance_fade_length = 15.0
		add_child(light)
	_light.omni_range = 15.0
	_low.omni_range = 9.0
	_low.position = Vector3(0, 1.2, 0)
	_light.position = Vector3(0, 4.0, 0)
	for m in _mats:
		m.set_shader_parameter("middle", position)
		m.set_shader_parameter("dim", smoothstep(14.0, 60.0, high))
	_settings()
	Settings.changed.connect(func(_key: String) -> void: _settings())


## Fewer specks for a slow computer. What there is of everything else stays.
func _settings() -> void:
	var share := clampf(float(Settings.now.distance), 0.5, 1.0)
	if index == NightPlaces.SKY:
		return                           # there aren't many, and the picture needs them all
	for dots in _dots:
		dots.multimesh.visible_instance_count = -1 if share >= 1.0 else ceili(dots.multimesh.instance_count * share)


# ------------------------------------------------------------------ helpers

func _material(shader: Shader, mode := -1) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	if mode >= 0:
		m.set_shader_parameter("mode", mode)
	_mats.append(m)
	return m


## The sand under a spot of this place, from its middle.
func _sand(x: float, z: float) -> Vector3:
	return Vector3(x, world.terrain.height(position.x + x, position.z + z) - position.y, z)


func _many(mesh: Mesh, mat: Material, turns: Array[Transform3D], custom := PackedColorArray(), tall := 3.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not custom.is_empty()
	mm.mesh = mesh
	mm.instance_count = turns.size()
	for i in turns.size():
		mm.set_instance_transform(i, turns[i])
		if not custom.is_empty():
			mm.set_instance_custom_data(i, custom[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-9, -4, -9), Vector3(18, tall + 4.0, 18))
	Settings.draw_until(node, SOLID_FAR)
	add_child(node)
	return node


static func _shared(a: int, b: int) -> int:
	return a if b == 0 else _shared(b, a % b)


## Specks of light: a card for each, and the shader does the rest.
func _specks(shader: Shader, turns: Array[Transform3D], custom: PackedColorArray, tall: float) -> ShaderMaterial:
	if index != NightPlaces.SKY:
		# Well mixed, so when only some of them are drawn there's a bit of everything.
		var step := int(turns.size() * 0.618)
		while _shared(step, turns.size()) > 1:
			step += 1
		var turns_ := turns.duplicate()
		var custom_ := custom.duplicate()
		for i in turns.size():
			turns[i] = turns_[i * step % turns.size()]
			custom[i] = custom_[i * step % turns.size()]
	var card := QuadMesh.new()
	card.size = Vector2(2, 2)
	var mat := _material(shader)
	mat.render_priority = 3              # over the underside of the waves, which is drawn late
	var node := _many(card, mat, turns, custom, tall)
	node.custom_aabb = AABB(Vector3(-14, -4, -14), Vector3(28, tall + 4.0, 28))
	node.visibility_range_end = 0.0      # lights are seen for as long as the place is there
	_dots.append(node)
	return mat


func _mounds() -> ShaderMaterial:
	var mat := _material(preload("res://shaders/night_life.gdshader"), 5)
	var tone := _ground_tone()
	mat.set_shader_parameter("sand", Vector3(tone.r, tone.g, tone.b))
	return mat


## The colour of the ground here: the same sum as ground_paint in rock.gdshaderinc and the
## wash over it in terrain.gdshader.
func _ground_tone() -> Color:
	var deep := smoothstep(8.0, 45.0, high)
	var c := Color("d3c594").srgb_to_linear().lerp(Color("5b6a86").srgb_to_linear(), deep).lerp(Color("6d7f86").srgb_to_linear(), 0.15)
	var tint := FileAccess.get_file_as_bytes("res://assets/map/tint.bin")
	var at := (Vector2i(roundi((position.x + 500.0) / 10.0), roundi((position.z + 500.0) / 10.0))).clampi(0, 100)
	var n := (at.y * 101 + at.x) * 3
	var wash := Color(tint[n] / 255.0, tint[n + 1] / 255.0, tint[n + 2] / 255.0) * 1.275
	return c * wash * wash


func _r() -> float:
	return _rng.randf()


func _four() -> Color:
	return Color(_r(), _r(), _r(), _r())


# ------------------------------------------------------------------ in every place

## A ring of pale round stones, a few of them loose beside it.
func _pebbles() -> void:
	var turns: Array[Transform3D] = []
	var ring: float = place.ring
	var many := int(TAU * ring / 0.66)
	for i in many + 9:
		var a := TAU * (i + _rng.randf_range(-0.12, 0.12)) / many if i < many else _r() * TAU
		var r := ring + (_rng.randf_range(-0.10, 0.10) if i < many else _rng.randf_range(0.35, 0.75) * (1.0 if i % 2 else -1.0))
		var size := _rng.randf_range(0.17, 0.28) if i < many else _rng.randf_range(0.09, 0.15)
		var at := _sand(cos(a) * r, sin(a) * r)
		var lie := world.terrain.lean(position.x + at.x, position.z + at.z, 0.4) * Basis(Vector3.UP, _r() * TAU)
		turns.append(Transform3D(lie * Basis.from_scale(Vector3(size, size * _rng.randf_range(0.75, 1.0), size)), at - Vector3.UP * size * 0.12))
	_many(NightLooks.pebble(), _material(preload("res://shaders/night_life.gdshader"), 1), turns)
	var stone := MeshInstance3D.new()
	stone.mesh = NightLooks.seat()
	stone.material_override = DeepLooks.material(DeepLooks.Mode.STILL)
	stone.transform = seat_turn(world, position, place)
	stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(stone, SOLID_FAR)
	add_child(stone)
	var air := SeaLooks.wild_bubbles(self)
	air.position = stone.transform * Vector3(1.40, 0.28, 0.02)
	air.scale.y = bubbles_high(position + air.position) / 5.6


## How far the bubbles by the stone rise: never out of the water.
static func bubbles_high(foot: Vector3) -> float:
	return clampf(-0.5 - foot.y, 1.0, 5.5)


## Where the stone lies, from the middle: level, its long side to the middle.
## Which way the stone lies from the middle. By the Low Sky it's on the side of the wall: the sky
## hangs toward the middle of the Well, and from anywhere else you'd sit with your back to it.
static func seat_way(middle: Vector3, what: Dictionary) -> float:
	return (Vector2(middle.x, middle.z) - DeepSea.WELL).angle() if what.id == NightPlaces.LIST[NightPlaces.SKY].id else float(what.seat)


static func seat_turn(of: World, middle: Vector3, what: Dictionary) -> Transform3D:
	var to := seat_way(middle, what)
	var way := Vector3(cos(to), 0, sin(to))
	var at := way * (float(what.ring) - 1.55)
	var high_ := -INF
	for x: float in [-1.0, 0.0, 1.0]:
		var p := middle + at + way.cross(Vector3.UP) * x
		high_ = maxf(high_, of.terrain.height(p.x, p.z))
	at.y = high_ - middle.y - 0.02
	return Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), at)


# ------------------------------------------------------------------ 1. Rising Snow

func _snow() -> void:
	var life := preload("res://shaders/night_life.gdshader")
	var mat := _material(life, 2)
	# One big cushion, and the others round it. None between the stone and the middle.
	var spots := [[0, 0.0, 0.2, 1.12], [1, 1.5, 2.1, 1.0], [1, 1.55, -1.9, 1.08], [2, 1.35, 3.1, 1.15], [0, 2.75, 2.75, 0.80], [2, 2.45, -2.6, 1.0], [1, 2.95, 1.55, 0.92], [2, 2.55, 1.05, 1.1], [1, 3.05, -1.45, 0.95], [2, 3.75, 2.2, 1.0], [2, 3.7, -2.1, 1.2], [2, 3.9, 3.5, 0.9]]
	var turns := {0: [] as Array[Transform3D], 1: [] as Array[Transform3D], 2: [] as Array[Transform3D]}
	var buds := PackedVector3Array()
	for row: Array in spots:
		var a: float = float(place.seat) + float(row[2])
		var at := _sand(cos(a) * float(row[1]), sin(a) * float(row[1]))
		var lie := world.terrain.lean(position.x + at.x, position.z + at.z, 0.7).slerp(Basis.IDENTITY, 0.45) * Basis(Vector3.UP, _r() * TAU).scaled(Vector3.ONE * float(row[3]))
		var turn := Transform3D(lie, at)
		turns[row[0]].append(turn)
		for bud in NightLooks.buds(NightLooks.CORALS[row[0]][0], NightLooks.CORALS[row[0]][1], int(row[0]) * 1.3):
			buds.append(turn * bud)
	for which: int in turns:
		_many(NightLooks.coral(which), mat, turns[which])
	var from: Array[Transform3D] = []
	var own := PackedColorArray()
	for i in SNOWFLAKES:
		from.append(Transform3D(Basis.IDENTITY, buds[i % buds.size()]))
		own.append(_four())
	var pearls := _specks(preload("res://shaders/night_pearls.gdshader"), from, own, high + 1.0)
	pearls.set_shader_parameter("high", high)
	pearls.set_shader_parameter("wide", 6.2)


# ------------------------------------------------------------------ 2. the Little Choir

func _choir() -> void:
	var mat := _material(preload("res://shaders/night_life.gdshader"), 3)
	var side := Vector3(-front.z, 0, front.x)
	var eels: Array[Transform3D] = []
	var own := PackedColorArray()
	var holes: Array[Transform3D] = []
	var tones: Array[Color] = [Color("f2b99a"), Color("a9d8c4"), Color("a8bfe6"), Color("cdb0e2")]
	var rings: Array[Transform3D] = []
	var notes := PackedColorArray()
	var paint: Array[Color] = []
	for row in 4:
		var many := 5 + row * 2
		for i in many:
			var a := (i - (many - 1) * 0.5) * lerpf(0.36, 0.215, row / 3.0) + _rng.randf_range(-0.03, 0.03)
			var r := 1.55 + row * 0.88
			var off := -front * (cos(a) * r - 1.05) + side * sin(a) * (r + 0.35)
			var at := _sand(off.x, off.z)
			var size := 0.94 + row * 0.21 + _rng.randf_range(-0.05, 0.05)
			# They look at the one in front, and past it at whoever came to listen.
			var to := (front * 3.6 - off)
			eels.append(Transform3D(Basis.from_scale(Vector3.ONE * size), at))
			own.append(Color(row / 4.0, fposmod(atan2(-to.x, -to.z) / TAU, 1.0), _r(), _r()))
			paint.append(tones[row].lerp(NightLooks.CREAM, _r() * 0.35))
			holes.append(Transform3D(world.terrain.lean(position.x + at.x, position.z + at.z, 0.2) * Basis.from_scale(Vector3.ONE * size), at + Vector3.UP * 0.01))
			for slot in 4:
				rings.append(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.84 * size, 0) + to.normalized() * 0.12))
				notes.append(Color(row / 4.0, slot / 4.0, own[own.size() - 1].a, _r()))
	# And the one who leads them, its back to the stone.
	var lead := front * 1.15
	var spot := _sand(lead.x, lead.z)
	eels.append(Transform3D(Basis.from_scale(Vector3.ONE * 1.02), spot))
	own.append(Color(0.0, fposmod(atan2(front.x, front.z) / TAU, 1.0), 0.0, 0.1))
	paint.append(Color("ffd27a"))
	holes.append(Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.01))
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = NightLooks.eel()
	mm.instance_count = eels.size()
	for i in eels.size():
		mm.set_instance_transform(i, eels[i])
		mm.set_instance_custom_data(i, own[i])
		mm.set_instance_color(i, paint[i])
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-8, -3, -8), Vector3(16, 7, 16))
	Settings.draw_until(node, SOLID_FAR)
	add_child(node)
	_many(NightLooks.mound(), _mounds(), holes)
	_specks(preload("res://shaders/night_rings.gdshader"), rings, notes, 12.0)


# ------------------------------------------------------------------ 3. the Snail Tree

func _tree() -> void:
	var shader := preload("res://shaders/night_tree.gdshader")
	var trunk := MeshInstance3D.new()
	trunk.mesh = NightLooks.tree()
	trunk.material_override = _material(shader)
	trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trunk.custom_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 13, 8))
	Settings.draw_until(trunk, SOLID_FAR)
	add_child(trunk)
	var mat := _material(shader)
	mat.set_shader_parameter("snail", true)
	var many := 34
	var turns: Array = []
	var own: Array = []
	for house in NightLooks.HOUSES.size():
		turns.append([] as Array[Transform3D])
		own.append(PackedColorArray())
	for i in many + 1:
		var last := i == many
		var a := i * 2.39996
		var r := 3.05 + 1.35 * fposmod(i * 0.618, 1.0)
		# Not on the stone.
		var away := Vector2(cos(a) * r, sin(a) * r)
		if away.normalized().dot(Vector2(front.x, front.z)) > 0.72:
			away = -away
		var at := _sand(away.x, away.y)
		turns[i % turns.size()].append(Transform3D(Basis.IDENTITY, Vector3(0, at.y, 0)))
		own[i % own.size()].append(Color(1.0 if last else (i + 0.7) / (many + 0.9), at.x / 16.0 + 0.5, at.z / 16.0 + 0.5, _r()))
	for house in turns.size():
		_many(NightLooks.snail(house), mat, turns[house], own[house], 12.0)
	# Gold dust from all over it, once it's lit.
	var from: Array[Transform3D] = []
	var data := PackedColorArray()
	for i in 900:
		var u := 1.0 - sqrt(1.0 - (i + 0.5) / 900.0)
		var a := i * 2.39996
		var r := NightLooks.tree_reach(u) * _rng.randf_range(0.55, 1.08)
		from.append(Transform3D(Basis.IDENTITY, Vector3(cos(a) * r, 0.2 + NightLooks.TREE_HIGH * u, sin(a) * r)))
		data.append(_four())
	var dust := _specks(preload("res://shaders/night_pearls.gdshader"), from, data, 15.0)
	for row: Array in [["high", 3.4], ["early", 0.0], ["rush", Vector2(0.575, 0.16)], ["one", Color("ffc86a")], ["two", Color("ffe0a0")], ["three", Color("ffb0a0")]]:
		dust.set_shader_parameter(row[0], row[1])


# ------------------------------------------------------------------ 4. Slow Fireworks

const HUES := ["ff5a86", "ffb43c", "4fe6c2", "a06cff", "ff8440", "4fb2ff", "ff66cc", "c8ec58"]


func _fireworks() -> void:
	var life := _material(preload("res://shaders/night_life.gdshader"), 4)
	var stars := _material(preload("res://shaders/night_feather.gdshader"))
	var beds: Array[Transform3D] = []
	var who := PackedColorArray()
	var stones: Array[Transform3D] = []
	var looks: Array[Vector4] = []
	var kinds := PackedFloat32Array()
	_bursts.clear()
	for i in 8:
		var a := float(place.seat) + 0.75 + (TAU - 1.5) * i / 7.0
		var r := 3.9 if i % 2 else 2.55
		var at := _sand(cos(a) * r, sin(a) * r)
		beds.append(Transform3D(Basis.IDENTITY, at))
		who.append(Color(i / 8.0, fposmod(i * 0.618, 1.0), 0, 0))
		stones.append(Transform3D(Basis(Vector3.UP, _r() * TAU), at))
	# First one after another, in no order anybody could guess, then nearly all at once.
	var order := [3, 6, 0, 5, 2, 7, 1, 4]
	for i in 8:
		var nth := order.find(i)
		var a := float(place.seat) + 0.75 + (TAU - 1.5) * i / 7.0
		_bursts.append(Vector4(cos(a) * 2.6, 6.2 + 1.5 * fposmod(i * 0.37, 1.0) + 1.1 * float(i % 2), sin(a) * 2.6, 0.155 + nth * 0.046))
	for i in 8:
		var nth := order.find(i)
		var a := float(place.seat) + TAU * (i + 0.5) / 8.0
		var middle := i == 4
		_bursts.append(Vector4(0.0 if middle else cos(a) * 5.6, 15.5 if middle else 9.4 + 3.6 * fposmod(i * 0.618, 1.0), 0.0 if middle else sin(a) * 5.6, 0.665 if middle else 0.585 + nth * 0.0105))
	for n in 16:
		var hue := Color(HUES[n % 8])
		if n == 12:
			hue = Color("ffc24a")              # the last one is all gold
		looks.append(Vector4(hue.r, hue.g, hue.b, 2.7 if n < 8 else (7.4 if n == 12 else 5.0)))
		kinds.append([0.0, 2.0, 0.0, 1.0, 0.0, 2.0, 0.0, 0.0][n % 8] if n != 12 else 2.0)
	_many(NightLooks.feather(), stars, beds, who, 22.0)
	_many(NightLooks.perch(), DeepLooks.material(DeepLooks.Mode.STILL), stones)
	var turns := [[] as Array[Transform3D], [] as Array[Transform3D], [] as Array[Transform3D]]
	var own := [PackedColorArray(), PackedColorArray(), PackedColorArray()]
	var spots := PackedVector2Array()
	for bed in beds:
		spots.append(Vector2(bed.origin.x, bed.origin.z))
	var n := 0
	for ring in 5:
		var many := 1 if ring == 0 else ring * 7
		for i in many:
			var a := TAU * (i + 0.5 * float(ring % 2) + _rng.randf_range(-0.18, 0.18)) / many
			var r := ring * 1.13 + _rng.randf_range(-0.14, 0.14)
			var off := Vector2(cos(a), sin(a)) * r
			var stone := seat_turn(world, position, place).origin
			if off.distance_to(Vector2(stone.x, stone.z)) < 1.65 or Array(spots).any(func(p: Vector2) -> bool: return p.distance_to(off) < 0.62):
				continue
			spots.append(off)
			var at := _sand(off.x, off.y)
			var kind := (ring + int(i % 5 == 0)) % 3
			var size := _rng.randf_range(0.78, 1.08)
			turns[kind].append(Transform3D(world.terrain.lean(position.x + at.x, position.z + at.z, 0.4) * Basis(Vector3.UP, _r() * TAU).scaled(Vector3.ONE * size), at))
			own[kind].append(Color(r / 5.0, _r(), _r(), _r()))
			n += 1
	for kind in 3:
		_many(NightLooks.flower(kind), life, turns[kind], own[kind])
	var seeds: Array[Transform3D] = []
	var data := PackedColorArray()
	for burst in 16:
		var lines := SEEDS / 5
		for i in SEEDS:
			# Even over a ball: each line has a few specks, brightest at its end.
			var line := i % lines
			var y := 1.0 - 2.0 * (line + 0.5) / lines
			var a := line * 2.39996 + burst
			var way := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
			way = (way + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 0.035).normalized()
			seeds.append(Transform3D(Basis.IDENTITY, way))
			data.append(Color(burst / 16.0, 1.0 - (i / lines) * 0.17 - 0.05 * _r(), _r(), _r()))
	var dots := _specks(preload("res://shaders/night_burst.gdshader"), seeds, data, 26.0)
	for m: ShaderMaterial in [life, stars, dots]:
		m.set_shader_parameter("bursts", _bursts)
	for m: ShaderMaterial in [stars, dots]:
		m.set_shader_parameter("looks", looks)
	dots.set_shader_parameter("kinds", kinds)


# ------------------------------------------------------------------ 5. Night School

func _school() -> void:
	var mat := _material(preload("res://shaders/night_squid.gdshader"))
	var turns: Array[Transform3D] = []
	var own := PackedColorArray()
	var trail: Array[Transform3D] = []
	var data := PackedColorArray()
	for i in 14:
		# The same sum as bed_of in night_school.gdshaderinc.
		var a := i * 2.39996 + 0.6
		var r := 0.7 + 3.3 * sqrt((i + 0.5) / 14.0)
		var sand := _sand(cos(a) * r, sin(a) * r).y
		turns.append(Transform3D(Basis.IDENTITY, Vector3(0, sand, 0)))
		own.append(Color(i / 14.0, _r(), _r(), _r()))
		for j in TRAIL:
			trail.append(Transform3D(Basis.IDENTITY, Vector3(0, sand, 0)))
			data.append(Color(i / 14.0, (j + _r()) / TRAIL, _r(), _r()))
	_many(NightLooks.squid(), mat, turns, own, 9.0)
	var dots := _specks(preload("res://shaders/night_trail.gdshader"), trail, data, 9.0)
	for m: ShaderMaterial in [mat, dots]:
		m.set_shader_parameter("front", Vector2(front.x, front.z))
	_heaps()


## A heap of sand for each of them to sleep in.
func _heaps() -> void:
	var turns: Array[Transform3D] = []
	for i in 14:
		var a := i * 2.39996 + 0.6
		var r := 0.7 + 3.3 * sqrt((i + 0.5) / 14.0)
		var at := _sand(cos(a) * r, sin(a) * r)
		turns.append(Transform3D(world.terrain.lean(position.x + at.x, position.z + at.z, 0.3) * Basis(Vector3.UP, a).scaled(Vector3.ONE * (2.1 if i == 0 else 1.45)), at))
	_many(NightLooks.mound(), _mounds(), turns)


# ------------------------------------------------------------------ 6. the Low Sky

func _sky() -> void:
	var pictures := NightLooks.drawings()
	var in_it := 300
	var data := PackedFloat32Array()
	data.resize(STARS * pictures.size() * 4)
	for row in pictures.size():
		var points := NightLooks.along(pictures[row], in_it)
		for i in points.size():
			# Spread through the crowd, so slower computers still draw all of it, thinner.
			var n := (i * 187 + row * 31) % STARS
			var at := (row * STARS + n) * 4
			data[at] = points[i].x
			data[at + 1] = points[i].y
			data[at + 2] = 1.0
	var sheet := ImageTexture.create_from_image(Image.create_from_data(STARS, pictures.size(), false, Image.FORMAT_RGBAF, data.to_byte_array()))
	var turns: Array[Transform3D] = []
	var own := PackedColorArray()
	var lean := _lean()
	for i in STARS:
		# The sky: a bowl turned over, wide and not very high.
		var a := i * 2.39996
		var far := sqrt((i + 0.5) / STARS)
		var up := lerpf(20.0, 8.5, far * far) + _rng.randf_range(-2.4, 2.4)
		turns.append(Transform3D(Basis.IDENTITY, Vector3(cos(a) * far * 12.0, up, sin(a) * far * 12.0) + lean))
		# Their beds: a heap in the middle, and some that rolled off.
		var b := i * 2.39996 + 1.0
		var r := 3.5 * sqrt(fposmod(i * 0.7548, 1.0)) if i % 5 else 2.0 + 2.7 * _r()
		var bed := _sand(cos(b) * r, sin(b) * r)
		if bed.distance_to(seat_turn(world, position, place).origin) < 1.5:
			bed = _sand(-bed.x, -bed.z)
		var heap := maxf(0.0, 1.0 - r / 3.4) * 0.55 * fposmod(i * 0.317, 1.0)
		own.append(Color(bed.x / 16.0 + 0.5, (bed.y + 0.10 + heap) / 4.0 + 0.5, bed.z / 16.0 + 0.5, _r()))
	var mat := _specks(preload("res://shaders/night_sky.gdshader"), turns, own, 26.0)
	mat.set_shader_parameter("drawn", sheet)
	mat.set_shader_parameter("heart_of", Vector3(0, 12.6, 0) + lean)
	var hollow: Array[Transform3D] = []
	for i in 9:
		var a := TAU * i / 9.0
		var at := _sand(cos(a) * 3.95, sin(a) * 3.95)
		if Vector3(cos(a), 0, sin(a)).dot(front) > 0.80:
			continue
		hollow.append(Transform3D(Basis(Vector3.UP, a * 3.0).scaled(Vector3(1.0, 0.8, 1.0) * _rng.randf_range(0.7, 1.15)), at))
	_many(NightLooks.perch(), DeepLooks.material(DeepLooks.Mode.STILL), hollow)


## The Well is a shaft: its sky hangs a little toward the middle, clear of the wall.
func _lean() -> Vector3:
	var to := Vector2(DeepSea.WELL.x - position.x, DeepSea.WELL.y - position.z)
	return Vector3(to.x, 0, to.y).limit_length(9.0) if to.length() < 60.0 else Vector3.ZERO


# ------------------------------------------------------------------ every frame, while it's in sight

## How bright it is round there, 0 to 1, over the course of a round.
static func glow_at(i: int, phase: float) -> float:
	if phase < 0.0:
		return 0.0
	var on := smoothstep(0.03, 0.30, phase) * 0.45 + smoothstep(0.48, 0.62, phase) * 0.55
	if i == NightPlaces.BURST:
		on = smoothstep(0.03, 0.15, phase) * 0.35 + 0.65 * smoothstep(0.585, 0.63, phase)
	return on * (1.0 - smoothstep(0.80, 0.965, phase))


func show_at(phase: float, shy: float, reply: float, listening: float) -> void:
	if _long != NightPlaces.round_long():
		_long = NightPlaces.round_long()      # the host may change how long a day is
		for m in _mats:
			m.set_shader_parameter("seconds", _long)
	for m in _mats:
		m.set_shader_parameter("phase", phase)
	for dots in _dots:
		dots.visible = phase >= 0.0 or index == NightPlaces.SKY      # those are the sleepers themselves
	if absf(shy - _shy_was) > 0.002:
		_shy_was = shy
		for m in _mats:
			m.set_shader_parameter("shy", shy)
	if index == NightPlaces.SCHOOL:
		_mats[1].set_shader_parameter("reply", reply)
		_mats[1].set_shader_parameter("listening", listening)
	elif index == NightPlaces.SKY:
		_mats[1].set_shader_parameter("which", float(picture_now()))
	var on := glow_at(index, phase) * (1.0 - 0.94 * shy)
	if index == NightPlaces.BURST:
		on = maxf(on, _flash(phase) * (1.0 - 0.94 * shy))
	var breath := 0.92 + 0.08 * sin(Clock.now * 0.9)
	_light.light_energy = float(BEST[index]) * on * breath + reply * 1.4
	_low.light_energy = float(BEST[index]) * (0.55 * on + 0.10 * float(phase >= 0.0) * (1.0 - shy)) * breath
	for light: OmniLight3D in [_light, _low]:
		light.visible = light.light_energy > 0.005


## A picture each round. The first round of the next night goes on where the last one stopped.
static func picture_now(at := Clock.now) -> int:
	return posmod((int(at / Clock.DAY)) * NightPlaces.rounds() + NightPlaces.number(at) + int(at / Clock.DAY), 4)


func _flash(phase: float) -> float:
	var sum := 0.0
	for b in _bursts:
		var since := (phase - b.w) * NightPlaces.round_long()
		if since > 0.0 and since < 9.0:
			sum += smoothstep(0.0, 0.5, since) * exp(-since * 0.45) * 0.55
	return minf(sum, 1.35)


func burst_times() -> Array:
	return _bursts.map(func(b: Vector4) -> float: return b.w)
