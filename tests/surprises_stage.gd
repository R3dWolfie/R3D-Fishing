extends Bot
const Clip := preload("res://tests/trailer/clip.gd")
## Pictures of the surprises: res://tests/surprises_stage.tscn -- --out=/folder --only=raft_far,snail_side
## A name is the kind and the view. Each view has its own part of the day.

var folder := ""
var only := ""
var clip: RefCounted = null         # with --check nothing is drawn, every frame is searched for clipping
var cam := Camera3D.new()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	seed(12)
	await start()
	world.surprises.set_process(true)
	if OS.get_cmdline_user_args().has("--check"):
		clip = Look.new(self, "days")
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.put("pixels", 0)
	Settings.now.shadows = 1
	Settings.now.tips = false
	Save.look_of_me = Wardrobe.of_animal("otter")
	Save.player_name = "Clover"
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	world.add_child(cam)
	cam.far = 900.0
	world.bay.step = 3
	world.bay._places()
	world.bay._settle()
	world.bay._wait = 99999.0
	world.bay.publish()
	for name_: String in only.split(",", false):
		var kind := name_.get_slice("_", 0)
		if has_method("_" + kind):
			await call("_" + kind, name_.trim_prefix(kind + "_"))
	if clip != null:
		clip.tell()
	print("RESULT ok")
	Net.leave()
	await get_tree().process_frame
	get_tree().quit()


## The trailer's check, and it also looks at everybody and everything of a surprise.
class Look extends "res://tests/trailer/clip.gd":
	func _who() -> void:
		super()
		var today: Surprise = stage.world.surprises.node
		if today == null:
			return
		var some := {}
		for one: Node in today.find_children("*", "", true, false):
			if one is Critter:
				some[one] = "%s in %s" % [one.look.get("animal", "somebody"), stage.world.surprises.kind]
		for field: String in ["_bodies", "_birds", "_buoy", "_boats", "_calf", "_gull"]:
			var has: Variant = today.get(field)
			for one: Variant in has if has is Array else [has]:
				if one is Node3D and not one is MeshInstance3D:
					some[one] = field.trim_prefix("_")
		for one: Node3D in some:
			_bodies.append({"name": some[one], "node": one, "kind": "prop", "ship": null})
			_bodies[-1]["parts"] = _parts(one, _bodies[-1])


func _outside() -> void:
	main.hud._root.hide()
	Controls.clean = true
	me().teleport(Vector3(-2, world.terrain.height(-2, -4) + 0.1, -4))      # up on the hill, out of the picture


func _from(from: Vector3, to: Vector3, fov := 50.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)
	cam.make_current()
	cam.reset_physics_interpolation()


func _snap(title: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(title + ".png"))


## This surprise, on a dry morning of that season, at that part of the day.
func _on(kind: String, part: float, first_day := 10) -> Surprise:
	_outside()
	var day := first_day
	while range(26).any(func(i: int) -> bool: return Weather.intensity((day - 1 + i * 0.03) * Clock.DAY) > 0.01) or Seasons.festival(day) >= 0 or not Surprises.kinds()[kind].fits(world, day) or Seasons.fog_bank((day - 0.9) * Clock.DAY, 1.0) > 0.01 and kind != "fog" or Weather.intensity((day - 1 + part) * Clock.DAY) > 0.01:
		day += 1
		if Seasons.of(day) != Seasons.of(first_day):
			day += 21
	Clock.now = (day - 1 + 0.02) * Clock.DAY
	world.seasons._tick()
	world.surprises._picked = day
	world.surprises.start(kind)
	await skip_to(part)
	return world.surprises.node


## Runs there in steps, so the host does everything that belongs to it.
func skip_to(part: float) -> void:
	var today := world.surprises.node
	RenderingServer.render_loop_enabled = false
	var n := 0
	while Clock.part() < part:
		Clock.now += 0.25
		today.tick(0.25)
		n += 1
		if n % 30 == 0:
			await get_tree().physics_frame
	await wait(1.2)
	RenderingServer.render_loop_enabled = true


# ------------------------------------------------------------------ the scenes

