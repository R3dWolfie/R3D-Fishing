extends Bot
## Everything for visitors on one island: a restaurant, the print counter and a claw machine by the pier, the ferris
## wheel, two arcade cabinets and the ice cream counter on the beach. Somebody looks after all of it for some days.
## Do people get stuck, stand in each other or in things, and does each place still earn what its page says?
## tools/test.sh resort [--solo|--coop]. DAYS=2.7 for longer, ONLY=wheel,arcade for some of the places.

const Fixture := preload("res://tests/cafe_fixture.gd")
const LAND := ["scoop", "wheel", "hook", "crabs"]
const SPOTS := {"wheel": Vector3(9.0, 0, -18.0), "scoop": Vector3(-5.0, 0, -22.0), "hook": Vector3(1.5, 0, -17.5), "crabs": Vector3(4.2, 0, -17.5), "stand": Vector3(-11.0, 0, -18.5)}
const PRINTS := ["print:duck:2:poppy", "print:star:3:plain", "print:tugboat:2:bluebell", "print:cup:3:tulip", "print:duck:3:bluebell"]
const STUCK := 200.0                   # seconds in one phase, or in one spot with nothing to wait for

var _role := "solo"
var _sync := ""
var b: Base
var at := {}
var only: PackedStringArray = ["cafe", "print", "claw", "wheel", "hook", "crabs", "scoop", "stand"]
var earned := {}
var people := {}
var seen := {}                         # somebody: [phase, where, standing there since]
var close := {}                        # two of them: how long they've stood in each other
var found := {"stuck": {}, "in each other": {}, "in a thing": {}}
var shoppers := {}                     # who bought something at the farm stand
var _paid := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	if OS.has_environment("ONLY"):
		only = OS.get_environment("ONLY").split(",")
	Engine.max_fps = 0 if _role == "solo" else 60
	await start()
	b = world.base
	Settings.now.pause = 0
	world.lurker.set_physics_process(false)
	match _role:
		"solo": await _solo()
		"host": await _host()
		"guest": await _guest()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _p(key: String) -> Base.Piece:
	return b.pieces.get(at.get(key, 0))


func _build() -> void:
	var f := Fixture.new()
	if "cafe" in only:
		at.merge(f.hut(), true)
	for x in [-1, -2, -3]:
		for z in [-12, -11]:
			f.put("floor", Vector3i(x, 0, z))
	for i in PRINTS:
		PrintLooks.learn(i)
	if "print" in only:
		at["print"] = f.prop(PrintData.COUNTER, Vector3(-4.4, 1.3, -33.6), 0.0)
		f.prop(PrintData.PRINTER, Vector3(-9.8, 1.3, -36.6), 0.0, {"level": 2})
	if "claw" in only:
		var d := {"slots": [], "jar": {}, "today": {"tries": 0, "won": 0, "sum": 0}}
		for i in ClawData.MOST:
			d.slots.append({})
		for i in 12:
			d.slots[i] = {"item": PRINTS[i % PRINTS.size()], "by": "", "r": 0.0}
		at["claw"] = f.prop(ClawData.KIND, Vector3(-8.0, 1.3, -33.4), 0.0, d)
	var kinds := {"wheel": FairData.WHEEL, "scoop": ScoopData.BAR, "hook": FairData.HOOK, "crabs": FairData.CRABS, "stand": FarmStand.KIND}
	for key: String in SPOTS:
		if key in only:
			var to: Vector3 = SPOTS[key]
			to.y = world.terrain.height(to.x, to.z)
			at[key] = f.prop(kinds[key], to, PI if key != "stand" else 0.0, FarmStand.fresh() if key == "stand" else {})
	for to: Vector3 in [Vector3(4.6, 0, -14.8), Vector3(-6.6, 1.3, -32.4)]:
		f.prop("granny_jar", Vector3(to.x, to.y if to.y > 0.0 else world.terrain.height(to.x, to.z), to.z), 0.0, {"sparks": 99999.0})
	b.load_state(f.rows)
	_clear_the_beach()
	world.neighbours.rooms.index()
	world.neighbours.layout_changed()
	b.kitchen.send_to(1)


