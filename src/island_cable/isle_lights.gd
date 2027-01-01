class_name IsleLights
extends Node3D
## What an island gets for its sparks: a post with a jar on the jetty, and once there's a cable a string of
## lamps from there up to the front door, lit windows, and one thing of their own. Each island is one mesh
## for all of its lamps and one batch of dots for whoever looks from far away.

const POLE := 2.25
const BULBS_EVERY := 0.86
const SEEN := 165.0
const FAR := 560.0
const ALL_ON := 4.6                # seconds until the last lamp is on
const SHOWS := 11.0                # so long they're lit when the cable goes in

## Where the thing of their own stands, from the middle of the island.
const THING := [Vector2(-6.45, 7.75), Vector2.ZERO, Vector2(3.3, 11.6), Vector2(-2.6, 9.8), Vector2.ZERO]
const TONES := [Color("ffb45c"), Color("ff9a6b"), Color("8ff0dc"), Color("dba6ff"), Color("b9e67a")]
const WARM := Color("ffcf86")
const WOOD := Color("a77352")
const DARK := Color("5b4636")

var cable: IslandCable
var site: IsleSite
var isle := 0
var since := -1.0
var shine := 0.0
var show_left := 0.0
var lamps: Array = []              # where each lamp is and its turn: [Vector3, 0 to 1]
var _post: Node3D
var _fill: MeshInstance3D
var _plug: MeshInstance3D
var _string: MeshInstance3D
var _dots: MultiMeshInstance3D
var _lights: Array[OmniLight3D] = []
var _thing: Node3D                 # a radio that bounces
var _music: AudioStreamPlayer3D
var _board: Label3D
var _popped := 0


## MeshKit's corners with what the lamps' shader needs to know beside them.
class Kit:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var pivot := PackedFloat32Array()

	func add(k: MeshKit, turn := 0.0, moves := 0.0, phase := 0.0, round_ := Vector3.ZERO) -> void:
		k.soften()
		v.append_array(k.verts)
		n.append_array(k.norms)
		c.append_array(k.cols)
		for i in k.verts.size():
			uv.append(Vector2(turn, moves))
			uv2.append(Vector2(0, phase))
			pivot.append_array([round_.x, round_.y, round_.z, 0.0])

	func commit() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_CUSTOM0] = pivot
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		return mesh


static var _mat: ShaderMaterial
static var _far: ShaderMaterial


func setup() -> void:
	name = "Isle%d" % isle
	_post = Node3D.new()
	_post.position = cable.post_at(isle)
	add_child(_post)
	_mesh(_post, CableLooks.post(), Scenery.material())
	_fill = _mesh(_post, CableLooks.post_fill(), Scenery.material())
	_fill.position = CableLooks.JAR_AT + Vector3.UP * 0.015
	_fill.hide()
	_mesh(_post, CableLooks.post_glass(), LivelyLooks.glass())


func _mesh(parent: Node3D, mesh: Mesh, mat: Material, seen := SEEN) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	Settings.draw_until(mi, seen)
	parent.add_child(mi)
	return mi


## The cable is in: everything the islander puts up for it.
func connect_up() -> void:
	if _string != null:
		return
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/isle_lights.gdshader")
		_far = ShaderMaterial.new()
		_far.shader = preload("res://shaders/isle_far_lights.gdshader")
	var at := _post.position
	_plug = _mesh(_post, CableLooks.plug(minf(site.world.terrain.height(at.x - 0.5, at.z) - at.y - 0.05, -0.4)), Scenery.material())
	var kit := Kit.new()
	lamps.clear()
	_hang(kit)
	_windows(kit)
	_own(kit)
	_string = _mesh(self, kit.commit(), _mat)
	_string.extra_cull_margin = 1.0
	_batch()
	for row: Array in [[at + Vector3(0.1, 2.1, 0), 9.0], [lamps[lamps.size() / 2][0], 11.0]]:
		var light := OmniLight3D.new()
		light.position = row[0]
		light.light_color = WARM
		light.omni_range = row[1]
		light.distance_fade_enabled = true
		light.distance_fade_begin = 60.0
		light.distance_fade_length = 14.0
		light.visible = false
		add_child(light)
		_lights.append(light)
	_tell()


