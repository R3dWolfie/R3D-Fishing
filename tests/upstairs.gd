extends Bot
## The balcony: where it goes, who gets up there, a full house with it, and what stays when it's gone.
## Part by part alone, then a host and a guest: tools/test.sh upstairs [--solo|--coop]. --part=econ and
## --part=speed only measure.

const Fixture := preload("res://tests/upstairs_fixture.gd")
const PORT := 25211

var cafe: Cafe
var base: Base
var at := {}
var _role := ""
var _sync := ""
var _part := ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
		elif arg.begins_with("--part="):
			_part = arg.trim_prefix("--part=")
	await start()
	cafe = world.cafe
	base = world.base
	Settings.now.pause = 0
	Save.player_name = "Hazel"
	world.lurker.set_physics_process(false)
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	match _role:
		"host":
			await _host()
		"guest":
			await _guest()
		_:
			Net.play_solo()
			for part: String in ["rules", "ways", "feet", "house", "sea", "staff", "storeys", "saves", "econ", "speed"]:
				if _part == part or _part.is_empty() and not part in ["econ", "speed"]:
					print("-- ", part)
					await call("_" + part)
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _set_up(kind: String, args := [], part := 0.12) -> void:
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	cafe.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * (8.0 + part)
	var f := Fixture.new()
	at = f.callv(kind, args)
	base.load_state(f.rows)
	base.kitchen.send_to(1)
	me().teleport(at.get("middle", Vector3(6, 1.3, -42)) + Vector3(-1.0, 0.1, 2.6))
	await wait(0.5)


func _rec() -> Dictionary:
	return cafe.places.get(at.sign, {})


func _site() -> CafeSite:
	return cafe.site(at.sign)


func _menu(dishes := ["crab_cakes", "garden_soup", "tide_skewers"]) -> void:
	_rec().menu = dishes.map(func(dish: String) -> Dictionary: return {"dish": dish, "name": "", "price": 1})
	cafe.tell(at.sign)


func _pos(p: Vector3) -> Vector3:
	return base.pieces[at.loft].node.to_global(p)


## Would this piece go here if it weren't there yet?
func _again(id: int) -> String:
	var p: Base.Piece = base.pieces[id]
	base.pieces.erase(id)
	world.neighbours.layout_changed()
	var why := base.why_not(p.kind, p.cell, p.dir, p.pos, p.yaw)
	base.pieces[id] = p
	world.neighbours.layout_changed()
	return why


func _move_in(n: int) -> int:
	var nb := world.neighbours
	var mat: int = at.homes[n].mat
	nb.rooms.index()
	var who: String = nb.offers(mat)[0]
	nb._arrive(mat, who, nb.rooms.inspect(base.pieces[mat], true))
	var record: Dictionary = nb.homes[mat]
	record.phase = "seat"
	record.plan = NeighbourPose.still(base.pieces[mat].pos + Vector3(0.4, 0, 0), NeighbourPose.WAIT)
	nb.publish(mat)
	return mat


func _hire(home: int, tool: String, xp := 30) -> void:
	var job: String = CafeStaff.JOBS[tool]
	_rec().staff[home] = {"who": world.neighbours.homes[home].who, "job": job, "tool": tool, "xp": {job: xp}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}


## Is there something under these feet? The floor, the balcony, its stair, a boat or the sea.
func _stands(at_: Vector3) -> bool:
	if base.is_wet(at_ + Vector3.UP * 0.2) or at_.y < 0.5 and at_.y > -0.6:
		return true
	if absf(at_.y - base._surface_under(at_)) < 0.3 or absf(at_.y - world.ground_at(at_ + Vector3.UP * 0.4)) < 0.3:
		return true
	var under := PhysicsRayQueryParameters3D.create(at_ + Vector3.UP * 0.4, at_ + Vector3.DOWN * 0.45, World.SOLID)
	return not world.get_world_3d().direct_space_state.intersect_ray(under).is_empty()


# ------------------------------------------------------------------ the parts

