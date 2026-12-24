extends "res://tests/shots.gd"
## Fish and the sea around them, always from the same places: tools/shots.sh /folder undersea[:name,name]
## The world stands still but for what a picture is about, so two versions can be laid side by side.
##   kinds_1 to kinds_4   every species swimming past, close enough to see its eyes
##   far_1, far_2         the same ones ten metres off
##   day_3 to dark_80     the reef at 3, 12, 30 and 80 m, by day, at dusk and at night
##   slope, wood          along the slope by the pier, into a kelp wood
##   open, shoal, turn    nothing in view, a shoal going by, a shoal that turns
##   pier                 from the pier down through the water
##   turtle, manta, whale
##   log, card, card_big, wall, tank, bowl   where a fish ends up
## Not taken unless asked for by name:
##   speed                what a frame costs in four of those places, on two picture settings
##   film                 the dive, frames of --from= to --to= seconds at --rate= a second

const PLACES := {
	"3": [Vector3(32, -2.85, 49), Vector3(40, -6.2, 41)],
	"12": [Vector3(156, -9.5, -5), Vector3(165, -16.0, -14)],
	"30": [Vector3(-48, -26.0, -66), Vector3(-39, -30.5, -76)],
	"80": [Vector3(222, -80, -262), Vector3(250, -88, -290)],
}
const HOURS := {"day": 0.30, "dusk": 0.655, "dark": 0.82}

var cast: Array[FishView] = []
var _going: Array = []          # [view, from, way, speed, start]
var _t := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",", false)
		elif arg.begins_with("--pixels="):
			Settings.now.pixels = arg.trim_prefix("--pixels=").to_int()
	seed(5)
	await start()
	b = world.base
	Settings.now.window = "windowed"
	Settings.changed.emit("pixels")
	Save.money = 340
	Save.log_book = {}
	for i in FishDB.LIST.size():
		var s := FishDB.get_species(i)
		Save.log_book[str(i)] = {"count": 1 + i % 5, "best": lerpf(s.weight.x, s.weight.y, 0.6)}
	Save.tools = ["rod", "hammer", "axe"]
	Net.play_solo()
	open_test_ideas()
	await until(func() -> bool: return world.me != null, 20.0)
	world.lurker._calm = 999.0
	world.lurker.set_physics_process(false)
	world.shoal.set_physics_process(false)
	world.weather.set_process(false)
	_clear_sea()
	Controls.clean = true
	main.hud.visible = false
	me().hold("hammer")
	me().set_physics_process(false)
	await wait(0.4)
	for part in 4:
		await _kinds(part)
	for part in 2:
		await _far(part)
	for hour: String in HOURS:
		for deep: String in PLACES:
			await _place(hour, deep)
	await _open()
	await _shoal()
	await _pier()
	await _big_ones()
	await _indoors()
	if "speed" in only:
		await _speed()
	if "film" in only:
		await _film()
	finish()


## The bay's own fish swim where they like. They wait elsewhere while the pictures are taken.
func _clear_sea() -> void:
	for v: FishView in world.shoal.views.values():
		v.target = Vector3(0, 300, 0)
		v.position = v.target
		v.visible = false


func snap(title: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(title + ".png"))
	print("PICTURE ", title)


func look(from: Vector3, to: Vector3, hour: float) -> void:
	Clock.now = Clock.DAY * (2.0 + hour)
	me().teleport(from - Vector3.UP * Player.EYE)
	me().velocity = Vector3.ZERO
	me().swimming = world.base.is_wet(from)
	me().under = me().swimming
	me().depth = -from.y
	me().oxygen = Save.tank_seconds()
	face(to)


## One fish swimming along `way` from `at`, `speed` metres a second.
func put(species: int, at: Vector3, way: Vector3, speed := -1.0, kilos := -1.0) -> FishView:
	var s := FishDB.get_species(species)
	var v := FishView.new()
	v.world = world
	world.shoal.add_child(v)
	v.setup(species, kilos if kilos > 0.0 else lerpf(s.weight.x, s.weight.y, 0.4), at)
	v._facing = way.normalized()
	v._phase = species * 1.7 + cast.size() * 0.9
	cast.append(v)
	world.shoal.views[-cast.size()] = v          # so near and far are told apart as for any other
	_going.append([v, at, way.normalized(), speed if speed >= 0.0 else float(s.speed) * 0.5, _t])
	return v