## As if somebody had cleared the beach.
func _clear_the_beach() -> void:
	var h := world.harvest
	for i in h.spots.size():
		if h.is_there(i) and h.spots[i].distance_to(Vector3(0, 1, -20)) < 17.0 and h.spots[i].z < -12.0:
			h.away[i] = 99999.0
			h._set_there.rpc(i, false)


func _open(day := 8.03) -> void:
	Clock.now = Clock.DAY * day
	if not at.has("sign"):
		return
	var rec: Dictionary = world.cafe.places[at.sign]
	rec.menu = [{"dish": "salt_sprat", "name": "", "price": 1}, {"dish": "garden_soup", "name": "", "price": 1}, {"dish": "crab_cakes", "name": "", "price": 1}]
	rec.hearts = 220.0
	rec.served = 30
	rec.owner = Cafe.my_key()
	rec.open = true
	rec.wait = 1.0
	world.cafe.tell(at.sign)


func _solo() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	Net.play_solo()
	Controls.set_menu_open(false)
	seed(OS.get_environment("SEED").to_int() + 3)
	_build()
	me().teleport(Vector3(0, 1.4, -30.0))
	await wait(1.0)
	_open()
	for rng: RandomNumberGenerator in [world.scoop._rng, world.fair.crowd._rng, world.cafe.guests._rng, world.print_shop._rng, world.claw._rng]:
		rng.seed = OS.get_environment("SEED").to_int() + 5
	await wait(1.0)
	for key: String in LAND:
		if at.has(key):
			var w: ScoopWay = world.scoop.way(_p(key)) if key == "scoop" else world.fair.crowd.way(_p(key))
			check(w.why.is_empty() and w.spots.size() >= 2, "%s: people can get there and queue (%d%s)" % [key, w.spots.size(), " " + w.why])
	if at.has("print"):
		var quiet := world.print_shop.quiet(_p("print"))
		check(quiet.is_empty() or quiet.contains("morning"), "print: people know the way %s" % quiet)
	_queues_apart()
	await _closer()
	var days := OS.get_environment("DAYS").to_float() if OS.has_environment("DAYS") else 0.5
	var from := Clock.now
	_paid = Save.money
	while Clock.now - from < days * Clock.DAY:
		await _look_after()
		if Clock.part() > 0.9:
			world.clock.jump(1.03)
			for key: String in people:
				print("NOTE  by the morning of day %d, %s: %d people, $%d" % [Clock.day(), key, people[key].size(), earned.get(key, 0)])
	var n := maxf(days, 0.01)
	if not _whys.is_empty():
		print("NOTE  why nobody set out: ", _whys)
	for key: String in earned:
		if not people.has(key):
			print("NOTE  %s: $%.0f a day" % [key, earned[key] / n])
	for key: String in people:
		print("NOTE  %s: %.0f people and $%.0f a day" % [key, people[key].size() / n, earned.get(key, 0) / n])
		check(people[key].size() >= 3, "%s: people kept coming (%d)" % [key, people[key].size()])
	if at.has("stand") and at.has("sign"):
		print("NOTE  at the farm stand: ", shoppers.keys())
		check(not shoppers.is_empty(), "somebody who was here bought something at the farm stand (%d)" % shoppers.size())
	for what: String in found:
		var list: Dictionary = found[what]
		for key: String in list:
			print("NOTE  ", what, ": ", key, " ", list[key])
		check(list.is_empty(), "nobody is %s (%d)" % [what, list.size()])