func _rules() -> void:
	var idea: Dictionary = Ideas.LIST[CafeLoft.IDEA]
	check(idea.price == 6000 and idea.needs == "cafe_help" and idea.branch == "Big plans" and Ideas.for_piece(CafeLoft.KIND) == CafeLoft.IDEA, "an idea of its own, $%d" % idea.price)
	for kind: String in CafeLoft.PIECES:
		check(Pieces.sample(kind).get_aabb().size.length() > 0.8, "%s has a shape" % Pieces.LIST[kind].name)
	var tris: int = Pieces.sample(CafeLoft.KIND).surface_get_array_len(0) / 3
	check(tris < 40000, "drawn with %d triangles" % tris)
	check(not Cabin.allowed(CafeLoft.KIND).is_empty(), "not on a boat: %s" % Cabin.allowed(CafeLoft.KIND))
	await _set_up("dome")
	check(base.why_not(CafeLoft.KIND, Vector3i.ZERO, 0, at.middle, 0.0).contains("$6000"), "locked until it's bought")
	Ideas.bought[CafeLoft.IDEA] = true
	Ideas.bought["dome"] = true
	Ideas.bought["pods"] = true
	Ideas.bought["cafe_help"] = true
	for kind: String in ["dome", "tall", "terrace"]:
		await _set_up(kind)
		var bad := []
		if not _again(at.loft).is_empty():
			bad.append("balcony: " + _again(at.loft))
		for id: int in at.tables:
			if not _again(id).is_empty():
				bad.append("%s %v: %s" % [base.pieces[id].kind, base.pieces[id].pos - at.middle, _again(id)])
		check(bad.is_empty(), "%s: the hammer lets it all stand there %s" % [kind, bad])
		check(base.why_keep(at.loft).contains("standing on it"), "%s: it stays while things stand on it (%s)" % [kind, base.why_keep(at.loft)])
		check(base.why_not("stool", Vector3i.ZERO, 0, _pos(Vector3(1.9, 2.5, 0.5)), 0.0).contains("top of the stair"), "%s: the top of the stair stays free" % kind)
		check(not base.why_not("dinner_table", Vector3i.ZERO, 0, _pos(Vector3(2.9, 2.5, -1.6)), 0.0).is_empty(), "%s: nothing hangs over its edge" % kind)
		check(base.why_not("table", Vector3i.ZERO, 0, _pos(Vector3(1.9, 0, 2.0)), 0.0).contains("balcony"), "%s: nothing goes into its stair" % kind)
	await _set_up("dome", [false])
	var m: Vector3 = at.middle
	check(base.why_not(CafeLoft.KIND, Vector3i.ZERO, 0, m + Vector3(1, 0, 0), 0.0).contains("middle"), "in a dome only in the middle")
	check(base.why_not(CafeLoft.KIND, Vector3i.ZERO, 0, m + Vector3(-9, 0, 0), 0.0).contains("two storeys"), "not in a pod")
	await _set_up("tall", [false])
	m = at.middle
	check(base.why_not(CafeLoft.KIND, Vector3i.ZERO, 0, m, 0.0).contains("in the way") == false, "in a tall house (%s)" % base.why_not(CafeLoft.KIND, Vector3i.ZERO, 0, m, 0.0))
	check(base.why_not(CafeLoft.KIND, Vector3i.ZERO, 0, m + Vector3(-5, 0, 0), 0.0).contains("wall"), "not through its wall")
	base._add.rpc(9001, "floor", Vector3i(3, 1, -15), 0, Vector3.ZERO, 0.0, {}, false)
	check(base.why_not(CafeLoft.KIND, Vector3i.ZERO, 0, m, 0.0).contains("two storeys"), "nor under a floor")
	base._remove.rpc(9001)
	base._add.rpc(9002, CafeLoft.KIND, Vector3i.ZERO, 0, m, 0.0, {}, false)
	check(base.why_not("floor", Vector3i(3, 1, -15), 0) == "The balcony is in the way" and base.why_not("wall", Vector3i(3, 0, -15), 0) == "The balcony is in the way", "and no floor or wall goes through one")
	check(base.why_not("floor", Vector3i(1, 1, -13), 0) != "The balcony is in the way", "a corner it doesn't reach is free")
	check(base.why_keep(9002).is_empty(), "an empty one comes down")