func _process(delta: float) -> void:
	_t += delta
	for g: Array in _going:
		var v: FishView = g[0]
		v.target = g[1] + g[2] * g[3] * (_t - g[4]) + Vector3.UP * 0.05 * sin(_t * 1.3 + v.species)


func clear() -> void:
	for i in cast.size():
		world.shoal.views.erase(-i - 1)
		cast[i].queue_free()
	cast.clear()
	_going.clear()
	await get_tree().process_frame


# ------------------------------------------------------------------ the pictures

## Six at a time, each as far off as it's long: beside the slope under the pier, the deep on the left.
func _kinds(part: int) -> void:
	var title := "kinds_%d" % (part + 1)
	if not wanted(title):
		return
	var from := Vector3(3.0, -5.4, -66.5)
	var ahead := Vector3(1.0, -0.06, 0.06).normalized()
	var right := ahead.cross(Vector3.UP).normalized()
	look(from, from + ahead * 10.0, 0.30)
	for n in 6:
		var species := part * 6 + n
		if species >= FishDB.LIST.size():
			break
		var s := FishDB.get_species(species)
		var far := float(s.length) * 2.9 + 0.35
		var way := right * -1.0 + ahead * (-0.42 if n % 2 else 0.25)
		put(species, from + ahead * far + right * (n % 3 - 1) * far * 0.88 + Vector3.UP * far * (0.36 if n < 3 else -0.42) - way.normalized() * float(s.speed) * 0.5 * 1.2, way)
	await wait(1.2)
	await snap(title)
	await clear()


## Eleven of them ten metres off. Can you still tell who is who?
func _far(part: int) -> void:
	var title := "far_%d" % (part + 1)
	if not wanted(title):
		return
	var from := Vector3(20, -6.0, -84)
	look(from, from + Vector3(0, 0, -10), 0.30)
	for n in 11:
		var species := part * 11 + n
		if species >= FishDB.LIST.size():
			break
		var s := FishDB.get_species(species)
		var row := n / 4
		var at := from + Vector3((n % 4 - 1.5) * 3.6 + row * 0.8, 3.0 - row * 3.0, -10.0)
		put(species, at + Vector3.RIGHT * float(s.speed) * 0.6, Vector3(-1, 0, 0.1))
	await wait(1.2)
	await snap(title)
	await clear()


func _place(hour: String, deep: String) -> void:
	var title := "%s_%s" % [hour, deep]
	if not wanted(title):
		return
	var from: Vector3 = PLACES[deep][0]
	var to: Vector3 = PLACES[deep][1]
	look(from, to, HOURS[hour])
	me().lamp = deep == "80" or hour == "dark" and deep != "3"
	var kinds: Array = {"3": ["sprat", "sprat", "sprat", "butterbelly", "lampion"], "12": ["butterbelly", "grumpfish", "nightbloom", "twain", "beadle"], "30": ["noodle_eel", "prismit", "beadle", "lantern_gob"], "80": ["echo", "kettlefin"]}[deep]
	var ahead := (to - from).normalized()
	var right := ahead.cross(Vector3.UP).normalized()
	for n in kinds.size():
		var species := FishDB.ids().find(kinds[n])
		if species < 0:
			continue
		var far := 4.0 + n * 1.5
		put(species, from + ahead * far + right * (-1.9 + n * 1.65) + Vector3.UP * (0.6 + 0.35 * (n % 3)), right * (-1.0 if n % 2 else 1.0) + ahead * 0.3, 0.22)
	await wait(1.0)
	RenderingServer.global_shader_parameter_set("lamp_call", Vector4(0, -999, 0, -999))       # not the answer to a lamp, only the lamp
	await wait(0.4)
	await snap(title)
	me().lamp = false
	await clear()


func _open() -> void:
	if wanted("slope"):
		look(Vector3(-20, -7.0, -66), Vector3(-44, -10.5, -62), 0.30)
		await wait(1.2)
		await snap("slope")
	if wanted("wood"):
		look(Vector3(8.5, -5.5, -64.5), Vector3(20, -4.2, -60), 0.30)
		await wait(1.2)
		await snap("wood")
	if not wanted("open"):
		return
	look(Vector3(30, -11, -96), Vector3(-10, -13, -106), 0.30)
	await wait(1.0)
	await snap("open")


