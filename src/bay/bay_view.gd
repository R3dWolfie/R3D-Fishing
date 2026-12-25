class_name BayView
extends Node3D
## Draws how far the bay has come, on this computer: lamp posts, boats that stay, the market boat's
## mark, the tea stall, lights strung along the pier, fishing boats in the dark, and the windows of
## the lighthouse. Built again only when something changed. What glows does it in a shader, from the
## shared clock, and many small things share one mesh.

const SLOW := 0.5
const GLINTS := 8                            # as many as shaders/lantern_glints.gdshaderinc takes
const NEAR_GLINTS := 60.0
const ROW_LIGHT := 7.2
const PEOPLE_NEAR := 64.0                    # further off nobody is drawn, like the neighbours
const OUT_FROM := 0.60                       # share of the day: the fishing boats row out
const OUT_BY := 0.70
const HOME_FROM := 0.955                     # and home again, before it's light
const NIGHT_SPOTS := [Vector2(-34, -118), Vector2(38, -132), Vector2(6, -158), Vector2(76, -104), Vector2(-78, -138), Vector2(-52, -92), Vector2(112, -140)]
## The lighthouse windows that look at the pier, one for each piece of the lens: height, and a bit to the side.
const WINDOWS := [Vector2(4.6, 0.05), Vector2(9.5, -0.05), Vector2(14.4, 0.05), Vector2(19.3, -0.05)]
const FLOATS := [Vector2(-4.6, -45.0), Vector2(4.8, -48.5), Vector2(-3.6, -58.9), Vector2(5.4, -55.6), Vector2(-7.6, -50.0), Vector2(3.9, -63.4), Vector2(-2.2, -65.4),
	Vector2(-6.0, -40.4), Vector2(4.4, -42.4), Vector2(8.2, -51.2), Vector2(-10.6, -45.6), Vector2(-7.8, -61.6), Vector2(8.6, -61.0), Vector2(1.6, -68.0)]
const PERCHES := 4

var bay: Bay
var _poles := MultiMeshInstance3D.new()
var _lanterns := MultiMeshInstance3D.new()
var _glows := MultiMeshInstance3D.new()      # round every lantern and lamp at the pier
var _far := MultiMeshInstance3D.new()        # the boats out in the bay
var _far_boats := MultiMeshInstance3D.new()
var _panes := MultiMeshInstance3D.new()      # the lighthouse
var _pane_glow := MultiMeshInstance3D.new()
var _boat_glow := MultiMeshInstance3D.new()  # round the lamp of every boat that is out after dark
var _lit: Array[Node3D] = []                 # those boats
var _lights: Array[OmniLight3D] = []
var _stage := Node3D.new()                   # everything else a step brings, built again with it
var _beach: Node3D
var _bucket: Node3D
var _paper: ShaderMaterial                   # what the paper lanterns are made of
var _floats: MultiMeshInstance3D             # small lights on the water, at the last step
var _steam: MeshInstance3D                   # out of the kettle while somebody pours
var _gulls: Array[MeshInstance3D] = []
var _perch: Array[Vector3] = []
var _up := {}                                # lamp -> when its post went up here, for a small pop
var _hung := {}                              # lamp -> when the lantern did
var _in_paws: MeshInstance3D                 # the lantern that is being hung
var _shown := []
var _stands := []
var _stood := true                           # the stall was there the last time we looked
var _fits := []
var _open := []                               # which of FLOATS have open water
var _slow := 0.0
var _ladder: MeshInstance3D
var _rig := {}                               # the boat somebody rows in: its hull and oars
var _off := {}                               # gull -> when it flew off
var _shining := false
var _noise := {}                             # sound and lamp -> the moment it was for