## Everybody gets up there and down again, without walking through anything.
func _ways() -> void:
	for kind: String in ["dome", "tall", "terrace"]:
		await _set_up(kind)
		_menu()
		var s := _site()
		var high := s.places.filter(func(r: Dictionary) -> bool: return r.rest.y > at.middle.y + 2.4)
		check(high.size() == 8 and s.upstairs, "%s: eight seats up there count, %d in all (%s)" % [kind, s.places.size(), s.missing(_rec().menu)])
		var from: Vector3 = at.middle + ({"dome": Vector3(-9, 0, 0.9), "tall": Vector3(-6.4, 0, 2.6), "terrace": Vector3(-5.5, 0, 4.0)}[kind] as Vector3)
		var walk := world.neighbours.walk
		var bad := []
		var ms := 0
		var first := 0
		var cold := Time.get_ticks_usec()              # the first look at a house goes through all of it
		walk.route(from, CafeLoft.foot(base.pieces[at.loft]))
		cold = Time.get_ticks_usec() - cold
		for r: Dictionary in s.places:
			var began := Time.get_ticks_usec()
			var trail := s.way_to(base.pieces[r.seat], from)
			first = maxi(first, Time.get_ticks_usec() - began)
			began = Time.get_ticks_usec()                  # from then on it knows the cells it went through
			s.way_to(base.pieces[r.seat], from)
			ms = maxi(ms, Time.get_ticks_usec() - began)
			if trail.is_empty():
				bad.append("no way to %v" % (r.rest - at.middle))
				continue
			var back := s.way_from(base.pieces[r.seat], from, trail.points[-1])
			var out := walk.route(trail.points[-1], from)
			if out.is_empty() or back.is_empty():
				bad.append("no way back from %v" % (r.rest - at.middle))
			for list: Dictionary in [trail, out]:
				var points: PackedVector3Array = list.get("points", PackedVector3Array())
				for i in range(1, points.size()):
					var steps := ceili(points[i - 1].distance_to(points[i]) / 0.15)
					var tight := 0
					for k in steps:
						var p := points[i - 1].lerp(points[i], float(k) / steps)
						if not _stands(p) and not walk.surface(NeighbourRoom.cell_at(p)).is_finite():
							bad.append("in the air at %v" % (p - at.middle))
						elif not walk.clear_at(p) and p.distance_to(points[0]) > 0.8 and p.distance_to(points[-1]) > 0.8 and CafeLoft.step_at(CafeLoft.local(base.pieces[at.loft], p)) == INF:
							tight += 1
							if tight == 4:                # a corner may be cut a little
								bad.append("through something at %v" % (p - at.middle))
		check(bad.is_empty(), "%s: up and down to every seat %s" % [kind, bad.slice(0, 5)])
		print("NOTE  %s: %.1f ms to the foot of the stair the first time, the slowest way to a seat %.1f ms the first time and %.1f ms after" % [kind, cold / 1000.0, first / 1000.0, ms / 1000.0])
		check(ms < 40000, "%s: ways up there are quick to find" % kind)
		check(cafe.guests.shut(s).is_empty(), "%s: guests can get in %s" % [kind, cafe.guests.shut(s)])
		if high.size() < 8:
			continue
		# From one table up there to another, and from the middle of the stair.
		var a := s.beside(base.pieces[high[0].seat], at.middle)
		var b := s.beside(base.pieces[high[7].seat], at.middle)
		var over := walk.route(a, b)
		check(not over.is_empty() and Array(over.points).all(func(p: Vector3) -> bool: return absf(p.y - at.middle.y - 2.5) < 0.05), "%s: between two tables they stay up there" % kind)
		var half := _pos(Vector3(1.9, 1.25, 2.1))
		var on := walk.route(half, b)
		var off := walk.route(half, from)
		check(not on.is_empty() and not off.is_empty() and on.points[1].y > half.y and off.points[1].y < half.y, "%s: and whoever stops on the stair goes on" % kind)