## Twenty four sprats at 4 m, first going by and then turning away.
func _shoal() -> void:
	if not wanted("shoal") and not wanted("turn"):
		return
	var from := Vector3(9, -3.6, -58)
	look(from, from + Vector3(-1.0, -0.55, -5.5), 0.30)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for n in 26:
		var at := from + Vector3(rng.randf_range(-1.0, 4.4), rng.randf_range(-1.5, 0.8), rng.randf_range(-6.6, -3.0))
		put(0, at, Vector3(-1, 0.02, -0.12), 1.3)
	_big_shoal([Vector3(27, -6.2, -76), Vector3(19, -5.0, -71), Vector3(11, -4.1, -67), Vector3(4, -3.7, -66), Vector3(-3, -4.0, -68), Vector3(-9, -5.0, -73)], 21.0)
	await wait(1.2)
	if wanted("shoal"):
		await snap("shoal")
	if wanted("turn"):
		for g: Array in _going:
			g[1] = (g[0] as FishView).target
			g[2] = Vector3(-0.35, 0.05, -1.0).normalized()
			g[4] = _t
		await wait(0.5)
		await snap("turn")
	await clear()


## A turtle close by, a manta, the whale far off.
func _big_ones() -> void:
	for plan: Array in [["turtle", "turtle", Vector3(1.5, 0.6, -1.7), Vector3.ZERO], ["manta", "manta", Vector3(3.2, 1.6, -4.2), Vector3(0, -0.2, 0)], ["whale", "whale", Vector3(17.0, -2.0, -20.0), Vector3(0, 0, -2)]]:
		if not wanted(plan[0]):
			continue
		var beast: Sealife.Beast = world.sealife.beasts.filter(func(x: Sealife.Beast) -> bool: return x.kind == plan[1])[0]
		var pose := world.sealife.pose(beast, Clock.DAY * 2.30 + 0.6)
		look(pose * (plan[2] as Vector3) + Vector3(0, 0.01, 0), pose * (plan[3] as Vector3), 0.30)
		for i in 24:
			await get_tree().process_frame          # the backdrop takes a few frames to follow a jump
		pose = world.sealife.pose(beast, Clock.now + 0.1)
		me().teleport(pose * (plan[2] as Vector3) - Vector3.UP * Player.EYE)
		face(pose * (plan[3] as Vector3))
		await wait(0.1)
		await snap(plan[0])


## Leads the first of the big shoals over a line of points, its head `metres` along it by the time
## of the picture. The version before had none.
func _big_shoal(line: Array, metres: float) -> void:
	var silver: Node = world.sealife.get("silver")
	if silver == null:
		return
	var starts := Clock.now + 1.2
	var long := 0.0
	for i in line.size() - 1:
		long += (line[i] as Vector3).distance_to(line[i + 1])
	silver.bodies[0].lead = func(now: float) -> Vector3:
		var t := clampf((metres + (now - starts) * 1.45) / long, 0.0, 1.0) * (line.size() - 1)
		var k := mini(int(t), line.size() - 2)
		return (line[k] as Vector3).cubic_interpolate(line[k + 1], line[maxi(k - 1, 0)], line[mini(k + 2, line.size() - 1)], t - k)


func _pier() -> void:
	if not wanted("pier"):
		return
	look(Vector3(0.9, 1.35 + Player.EYE, -61.3), Vector3(-1.6, -2.5, -66.0), 0.30)
	for n in 9:
		put([0, 0, 0, 0, 0, 1, 1, 11, 7][n], Vector3(-0.6 + sin(n * 2.4) * 1.6, -1.0 - 0.18 * n, -65.0 + cos(n * 2.4) * 1.5), Vector3(-1, 0, 0.3 * sin(n)), 0.7)
	await wait(1.0)
	await snap("pier")
	await clear()