func _ready() -> void:
	process_priority = 30                    # after the walking, and after the bodies have moved their arms
	for pair: Array in [[_poles, BayLooks.pole(), Scenery.material()], [_lanterns, BayLooks.lantern(), _shader("bay_lantern")], [_glows, _quad(), _shader("bay_glow")],
			[_far, _quad(), _shader("bay_glow")], [_far_boats, BayLooks.night_boat(), Scenery.material()], [_panes, _pane(), _pane_paint()], [_pane_glow, _quad(), _shader("bay_glow")], [_boat_glow, _quad(), _shader("bay_glow")]]:
		var node: MultiMeshInstance3D = pair[0]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = pair[1]
		node.multimesh = many
		node.material_override = pair[2]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.extra_cull_margin = 4.0
		add_child(node)
	_poles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	Settings.draw_until(_poles, 150.0)
	Settings.draw_until(_lanterns, 190.0)
	add_child(_stage)
	for z: float in Bay.ROWS:
		var light := OmniLight3D.new()
		light.light_color = Color("ffc585")
		light.omni_range = ROW_LIGHT
		light.omni_attenuation = 1.1
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = 42.0
		light.distance_fade_length = 14.0
		light.position = Vector3(0, Scenery.DECK + 1.75, z)
		light.visible = false
		add_child(light)
		_lights.append(light)
	_ladder = MeshInstance3D.new()
	_ladder.mesh = BayLooks.ladder()
	_ladder.material_override = Scenery.material()
	_ladder.hide()
	add_child(_ladder)
	_in_paws = MeshInstance3D.new()
	_in_paws.mesh = BayLooks.lantern()
	_in_paws.material_override = _lanterns.material_override
	_in_paws.hide()
	add_child(_in_paws)
	for i in PERCHES:
		var gull := MeshInstance3D.new()
		gull.mesh = BayLooks.gull()
		gull.material_override = Scenery.material()
		Settings.draw_until(gull, 70.0)
		gull.hide()
		add_child(gull)
		_gulls.append(gull)
	bay.changed.connect(func() -> void: _slow = 0.0)