## No place in one queue is in another one, or in front of somebody else's counter.
func _queues_apart() -> void:
	var all: Array = []
	for key: String in LAND:
		if at.has(key):
			var w: ScoopWay = world.scoop.way(_p(key)) if key == "scoop" else world.fair.crowd.way(_p(key))
			for spot in w.spots:
				all.append([key, spot])
	for key: String in ["print", "claw"]:
		if at.has(key):
			var s: Dictionary = world.print_shop._shop(_p(key))
			for spot: Vector3 in [s.front] + Array(s.spots):
				all.append([key, spot])
	var least := INF
	var who := ""
	for i in all.size():
		for j in i:
			if all[i][0] != all[j][0] and (all[i][1] as Vector3).distance_to(all[j][1]) < least:
				least = (all[i][1] as Vector3).distance_to(all[j][1])
				who = "%s and %s" % [all[i][0], all[j][0]]
	check(least > 0.85, "the queues keep out of each other (%.2f m, %s)" % [least, who])


## The same things side by side, as close as they'd be put: the queues still go round each other.
func _closer() -> void:
	if only.size() < 8:
		return
	var rows := b.save_state()
	var was := at.duplicate()
	var moved := {"hook": Vector3(4.6, 0, -19.6), "crabs": Vector3(2.9, 0, -19.6), "scoop": Vector3(0.2, 0, -20.4), "claw": Vector3(-6.2, 1.3, -33.6)}
	var near := rows.duplicate(true)
	for row: Array in near:
		for key: String in moved:
			if row[0] == at[key]:
				row[4] = moved[key] if moved[key].y > 0.0 else Vector3(moved[key].x, world.terrain.height(moved[key].x, moved[key].z), moved[key].z)
	b.load_state(near)
	await wait(1.5)
	for key: String in LAND:
		var w: ScoopWay = world.scoop.way(_p(key)) if key == "scoop" else world.fair.crowd.way(_p(key))
		check(w.why.is_empty() and w.spots.size() >= 2, "%s, close to the others: people can queue (%d%s)" % [key, w.spots.size(), " " + w.why])
	_queues_apart()
	b.load_state(rows)
	b.kitchen.send_to(1)
	at = was
	await wait(1.0)


# ------------------------------------------------------------------ somebody who works here

func _pay(key: String) -> void:
	earned[key] = int(earned.get(key, 0)) + Save.money - _paid
	_paid = Save.money