## A player walks up, sits down, looks over the rail and comes down.
func _feet() -> void:
	for kind: String in ["dome", "tall"]:
		await _set_up(kind)
		var m: Vector3 = at.middle
		me().teleport(m + Vector3(1.9, 0.1, 3.7))
		face(m + Vector3(1.9, 3.8, -3))
		await wait(0.2)
		Input.action_press("forward")
		var top := await until(func() -> bool: return me().global_position.y > m.y + 2.45, 3.0)
		await wait(0.12)
		Input.action_release("forward")
		await wait(0.4)
		check(top and absf(me().global_position.y - m.y - 2.5) < 0.1, "%s: walked up to %.2f m" % [kind, me().global_position.y - m.y])
		# Pressed against the rail all round nobody falls off.
		var least := INF
		for i in 12:
			var a := TAU * i / 12.0
			me().teleport(m + Vector3(0.45, 2.6, 0.05))
			face(m + Vector3(sin(a) * 9, 3.8, cos(a) * 9))
			Input.action_press("forward")
			await wait(0.8)
			Input.action_release("forward")
			least = minf(least, me().global_position.y - m.y)
			var l := me().global_position - m
			if l.y < 2.4 and not (absf(l.x - 1.9) < 0.8 and l.z > 0.8):
				check(false, "%s: over the rail at %v" % [kind, l])
		check(true, "%s: the rail holds" % kind)
		me().teleport(m + Vector3(1.9, 2.55, 0.4))
		face(m + Vector3(1.9, 1.0, 9))
		Input.action_press("forward")
		var down := await until(func() -> bool: return me().global_position.y < m.y + 0.1, 3.0)
		Input.action_release("forward")
		check(down, "%s: and down again" % kind)
		# A seat up there.
		var seat: Base.Piece = base.pieces[at.tables[1]]
		me().teleport(m + Vector3(-1.0, 2.55, 0.35))
		face(seat.pos + Vector3.UP * 0.45)
		await wait(0.3)
		check(me().hands.prompt.to_lower().contains("sit"), "%s: a stool up there offers a seat (%s)" % [kind, me().hands.prompt.replace("\n", " / ")])
		# Under it there's room to stand.
		me().teleport(m + Vector3(-1.2, 0.1, 0.3))
		await wait(0.3)
		check(absf(me().global_position.y - m.y) < 0.12, "%s: head room under it" % kind)


## A whole evening rush in a tall house: eleven guests, plates carried up the stair, nobody in the air.
func _house() -> void:
	await _rush("tall", 260.0)


func _sea() -> void:
	await _rush("dome", 260.0)