static func _shader(name_: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/%s.gdshader" % name_)
	mat.render_priority = 2 if name_ == "bay_glow" else 0      # after the sea, or the sea is drawn over it
	return mat


static func _quad() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	return quad


## A window: its frame, and the pane that glows once its piece of the lens is back.
static func _pane() -> ArrayMesh:
	var k := MeshKit.new()
	k.blob(Vector3.ZERO, Vector3(0.62, 0.90, 0.10), Color("5b4a48"), 6, 12)
	k.blob(Vector3(0, 0, 0.05), Vector3(0.48, 0.75, 0.10), MeshKit.glow(Color("ffcf7c"), 0.99), 6, 12)
	k.box(Vector3(0, 0, 0.15), Vector3(0.07, 1.46, 0.05), Color("5b4a48"))
	k.box(Vector3(0, 0.06, 0.15), Vector3(0.94, 0.07, 0.05), Color("5b4a48"))
	return k.commit()


static func _pane_paint() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/bay_pane.gdshader")
	return mat


func _part(mesh: Mesh, at: Transform3D, mat: Material = null, far := 130.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat if mat != null else Scenery.material()
	mi.transform = at
	Settings.draw_until(mi, far)
	_stage.add_child(mi)
	return mi


# ------------------------------------------------------------------ built again when it changed

func _process(delta: float) -> void:
	if not Net.active or bay.world.me == null and get_viewport().get_camera_3d() == null:
		return
	_slow -= delta
	if _slow <= 0.0:
		_slow = SLOW
		_look()
		_light_boats()
	_pop_lamps()
	_sounds()
	_boats_out()
	_boat_glows()
	_perform()
	_sit_gulls(delta)


func _look() -> void:
	var world := bay.world
	if bay.moor >= 0:
		world.scenery.set_moored(bay.boats > 0, Bay.MOORINGS[bay.moor][0], Bay.MOORINGS[bay.moor][1], Bay.MOORINGS[bay.moor][2])
	else:
		world.scenery.set_moored(false)
	var busy := working()
	var board := world.contest.board != null and world.contest.board.position.x > 0.0
	var stands := [world.neighbours._layout, bay.hung, busy, board]
	if stands != _stands:                    # only looked at again when somebody built
		_stands = stands
		_fits = range(Bay.LAMPS.size()).map(func(n: int) -> bool: return (n < bay.hung or n == busy) and bay.lamp_fits(n))
		_open = range(FLOATS.size()).filter(func(i: int) -> bool:
			var c := NeighbourRoom.cell_at(Vector3(FLOATS[i].x, 0.8, FLOATS[i].y))
			return not world.base.slots.has(Base.key(c, 0)) and not world.base.slots.has(Base.key(c, 1)))
	var fits := _fits
	var night := world.festivals.showing
	var lens := world.goal.have.duplicate()
	var now := [bay.step, fits, bay.hung, bay.strung, bay.stall_up, bay.boats, bay.moor, bay.beach, bay.stall, night, _open, lens, board, not bay.market_berth().is_empty()]
	if now != _shown:
		_shown = now
		_build(fits, night)
	_shine()
	var cam := get_viewport().get_camera_3d()
	for actor: NeighbourActor in bay.folk.actors.values() if cam != null else []:
		actor.show_near(cam.global_position.distance_squared_to(NeighbourPose.read(actor.plan).at) < PEOPLE_NEAR ** 2)
	var dark := Bay.dark()
	for i in _lights.size():
		var here := range(Bay.LAMPS.size()).any(func(n: int) -> bool: return fits[n] and Bay.LAMPS[n][1] == i)
		_lights[i].visible = here and dark
		_lights[i].light_energy = 1.15 * (1.0 - smoothstep(-0.02, 0.09, Clock.sun()))


func _build(fits: Array, fest: int) -> void:
	for old: Node in _stage.get_children():
		_stage.remove_child(old)                 # at once, or its name is still taken
		old.queue_free()
	_beach = null
	_bucket = null
	_steam = null
	_floats = null
	# On Lantern night the festival hangs its own paper lanterns from every post.
	var paper := fest == Seasons.AUTUMN
	var up: Array[int] = []
	for n in fits.size():
		if fits[n] and not paper:
			up.append(n)
			var seen := Clock.now if bay.folk.at_work() else -100.0
			if not _up.has(n):
				_up[n] = seen
			if n < bay.hung and not _hung.has(n):
				_hung[n] = seen
	for had: Dictionary in [_up, _hung]:
		for n: int in had.keys():
			if not n in up:
				had.erase(n)
	_lamps(up)
	_windows()
	if bay.boats > 1 and bay.beach >= 0:
		_beach = Node3D.new()
		_stage.add_child(_beach)
		_beach.transform = bay.beach_at()
		var hull := MeshInstance3D.new()
		hull.mesh = BayLooks.beach_boat()
		hull.material_override = Scenery.material()
		_beach.add_child(hull)
		Scenery.keep_dry(hull, Scenery.boat_rim(0.80))
		var row: Vector3 = Bay.BEACH[bay.beach]
		var ahead := Vector3(-sin(row.z), 0, -cos(row.z))
		var stake := Vector3(row.x, 0, row.y) + ahead * 3.6 + Vector3(0.5, 0, 0)
		stake.y = bay.world.terrain.height(stake.x, stake.z)
		_part(BayLooks.stake(), Transform3D(Basis.IDENTITY, stake))
		_part(_rope(stake + Vector3(0.05, 0.36, 0), _beach.transform * (Vector3(0, 1.45, -2.45) * 0.80)), Transform3D.IDENTITY)
	if not bay.market_berth().is_empty():
		_part(BayLooks.market_mark(), Transform3D(Basis.IDENTITY, Vector3(Bay.POST, Scenery.DECK, Bay.MARKET.land.z)))
	if bay.step >= 2:
		_bucket = Node3D.new()
		_stage.add_child(_bucket)
		_bucket.position = BayFolk.FISHING + Vector3(-0.08, 0, 0.62)
		for part: ArrayMesh in [StockLooks.bucket(), BayLooks.tails()]:
			var mi := MeshInstance3D.new()
			mi.mesh = part
			mi.material_override = Scenery.material()
			Settings.draw_until(mi, 40.0)
			_bucket.add_child(mi)
		_bucket.hide()
	var stall := bay.stall_spot()
	if stall.origin.is_finite() and bay.stall_up:
		var stand := _part(BayLooks.stall(), stall)
		if not _stood and bay.folk.pours():      # it has just been put up
			stand.scale = Vector3.ONE * 0.2
			stand.create_tween().tween_property(stand, "scale", Vector3.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			Sfx.play_at("build", stall.origin, -8.0, 0.9, 30.0)
		_steam = _part(KitchenLooks._cached("steam", KitchenLooks._vapour.bind(false)), stall * Transform3D(Basis.from_scale(Vector3.ONE * 0.62), Vector3(-0.44, 1.24, 0.02)), KitchenLooks.steam_mat(), 30.0)
		_steam.set_instance_shader_parameter("steam_pose", Vector4(0.3, 10.0, 0.0, 1.0e9))
		_steam.set_instance_shader_parameter("steam_strength", 1.1)
		_steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light := OmniLight3D.new()
		light.light_color = Color("ffc585")
		light.omni_range = 5.5
		light.light_energy = 1.0
		light.distance_fade_enabled = true
		light.distance_fade_begin = 36.0
		light.distance_fade_length = 10.0
		light.position = stall * (BayLooks.STALL_LIGHT - Vector3(0, 0.35, -0.2))
		light.name = "StallLight"
		_stage.add_child(light)
	_stood = bay.stall_up
	if bay.step >= BayDeeds.LAST:
		_festive(up, fest)


## Lamp posts, lanterns and the soft light round them. A new one pops up from the post.
func _lamps(up: Array[int]) -> void:
	var stall := bay.stall_spot() if bay.stall_up else Transform3D(Basis.IDENTITY, Vector3.INF)
	_poles.multimesh.instance_count = up.size()
	_lanterns.multimesh.instance_count = up.size() + int(stall.origin.is_finite())
	_glows.multimesh.instance_count = up.size() + int(stall.origin.is_finite())
	_poles.set_meta("up", up)
	for i in up.size():
		_place_lamp(i, up[i], 1.0, 1.0 if _hung.has(up[i]) else 0.0)
	if stall.origin.is_finite():
		var at := stall * BayLooks.STALL_LIGHT
		_lanterns.multimesh.set_instance_transform(up.size(), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.8), at))
		_lanterns.multimesh.set_instance_custom_data(up.size(), Color(0.0, 1, 0, 0))
		_glows.multimesh.set_instance_transform(up.size(), Transform3D(Basis.IDENTITY, at + Vector3.DOWN * 0.28))
		_glows.multimesh.set_instance_custom_data(up.size(), Color(0.0, 1.5, 0.010, 0.9))


func _place_lamp(i: int, n: int, high: float, big: float) -> void:
	var top := bay.lamp_top(n)
	var turn := Basis(Vector3.UP, 0.0 if top.x > 0.0 else PI)
	_poles.multimesh.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3(1, maxf(high, 0.02), 1)), top))
	_poles.multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
	var hook := top + turn * BayLooks.HINGE
	_lanterns.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, n * 1.3).scaled(Vector3.ONE * maxf(big, 0.001)), hook))
	var when := float(Bay.LAMPS[n][1]) / (Bay.ROWS.size() - 1.0)
	_lanterns.multimesh.set_instance_custom_data(i, Color(when, 1, 0, 0))
	_glows.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, hook + Vector3.DOWN * 0.35))
	_glows.multimesh.set_instance_custom_data(i, Color(when, 1.9, 0.011, big))