func disconnect_all() -> void:
	for node: Node in [_plug, _string, _dots, _thing, _board] + _lights:
		if node != null:
			node.queue_free()
	_plug = null
	_string = null
	_dots = null
	_thing = null
	_board = null
	_music = null
	_lights.clear()
	lamps.clear()
	since = -1.0
	shine = 0.0
	show_left = 0.0


# ------------------------------------------------------------------ building it

func _ground(by: Vector2) -> Vector3:
	return site.ground(by)


## Where the string goes: from the post along the path up to the porch.
func way() -> Array[Vector3]:
	var end: Vector2 = IsleSite.HOUSE[isle] + Vector2(0, 3.9)
	var path: Array[Vector2] = [Vector2(2, 19), Vector2(4, 13), (end + Vector2(2, 13)) * 0.5, end]
	if isle == 2:
		path = [Vector2(2, 19), Vector2(8, 13), Vector2(11, 8), Vector2(11, 1), end]
	var tops: Array[Vector3] = [_post.position + Vector3(0, CableLooks.JAR_AT.y + CableLooks.JAR_HIGH + 0.15, 0)]
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var aside := (b - a).normalized().orthogonal() * 1.35
		var n := maxi(1, roundi(a.distance_to(b) / 6.0))
		for j in n:
			var spot := a.lerp(b, (j + 0.5) / n) + aside * (1.0 if isle != 1 else -1.0)
			var foot := _ground(spot)
			if foot.y > 0.35:
				tops.append(foot + Vector3.UP * POLE)
	var w := 2.08 if isle == 0 else 2.33
	tops.append(site.home + Vector3(1.44, 2.12, w + 1.29))
	tops.append(site.home + Vector3(-1.44, 2.12, w + 1.29))
	return tops


func _hang(kit: Kit) -> void:
	var tops := way()
	var all := 0.0
	for i in tops.size() - 1:
		all += tops[i].distance_to(tops[i + 1])
	var along := 0.0
	var poles := MeshKit.new()
	for i in range(1, tops.size() - 2):
		var foot := tops[i] - Vector3.UP * POLE
		poles.rod(foot - Vector3.UP * 0.4, tops[i], 0.062, 0.042, 10, WOOD)
		poles.blob(foot + Vector3.UP * 0.02, Vector3(0.13, 0.07, 0.13), DARK, 5, 11)
		poles.blob(tops[i] + Vector3.UP * 0.04, Vector3.ONE * 0.075, TONES[isle], 6, 12)
		poles.hoop(tops[i] - Vector3.UP * 0.5, 0.053, 0.016, TONES[isle], Basis.IDENTITY, 12, 6)
	poles.rod(tops[0] - Vector3.UP * 0.1, tops[0] + Vector3.UP * 0.02, 0.018, 0.018, 7, DARK)
	kit.add(poles)
	for i in tops.size() - 1:
		var long := tops[i].distance_to(tops[i + 1])
		var sags := minf(0.075 * long, 0.50)
		var point := func(t: float) -> Vector3:
			var at := tops[i].lerp(tops[i + 1], t) - Vector3.UP * sags * 4.0 * t * (1.0 - t)
			at.y = maxf(at.y, minf(site.world.terrain.height(at.x, at.z) + 1.75, maxf(tops[i].y, tops[i + 1].y)))
			return at
		var wire := MeshKit.new()
		var steps := 7
		for s in steps:
			wire.rod(point.call(float(s) / steps), point.call((s + 1.0) / steps), 0.012, 0.012, 4, DARK, false)
		kit.add(wire)
		var n := maxi(1, roundi(long / BULBS_EVERY))
		for b in n:
			var t := (b + 0.5) / n
			var at: Vector3 = point.call(t) - Vector3.UP * 0.085
			var turn := (along + long * t) / all
			var lamp := MeshKit.new()
			lamp.blob(at, Vector3(0.060, 0.075, 0.060), MeshKit.glow(WARM if lamps.size() % 3 else TONES[isle], 0.94), 5, 9)
			lamp.rod(at + Vector3.UP * 0.055, at + Vector3.UP * 0.10, 0.026, 0.022, 7, DARK)
			kit.add(lamp, turn)
			lamps.append([at, turn])
		along += long