func _indoors() -> void:
	var hud: Hud = main.hud
	for plan: Array in [["card", "butterbelly", 1.7], ["card_big", "grumpfish", 6.4]]:
		if not wanted(plan[0]):
			continue
		look(Vector3(1.2, 1.35 + Player.EYE, -60.0), Vector3(3.6, -0.5, -70.0), 0.30)
		hud.visible = true
		Controls.clean = false
		me().hold("rod")
		await wait(0.3)
		var held := FishDB.ids().find(plan[1])
		if ResourceLoader.exists("res://src/fish/landed.gd"):
			load("res://src/fish/landed.gd").hold_up(me(), held, plan[2], true)
		hud._show_card(held, plan[2], true, 21)
		await wait(1.0)
		await snap(plan[0])
		hud._card.queue_free()
		hud._card = null
		Controls.clean = true
		me().hold("hammer")
		await wait(0.2)
	if wanted("log"):
		hud.visible = true
		hud.panels.open("log")
		await wait(0.5)
		await snap("log")
		hud.panels.close()
	hud.visible = false
	var kinds := {"wall": 1, "tank": 2, "bowl": 1}
	if not kinds.keys().any(func(k: String) -> bool: return wanted(k)):
		return
	showcase()
	var ids := FishDB.ids()
	for n in 2:
		b._add(b._next_id, "trophy", Vector3i.ZERO, 0, Vector3(3.6 + n * 1.7, 1.3, -39.0), PI, {"species": ids.find(["butterbelly", "grumpfish"][n]), "weight": [1.9, 5.6][n], "who": ["Moss", "Hazel"][n]}, false)
	var tank := Cute.fresh_tank()
	for kind: String in ["butterbelly", "sprat", "sprat", "lampion", "twain"]:
		tank.fish.append({"species": ids.find(kind), "weight": FishDB.get_species(ids.find(kind)).weight.x * 1.6})
	Cute.identify_fish(tank)
	stand("aquarium", Vector3(10.2, 1.3, -39.0), PI, tank)
	stand("tank", Vector3(8.2, 1.3, -39.2), PI, {"species": ids.find("sprat"), "weight": 0.3})
	await wait(0.5)
	if wanted("tank"):
		look(Vector3(10.2, 2.7, -41.0), Vector3(10.2, 2.05, -39.0), 0.30)
		await wait(0.6)
		await snap("tank")
	if wanted("bowl"):
		look(Vector3(8.3, 2.6, -40.6), Vector3(8.2, 2.1, -39.2), 0.30)
		await wait(0.6)
		await snap("bowl")
	if wanted("wall"):
		look(Vector3(4.45, 2.95, -41.5), Vector3(4.45, 2.85, -39.0), 0.30)
		await wait(0.6)
		await snap("wall")


# ------------------------------------------------------------------ what it costs