func _pop_lamps() -> void:
	if not _poles.has_meta("up"):
		return
	var up: Array = _poles.get_meta("up")
	for i in up.size():
		var age := Clock.now - float(_up.get(up[i], -100.0))
		var lit := Clock.now - float(_hung.get(up[i], INF))
		if i >= _poles.multimesh.instance_count or age > 1.6 and (lit > 1.6 or lit < 0.0):
			continue
		var pop := clampf(lit / 0.4, 0.0, 1.0) if lit >= 0.0 else 0.0
		_place_lamp(i, up[i], 1.0 - pow(1.0 - clampf(age / 0.5, 0.0, 1.0), 3.0), pop * (1.0 + 0.3 * sin(pop * PI)))


## A knock when the post goes in, a clink when the lantern is on its hook.
func _sounds() -> void:
	for kind: Array in [[_up, "build", 1.25, 0.0], [_hung, "clink", 0.9, 1.6]]:
		for n: int in kind[0]:
			var key := "%s%d" % [kind[1], n]
			if Clock.now - float(kind[0][n]) < 0.5 and _noise.get(key, -1.0) != kind[0][n]:
				_noise[key] = kind[0][n]
				Sfx.play_at(kind[1], bay.lamp_top(n) + Vector3.UP * float(kind[3]), -12.0, kind[2], 24.0)


## The lamp post whoever has the ladder is standing at, or -1.
func working() -> int:
	return int(bay.folk.crew.get("lamps", {}).get("lamp", -1))


func _rope(a: Vector3, b: Vector3) -> ArrayMesh:
	var k := MeshKit.new()
	var last := a
	for i in range(1, 9):
		var t := i / 8.0
		var p := a.lerp(b, t) - Vector3.UP * 0.55 * t * (1.0 - t)
		p.y = maxf(p.y, bay.world.terrain.height(p.x, p.z) + 0.03)
		k.rod(last, p, 0.026, 0.026, 5, Color("c7a579"), false)
		last = p
	return k.commit()