func _rush(kind: String, seconds: float) -> void:
	await _set_up(kind, [true, 2] if kind == "tall" else [], 0.4)
	_menu()
	var rec := _rec()
	rec.hearts = 500.0
	rec.owner = Cafe.my_key()
	rec.open = true
	rec.wait = 0.0
	cafe.tell(at.sign)
	var s := _site()
	check(cafe.at_once(at.sign, s) == 11, "%s: eleven at once with five shells" % kind)
	print("NOTE  %s: ways in: %s" % [kind, cafe.ways.of(s, base.pieces[s.places[0].seat], s.layout).map(func(w: Dictionary) -> String: return "%s %v" % [w.kind, w.dock.snappedf(0.1)])])
	var most := 0
	var up := 0
	var air := {}
	var fed := {}
	var gone := [0.0]
	while gone[0] < seconds:
		await get_tree().physics_frame
		gone[0] += 1.0 / 60.0
		rec.wait = minf(rec.wait, 4.0)
		most = maxi(most, cafe.guests._here(at.sign))
		var high := 0
		for v: Dictionary in cafe.visits.values():
			var pose := NeighbourPose.read(v.plan)
			if v.plan.has("rest") and not pose.moving and v.plan.rest.y > at.middle.y + 2.3:
				high += 1
			if v.phase in ["walking", "reading", "seating", "going"] and not _stands(pose.at):
				air["%s at %v" % [v.phase, (pose.at - at.middle).snappedf(0.1)]] = true
			if v.phase == "waiting" and v.wait > 30.0 and not fed.has(v.id):
				fed[v.id] = v.plan.rest.y > at.middle.y + 2.3
				cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
		up = maxi(up, high)
		for id: int in cafe.left.keys():
			if cafe.left[id].t > 5.0:
				cafe.settle(id)
		if high > 0 and not air.has("asked"):
			air["asked"] = true
			for id: int in at.tables:
				base.pieces[id].set_meta("was", true)
			check(CafeLoft._anybody(base, base.pieces[at.loft]), "%s: it knows that somebody is up there" % kind)
	air.erase("asked")
	print("NOTE  %s: at most %d guests at once, %d of them upstairs, %d served, %d up there" % [kind, most, up, fed.size(), fed.values().count(true)])
	check(most >= (9 if kind == "tall" else 7), "%s: more than fit without it (%d)" % [kind, most])
	check(up >= 5 and fed.values().count(true) >= 4, "%s: and they eat upstairs" % kind)
	check(air.is_empty(), "%s: with their feet on something %s" % [kind, air.keys().slice(0, 6)])
	# In the middle of it all: the furniture goes, then the balcony. It waits until nobody is on it.
	for id: int in at.tables:
		base._remove.rpc(id)
	var waits := base.why_keep(at.loft)
	check(waits.contains("Somebody"), "%s: it stays while anybody is on it (%s)" % [kind, waits])
	rec.wait = 9999.0
	check(await until(func() -> bool: return base.why_keep(at.loft).is_empty(), 60.0), "%s: they find another seat or go home" % kind)
	base._remove.rpc(at.loft)
	await wait(0.3)
	check(not _site().upstairs and cafe.at_once(at.sign, _site()) == 7, "%s: without it seven again" % kind)
	var lost := []
	await until(func() -> bool:
		for v: Dictionary in cafe.visits.values():
			var where: Vector3 = NeighbourPose.read(v.plan).at
			if not v.phase in ["rowing", "aboard", "homeward", "out"] and not _stands(where):
				lost.append("%s %v" % [v.phase, where - at.middle])
		return false, 20.0)
	check(lost.is_empty(), "%s: nobody is left in the air %s" % [kind, lost.slice(0, 3)])


## Eight people work there, plates go up the stair and the tables up there are cleared.
func _staff() -> void:
	await _set_up("tall", [true, 8], 0.06)
	_menu()
	var rec := _rec()
	rec.hearts = 500.0
	rec.owner = Cafe.my_key()
	var homes := range(8).map(func(n: int) -> int: return _move_in(n))
	await wait(0.4)
	check(cafe.staff_most(_site()) == 8, "eight may work here")
	for p: Base.Piece in base.pieces.values():         # most seats are up there
		if p.kind == "chair":
			base._remove.rpc(p.id)
	var tools := [Cookbook.PREP_PAN, CafeData.TRAY, CafeData.TRAY, CafeData.CLOTH, CafeData.BELL, Cookbook.PREP_PAN, StockData.ROD, CafeData.TRAY]
	var why := []
	for i in 8:
		var reply := {}
		var no := cafe.staff.hire(1, at.sign, homes[i], tools[i], reply)
		if not no.is_empty():
			why.append(no)
	check(rec.staff.size() == 8 and why.is_empty(), "all eight are hired %s" % [why])
	base.pieces[at.icebox].data.items = {"crab": 40, "egg": 40, "pea": 40, "carrot": 40, "shrimp": 40, "tomato": 40, "wood": 60}
	rec.open = true
	rec.wait = 0.0
	cafe.tell(at.sign)
	var carried := [0]
	var air := {}
	var ate := {}
	var done := await until(func() -> bool:
		rec.wait = minf(rec.wait, 5.0)
		for home: int in cafe.staff.crew:
			var c: Dictionary = cafe.staff.crew[home]
			var where: Vector3 = NeighbourPose.read(world.neighbours.homes[home].plan).at
			if where.y > at.middle.y + 2.3 and c.job == "serve" and not c.carry.is_empty():
				carried[0] += 1
			if where.y > at.middle.y + 0.3 and not _stands(where):
				air["%s %s %v" % [c.job, c.step, (where - at.middle).snappedf(0.1)]] = true
		for v: Dictionary in cafe.visits.values():
			if v.phase == "enjoying" and v.plan.rest.y > at.middle.y + 2.3:
				ate[v.id] = true
		return ate.size() >= 3 and rec.today.guests >= 6, 420.0)
	var jobs := cafe.staff.crew.values().map(func(c: Dictionary) -> String: return c.job)
	check(cafe.staff.crew.size() >= 7, "at work: %s" % [jobs])
	check(done and carried[0] > 0, "plates go up the stair, %d ate up there, %d in all" % [ate.size(), rec.today.guests])
	check(air.is_empty(), "nobody walks on air %s" % [air.keys().slice(0, 5)])
	check(await until(func() -> bool: return not cafe.left.values().any(func(l: Dictionary) -> bool: return l.t > 45.0), 60.0), "and tables up there are cleared")
	# Its tables go: whoever works here stays, but nobody new comes on top.
	for id: int in at.tables:
		base._remove.rpc(id)
	await wait(0.3)
	check(cafe.staff_most(_site()) == 5 and rec.staff.size() == 8, "without it nobody is sent away")