## Glass over the glass of the windows, a little in front of it.
func _windows(kit: Kit) -> void:
	var w := 2.08 if isle == 0 else 2.33
	for a: float in [-1.52, 1.52, 2.8]:
		var out := Vector3(sin(a), 0, cos(a))
		var mid := site.home + out * (w + 0.13) + Vector3.UP * 1.65
		var pane := MeshKit.new()
		pane.rod(mid + out * 0.13, mid + out * 0.222, 0.338, 0.322, 14, MeshKit.glow(Color("ffdf9c"), 0.95))
		kit.add(pane, 1.0)
		lamps.append([mid + out * 0.3, 1.0])
	# And one in the door, which looks at whoever comes up the path.
	var door := site.home + Vector3(0, 1.28, w + 0.15 + 0.205)
	var eye := MeshKit.new()
	eye.blob(door, Vector3(0.17, 0.17, 0.05), MeshKit.glow(Color("ffdf9c"), 0.95), 6, 14)
	kit.add(eye, 1.0)
	lamps.append([door + Vector3(0, 0, 0.1), 1.0])


func _own(kit: Kit) -> void:
	match isle:
		0: _radio()
		1: _sign(kit)
		2: _round(kit)
		3: _moths(kit)
		4: _rod_lamp(kit)


## Purl's radio on a stump by the fire.
func _radio() -> void:
	var at := _ground(THING[0])
	var stump := MeshKit.new()
	stump.rod(at - Vector3.UP * 0.25, at + Vector3.UP * 0.42, 0.27, 0.23, 14, DARK.lightened(0.1))
	stump.rod(at + Vector3.UP * 0.415, at + Vector3.UP * 0.43, 0.20, 0.20, 14, Color("e2b27a"))
	stump.soften()
	_thing = Node3D.new()
	add_child(_thing)
	_mesh(_thing, stump.commit(), Scenery.material(), 90.0)
	var box := Node3D.new()
	box.name = "Box"
	box.position = at + Vector3.UP * 0.43
	box.rotation.y = 0.9
	_thing.add_child(box)
	_mesh(box, CableLooks.cached("radio", func(k: MeshKit) -> void:
		Homely._soft(k, Vector3(0, 0.15, 0), Vector3(0.50, 0.30, 0.20), 0.085, Color("e8705c"))
		k.blob(Vector3(-0.115, 0.145, 0.095), Vector3(0.095, 0.095, 0.022), Color("ffe9c6"), 7, 16)
		for i in 5:
			var a := TAU * i / 5.0
			k.blob(Vector3(-0.115 + cos(a) * 0.05, 0.145 + sin(a) * 0.05, 0.116), Vector3(0.011, 0.011, 0.006), DARK, 4, 7)
		k.blob(Vector3(0.115, 0.190, 0.098), Vector3(0.085, 0.038, 0.014), MeshKit.glow(Color("ffdf9c"), 0.7), 6, 14)
		for x: float in [0.065, 0.165]:
			k.rod(Vector3(x, 0.095, 0.09), Vector3(x, 0.095, 0.125), 0.027, 0.024, 11, Color("f2c24c"))
		k.hoop(Vector3(0, 0.30, 0), 0.11, 0.014, DARK, Basis(Vector3.RIGHT, PI * 0.5), 16, 6)
		k.rod(Vector3(0.19, 0.29, -0.03), Vector3(0.34, 0.66, -0.05), 0.008, 0.006, 6, Color("9fb9bf"))
		k.blob(Vector3(0.34, 0.66, -0.05), Vector3.ONE * 0.017, Color("f2c24c"), 5, 8)), Scenery.material(), 90.0)
	_music = AudioStreamPlayer3D.new()
	_music.bus = "Music"
	_music.stream = PowerLooks._music()
	_music.max_distance = 22.0
	_music.unit_size = 2.6
	_music.volume_db = -15.0
	_music.pitch_scale = 0.84
	box.add_child(_music)