## Every evening a bit like a festival: bulbs from lamp to lamp on both sides, paper lanterns in the
## palms, and small lights that rock on the water beside the pier.
func _festive(up: Array[int], fest: int) -> void:
	var rows: Array = []
	for side: float in [-1.0, 1.0]:
		var tops: Array[Vector3] = []
		for n: int in up:
			var top := bay.lamp_top(n)
			if signf(top.x) == side and Bay.LAMPS[n][1] < bay.strung:
				tops.append(top + BayLooks.TIP)
		tops.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z > b.z)
		for i in tops.size() - 1:
			if absf(tops[i].z - tops[i + 1].z) < 6.5:
				rows.append([tops[i], tops[i + 1], 0.46])
	if not rows.is_empty():
		var made := BayLooks.strings(rows)
		_part(made[0], Transform3D.IDENTITY)
		var bulbs := _part(made[1], Transform3D.IDENTITY, GiftThings.glow_skin(), 160.0)
		bulbs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# And two paper lanterns on each one, nearer the posts, so nobody sits with their head in one.
		var paper: Array = [[], [], [], []]
		for i in rows.size() * 2 if fest != Seasons.AUTUMN else 0:
			var row: Array = rows[i / 2]
			var t := 0.21 if i % 2 == 0 else 0.79
			var at: Vector3 = (row[0] as Vector3).lerp(row[1], t) - Vector3.UP * float(row[2]) * 4.0 * t * (1.0 - t)
			paper[(i + i / 4) % 4].append(Transform3D(Basis.from_scale(Vector3.ONE * 0.86), at))
		if fest != Seasons.AUTUMN and bay.strung >= Bay.ROWS.size():      # it has lanterns of its own in the trees
			for spot: Vector3 in bay.world.festivals._tree_spots(Vector3(0, 0, -21), 24.0, 5):
				paper[int(absf(spot.x) * 7.0) % 4].append(Transform3D(Basis.from_scale(Vector3.ONE * 1.3), spot))
		for i in 4:
			_many(FestivalLooks.paper_lantern(i), paper[i], _paper_skin())
	if fest != Seasons.SUMMER and fest != Seasons.AUTUMN and bay.strung >= Bay.ROWS.size():
		_floats = _many(FestivalLooks.float_lantern(true), _open.map(func(i: int) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(FLOATS[i].x, -5.0, FLOATS[i].y))), FestivalLooks.paint())


## Paper by day, a soft light from dusk on. The festival's own burn all day long, once a year.
func _paper_skin() -> ShaderMaterial:
	if _paper == null:
		_paper = Scenery.moving(Scenery.Motion.HANG).duplicate()
	return _paper


## Many of the same thing in one go.
func _many(mesh: Mesh, at: Array, mat: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = at.size()
	for i in at.size():
		many.set_instance_transform(i, at[i])
	node.multimesh = many
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 1.0
	_stage.add_child(node)
	return node


# ------------------------------------------------------------------ the lighthouse

## One window for each piece of the lens that is back, so the goal can be counted from the pier.
func _windows() -> void:
	var have: Array = bay.world.goal.have
	var y := bay.world.terrain.height(Scenery.LIGHTHOUSE.x, Scenery.LIGHTHOUSE.z) - 0.3
	_panes.multimesh.instance_count = WINDOWS.size()
	var lit := 0
	for on: bool in have:
		lit += int(on)
	_pane_glow.multimesh.instance_count = lit
	for i in WINDOWS.size():
		var high: float = WINDOWS[i].x
		var part := clampf((high - 0.9) / 3.4, 0.0, 6.0)
		var r := 3.2 - 0.22 * part + 0.02
		# It looks east to the pier. The tower has ten flat sides, so nearly the middle of one.
		var out := Vector3(289, 0, -15).normalized().rotated(Vector3.UP, WINDOWS[i].y)
		var at := Vector3(Scenery.LIGHTHOUSE.x, y + high, Scenery.LIGHTHOUSE.z) + out * r * 0.985
		_panes.multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(-out), at))
		_panes.multimesh.set_instance_custom_data(i, Color(1.0 if i < lit else 0.0, 0, 0, 0))
		if i < lit:
			_pane_glow.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + out * 0.5))
			_pane_glow.multimesh.set_instance_custom_data(i, Color(-1.0, 3.0, 0.0115, 1.0))


# ------------------------------------------------------------------ boats out in the dark

## Where the nth one lies tonight, and how far it has got there. From the shared clock.
func night_boat(i: int) -> Vector3:
	var part := Clock.part()
	var there := smoothstep(OUT_FROM + i * 0.006, OUT_BY + i * 0.006, part) * (1.0 - smoothstep(HOME_FROM, 1.0, part))
	var spot: Vector2 = NIGHT_SPOTS[(i + Clock.day()) % NIGHT_SPOTS.size()]
	var away := spot + (spot - Vector2(0, -30)).normalized() * 150.0
	var at := away.lerp(spot, there)
	var t := Clock.now * 0.05 + i * 2.1
	at += Vector2(sin(t), cos(t * 0.8)) * 5.0
	return Vector3(at.x, there, at.y)