## An ordinary second floor with stairs of planks, painted for guests: that works too.
func _storeys() -> void:
	await _set_up("storeys")
	_menu()
	var rec := _rec()
	rec.owner = Cafe.my_key()
	check(_site().places.is_empty(), "upstairs in a house is yours until somebody paints it")
	rec.tiles = [Vector3i(3, 1, -15), Vector3i(3, 1, -16)]
	await wait(0.2)
	var s := _site()
	check(s.places.size() == 2 and not s.upstairs, "painted, two seats up there")
	check(cafe.at_once(at.sign, s) == 2 and cafe.staff_most(s) == 5, "but more guests come only with a balcony")
	rec.open = true
	rec.wait = 0.0
	cafe.tell(at.sign)
	var v := [{}]
	check(await until(func() -> bool:
		for one: Dictionary in cafe.visits.values():
			if one.phase == "waiting":
				v[0] = one
		return not v[0].is_empty(), 90.0), "a guest climbs the stairs (%s)" % rec.shut)
	if v[0].is_empty():
		return
	check(v[0].plan.rest.y > 3.7, "and sits upstairs")
	cafe.guests.serve(v[0], CafeMenu.sample(v[0].dish, 3), Cafe.my_key(), Cafe.my_key(), "")
	check(await until(func() -> bool: return v[0].phase == "out", 80.0), "eats and finds the way down")


func _saves() -> void:
	await _set_up("dome")
	_menu()
	_rec().hearts = 300.0
	world.save_world()
	cafe.reset()
	base.reset()
	world.neighbours.reset()
	world.load_world()
	await wait(0.6)
	check(base.pieces.has(at.loft) and _site().upstairs and cafe.at_once(at.sign, _site()) == 10, "the balcony and its guests come back")
	check(base.piece_in(Base.key(Fixture.DOME, 1)).parts.balcony, "and the dome's lamp hangs high")
	for id: int in at.tables:
		base._remove.rpc(id)
	base._remove.rpc(at.loft)
	await wait(0.2)
	check(not base.piece_in(Base.key(Fixture.DOME, 1)).parts.balcony, "without it the lamp comes down again")
	check(base.piece_in(Base.key(Fixture.DOME, 1)).parts.has("mobile"), "with its shells")


# ------------------------------------------------------------------ measuring