func _raft(view: String) -> void:
	var part: float = {"far": 0.06, "pier": 0.16, "top": 0.2, "bed": 0.2, "table": 0.2, "awake": 0.2, "gull": 0.46, "west": 0.60, "hands": 0.2}.get(view, 0.2)
	var today: RaftDay = await _on("raft", part)
	var at := today._raft.global_position
	match view:
		"far": _from(Vector3(-0.6, 3.1, -44.0), at + Vector3(0, 0.6, 0), 50.0)
		"pier": _from(Vector3(-0.8, 3.0, -58.5), at + Vector3(0, 0.5, 0), 55.0)
		"top": _from(at + Vector3(0.6, 4.2, 3.6), at + Vector3(0, 0.4, 0), 48.0)
		"bed": _from(today._raft.to_global(Vector3(-0.4, 2.2, 1.4)), today._raft.to_global(OddLooks.BED + Vector3(-0.2, 0.4, 0)), 45.0)
		"table", "gull": _from(today._raft.to_global(Vector3(0.4, 1.9, 2.3)), today._raft.to_global(OddLooks.TABLE + Vector3(0, 0.62, 0)), 40.0)
		"awake":
			world.surprises.share({"up": Clock.now + 60.0})
			today.say("finch", RaftDay.AWAKE[1])
			await wait(1.8)
			_from(today._raft.to_global(Vector3(1.0, 1.8, 3.0)), today._raft.to_global(OddLooks.TABLE + Vector3(-0.3, 0.5, 0)), 45.0)
		"west": _from(Vector3(0.6, 3.1, -58.0), at + Vector3(0, 0.6, 0), 36.0)
	await wait(0.3)
	await _snap("raft_" + view)


func _snail(view: String) -> void:
	var part: float = {"side": 0.20, "face": 0.20, "waits": 0.20, "pier": 0.16, "pass": 0.475, "met": 0.2, "trail": 0.4, "end": 0.655}.get(view, 0.2)
	var today: SnailDay = await _on("snail", part)
	if view == "met":
		today._quick = Clock.now + 999.0
		today._glide = Clock.now + 999.0
		RenderingServer.render_loop_enabled = false
		await until(func() -> bool: return today.state.met > 0.0, 60.0)
		await wait(6.5)
		RenderingServer.render_loop_enabled = true
	var a := today.place(0)
	var b := today.place(1)
	match view:
		"side": _from(a.origin + Vector3(-2.3, 1.1, -0.8), a.origin + Vector3(0, 0.5, 0), 42.0)
		"face": _from(a.origin + Vector3(-0.9, 1.0, -2.3), a.origin + Vector3(0, 0.45, 0), 42.0)
		"waits": _from(b.origin + Vector3(1.6, 1.1, 1.9), b.origin + Vector3(0, 0.4, 0), 42.0)
		"pier": _from(Vector3(0.2, 3.4, -28.0), Vector3(0, 1.4, -44), 52.0)
		"trail": _from(a.origin + Vector3(-0.5, 1.3, -2.6), a.origin + Vector3(-0.2, 0.2, 2.5), 52.0)
		"pass": _from(a.origin + Vector3(-0.72, 1.6, -3.6), a.origin + Vector3(-0.72, 0.5, 0.6), 46.0)
		"met": _from((a.origin + b.origin) * 0.5 + Vector3(3.0, 1.3, 0.5), (a.origin + b.origin) * 0.5 + Vector3(0, 0.55, 0), 40.0)
		"end": _from(a.origin + Vector3(-1.5, 1.5, 3.4), a.origin + Vector3(0, 0.4, 0), 50.0)
	await wait(0.3)
	await _snap("snail_" + view)