func _boats_out() -> void:
	var count := bay.night_boats() if Clock.part() > OUT_FROM or Clock.part() < 0.02 else 0
	if _far.multimesh.instance_count != count:
		_far.multimesh.instance_count = count
		_far_boats.multimesh.instance_count = count
	for i in count:
		var at := night_boat(i)
		var there := at.y
		at.y = 0.0
		at = _make_room(at, 16.0)                    # a ship on its way gets it
		at.y = Ocean.height(at.x, at.z) + 0.15
		var t := Clock.now + i * 3.3
		var turn := Basis(Vector3.UP, 0.7 + i * 1.9 + 0.25 * sin(t * 0.11)) * Basis(Vector3.BACK, 0.05 * sin(t * 1.3)) * Basis(Vector3.RIGHT, 0.04 * sin(t * 0.9))
		var seen := 1.0 if there > 0.01 else 0.0
		_far_boats.multimesh.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * maxf(seen, 0.001)), at))
		_far.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + turn * Vector3(0, 1.58, -1.05)))
		_far.multimesh.set_instance_custom_data(i, Color(0.0, 3.0, 0.030, 1.5 * smoothstep(0.0, 0.25, there)))


## Whoever rows over after dark has a lamp on a stick.
func _light_boats() -> void:
	_lit.clear()
	var world := bay.world
	var dark := Bay.dark()
	var here: Array = world.cafe.view.actors.values() + world.neighbours.actors.values() + bay.folk.actors.values() + [world.neighbours.visits.actor]
	for actor: Variant in here:
		if not is_instance_valid(actor) or actor._boat == null:
			continue
		var boat: MeshInstance3D = actor._boat
		var lamp := boat.get_node_or_null("Lamp") as Node3D
		var on := dark and boat.visible
		if on and lamp == null:
			lamp = Node3D.new()
			lamp.name = "Lamp"
			boat.add_child(lamp)
			for part: Array in [[AfloatLooks.boat_lamp_stick(), Scenery.material()], [AfloatLooks.boat_lamp(), GiftThings.glow_skin()]]:
				var mi := MeshInstance3D.new()
				mi.mesh = part[0]
				mi.material_override = part[1]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				Settings.draw_until(mi, 90.0)
				lamp.add_child(mi)
		if lamp != null:
			lamp.visible = on
		if on:
			_lit.append(boat)
	for id: int in world.cafe.view._boats if dark else {}:
		if not world.cafe.boats.get(id, {}).get("big", false):
			_lit.append(world.cafe.view._boats[id])
	_boat_glow.multimesh.instance_count = _lit.size()
	for i in _lit.size():
		_boat_glow.multimesh.set_instance_custom_data(i, Color(0.0, 1.5, 0.014, 0.9))


func _boat_glows() -> void:
	for i in _lit.size():
		var boat := _lit[i]
		if not is_instance_valid(boat) or i >= _boat_glow.multimesh.instance_count:
			continue
		var small := boat is MeshInstance3D
		var at: Vector3 = boat.global_transform * (Vector3(0, 1.12, 1.30) if small else Vector3(0, 1.72, -1.05))
		_boat_glow.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY if boat.is_visible_in_tree() else Basis.from_scale(Vector3.ONE * 0.001), at))


## Out of the way of whatever ship comes past.
func _make_room(at: Vector3, room: float) -> Vector3:
	for ship: Ship in bay.world.shipyard.ships.values():
		var to := (at - ship.global_position).slide(Vector3.UP)
		if to.length() < room and to.length() > 0.01:
			at += to.normalized() * (room - to.length())
	return at


## The lanterns shine back from the water, unless an open restaurant afloat is nearer.
func _shine() -> void:
	if _paper != null:
		_paper.set_shader_parameter("glow_strength", lerpf(0.12, 0.85, 1.0 - smoothstep(-0.02, 0.16, Clock.sun())))
	var world := bay.world
	var cam := get_viewport().get_camera_3d()
	if cam == null or world.cafe.view.afloat._shining:
		_shining = false
		return
	var up: Array = _poles.get_meta("up", [])
	var on := Bay.dark() and not up.is_empty() and cam.global_position.distance_to(Bay.PIER) < NEAR_GLINTS
	if not on:
		if _shining:
			_shining = false
			world.ocean.mat.set_shader_parameter("lantern_glow", 0.0)
		return
	var spots: Array = up.map(func(n: int) -> Vector3:
		var top := bay.lamp_top(n)
		return top + Vector3(signf(top.x) * BayLooks.HINGE.x, BayLooks.HINGE.y - 0.35, 0))
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(cam.global_position) < b.distance_squared_to(cam.global_position))
	var near := PackedVector3Array(spots.slice(0, GLINTS))
	while near.size() < GLINTS:
		near.append(Vector3(0, -900, 0))
	_shining = true
	world.ocean.mat.set_shader_parameter("lanterns", near)
	world.ocean.mat.set_shader_parameter("lantern_glow", 1.0 - smoothstep(-0.02, 0.10, Clock.sun()))


