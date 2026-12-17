extends RefCounted
## Repeatable camera positions at the pier, with the normal HUD and tackle models.

func run(stage: Node) -> void:
	Settings.now.places = false
	Settings.now.shadows = 1
	Settings.now.haze = false
	Net.play_solo()
	await stage.wait(0.25)
	var w: World = stage.world
	var p: Player = w.me
	var a := p.angler
	var page: Panels = stage.main.hud.panels
	var pier := Vector3(-1.22, Scenery.DECK + 0.08, -60.9)
	Settings.now.fishing = 1
	Settings.now.compass = false
	Settings.now.shake = 0.0
	Settings.now.fov = 68.0
	Save.food = 84.0
	Save.money = 915
	Save.glow_bait = 6
	Save.line_level = 4
	Save.gear = {"strength": 2, "reel": 2, "net": 2, "drag": 1}
	Save.give({"shell_spinner": 1, "reef_shrimp": 1, "moon_moth": 1, "prism_fry": 1, "copper": 8, "gear": 3})
	Save.pick_bait("prism_fry")
	Save.changed.emit()
	p.teleport(pier)
	await stage.wait(0.2)
	p.set_physics_process(false)
	a.set_physics_process(false)
	w.shoal.clear()
	w.lurker.mode = Lurker.Mode.LEAVE
	w.lurker._timer = 1000.0
	var id := 204
	var kind := FishDB.ids().find("grumpfish")
	var start := Vector3(-5.8, -1.7, -66.0)
	w.shoal._spawn(id, kind, 6.9, start)
	a.cast_bait = Baits.code(Save.fishing_bait)
	a.fish = id
	a.species = kind
	a.weight = 6.9
	p.hook = start
	p.bobber = Vector3(start.x, 0, start.z)
	a._begin_fight()
	Clock.now = Clock.DAY * 0.49
	for setup: Array in [
		["tackle_run", FishFight.Move.LEFT, Vector3(-7.9, -0.17, -63.8), 0.53, 0.83, 0.12, 4],
		["tackle_dive", FishFight.Move.DIVE, Vector3(-8.0, -4.4, -64.0), 0.86, 0.67, 0.83, 3],
		["tackle_pump", FishFight.Move.REST, Vector3(-6.7, -0.38, -64.1), 0.61, 0.46, 0.94, 4],
		["tackle_tired", FishFight.Move.CIRCLE, Vector3(-5.5, -0.13, -64.4), 0.37, 0.20, 0.12, 3],
		["tackle_jump", FishFight.Move.JUMP, Vector3(-5.5, 0.82, -64.0), 0.22, 0.31, 0.0, 1],
		["tackle_net", FishFight.Move.NET, Vector3(-4.3, -0.04, -63.0), 0.28, 0.13, 0.04, 3],
	]:
		if not stage.wanted(setup[0]):
			continue
		var at: Vector3 = setup[2]
		p.hook = at
		a.fight.move = setup[1]
		a.fight.stamina = setup[4]
		a.fight.lift = setup[5]
		a.fight.drag = setup[6]
		p.tension = setup[3]
		a.line_out = p.rod_tip().distance_to(at)
		var framing := at + Vector3(0.13, 0.04, -0.50)
		framing.y = maxf(-0.07, at.y - (0.15 if setup[1] == FishFight.Move.JUMP else 0.0))
		stage.face(framing)
		var v: FishView = w.shoal.views[id]
		v._facing = Vector3(-0.30, 0.12 if setup[1] != FishFight.Move.JUMP else 0.46, -0.90).normalized()
		v.basis = Basis.looking_at(v._facing).scaled(v.scale)
		await stage.wait(0.16)
		if setup[0] == "tackle_jump" and p._wake != null:
			p._wake._burst = Clock.now
		await stage.snap(setup[0])
	a._reset()
	w.shoal._remove(id)
	var front := w.scenery.shop_spot + Vector3(1.55, 0.0, 1.65)
	front.y = w.terrain.height(front.x, front.z) + 0.10
	p.teleport(front)
	stage.face(w.scenery.shop_spot + Vector3(-1.5, 1.0, -2.0))
	await stage.wait(0.27)
	if stage.wanted("tackle_gear"):
		page.open_idea()
		page._ideas_tab = "Gear"
		page._show()
		await stage.wait(0.16)
		await stage.snap("tackle_gear")
		page.close()
	if stage.wanted("tackle_bait"):
		page.open("rod")
		page._rod_tab = "Bait"
		page._show()
		await stage.wait(0.16)
		await stage.snap("tackle_bait")
		page.close()