## Marm's sign on the edge of the porch: a bowl with steam, and what's in it.
func _sign(kit: Kit) -> void:
	var at := site.home + Vector3(0, 2.44, 2.33 + 1.52)
	var board := MeshKit.new()
	for x: float in [-0.42, 0.42]:
		board.rod(at + Vector3(x, -0.06, 0), at + Vector3(x, 0.14, 0), 0.035, 0.035, 9, DARK)
	Homely._soft(board, at + Vector3(0, 0.44, 0), Vector3(1.38, 0.66, 0.10), 0.10, Color("974b5d"))
	Homely._soft(board, at + Vector3(0, 0.44, 0.03), Vector3(1.24, 0.53, 0.07), 0.08, Color("4b3340"))
	kit.add(board)
	var bowl := MeshKit.new()
	bowl.blob(at + Vector3(-0.38, 0.35, 0.075), Vector3(0.155, 0.085, 0.025), MeshKit.glow(Color("ff9a6b"), 0.95), 7, 16)
	for i in 3:
		for s in 4:
			var y := 0.47 + s * 0.045
			bowl.rod(at + Vector3(-0.46 + i * 0.08 + sin(s * 1.9) * 0.014, y, 0.075), at + Vector3(-0.46 + i * 0.08 + sin((s + 1) * 1.9) * 0.014, y + 0.045, 0.075), 0.011, 0.011, 6, MeshKit.glow(Color("fff0c7"), 0.95))
	kit.add(bowl, 1.0)
	lamps.append([at + Vector3(0, 0.44, 0.15), 1.0])
	_board = Label3D.new()
	_board.text = "SOUP"
	_board.font = UiKit.FONT
	_board.font_size = 96
	_board.outline_size = 0
	_board.pixel_size = 0.0036
	_board.position = at + Vector3(0.19, 0.44, 0.072)
	_board.shaded = false
	_board.visibility_range_end = 90.0
	add_child(_board)


## Wicket's lanterns go round a pole, for no reason.
func _round(kit: Kit) -> void:
	var at := _ground(THING[2])
	var pole := MeshKit.new()
	pole.rod(at - Vector3.UP * 0.4, at + Vector3.UP * 2.5, 0.085, 0.055, 12, WOOD)
	pole.blob(at + Vector3.UP * 0.03, Vector3(0.24, 0.09, 0.24), DARK, 5, 14)
	pole.blob(at + Vector3.UP * 2.56, Vector3.ONE * 0.10, Color("f2c24c"), 7, 13)
	kit.add(pole)
	var ring := MeshKit.new()
	ring.hoop(at + Vector3.UP * 2.3, 0.62, 0.030, Color("76b7aa"), Basis.IDENTITY, 30, 8)
	for i in 5:
		var dir := Vector3(cos(TAU * i / 5.0), 0, sin(TAU * i / 5.0))
		ring.rod(at + Vector3.UP * 2.42 + dir * 0.05, at + Vector3.UP * 2.3 + dir * 0.62, 0.018, 0.018, 6, DARK)
		ring.rod(at + Vector3.UP * 2.3 + dir * 0.62, at + Vector3.UP * 2.1 + dir * 0.62, 0.010, 0.010, 5, DARK)
	kit.add(ring, 0.0, 1.0, 0.0, at)
	for i in 5:
		var dir := Vector3(cos(TAU * i / 5.0), 0, sin(TAU * i / 5.0))
		var lamp := MeshKit.new()
		var c: Color = [Color("ffcf86"), Color("8ff0dc"), Color("ff9fb4"), Color("b9d3ff"), Color("ffe36b")][i]
		lamp.blob(at + Vector3.UP * 1.95 + dir * 0.62, Vector3(0.12, 0.15, 0.12), MeshKit.glow(c, 0.95), 7, 13)
		for y: float in [1.82, 2.08]:
			lamp.rod(at + Vector3.UP * (y - 0.018) + dir * 0.62, at + Vector3.UP * (y + 0.018) + dir * 0.62, 0.075, 0.068, 10, DARK)
		kit.add(lamp, 0.2 + i * 0.15, 1.0, 0.0, at)
	lamps.append([at + Vector3.UP * 1.95, 0.4])