# ------------------------------------------------------------------ people at work

func _body(slot: String) -> NeighbourActor:
	if not bay.folk.crew.has(slot):
		return null
	var row: Dictionary = bay.folk.crew[slot]
	return bay.world.neighbours.actors.get(row.home) if int(row.home) > 0 else bay.folk.actors.get(slot)


func _perform() -> void:
	_row(_body("rower"))
	if _bucket != null:
		_bucket.visible = bay.folk.crew.get("angler", {}).get("phase", "") == "there"
	if _steam != null:
		_steam.visible = bay.folk.pours()
	_carry_ladder(_body("lamps"))
	if _floats != null:
		_floats.visible = Clock.part() > OUT_FROM + 0.02 or Clock.part() < 0.02
		for k in _open.size() if _floats.visible else 0:
			var i: int = _open[k]
			var t := Clock.now * 0.3 + i * 2.0
			var at := _make_room(Vector3(FLOATS[i].x + sin(t) * 0.5, 0, FLOATS[i].y + cos(t * 0.7) * 0.5), 3.6)
			# Set down on the water at dusk, one by one.
			var here := Clock.part() < 0.02 or Clock.part() > OUT_FROM + 0.02 + i * 0.004
			_floats.multimesh.set_instance_transform(k, Transform3D(Basis(Vector3.UP, i * 1.3 + 0.3 * sin(t)).scaled(Vector3.ONE * (1.35 if here else 0.001)), Vector3(at.x, Ocean.height(at.x, at.z) + 0.02, at.z)))
	var stall := _stage.get_node_or_null("StallLight") as OmniLight3D
	if stall != null:
		stall.visible = Bay.dark()


## The one who rows in sits in the boat that is going to stay.
func _row(actor: NeighbourActor) -> void:
	var which := int(bay.folk.crew.get("rower", {}).get("boat", -1))
	if actor == null or which < 0 or actor.critter == null:
		if not _rig.is_empty():
			# The oars go back where they came from, if whoever rowed is still around.
			for oar: Variant in _rig.oars:
				if is_instance_valid(oar) and is_instance_valid(_rig.actor):
					oar.reparent(_rig.actor._boat, false)
					oar.scale = Vector3.ONE
			Sfx.play_at("walnut_wood", _rig.root.position, -10.0, 1.1, 26.0)
			_rig.root.queue_free()
			_rig = {}
		return
	if _rig.is_empty():
		var root := Node3D.new()
		add_child(root)
		var hull := MeshInstance3D.new()
		hull.mesh = Scenery.moored_hull(false) if which == 0 else BayLooks.beach_boat()
		hull.material_override = Scenery.material()
		root.add_child(hull)
		Scenery.keep_dry(hull, Scenery.boat_rim(0.83 if which == 0 else 0.80))
		_rig = {"which": which, "root": root, "actor": actor, "oars": actor._oars}
	actor._boat.hide()
	var at := actor.position
	var swell := Ocean.height(at.x, at.z)
	_rig.root.position = Vector3(at.x, swell * 0.88 + Scenery.BOAT_AT.y, at.z)
	_rig.root.rotation = Vector3(sin(Clock.now * 1.58) * 0.03, actor.rotation.y, sin(Clock.now * 2.2) * 0.04)
	# On the middle bench. Their own small boat rides RIDE higher than this one.
	actor.critter.position = Vector3(0, Scenery.BOAT_AT.y - NeighbourActor.RIDE + 0.37, 0.29)
	var beat := Clock.now * 3.25
	for i in 2:
		var oar := actor._oars[i]
		if oar.get_parent() != _rig.root:
			oar.reparent(_rig.root, false)
		var side := -1.0 if i == 0 else 1.0
		# From the paws over the edge into the water: up with the paws is down with the blade.
		var dip := 0.5 + 0.5 * cos(beat)
		oar.position = Vector3(side * 0.34, lerpf(1.00, 1.12, dip), -0.16 - 0.11 * sin(beat))
		oar.rotation = Vector3(lerpf(0.13, 0.31, dip), side * (1.42 + sin(beat) * 0.28), 0)
		oar.scale = Vector3(1.0, 1.0, 1.75)
		ClosePose.arm_to(actor.critter, i, oar.global_position, 1.0)