## A whole day with and without it: one pair of paws first, then people who work there with you away.
func _econ() -> void:
	for plan: Array in [["without", false, 1, 0], ["with", true, 1, 0], ["without, staff of five", false, 1, 5], ["with, staff of eight", true, 1, 8]]:
		if not OS.get_environment("ECON").is_empty() and OS.get_environment("ECON") != plan[0]:
			continue
		seed(5)
		await _set_up("tall", [plan[1], maxi(1, plan[3])], 0.04)
		_menu(["salt_sprat", "crab_cakes", "tide_skewers", "grump_hash"] if plan[3] == 0 else ["crab_cakes", "garden_soup", "tide_skewers"])
		var rec := _rec()
		rec.hearts = 500.0
		rec.open = true
		rec.wait = 1.0
		rec.owner = Cafe.my_key()
		if plan[3] > 0:
			var tools := [Cookbook.PREP_PAN, CafeData.TRAY, Cookbook.PREP_PAN, CafeData.CLOTH, CafeData.TRAY, CafeData.BELL, CafeData.TRAY, CafeData.CLOTH]
			for i: int in plan[3]:
				_hire(_move_in(i), tools[i])
			base.pieces[at.icebox].data.items = {"crab": 90, "egg": 90, "pea": 90, "carrot": 90, "shrimp": 90, "tomato": 90, "wood": 90}
			if OS.get_environment("AWAY") == "1":
				var isle: IsleSite = world.isles.sites.values()[0]
				me().teleport(isle.home + Vector3(3, 1.0, 3))
		var worth := [0]
		var most := [0]
		await until(func() -> bool:
			most[0] = maxi(most[0], cafe.guests._here(at.sign))
			if plan[3] == 0:
				for v: Dictionary in cafe.visits.values():
					if v.phase == "waiting" and v.wait > 14.0:
						worth[0] += CafeMenu.worth(v.dish)
						cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
				for id: int in cafe.left.keys():
					if cafe.left[id].t > 6.0:
						cafe.settle(id)
			return Clock.now > Clock.DAY * 8.83, 900.0)
		var t: Dictionary = rec.last if not rec.last.is_empty() and int(rec.today.guests) == 0 else rec.today
		var all := int(t["in"]) + int(t.tips)
		print("NOTE  ECON %s: %d guests, at most %d at once, $%d in, $%d tips, $%d wages, food $%d. $%.0f a minute, $%d that day after wages" % [plan[0], t.guests, most[0], t["in"], t.tips, t.wages, maxi(worth[0], int(t.get("food", 0))), all / 14.0, all - int(t.wages)])


## What a full house costs the host: eleven guests and eight people at work.
func _speed() -> void:
	await _set_up("tall", [true, 8], 0.3)
	_menu()
	var rec := _rec()
	rec.hearts = 500.0
	rec.owner = Cafe.my_key()
	var tools := [Cookbook.PREP_PAN, CafeData.TRAY, CafeData.CLOTH, CafeData.BELL, CafeData.TRAY, Cookbook.PREP_PAN, CafeData.TRAY, CafeData.CLOTH]
	for i in 8:
		_hire(_move_in(i), tools[i])
	base.pieces[at.icebox].data.items = {"crab": 90, "egg": 90, "pea": 90, "carrot": 90, "shrimp": 90, "tomato": 90, "wood": 90}
	rec.open = true
	var times: Array[float] = []
	var most := 0
	var t := 0.0
	while t < 260.0:
		rec.wait = 0.0
		var began := Time.get_ticks_usec()
		cafe.guests.tick(0.0)
		cafe.staff.tick(0.0)
		times.append((Time.get_ticks_usec() - began) / 1000.0)
		if times[-1] > 25.0:
			print("NOTE  slow: %.0f ms at %.0f s, %s" % [times[-1], t, cafe.visits.values().map(func(v: Dictionary) -> String: return "%s %.1f %s" % [v.phase, v.t, v.who])])
		most = maxi(most, cafe.guests._here(at.sign))
		await wait(0.25)
		t += 0.25
	times.sort()
	print("NOTE  SPEED %d guests, %d at work: a look at everybody takes %.2f ms, one in twenty %.2f ms, the slowest %.1f ms. It happens four times a second" % [most, cafe.staff.crew.size(), times[times.size() / 2], times[times.size() * 95 / 100], times[-1]])
	check(times[times.size() * 95 / 100] < 8.0, "a full house stays smooth")


# ------------------------------------------------------------------ two players

func _signal(what: String, value := "ready") -> void:
	var f := FileAccess.open(_sync.path_join(what), FileAccess.WRITE)
	f.store_string(value)


func _wait_for(what: String, seconds := 60.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)