func _sprats(view: String) -> void:
	var part: float = {"cloud": 0.05, "rain": 0.10, "lie": 0.15, "by": 0.13, "lens": 0.0, "lamp": 0.105, "hat": 0.10, "wood": 0.16, "gulls": 0.26, "fat": 0.45, "home": 0.585}.get(view, 0.1)
	var today: SpratDay = await _on("sprats", part)
	match view:
		"cloud": _from(Vector3(1.0, 3.2, -30.0), Vector3(-3, 10, -52), 62.0)
		"rain": _from(Vector3(0.5, 3.3, -31.0), Vector3(-0.3, 4.6, -46), 62.0)
		"lamp":
			var top := world.bay.lamp_top(today.day % 2)
			_from(top + Vector3(-1.6 * signf(top.x), 1.0, 2.6), top + Vector3(0, 1.5, 0), 50.0)
		"hat":
			var at: Vector3 = today.actors.by.position
			_from(at + Vector3(-0.8, 1.9, 2.0), at + Vector3(0, 1.1, 0), 45.0)
		"lens":
			today._slid = true
			await skip_to(lerpf(SpratDay.FROM, SpratDay.TO, 0.30 + 0.3 * today._rnd(1, 31)) - 0.0004)
			_from(Vector3(0.3, 3.0, -33.0), Vector3(-0.2, 3.2, -46), 62.0)
			await wait(0.2)
		"lie": _from(Vector3(-0.9, 3.0, -38.0), Vector3(0.1, 1.2, -43.0), 55.0)
		"by":
			var at: Vector3 = today.actors.by.position
			_from(at + Vector3(1.5, 1.6, 2.6), at + Vector3(0, 1.0, 0), 45.0)
		"wood":
			var at: Vector3 = today.spot(int(today.state.many) - 1)[0]
			_from(at + Vector3(0.6, 1.0, 1.0), at, 40.0)
		"gulls", "fat", "home":
			var mid := Vector3.ZERO
			for one: Array in today.state.gulls:
				mid += today.where(one) / today.state.gulls.size()
			_from(mid + Vector3(0.8, 2.2, 5.2) if view != "fat" else today.where(today.state.gulls[0]) + Vector3(0.6, 0.8, 1.7), mid if view != "fat" else today.where(today.state.gulls[0]) + Vector3(0, 0.25, 0), 50.0)
	await wait(0.3)
	await _snap("sprats_" + view)


func _crate(view: String) -> void:
	var part: float = {"ticks": 0.12, "march": 0.360, "swim": 0.45, "back": 0.45}.get(view, 0.12)
	var today: CrateDay = await _on("crate", part)
	var b := today.box()
	match view:
		"ticks": _from(b + Vector3(0.6, 1.5, 2.9), b + Vector3(0.4, 0.55, 0), 45.0)
		"march": _from(Vector3(0.2, 2.0, b.z - 9.0), Vector3(0.25, 1.4, b.z - 1.0), 48.0)
		"swim": _from(Vector3(-0.9, 1.9, -62.4), Vector3(0.6, 0, -67), 50.0)
		"back":
			for i in today.many():
				today.state.pen[i] = [2]
			_from(b + Vector3(0.9, 1.7, 1.7), b + Vector3(0, 0.4, 0), 45.0)
	await wait(0.3)
	await _snap("crate_" + view)


func _tide(view: String) -> void:
	var part: float = {"wrong": 0.50, "back": 0.40, "right": 0.50}.get(view, 0.12)
	var today: TideDay = await _on("tide", part)
	var b := today.buoy_pose().origin
	if view in ["up", "right"]:
		world.surprises.share({"push": [TideDay.PUSHES, Clock.now - 9.0]})
		await wait(0.3)
		b = today.buoy_pose().origin
	var in_ := -signf(b.x)
	match view:
		"wide": _from(Vector3(13, 9, -21), Vector3(-1, -1.8, -40), 62.0)
		"pier", "back": _from(Vector3(0.6, 3.1, -33.5), Vector3(-7.4, -1.8, -41.5), 62.0)
		"bubba", "up": _from(b + Vector3(in_ * 3.4, 1.0, 4.2), b + Vector3(in_ * 0.7, 0.1, 0), 46.0)
		"pool", "ruler":
			var at: Vector3 = today.state.pools[1][0] if view == "pool" else today.state.ruler[1]
			_from(at + Vector3(0.7, 1.25, 1.5), at, 48.0)
		"juno": _from(today.actors.by.position + Vector3(0.6, 1.4, 2.8), today.actors.by.position + Vector3(0, 0.7, 0), 46.0)
		"wrong", "right": _from(b + Vector3(in_ * 3.0, 1.5, 4.0), b + Vector3(0, 0.6, 0), 46.0)
	await wait(0.3)
	await _snap("tide_" + view)