## Under one arm on the way, on its feet at the post, and the lantern goes up in both paws.
func _carry_ladder(actor: NeighbourActor) -> void:
	_in_paws.hide()
	if actor == null or actor.critter == null or not actor.visible or bay.folk.crew.lamps.phase == "going" and int(bay.folk.crew.lamps.home) > 0:
		_ladder.hide()
		return
	_ladder.show()
	var c := actor.critter
	c.load = 0.4
	var n := working()
	if n < 0:
		_ladder.global_transform = actor.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.50, 0.52, 0.55))
		ClosePose.arm_to(c, 1, actor.global_transform * Vector3(0.44, 0.62, -0.10), 1.0)
		return
	var foot := bay.folk._lamp_foot(n)
	var side := signf(foot.x)
	_ladder.global_transform = Transform3D(Basis(Vector3.UP, -side * PI * 0.5), foot + Vector3(side * BayFolk.LADDER, 0, 0))
	var t := NeighbourPose.elapsed(actor.plan)
	var hook := bay.lamp_top(n) + Vector3(side * BayLooks.HINGE.x, BayLooks.HINGE.y, 0)
	if t > 0.6 and t < BayFolk.HUNG + 0.5:
		# Held by its belly in front of them, then up onto the hook.
		var chest := c.global_transform * Vector3(0, 0.98, -0.52)
		var lift := smoothstep(BayFolk.LAMP_TIMES[2] - 0.1, BayFolk.HUNG, t)
		var at := chest.lerp(hook, lift)
		_in_paws.visible = t < BayFolk.HUNG + 0.1 and n >= bay.hung
		_in_paws.global_position = at
		var hold := smoothstep(0.6, 0.8, t) * (1.0 - smoothstep(BayFolk.HUNG + 0.2, BayFolk.HUNG + 0.5, t))
		for i in 2:
			ClosePose.arm_to(c, i, at + Vector3(0, -0.46, (i * 2 - 1) * -side * 0.13), hold)
		c.head.rotation.x = 0.30 * lift * hold
	if t > BayFolk.LAMP_TIMES[2] - 0.1 and t < BayFolk.LAMP_TIMES[3] + 0.1:
		c.pace = 0.0                             # up there they stand still


# ------------------------------------------------------------------ gulls that sit down

func _perches() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var up: Array = _poles.get_meta("up", [])
	if bay.beach >= 0 and bay.boats > 1:
		out.append(bay.beach_at() * (Vector3(0, 1.80, -3.06) * 0.80))
	for i in [4, 5, 3, 2]:
		for side: float in [1.0, -1.0]:
			var here := up.any(func(n: int) -> bool: return Bay.LAMPS[n][1] == i and bay.lamp_side(n) == side)
			if here or i % 2 == int(side > 0.0):
				continue
			out.append(Vector3(side * Bay.POST, Bay.TOP, Bay.ROWS[i]))
	out.append(Vector3(0.95, 3.965, -61.1))             # the arm of the old lamp
	out.append(Vector3(15.0, 0, -29.0) + Vector3(1.9, bay.world.terrain.height(15.0, -29.0) + 1.15, -1.5))
	return out


func _sit_gulls(delta: float) -> void:
	var me := bay.world.me
	var want := clampi(bay.gulls() / 2, 0, PERCHES) if Clock.sun() > 0.03 and not bay.world.weather.is_raining() and Settings.now.wildlife else 0
	if _perch.is_empty() or _slow == SLOW:
		_perch = _perches()
	for i in _gulls.size():
		var gull := _gulls[i]
		if i >= want or i >= _perch.size():
			gull.hide()
			continue
		var at := _perch[i]
		var gone := Clock.now - float(_off.get(i, -100.0))
		if me != null and me.global_position.distance_to(at) < 3.4 and gone > 22.0:
			_off[i] = Clock.now                          # too close: up and away
			gone = 0.0
			Sfx.play_at("umbrella", at, -15.0, 1.5, 14.0)
		if gone < 22.0:
			var t := gone / 1.6
			gull.visible = t < 1.0
			gull.position = at + Vector3(sin(i * 2.0) * 7.0 * t, 5.5 * t * t + 1.2 * t, cos(i * 2.0) * 7.0 * t)
			gull.rotation = Vector3(0.3, atan2(-sin(i * 2.0), -cos(i * 2.0)), 0.5 * sin(gone * 28.0))
			continue
		gull.show()
		gull.position = at
		var beat := floorf(Clock.now / 3.7 + i * 0.41)
		var turn := i * 1.7 + 0.9 * sin(beat * 2.3)
		gull.rotation = Vector3(0.0, lerp_angle(gull.rotation.y, turn, 1.0 - exp(-7.0 * delta)), 0.0)