## The whole frame, drawn by the processor on a computer without a graphics card, so the numbers
## only mean something next to each other: this build and an older one, in one go.
func _speed() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	showcase()
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var looks := ["Light", "Normal"]
	var crowd := 24
	var many := 26          # frames to measure; more on a real graphics card, where they cost little
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--looks="):
			looks = arg.trim_prefix("--looks=").split(",")
		elif arg.begins_with("--crowd="):
			crowd = arg.trim_prefix("--crowd=").to_int()
		elif arg.begins_with("--many="):
			many = arg.trim_prefix("--many=").to_int()
	for title: String in looks:
		for key: String in Settings.LOOKS[title]:
			Settings.put(key, Settings.LOOKS[title][key])
		for spot: Array in [["reef 3 m", PLACES["3"][0], PLACES["3"][1], false], ["reef 12 m", PLACES["12"][0], PLACES["12"][1], false],
				["80 m, lamp", PLACES["80"][0], PLACES["80"][1], true], ["below a base", Vector3(-9.5, -3.0, -59.5), Vector3(0.5, -2.8, -51.0), false]]:
			look(spot[1], spot[2], 0.30)
			me().lamp = spot[3]
			var ahead := ((spot[2] as Vector3) - (spot[1] as Vector3)).normalized()
			var right := ahead.cross(Vector3.UP).normalized()
			for n in crowd:
				put(n % 13, (spot[1] as Vector3) + ahead * (3.0 + n * 0.7) + right * (n % 7 - 3) * 0.9 + Vector3.UP * (n % 5 - 2) * 0.6, right, 0.2)
			world.shoal._rest_far()
			for i in maxi(12, many / 2):
				await RenderingServer.frame_post_draw
			var times: Array[float] = []
			var scripts: Array[float] = []
			for i in many:
				await RenderingServer.frame_post_draw
				times.append(RenderingServer.viewport_get_measured_render_time_gpu(view) + RenderingServer.viewport_get_measured_render_time_cpu(view))
				scripts.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			times.sort()
			scripts.sort()
			print("SPEED  %-7s %-13s picture %7.2f ms at best, %7.2f often   whole frame %6.1f   %d draws   %d k triangles" % [title, spot[0], times[0], times[many / 3], scripts[0],
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
			if "--parts" in OS.get_cmdline_user_args():
				await _parts(view)
			await clear()
	me().lamp = false


## What each part of the sea costs there: the same picture without it.
func _parts(view: RID) -> void:
	var whole := await _best(view)
	for part: Array in [["ground", world.terrain], ["reef", world.reef], ["stones, kelp", world.scenery], ["fish", world.shoal], ["company", world.sealife], ["waves", world.ocean], ["base", world.base], ["ore", world.harvest]]:
		var node: Node3D = part[1]
		var was := node.visible
		node.visible = false
		var without := await _best(view)
		node.visible = was
		print("PART   %-13s %6.1f ms of %.1f" % [part[0], whole - without, whole])


func _best(view: RID) -> float:
	var best := INF
	for i in 16:
		await RenderingServer.frame_post_draw
		if i > 3:
			best = minf(best, RenderingServer.viewport_get_measured_render_time_gpu(view) + RenderingServer.viewport_get_measured_render_time_cpu(view))
	return best


# ------------------------------------------------------------------ the film

## [second, where the camera is, what it looks at]: off the pier, over the gardens, down the slope.
const DIVE := [
	[0.0, Vector3(-0.75, 3.25, -57.4), Vector3(0.3, 2.5, -70.0)],
	[1.3, Vector3(-0.85, 3.1, -61.4), Vector3(-1.8, -1.0, -67.6)],
	[2.1, Vector3(-0.45, 1.3, -63.6), Vector3(-2.8, -4.5, -66.5)],
	[2.7, Vector3(0.1, -1.1, -64.3), Vector3(-5.0, -5.0, -62.0)],
	[4.4, Vector3(-2.4, -3.5, -62.7), Vector3(-12.0, -6.0, -55.0)],
	[7.2, Vector3(-6.3, -3.8, -59.2), Vector3(-14.0, -5.8, -52.4)],
	[10.2, Vector3(-10.4, -4.0, -58.8), Vector3(-18.0, -5.4, -52.4)],
	[13.0, Vector3(-15.0, -3.9, -60.4), Vector3(-26.5, -5.0, -57.0)],          # past the kelp, on the side of the slope
	[14.6, Vector3(-18.3, -4.1, -61.5), Vector3(-28.8, -5.0, -56.9)],
	[16.0, Vector3(-21.6, -4.6, -61.0), Vector3(-32.0, -5.2, -58.8)],
	[19.0, Vector3(-28.0, -5.3, -58.8), Vector3(-39.0, -8.2, -62.4)],
	[22.0, Vector3(-34.5, -8.2, -61.6), Vector3(-45.0, -15.4, -68.5)],
	[25.2, Vector3(-40.5, -12.8, -65.4), Vector3(-50.0, -24.0, -77.0)],
]
## [second, where the middle of the shoal is]
const LEAD := [
	[6.0, Vector3(-37.0, -4.4, -41.0)], [10.0, Vector3(-33.5, -4.3, -47.0)], [12.5, Vector3(-29.5, -4.4, -51.5)],
	[14.6, Vector3(-26.0, -4.4, -56.2)], [15.7, Vector3(-25.6, -4.5, -59.0)], [16.6, Vector3(-27.8, -4.7, -60.8)],
	[18.2, Vector3(-33.0, -6.0, -61.8)], [21.0, Vector3(-41.5, -10.2, -64.5)], [24.0, Vector3(-49.0, -16.5, -70.0)], [27.0, Vector3(-57.0, -23.0, -77.0)],
]


static func _on_way(way: Array, t: float, what := 1) -> Vector3:
	for i in way.size() - 1:
		if t <= way[i + 1][0] or i == way.size() - 2:
			var a: Array = way[i]
			var c: Array = way[i + 1]
			var u := clampf((t - float(a[0])) / (float(c[0]) - float(a[0])), 0.0, 1.0)
			var before: Array = way[maxi(i - 1, 0)]
			var after: Array = way[mini(i + 2, way.size() - 1)]
			return (a[what] as Vector3).cubic_interpolate_in_time(c[what], before[what], after[what], u, float(c[0]) - float(a[0]), minf(float(before[0]) - float(a[0]), -0.001), maxf(float(after[0]) - float(a[0]), 0.001))
	return way[0][what]


func _film() -> void:
	var from := 0.0
	var to := 25.0
	var rate := 60.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--from="):
			from = arg.trim_prefix("--from=").to_float()
		elif arg.begins_with("--to="):
			to = arg.trim_prefix("--to=").to_float()
		elif arg.begins_with("--rate="):
			rate = arg.trim_prefix("--rate=").to_float()
	# A day on which a big one happens to come by at the right moment.
	var day := 2
	var near := INF
	for d in range(2, 40):
		for b_ in world.sealife.beasts:
			if b_.track == null and b_.way == null:
				continue
			var at := world.sealife.pose(b_, Clock.DAY * (d + 0.30) + 20.5).origin
			var gap := at.distance_to(Vector3(-46.0, -9.0, -74.0))
			if gap < near:
				near = gap
				day = d
	print("NOTE  day %d, something big %.0f m from the end of the shoal's way" % [day, near])
	Clock.now = Clock.DAY * (day + 0.30)
	var start_at := Clock.now
	var cam := Camera3D.new()
	cam.fov = 74.0
	cam.near = 0.05
	cam.far = 900.0
	add_child(cam)
	cam.make_current()
	me().teleport(Vector3(0.0, 1.4, -38.0))
	# The sky takes a moment to find its colours.
	cam.position = _on_way(DIVE, 0.0)
	cam.look_at(_on_way(DIVE, 0.0, 2))
	for i in 90:
		Clock.now = start_at
		await get_tree().process_frame
	var ids := FishDB.ids()
	for plan: Array in [["butterbelly", Vector3(-13.5, -4.7, -54.2), Vector3(-1, 0, -0.2)], ["butterbelly", Vector3(-15.2, -4.3, -52.6), Vector3(-0.8, 0.05, 0.3)], ["butterbelly", Vector3(-19.5, -4.6, -53.4), Vector3(1, 0, -0.3)],
			["lampion", Vector3(-8.6, -3.7, -56.2), Vector3(-0.4, 0.1, 0.8)], ["lampion", Vector3(-10.4, -4.4, -53.4), Vector3(0.7, 0, 0.4)], ["twain", Vector3(-23.5, -5.0, -54.6), Vector3(0.9, 0, -0.5)],
			["grumpfish", Vector3(-38.0, -10.6, -64.5), Vector3(0.5, 0, -0.7)], ["noodle_eel", Vector3(-45.5, -14.5, -71.5), Vector3(0.75, 0.05, 0.35)], ["nightbloom", Vector3(-42.0, -13.2, -66.0), Vector3(-0.3, 0, -1)],
			["lantern_gob", Vector3(-51.5, -20.6, -70.5), Vector3(0.8, 0, 0.2)], ["lantern_gob", Vector3(-46.0, -25.5, -82.0), Vector3(0.6, 0, 0.6)], ["moonjaw", Vector3(-66.0, -17.0, -84.0), Vector3(0.95, 0.02, -0.1)]]:
		put(ids.find(plan[0]), plan[1], plan[2], 0.28 if plan[0] != "moonjaw" else 0.9)
	var silver: Node = world.sealife.get("silver")
	if silver != null:
		silver.bodies[0].long = 5.0
		silver.bodies[0].lead = func(now: float) -> Vector3: return _on_way(LEAD, now - start_at)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var shoal: Array = []
	for n in 24:
		var off := Vector3(rng.randfn(0.0, 1.0), rng.randfn(0.0, 0.52), rng.randfn(0.0, 0.85)).limit_length(2.3)
		var v := put(0, _on_way(LEAD, 0.0) + off, Vector3(1, 0, -0.5), 0.0)
		_going.pop_back()
		shoal.append([v, off, rng.randf() * TAU])
	var frames := roundi(to * rate)
	var first := roundi(from * rate)
	RenderingServer.render_loop_enabled = false
	for f in frames:
		var t := f / rate
		Clock.now = start_at + t
		for one: Array in shoal:
			var own: float = one[2]
			var off: Vector3 = one[1]
			var sway := Vector3(sin(t * 0.8 + own), 0.5 * sin(t * 1.1 + own * 2.0), cos(t * 0.7 + own)) * 0.22
			(one[0] as FishView).target = _on_way(LEAD, t + 0.05 * sin(own)) + off * (1.0 + 0.12 * sin(t * 0.9)) + sway
		cam.position = _on_way(DIVE, t)
		var bob := Vector3(0, 0.05 * sin(t * 1.4), 0) * smoothstep(2.7, 4.0, t)
		cam.position += bob
		cam.look_at(_on_way(DIVE, t, 2))
		if f < first - 1:
			await get_tree().process_frame
			continue
		# The one before the first is drawn but not kept, or the water would stand still for a moment.
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		if f < first:
			continue
		get_viewport().get_texture().get_image().save_png("%s/f%05d.png" % [out, f])
	RenderingServer.render_loop_enabled = true
	print("PICTURE  frames %d to %d" % [first, frames])
	cam.queue_free()
	await clear()