func _market(view: String) -> void:
	var part: float = {"comes": 0.024, "late": 0.52, "hop": 0.5985, "home": 0.622}.get(view, 0.12)
	var today: MarketDay = await _on("market", part)
	var m: Vector3 = today.state.spot
	match view:
		"top", "late": _from(m + Vector3(5.6, 4.4, -6.2), m + Vector3(0, 0.5, 0.3), 50.0)
		"pier", "comes", "home": _from(Vector3(-0.7, 3.1, -56.0), m + Vector3(0, 0.8, -1), 60.0)
		"one", "two", "three", "four", "five":
			var i := ["one", "two", "three", "four", "five"].find(view)
			var b := today._boats[i].global_transform
			_from(b * Vector3(0.75, 1.35, -2.5), b * Vector3(0, 0.80, -0.3), 48.0)
		"plank": _from(m + Vector3(5.5, 2.4, 4.6), m + Vector3(0, 0.8, 2.6), 46.0)
		"back1", "back2", "back3", "back4", "back5":
			var b := today._boats[int(view.right(1)) - 1].global_transform
			_from(b * Vector3(1.9, 1.3, 2.9), b * Vector3(0, 0.55, 0.3), 46.0)
		"hop": _from(m + Vector3(3.0, 4.5, 7.5), m + Vector3(0, 0.8, 0), 52.0)
	await wait(0.3 if view != "hop" else 0.6)
	await _snap("market_" + view)


func _whale(view: String) -> void:
	var part: float = {"noon": 0.4205}.get(view, 0.12)
	var today: WhaleDay = await _on("whale", part)
	if view in ["nose", "blow", "bump"]:
		world.surprises.share({"fetches": Clock.now - WhaleDay.COMES_IN - 2.0} if view == "bump" else {"met": Clock.now, "spot": today.mother_pose().origin * Vector3(1, 0, 1), "way": -today.mother_pose().basis.z})
		await wait({"nose": 5.8, "blow": 7.1, "bump": 8.0}[view])
	var c := today._calf.global_position
	match view:
		"calf": _from(c + Vector3(1.9, 1.3, 2.4), c + Vector3(0, 0.05, 0), 48.0)
		"front": _from(c + today._calf.global_basis * Vector3(0.7, 0.8, -2.9), c, 48.0)
		"pier": _from(Vector3(-0.8, 3.1, -56.5), Vector3(-6, 0.5, -90), 58.0)
		"nose", "blow":
			var n := today.nose_at()
			_from(n + Basis(Vector3.UP, today.mother_pose().basis.get_euler().y) * Vector3(7.5, 0.6, -10.5), n + Vector3(0, -0.6 if view == "nose" else 1.6, 0), 52.0)
		"bump": _from(Vector3(-1.0, 3.2, -50.5), Vector3(0.2, 2.6, -64), 58.0)
	await wait(0.2)
	await _snap("whale_" + view)


# ------------------------------------------------------------------ films

var _frame := 0


## Sixty pictures a second into the folder, while `move` says where the camera is. `fast` runs the clock.
func _roll(seconds: float, move: Callable, fast := 0.0) -> void:
	for i in roundi(seconds * 60.0):
		var t := i / (seconds * 60.0)
		if fast > 0.0:
			Clock.now += fast / 60.0
		move.call(t)
		cam.make_current()
		if clip != null:
			await get_tree().physics_frame
			clip.step(_frame, cam)
			_frame += 1
			continue
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(folder.path_join("film_%05d.jpg" % _frame), 0.94)
		_frame += 1


func _glide(a: Vector3, b: Vector3, to_a: Vector3, to_b: Vector3, fov := 45.0) -> Callable:
	return func(t: float) -> void:
		var k := smoothstep(0.0, 1.0, t)
		cam.fov = fov
		cam.look_at_from_position(a.lerp(b, k), to_a.lerp(to_b, k))
		cam.reset_physics_interpolation()