## A tall lamp for Moth to read by, and who comes to read over their shoulder.
func _moths(kit: Kit) -> void:
	var at := _ground(THING[3])
	var pole := MeshKit.new()
	var top := at + Vector3(0.34, 2.12, 0.1)
	pole.rod(at - Vector3.UP * 0.4, at + Vector3.UP * 1.9, 0.060, 0.044, 11, WOOD)
	pole.rod(at + Vector3.UP * 1.9, at + Vector3(0.14, 2.24, 0.04), 0.044, 0.036, 10, WOOD)
	pole.rod(at + Vector3(0.14, 2.24, 0.04), top + Vector3.UP * 0.13, 0.036, 0.030, 10, WOOD)
	pole.blob(at + Vector3.UP * 0.03, Vector3(0.20, 0.08, 0.20), DARK, 5, 13)
	ScoopLooks._turned(pole, top - Vector3.UP * 0.07, [[0.0, 0.215], [0.02, 0.23], [0.12, 0.17], [0.20, 0.07], [0.22, 0.0]], Color("b495c4"), 18)
	kit.add(pole)
	var lamp := MeshKit.new()
	lamp.blob(top - Vector3.UP * 0.08, Vector3(0.13, 0.11, 0.13), MeshKit.glow(Color("ffe2a4"), 0.96), 7, 14)
	kit.add(lamp, 0.5)
	lamps.append([top, 0.5])
	for i in 7:
		var moth := MeshKit.new()
		var a := i * 2.4
		var where := top + Vector3(cos(a), 0, sin(a)) * (0.30 + 0.07 * i) + Vector3.UP * (0.18 * sin(i * 1.7) - 0.05)
		var ahead := Vector3(-sin(a), 0, cos(a))
		var out := Vector3(cos(a), 0, sin(a))
		moth.blob(where, Vector3(0.018, 0.016, 0.018), Color("fff0d8"), 4, 7)
		for side: float in [-1.0, 1.0]:
			moth.fin(where, where + out * side * 0.075 + ahead * 0.035 + Vector3.UP * 0.045, where + out * side * 0.065 - ahead * 0.055 + Vector3.UP * 0.03, Color("f4e2f5"))
		kit.add(moth, 0.0, 2.0, fposmod(i * 0.37, 1.0), top)


## Tuck's lamp leans out over the water at the end of the jetty.
func _rod_lamp(kit: Kit) -> void:
	var end := IslandCable.jetty(site)[1]
	var at := Vector3(end.x - 0.86, end.y + 0.06, end.z - 0.45)
	var pole := MeshKit.new()
	var bends: Array[Vector3] = [at, at + Vector3(0, 1.5, 0), at + Vector3(0.05, 1.95, 0.16), at + Vector3(0.16, 2.14, 0.46), at + Vector3(0.24, 2.06, 0.74)]
	for i in bends.size() - 1:
		pole.rod(bends[i], bends[i + 1], 0.055 - i * 0.007, 0.050 - i * 0.007, 10, WOOD)
		pole.blob(bends[i + 1], Vector3.ONE * (0.050 - i * 0.007), WOOD, 5, 10)
	pole.blob(at + Vector3.UP * 0.02, Vector3(0.17, 0.07, 0.17), DARK, 5, 13)
	var top := bends[-1]
	ScoopLooks._turned(pole, top - Vector3.UP * 0.15, [[0.0, 0.20], [0.02, 0.215], [0.11, 0.15], [0.17, 0.05], [0.19, 0.0]], Color("53755b"), 18)
	kit.add(pole)
	var lamp := MeshKit.new()
	lamp.blob(top - Vector3.UP * 0.16, Vector3(0.12, 0.10, 0.12), MeshKit.glow(Color("ffe2a4"), 0.96), 7, 14)
	kit.add(lamp, 0.0)
	lamps.append([top - Vector3.UP * 0.1, 0.0])


## Where Tuck sits with a rod while it's lit, or INF.
static func seat(site_: IsleSite) -> Vector3:
	if site_.index != 4:
		return Vector3.INF
	var end := IslandCable.jetty(site_)[1]
	return Vector3(end.x - 0.20, end.y + 0.06, end.z + 0.02)