## Half a second of it: whoever waits is served, by hand or from the shelf.
func _look_after() -> void:
	_pay("print")                           # and the claw machine's, taken off again below
	var cafe := world.cafe
	if at.has("sign"):
		for v: Dictionary in cafe.visits.values():
			if v.phase == "waiting" and v.wait > 14.0:
				cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
		for id: int in cafe.left.keys():
			if cafe.left[id].t > 6.0:
				cafe.settle(id)
		_pay("till")                          # some of it, see below for all
	var s := world.print_shop
	if at.has("print"):
		var p := _p("print")
		if PrintShopData.filled(p) < 5 and fmod(Clock.now, 40.0) < 0.5:
			s.put(p, PRINTS[randi() % PRINTS.size()], Cafe.my_key())
			b._tell(p)
		for v: Dictionary in s.visits.values():
			if v.kind != "claw" and v.phase == "waiting" and v.t > 10.0 and not s.slip_of(v).is_empty():
				var slip := s.slip_of(v)
				var item := PrintData.id(slip.model, 2, slip.colors)
				PrintLooks.learn(item)
				s._give(p, Cafe.my_key(), item, v, {})
	if at.has("claw"):
		var d: Dictionary = _p("claw").data
		var sum := int(d.get("today", {}).get("sum", 0))
		var more := sum - int(at.get("claw_sum", 0)) if sum >= int(at.get("claw_sum", 0)) else sum
		at["claw_sum"] = sum
		earned["claw"] = int(earned.get("claw", 0)) + more
		earned["print"] = int(earned.get("print", 0)) - more
		for i in ClawData.MOST:
			if i < 12 and d.slots[i].is_empty() and ClawData.play(_p("claw")).is_empty():
				d.slots[i] = {"item": PRINTS[randi() % PRINTS.size()], "by": Cafe.my_key(), "r": 0.0}
	if at.has("scoop"):
		var bar := _p("scoop")
		bar.data["press"] = {"fruit": "cherry", "whole": 2, "glasses": 6}
		bar.data["tubs"] = [{"id": "honey", "n": 6}, {"id": "lemon", "n": 6}]
		world.scoop.touched(1, bar)
		_pay("print")
		for v: Dictionary in world.scoop.queue_of(bar.id).slice(0, 1):
			if v.phase == "queue" and not String(v.want).is_empty() and v.wait > 3.5:
				var back := me().global_position
				Save.pack[v.want] = 1
				me().teleport(bar.node.to_global(Vector3(1.6, 0.1, 1.0)))
				me().hold_item(v.want)
				await get_tree().physics_frame
				b.kitchen.exchange(bar, "serve", "swim", v.want, v.id)
				await wait(0.3)
				me().teleport(back)
				Save.pack.erase(v.want)
				_pay("scoop")
	if at.has("stand") and FarmStand.held(_p("stand")) < 4:
		_p("stand").data.baskets[0] = {"item": "apple", "n": 8, "owner": "x", "name": "X", "price": FarmStand.price_of("apple")}
		b._tell(_p("stand"))
	for p: Base.Piece in world.neighbours.rooms.kinds.get("granny_jar", []):
		p.data.sparks = 3000.0                  # enough of them, that's another page
	# What lies in boxes and jars is counted where it lies.
	for key: String in ["wheel", "hook", "crabs", "stand"]:
		if at.has(key):
			var p := _p(key)
			if key in ["hook", "crabs"] and FairData.coins(p) > 150:      # a full box takes no more
				at[key + "_had"] = int(at.get(key + "_had", 0)) + FairData.coins(p)
				p.data["coins"] = 0
			earned[key] = FairWheel.jar(p) if key == "wheel" else (int(p.data.get("tin", {}).get("x", 0)) if key == "stand" else FairData.coins(p) + int(at.get(key + "_had", 0)))
	if at.has("sign"):
		var day: Dictionary = world.cafe.places[at.sign].today
		if int(day.guests) < int(at.get("cafe_guests", 0)):
			at["cafe_before"] = int(at.get("cafe_before", 0)) + int(at.get("cafe_sum", 0))
		at["cafe_guests"] = int(day.guests)
		at["cafe_sum"] = int(day["in"]) + int(day.tips)
		earned["cafe"] = int(at.get("cafe_before", 0)) + int(at.cafe_sum)
	for i in 2:
		await wait(0.25)
		_look()
	if OS.has_environment("WHY"):
		_why_nobody()


var _whys := {}

## Counts what keeps the next one from setting out: WHY=1.
func _why_nobody() -> void:
	if at.has("sign") and world.cafe.places[at.sign].open:
		var g := world.cafe.guests
		var s := world.cafe.site(at.sign)
		var rec: Dictionary = world.cafe.places[at.sign]
		var free := g._free_places(at.sign, s)
		var why := "waits" if float(rec.wait) > 1.5 else "ready"
		if g._here(at.sign) >= world.cafe.at_once(at.sign, s):
			why = "full"
		elif free.is_empty():
			why = "no seat"
		elif g._pick_way(s, free[0]).is_empty():
			why = "nowhere to tie up"
		_whys["cafe " + why] = int(_whys.get("cafe " + why, 0)) + 1
	var c := world.fair.crowd
	for key: String in ["wheel", "hook", "crabs"]:
		if at.has(key):
			var p := _p(key)
			var w := c.way(p)
			var why := "sets out" if float(c._bar(p.id).wait) > 1.0 else "ready"
			if not Lively.why(b.power, p).is_empty():
				why = Lively.why(b.power, p)
			elif c.swimmers.size() >= FairData.MOST:
				why = "world full"
			elif c.queue_of(p.id).size() >= w.spots.size():
				why = "queue full"
			_whys[key + " " + why] = int(_whys.get(key + " " + why, 0)) + 1