func _film(which: String) -> void:
	match which:
		"one":
			var raft: RaftDay = await _on("raft", 0.17)
			var r := raft._raft.global_position
			await _roll(3.6, _glide(Vector3(-0.9, 3.1, -55.0), Vector3(-0.2, 2.7, -60.2), r + Vector3(0, 0.4, 0), r + Vector3(0, 0.6, 0), 50.0))
			world.surprises.share({"up": Clock.now + 60.0, "woke": Clock.now + 0.4})
			await _roll(12.0, _glide(r + Vector3(0.9, 2.0, 2.9), r + Vector3(1.5, 1.9, 2.9), r + Vector3(-0.3, 0.8, -0.3), r + Vector3(0.1, 0.8, 0.0), 48.0))
			var snail: SnailDay = await _on("snail", 0.12)
			var a := snail.place(0).origin
			await _roll(3.4, _glide(a + Vector3(-2.6, 1.0, -1.4), a + Vector3(-1.5, 0.9, -2.3), a + Vector3(0, 0.55, 0), a + Vector3(0, 0.5, -0.2)))
			await skip_to(0.405)
			a = snail.place(0).origin
			await _roll(3.0, _glide(a + Vector3(-0.72, 1.5, -5.6), a + Vector3(-0.72, 1.4, -5.0), a + Vector3(-0.72, 0.5, 0), a + Vector3(-0.72, 0.5, 0), 40.0), 9.0)
			snail._meets((snail.along(0) + snail.along(1)) * 0.5, snail.along(1) < snail.along(0))
			await _roll(0.1, _glide(a, a, a + Vector3.FORWARD, a + Vector3.FORWARD))
			_frame -= 6
			Clock.now += float(snail.state.takes) - 1.0
			var mid := (snail.place(0).origin + snail.place(1).origin) * 0.5
			snail._follow = 0.0
			await _roll(2.2, _glide(mid + Vector3(-3.0, 1.5, 0.6), mid + Vector3(-2.4, 1.2, 0.2), mid + Vector3(0, 0.55, 0), mid + Vector3(0, 0.6, 0), 40.0))
			var sprats: SpratDay = await _on("sprats", 0.095)
			await _roll(4.4, _glide(Vector3(0.9, 3.0, -30.6), Vector3(0.5, 3.0, -33.6), Vector3(-0.6, 4.2, -46), Vector3(-0.2, 3.2, -46), 62.0))
			await skip_to(0.52)
			var bird: Node3D = sprats._birds[0]
			for one: Node3D in sprats._birds:                       # not one beside a post, somebody sits on those
				if absf(one.position.x) < absf(bird.position.x):
					bird = one
			var g := bird.position + Vector3.UP * 0.28
			var ahead := -bird.global_basis.z
			var side := bird.global_basis.x
			await _roll(2.4, _glide(g + ahead * 1.7 - side * signf(g.x * side.x) * 0.5 + Vector3.UP * 0.5, g + ahead * 1.4 - side * signf(g.x * side.x) * 0.3 + Vector3.UP * 0.35, g, g))
			await skip_to(0.572)
			var row := sprats._birds.map(func(one: Node3D) -> float: return one.position.z)
			var first: float = row.max()
			await _roll(3.0, _glide(Vector3(-0.7, 2.1, first + 4.6), Vector3(-0.5, 2.0, first + 4.0), Vector3(0.25, 1.4, first - 1.5), Vector3(0.25, 1.4, first), 48.0))
		"wake":
			var raft: RaftDay = await _on("raft", 0.17)
			var r := raft._raft.global_position
			world.surprises.share({"up": Clock.now + 11.0, "woke": Clock.now + 0.4})
			await _roll(16.0, _glide(r + Vector3(0.9, 2.0, 2.9), r + Vector3(1.5, 1.9, 2.9), r + Vector3(-0.3, 0.8, -0.3), r + Vector3(0.1, 0.8, 0.0), 48.0))
		"rain":
			var sprats: SpratDay = await _on("sprats", 0.095)
			await _roll(6.0, _glide(Vector3(0.9, 3.0, -30.6), Vector3(0.3, 3.0, -39.0), Vector3(-0.6, 3.6, -46), Vector3(-0.2, 2.2, -50), 62.0))
		"two":
			var crate: CrateDay = await _on("crate", 0.12)
			var b := crate.box()
			var on_box := b + Vector3(0.45, 0.6, -0.4)
			await _roll(1.6, _glide(b + Vector3(-0.5, 1.7, -5.0), b + Vector3(-0.4, 1.6, -4.7), on_box, on_box, 42.0))
			crate._open()
			await _roll(7.0, _glide(b + Vector3(-0.4, 1.6, -4.7), b + Vector3(-0.2, 1.5, -5.6), on_box, on_box + Vector3(0, -0.2, -0.6), 42.0))
			await skip_to(Clock.part() + 46.0 / Clock.DAY)
			await _roll(4.4, _glide(Vector3(-3.0, 2.2, -64.6), Vector3(-2.6, 1.9, -65.4), Vector3(0.4, 1.2, -61.4), Vector3(0.4, 0.8, -62.0), 50.0))
			var tide: TideDay = await _on("tide", 0.12)
			await _roll(3.2, _glide(Vector3(0.6, 3.2, -32.0), Vector3(0.6, 3.1, -34.0), Vector3(-6.5, -1.6, -42), Vector3(-7.2, -1.9, -41), 62.0))
			var buoy := tide.berth_at()
			var in_ := -signf(buoy.x)
			for n in 4:
				world.surprises.share({"push": [n + 1, Clock.now]})
				world.surprises.happen("push")
				if n in [0, 3]:
					tide.say("bubba", TideDay.UP[0] if n == 0 else TideDay.THANKS)
				await _roll(1.1 if n < 3 else 2.6, _glide(buoy + Vector3(in_ * 3.6, 1.9, 4.6), buoy + Vector3(in_ * 3.6, 1.9, 4.6), buoy + Vector3(in_ * 0.5, 1.0, 0), buoy + Vector3(in_ * 0.5, 1.0, 0), 48.0))
			tide = await _on("tide", 0.50)
			buoy = tide.buoy_pose().origin
			await _roll(3.0, _glide(buoy + Vector3(in_ * 3.6, 1.9, 4.8), buoy + Vector3(in_ * 3.3, 1.8, 4.6), buoy + Vector3(0, 0.9, 0), buoy + Vector3(0, 0.9, 0), 48.0))
			var market: MarketDay = await _on("market", 0.12)
			var m: Vector3 = market.state.spot
			await _roll(3.4, _glide(m + Vector3(9.4, 3.4, 1.0), m + Vector3(7.8, 5.4, -3.6), m + Vector3(0, 0.8, 0), m + Vector3(0, 0.5, 0), 48.0))
			await skip_to(MarketDay.HOPS - 1.6 / Clock.DAY)
			await _roll(4.4, _glide(m + Vector3(8.0, 5.6, -2.6), m + Vector3(8.0, 5.6, -3.0), m + Vector3(0, 0.6, 0), m + Vector3(0, 0.6, 0), 48.0))
			await skip_to(MarketDay.LEAVES)
			await _roll(4.0, _glide(Vector3(0.9, 3.4, -57.0), Vector3(0.9, 3.4, -58.0), m + Vector3(0, 0.4, -1), m + Vector3(0, 0.4, -3), 62.0))
			var whale: WhaleDay = await _on("whale", 0.12)
			whale.happened("stroke", null)
			await _roll(2.4, func(t: float) -> void:
				var c: Vector3 = whale._calf.global_position
				_from(c + whale._calf.global_basis * Vector3(1.5 - 0.5 * t, 0, -2.6) * Vector3(1, 0, 1) + Vector3(0, 1.1, 0), c + Vector3(0, 0.25, 0), 48.0))
			world.surprises.share({"fetches": Clock.now - WhaleDay.COMES_IN + 14.0})
			await wait(4.0)
			await _roll(12.0, _glide(Vector3(-1.1, 3.3, -51.0), Vector3(-1.1, 3.3, -53.5), Vector3(-1.4, 1.6, -66), Vector3(-0.6, 2.6, -64), 58.0))
			await _roll(10.8, _glide(Vector3(-1.1, 3.3, -53.5), Vector3(-1.1, 3.3, -54.0), Vector3(-0.6, 2.6, -64), Vector3(-0.4, 3.0, -64), 58.0))