func _host() -> void:
	Net.profile_folder = _sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	Save.world_rules[0].merge({"free_building": true})
	var port := coop_port(PORT)
	check(Net.host({"port": port, "keep_packs": "server"}).is_empty(), "opened a world")
	await _set_up("tall", [false, 1], 0.3)
	_menu(["crab_cakes"])
	var rec := _rec()
	rec.hearts = 500.0
	rec.owner = Cafe.my_key()
	rec.wait = 9999.0
	rec.open = true
	cafe.tell(at.sign)
	_signal("ids", JSON.stringify({"sign": at.sign, "x": at.middle.x, "y": at.middle.y, "z": at.middle.z}))
	_signal("port", str(port))
	check(await _wait_for("built", 90.0), "a friend builds a balcony with a table")
	await wait(0.5)
	var s := _site()
	check(s.upstairs and cafe.at_once(at.sign, s) == 11, "and here it counts")
	# Only seats up there, so whoever comes climbs.
	for p: Base.Piece in base.pieces.values():
		if Pieces.LIST[p.kind].has("seat") and p.pos.y < at.middle.y + 1.0 and p.pos.distance_to(at.middle) < 14.0:
			base._remove.rpc(p.id)
	rec.wait = 0.0
	var v := [{}]
	check(await until(func() -> bool:
		for one: Dictionary in cafe.visits.values():
			if one.phase == "waiting":
				v[0] = one
		return not v[0].is_empty(), 100.0), "a guest goes up there")
	rec.wait = 9999.0
	_signal("waiting", str(v[0].get("id", 0)))
	check(await _wait_for("asked", 40.0), "the friend tries to take it down")
	check(base.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == CafeLoft.KIND), "but it's still there")
	_signal("done")
	await _wait_for("over", 20.0)


func _guest() -> void:
	Save.player_name = "Moss"
	if not await _wait_for("port", 60.0):
		check(false, "the host never opened")
		return
	at = JSON.parse_string(FileAccess.get_file_as_string(_sync.path_join("ids")))
	at.sign = int(at.sign)
	at.middle = Vector3(at.x, at.y, at.z)
	check(Net.join("127.0.0.1:" + FileAccess.get_file_as_string(_sync.path_join("port"))).is_empty(), "joining")
	check(await until(func() -> bool: return is_instance_valid(me()) and base.pieces.has(at.sign) and not _rec().is_empty(), 30.0), "in the world")
	Controls.set_menu_open(false)
	var m: Vector3 = at.middle
	me().teleport(m + Vector3(-2.6, 0.1, 2.8))
	await wait(0.6)
	var said: Array[String] = []
	base.said.connect(func(words: String) -> void: said.append(words))
	var why := base.build(CafeLoft.KIND, Vector3i.ZERO, 0, m, 0.0)
	var up := [null]
	check(await until(func() -> bool:
		for p: Base.Piece in base.pieces.values():
			if p.kind == CafeLoft.KIND:
				up[0] = p
		return up[0] != null, 10.0), "the balcony stands (%s %s)" % [why, said])
	if up[0] == null:
		return
	me().teleport(m + Vector3(0.3, 2.6, 0.3))
	await wait(0.5)
	check(absf(me().global_position.y - m.y - 2.5) < 0.12, "I stand on it")
	base.build(CafeLoft.TABLE, Vector3i.ZERO, 0, m + Vector3(-1.75, 2.5, -0.45), 0.0)
	await wait(0.6)
	base.build("stool", Vector3i.ZERO, 0, m + Vector3(-1.75, 2.5, 0.43), 0.0)
	await wait(0.6)
	check(await until(func() -> bool: return _site().upstairs, 6.0), "a table and a stool up there %s" % [said])
	_signal("built")
	if not await _wait_for("waiting", 120.0):
		check(false, "nobody came")
		return
	var id := FileAccess.get_file_as_string(_sync.path_join("waiting")).to_int()
	check(await until(func() -> bool: return cafe.view.actors.has(id) and cafe.view.actors[id].position.y > m.y + 2.3, 5.0), "I see them sit up there")
	base.take_down(up[0].id)
	await wait(1.0)
	check(base.pieces.has(up[0].id), "nobody pulls it from under them %s" % [said.slice(-1)])
	_signal("asked")
	await _wait_for("done", 20.0)
	_signal("over")