# ------------------------------------------------------------------ everybody, looked at

## Everybody who isn't in a boat: [key, place, plan, phase, sits].
func _crowd() -> Array:
	var out: Array = []
	for v: Dictionary in world.cafe.visits.values():
		out.append(["guest %d %s" % [v.id, v.who], "cafe", v.plan, v.phase, v.home])
	for v: Dictionary in world.print_shop.visits.values():
		out.append(["customer %d %s" % [v.id, v.who], "claw" if v.kind == "claw" else "print", v.plan, v.phase, v.home])
	for v: Dictionary in world.scoop.swimmers.values():
		out.append(["swimmer %d %s" % [v.id, v.who], "scoop", v.plan, v.phase, 0])
	for v: Dictionary in world.fair.crowd.swimmers.values():
		out.append(["rider %d %s" % [v.id, v.who], "wheel" if v.bar == at.get("wheel", 0) else ("hook" if v.bar == at.get("hook", 0) else "crabs"), v.plan, v.phase, 0])
	var busy := out.map(func(row: Array) -> int: return row[4])
	for id: int in world.neighbours.homes:
		var h: Dictionary = world.neighbours.homes[id]
		if not id in busy and not h.get("out", false):
			out.append(["neighbour %s" % h.who, "", h.plan, h.get("phase", ""), id])
	return out


func _look() -> void:
	var standing: Array = []
	var trip := b.stand.buyers.trip
	if not trip.is_empty() and trip.paid:
		shoppers["%s, %s" % [trip.row.who, "a neighbour" if trip.home > 0 else "on the way home"]] = true
	for row: Array in _crowd():
		var key: String = row[0]
		if not row[1].is_empty():
			people.get_or_add(row[1], {})[key] = true
		var pose := NeighbourPose.read(row[2])
		var where: Vector3 = pose.at
		var was: Array = seen.get_or_add(key, [row[3], where, Clock.now])
		if was[0] != row[3]:
			was[0] = row[3]
			was[2] = Clock.now
		if where.distance_to(was[1]) > 0.3:
			was[1] = where
			was[2] = Clock.now
		if not row[1].is_empty() and Clock.now - float(was[2]) > STUCK and not row[3] in ["riding", "eating", "sitting", "aboard"]:
			found.stuck["%s, %s" % [key, row[3]]] = "%.0f s at %.1v" % [Clock.now - float(was[2]), where]
		if pose.job in [NeighbourPose.BOAT, NeighbourPose.SIT, NeighbourPose.SLEEP, NeighbourPose.AFLOAT] or row[2].has("rest") or row[3] in ["rowing", "out", "riding", "boarding"] or where.y < 0.05:
			continue
		if row[2].has("wet") and NeighbourPose.elapsed(row[2]) > row[2].wet.x and NeighbourPose.elapsed(row[2]) < row[2].wet.y:
			continue
		if not pose.moving:
			standing.append([key, where, row[3]])
		var hit := _inside(where)
		if not hit.is_empty() and not row[3] in ["playing", "seating"]:
			var since: float = close.get_or_add(key + hit, Clock.now)
			if Clock.now - since > 1.0:
				found["in a thing"]["%s in %s, %s" % [key, hit, row[3]]] = "%.1v" % where
		for k: String in close.keys():
			if k.begins_with(key) and k != key + hit and not "|" in k:
				close.erase(k)
	var now := {}
	for i in standing.size():
		for j in i:
			if (standing[i][1] as Vector3).distance_to(standing[j][1]) < 0.5:
				now["%s, %s|%s, %s" % [standing[i][0], standing[i][2], standing[j][0], standing[j][2]]] = standing[i][1]
	for k: String in close.keys():
		if "|" in k and not now.has(k):
			close.erase(k)
	for k: String in now:
		var since: float = close.get_or_add(k, Clock.now)
		if Clock.now - since > 2.0:
			found["in each other"][k] = "%.0f s at %.1v" % [Clock.now - since, now[k]]