## How high the jetty's planks are there, or far down where there are none.
static func planks(site_: IsleSite, at: Vector3) -> float:
	var ends := IslandCable.jetty(site_)
	if absf(at.x - ends[0].x) > 1.2 or at.z < ends[0].z - 0.3:
		return -INF
	return lerpf(ends[0].y, ends[1].y, clampf((at.z - ends[0].z) / (ends[1].z - ends[0].z), 0.0, 1.0)) + 0.06


func _batch() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	var few := range(lamps.size()).filter(func(i: int) -> bool: return i % 2 == 0 or float(lamps[i][1]) >= 1.0)
	mm.instance_count = few.size()
	for n in few.size():
		var row: Array = lamps[few[n]]
		var big := 1.0 if float(row[1]) < 1.0 else 1.7
		mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, row[0]))
		mm.set_instance_color(n, (WARM if n % 4 else TONES[isle]).srgb_to_linear())
		mm.set_instance_custom_data(n, Color(row[1], big, fposmod(n * 0.377, 1.0)))
	_dots = MultiMeshInstance3D.new()
	_dots.multimesh = mm
	_dots.material_override = _far
	_dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dots.extra_cull_margin = 4.0
	_dots.visibility_range_end = FAR
	_dots.visible = false
	add_child(_dots)


# ------------------------------------------------------------------ while it runs

func lit() -> bool:
	return since >= 0.0 and shine > 0.01


## They come on one after the other, from the jetty up to the house.
func run(on: bool, delta: float, eye: Vector3, at_once := false) -> void:
	if _string == null:
		return
	show_left = maxf(show_left - delta, 0.0)
	on = on or show_left > 0.0
	var was := [since, shine]
	if on:
		if since < 0.0 or shine < 0.05 and since > ALL_ON:
			since = 100.0 if at_once or not Settings.now.flashes else 0.0
			_popped = 0 if since == 0.0 else lamps.size()
			shine = 1.0 if at_once or since == 0.0 else 0.0
		since = minf(since + delta, 100.0)
		shine = move_toward(shine, 1.0, delta * 0.8)
	elif since >= 0.0:
		shine = move_toward(shine, 0.0, delta * 0.7)
		if shine <= 0.0:
			since = -1.0
	if was != [since, shine] and (since < ALL_ON + 1.0 or was[1] != shine):
		_tell()
	if since >= 0.0 and _popped < lamps.size() and since < ALL_ON:
		_pop(eye)
	var near := eye.distance_squared_to(_post.position) < 55.0 * 55.0
	if _thing != null:
		var plays := lit() and since > 2.5 and near and not cable.world.play.band.near      # somebody plays themselves
		if plays != _music.playing:
			if plays:
				_music.play()
			else:
				_music.stop()
		if plays:
			var beat := fposmod(since if since < 100.0 else Clock.now, 0.536) / 0.536
			(_thing.get_node("Box") as Node3D).scale = Vector3(1.0 - 0.03 * sin(beat * TAU), 1.0 + 0.055 * sin(beat * TAU), 1.0)


func _pop(eye: Vector3) -> void:
	var n := 0
	for row: Array in lamps:
		n += int(float(row[1]) * 4.0 < since)
	if n > _popped:
		var at: Vector3 = lamps[mini(n - 1, lamps.size() - 1)][0]
		if eye.distance_squared_to(at) < 42.0 * 42.0 and _popped % 2 == 0:
			Sfx.play_at("cable_lamp", at, -11.0, 0.86 + 0.5 * n / lamps.size(), 34.0)
		_popped = n


func _tell() -> void:
	for node: GeometryInstance3D in [_string, _dots]:
		node.set_instance_shader_parameter("since", since)
		node.set_instance_shader_parameter("shine", shine)
	_dots.visible = lit()
	for i in _lights.size():
		_lights[i].light_energy = 1.25 * shine * smoothstep(0.2 + i * 1.8, 0.9 + i * 1.8, since)
		_lights[i].visible = lit()
	if _board != null:
		var on := shine * smoothstep(4.0, 4.4, since)
		_board.modulate = Color("6b5560").lerp(Color("ffe7a8"), on)


func fill(share: float) -> void:
	_fill.visible = share > 0.01
	_fill.scale.y = maxf(share, 0.02)