## The thing somebody stands in, a hand deep or more.
func _inside(where: Vector3) -> String:
	for p: Base.Piece in b.pieces.values():
		var info: Dictionary = Pieces.LIST[p.kind]
		if info.slot != "free" or info.get("flat", false) or info.get("wall_prop", false) or info.has("seat") or absf(p.pos.y - where.y) > 0.8 or p.kind == FairData.WHEEL:
			continue
		var half := Base.size_of(p.kind, p.data) * 0.5
		var here := (where - p.pos).rotated(Vector3.UP, -p.yaw)
		if p.kind in NeighbourWalk.ROUND and Vector2(here.x, here.z).length() > half.x:
			continue
		if absf(here.x) < half.x - 0.08 and absf(here.z) < half.z - 0.08:
			return p.kind
	return ""


# ------------------------------------------------------------------ with a friend

func _write(what: String, words := "x") -> void:
	var f := FileAccess.open(_sync.path_join(what + ".tmp"), FileAccess.WRITE)
	f.store_string(words)
	f.close()
	DirAccess.rename_absolute(_sync.path_join(what + ".tmp"), _sync.path_join(what))


func _read(what: String, seconds := 60.0) -> String:
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)
	return FileAccess.get_file_as_string(_sync.path_join(what))


## Where everybody is, by name: on both computers the same people walk the same ways.
func _who_is_where() -> Dictionary:
	var out := {}
	for row: Array in _crowd():
		if not row[2].is_empty():
			out[row[0]] = NeighbourPose.read(row[2]).at
	return out


func _host() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	check(Net.host({"port": coop_port(24650), "keep_packs": "server"}).is_empty(), "host opened")
	Controls.set_menu_open(false)
	await wait(0.4)
	_build()
	me().teleport(Vector3(0, 1.4, -30.0))
	await wait(1.0)
	_open(8.15)
	_write("ready", var_to_str(at))
	check(await until(func() -> bool: return multiplayer.get_peers().size() == 1, 60.0), "a friend comes")
	show_home()
	var from := Clock.now
	while Clock.now - from < 75.0:
		await _look_after()
	_write("busy")
	while not FileAccess.file_exists(_sync.path_join("seen")) and Clock.now - from < 140.0:
		_write("where", var_to_str([Clock.now, _who_is_where()]))
		await _look_after()
	check(FileAccess.file_exists(_sync.path_join("seen")), "the friend looked round")
	for what: String in found:
		for key: String in found[what]:
			print("NOTE  ", what, ": ", key, " ", found[what][key])
		check(found[what].is_empty(), "nobody is %s (%d)" % [what, found[what].size()])


func _guest() -> void:
	at = str_to_var(await _read("ready"))
	Net.join("127.0.0.1:%d" % coop_port(24650))
	check(await until(func() -> bool: return Net.active and is_instance_valid(me()) and b.pieces.has(at.wheel), 40.0), "in, and the places are there")
	me().teleport(Vector3(0.6, 1.4, -31.5))
	await _read("busy", 120.0)
	var best := 0
	var off := 99.0
	for i in 12:
		await wait(0.5)
		var row: Array = str_to_var(await _read("where"))
		var mine := _who_is_where()
		var both: Array = (row[1] as Dictionary).keys().filter(func(who: String) -> bool: return mine.has(who))
		var most := 0.0
		for who: String in both:
			most = maxf(most, (mine[who] as Vector3).distance_to(row[1][who]))
		if both.size() >= best and both.size() > 3:
			best = both.size()
			off = minf(off, most)
	check(best > 5, "the same people are about here (%d)" % best)
	check(off < 2.5, "and in the same places, half a second later (%.2f m)" % off)
	_write("seen")
	await wait(0.5)
