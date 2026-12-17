class_name SeaFinds
extends Node3D
## The host keeps the tide, gear and treasure. Clients keep their own packs.

const ARMS := 4.25
const MAX_LOOSE := 144
const MAX_GEAR := 160
const MAX_DIGS := 32
const MAX_MAIL := 8
const TICK := 0.5
const STROKES := 3
const EMPTY := -1
const AHEAD := 0.89

var world: World
var sites := FindSites.new()
var gear := FindGear.new()
var records: Dictionary = {}
var views: FindViews
var key := ""
var local_owner := ""
var _local_buoy := ""
var plans: Array = []
var opened: Dictionary = {}
var busy: Dictionary = {}
var anchors: Dictionary = {}
var four_done := false
var treasure_count := 0
var quarter_next := 0
var tide: Dictionary = {}
var beach_after := 0.0
var rain_seen := -1000.0
var rng := RandomNumberGenerator.new()
var time := 0.0
var _next := 1
var _tic := 0.0
var _loose := 0
var _gear := 0
var _by_owner: Dictionary = {}
var _at_spot: Dictionary = {}
var _ask_after: Dictionary = {}
var _dig_after: Dictionary = {}
var _settle_after: Dictionary = {}
var _offers: Dictionary = {}
var _ticket := 0
var _mail: Dictionary = {}
var _paid: Dictionary = {}
var _receipt := 0
var _latest_payment := 0
var _client_wait := 0.0
var _lift_candidates := PackedVector4Array()
var claws: Dictionary = {}              # peer -> the find their submarine's claw holds on to


func _ready() -> void:
	sites.world = world
	gear.sea = self
	views = FindViews.new()
	views.sea = self
	add_child(views)
	Net.left.connect(_left)


func reset() -> void:
	records.clear()
	gear.clear()
	views.reset()
	busy.clear()
	anchors.clear()
	opened.clear()
	plans.clear()
	tide.clear()
	_by_owner.clear()
	_at_spot.clear()
	_ask_after.clear()
	_dig_after.clear()
	_settle_after.clear()
	_offers.clear()
	_mail.clear()
	_paid.clear()
	sites.points.clear()
	key = ""
	local_owner = ""
	_local_buoy = ""
	four_done = false
	treasure_count = 0
	quarter_next = 0
	beach_after = 0.0
	rain_seen = -1000.0
	_next = 1
	_loose = 0
	_gear = 0
	_receipt = 0
	_client_wait = 0.0
	time = 0.0
	_tic = 0.0


func new_world() -> void:
	local_owner = Save.token.left(64).sha256_text()
	_local_buoy = local_owner.sha256_text().left(16)
	if key.is_empty():
		key = Crypto.new().generate_random_bytes(16).hex_encode()
	rng.randomize()
	sites.prepare()
	_reconcile_payment()
	if world.me != null:
		for envelope: Array in Array(_mail.get(_owner(1), [])).duplicate():
			_deliver.rpc_id(1, key, envelope[0], envelope[1])


func knows_plan(kind: String) -> bool:
	return kind not in FindData.PLANS or kind in plans or Rules.on("free_ideas") or Rules.on("free_building")


func save() -> Dictionary:
	return {"key": key, "next": _next, "records": records, "opened": opened, "big": four_done,
		"count": treasure_count, "quarter": quarter_next, "tide": tide, "beach": beach_after, "rain": rain_seen,
		"plans": plans, "mail": _mail, "paid": _paid, "receipt": _receipt}


func restore(data: Dictionary, ratio: float) -> void:
	if data.is_empty():
		return
	key = data.get("key", "")
	_next = data.get("next", 1)
	opened = data.get("opened", {})
	four_done = data.get("big", false)
	treasure_count = data.get("count", 0)
	quarter_next = data.get("quarter", 0)
	tide = data.get("tide", {})
	beach_after = float(data.get("beach", 0.0)) * ratio
	rain_seen = float(data.get("rain", -1000.0)) * ratio
	plans = data.get("plans", [])
	_paid = data.get("paid", {})
	_mail = data.get("mail", {})
	_receipt = data.get("receipt", 0)
	var found: Dictionary = data.get("records", {})
	for id: int in found:
		var r: Dictionary = found[id].duplicate(true)
		for field: String in ["born", "expires", "ready", "pull_at", "catch_after", "lift", "octopus_at"]:
			if r.has(field):
				r[field] *= ratio
		_remember(id, r)
		views.dress(id, _public(r))
	for owner: String in tide:
		tide[owner] *= ratio


func send_to(peer: int) -> void:
	var list := {}
	for id: int in records:
		list[id] = _public(records[id])
	_snapshot.rpc_id(peer, key, list, plans, opened, four_done)
	var owner := _owner(peer)
	for envelope: Array in Array(_mail.get(owner, [])).duplicate():
		_deliver.rpc_id(peer, key, envelope[0], envelope[1])
	for spot: int in busy:
		_dig_picture.rpc_id(peer, spot, sites.points[spot], int(busy[spot].hits), int(busy[spot].chart))


@rpc("authority", "reliable")
func _snapshot(world_key: String, list: Dictionary, learned: Array, used: Dictionary, big: bool) -> void:
	key = world_key
	local_owner = Save.token.left(64).sha256_text()
	_local_buoy = local_owner.sha256_text().left(16)
	plans = learned
	opened = used
	four_done = big
	sites.prepare()
	for id: int in list:
		_show(id, list[id])
	_reconcile_payment()


func _owner(peer: int) -> String:
	return Save.token.left(64).sha256_text() if peer == 1 and not Net.dedicated else str(Net.people.get(peer, {}).get("token", ""))


func _left(peer: int, _name: String) -> void:
	_ask_after.erase(peer)
	_dig_after.erase(peer)
	_settle_after.erase(peer)
	anchors.erase(peer)
	_offers.erase(peer)


func _physics_process(delta: float) -> void:
	if not Net.active:
		return
	time += delta
	_tic -= delta
	if _tic > 0.0:
		return
	_tic = TICK
	if world.me != null:
		_files_in_pack()
	if world.hosting:
		_tick()


func _tick() -> void:
	_lift_candidates.clear()
	if gear.has_nets():
		for beast: Sealife.Beast in world.sealife.beasts:
			if beast.installed() and not world.sealife.gone.has(beast.id):
				var at := world.sealife.pose(beast, Clock.now).origin
				var wing := clampf(beast.span() * 0.35, 0.7, 2.4)
				if at.y > FindGear.NET_LOW - wing and at.y < wing:
					_lift_candidates.append(Vector4(at.x, at.y, at.z, wing))
	for id: int in records.keys():
		var r: Dictionary = records[id]
		if r.has("expires") and Clock.now >= float(r.expires):
			remove(id)
		elif r.kind == "pot":
			_steep(id, r)
		elif r.kind == "net":
			_lift_over(id, r)
	for peer: int in anchors.keys():
		if time >= float(anchors[peer].until):
			_start_float(peer, Vector3.INF)
	for index: int in busy.keys():
		if time >= float(busy[index].until):
			busy.erase(index)
			_dig_picture.rpc(index, Vector3.INF, 0)
	for peer: int in _offers.keys():
		if time > float(_offers[peer].until):
			_offers.erase(peer)
	if Weather.intensity(Clock.now) > 0.25:
		rain_seen = Clock.now
	for p: Player in world.players.values():
		_spawn_for(p)
	if Clock.now > beach_after:
		_wash()


func _spawn_for(p: Player) -> void:
	if _loose >= MAX_LOOSE:
		return
	var owner := _owner(p.id)
	if owner.is_empty():
		return
	if not tide.has(owner):
		tide[owner] = Clock.now + Clock.DAY * rng.randf_range(0.065, 0.16)
	if Clock.now < float(tide[owner]):
		return
	var at := world.isles.player_pos(p)
	if not at.is_finite():
		return
	var shore := Clock.now - rain_seen < Clock.DAY * 0.22 and rng.randf() < 0.58
	var found := _strand(at) if shore else _drift_in(at)
	if not found.is_finite() and not shore:
		found = _strand(at)
		shore = true
	if not found.is_finite():
		tide[owner] = Clock.now + 12.0
		return
	tide[owner] = Clock.now + Clock.DAY * rng.randf_range(0.72, 1.28)
	spawn_bottle(found, shore, "", at)


func _drift_in(by: Vector3) -> Vector3:
	for i in 30:
		var d := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
		var at := by * Vector3(1, 0, 1) + d * rng.randf_range(4.0, 15.0 + i * 1.3)
		if Vector2(at.x, at.z).length() > SeaMap.EDGE - 8.0:
			continue
		if world.terrain.height(at.x, at.z) < -0.85 and world.terrain.height(at.x + 3.0, at.z - 2.0) < -0.6 and not sites.covered(at):
			return at
	return Vector3.INF


func _strand(by: Vector3) -> Vector3:
	for i in 24:
		var angle := rng.randf() * TAU
		var at := by + Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(3.0, 44.0)
		at.y = world.terrain.height(at.x, at.z)
		if at.y > 0.18 and at.y < 0.85 and world.terrain.slope(at.x, at.z) < 0.55 and _strand_clear(at):
			return at
	var nearest := Vector3.INF
	for i in 18:
		var at := sites.points[i]
		if at.distance_squared_to(by) < minf(87.0 ** 2, nearest.distance_squared_to(by)) and _strand_clear(at):
			nearest = at
	return nearest


func _strand_clear(at: Vector3) -> bool:
	if sites.covered(at):
		return false
	for r: Dictionary in records.values():
		if r.kind in ["wash", "beach_bottle"] and at.distance_squared_to(r.at) < 0.95 ** 2:
			return false
	return true


func spawn_bottle(at: Vector3, shore: bool, item := "", toward := Vector3.INF) -> int:
	if item.is_empty():
		item = _random_chart(at)
	var wind := Wind.weather(Clock.now, Clock.DAY)
	var direction := Vector3(wind.x, 0, wind.y)
	if toward.is_finite():
		direction = direction.lerp(((toward - at) * Vector3(1, 0, 1)).normalized(), 0.76).normalized()
	var drift := 0.0
	if not shore:
		for i in range(1, 8):
			var check := at + direction * float(i)
			if world.terrain.height(check.x, check.z) > -0.58:
				break
			drift = float(i)
	var kind := "beach_bottle" if shore else "bottle"
	return add({"kind": kind, "at": at, "item": item, "dir": direction * drift,
		"born": Clock.now, "expires": Clock.now + Clock.DAY * 2.6})


func _random_chart(at: Vector3) -> String:
	# Keep new arrivals working nearby, with occasional maps worth a voyage.
	if not four_done and rng.randf() < 0.31:
		var part := quarter_next % 4
		quarter_next += 1
		return FindData.FOUR + str(part)
	var first := rng.randi_range(0, FindSites.COUNT - 1)
	if rng.randf() < 0.57:
		for i in 9:
			var other := rng.randi_range(0, FindSites.COUNT - 1)
			if sites.points[other].distance_squared_to(at) < sites.points[first].distance_squared_to(at):
				first = other
	return FindData.chart(first)


func _wash() -> void:
	beach_after = Clock.now + Clock.DAY * 0.065
	if _loose >= MAX_LOOSE - 6 or Clock.now - rain_seen > Clock.DAY * 0.24 or Wind.weather(Clock.now, Clock.DAY).z < 0.5:
		return
	var kinds := ["mermaid_purse", "driftwood"]
	for tone: String in FindData.GLASS:
		kinds.append("sea_glass_" + tone)
	for p: Player in world.players.values():
		var at := _strand(world.isles.player_pos(p))
		if at.is_finite() and _loose < MAX_LOOSE - 1:
			add({"kind": "wash", "at": at, "item": kinds[rng.randi_range(0, kinds.size() - 1)],
				"born": Clock.now, "expires": Clock.now + Clock.DAY * 1.6})


func _steep(id: int, r: Dictionary) -> void:
	if not r.get("steeped", false) and Clock.now >= float(r.ready):
		r.catch = FindGear.pot_catch(r, rng.randf())
		r.steeped = true
		if r.catch == "bottle":
			r["chart"] = _random_chart(r.at)
		if r.catch == "octopus":
			r["octopus_at"] = Clock.now
		publish(id, r)


func _lift_over(id: int, r: Dictionary) -> void:
	if Clock.now < float(r.get("lift", -100.0)) + 8.0:
		return
	for candidate: Vector4 in _lift_candidates:
		var y := clampf(candidate.y, FindGear.NET_LOW, FindGear.NET_HIGH)
		var at := Vector3(candidate.x, candidate.y, candidate.z)
		var mesh := Geometry3D.get_closest_point_to_segment(at, r.at + Vector3.UP * y, r.end + Vector3.UP * y)
		if at.distance_squared_to(mesh) < candidate.w * candidate.w:
			r["lift"] = Clock.now
			publish(id, r)
			return


static func float_at(at: Vector3, high := 0.09) -> Vector3:
	return Vector3(at.x, Ocean.height(at.x, at.z) + high, at.z)


func position(r: Dictionary) -> Vector3:
	match r.kind:
		"bottle":
			return float_at(r.at + r.dir * (1.0 - exp(-maxf(0.0, Clock.now - float(r.born)) * 0.012)))
		"pot", "net":
			return float_at(r.at, 0.17)
		"chest", "wash", "beach_bottle":
			return r.at + Vector3.UP * (0.28 if r.kind == "chest" else 0.11)
	return r.at


func near(p: Player, at: Vector3, reach: float, aim: float = AHEAD) -> bool:
	if p == null or p.frozen or p.asleep or not at.is_finite():
		return false
	# The Walnut's claw has already been checked for reach, and holds it now.
	if claws.has(p.id) and at.distance_squared_to(claws[p.id]) < 1.0:
		return true
	var eye := FindGear.eye(world, p)
	var offset := at - eye
	if not eye.is_finite() or offset.length_squared() > reach * reach:
		return false
	if offset.length_squared() > 0.12 and (-p.look_basis().z).dot(offset.normalized()) < aim:
		return false
	return world.isles.open_view(eye, at)


func target(r: Dictionary, p: Player) -> Vector3:
	var at := position(r)
	if r.kind == "net":
		var b := float_at(r.end, 0.17)
		var eye := FindGear.eye(world, p)
		var end := eye - p.look_basis().z * FindGear.REACH
		var on: Vector3 = at
		var close := INF
		for depth: float in [0.0, 0.75, 1.55, 2.45]:
			var down := Vector3.DOWN * depth
			var hit := Geometry3D.get_closest_points_between_segments(at + down, b + down, eye, end)
			var gap := hit[0].distance_squared_to(hit[1])
			if gap < close:
				close = gap
				on = hit[0]
		return on
	return at


func locate(chart: int) -> int:
	if chart < 0 or chart > FindSites.BIG or sites.points.is_empty() or (chart == FindSites.BIG and four_done):
		return EMPTY
	var blocked := _at_spot.duplicate()
	for index: int in opened:
		if int(opened[index]) >= Clock.day():
			blocked[index] = true
	for id: int in records:
		var r: Dictionary = records[id]
		if r.kind == "chest" and r.chart == chart and not sites.covered(r.at):
			return r.spot
	for index: int in busy:
		if busy[index].chart == chart and sites.clear(index):
			return index
		blocked[index] = true
	return sites.next(chart, blocked)


func add(r: Dictionary) -> int:
	var id := _next
	_next += 1
	_remember(id, r)
	_change.rpc(id, _public(r))
	return id


func publish(id: int, r: Dictionary) -> void:
	r["revision"] = int(r.get("revision", 0)) + 1
	_change.rpc(id, _public(r))


func _remember(id: int, r: Dictionary) -> void:
	records[id] = r
	if r.kind in ["net", "pot"]:
		_gear += 1
		var mine: Dictionary = _by_owner.get_or_add(r.get("owner", ""), {})
		mine[r.kind] = int(mine.get(r.kind, 0)) + 1
		gear.index(id, r, true)
	elif r.kind == "chest":
		_at_spot[r.spot] = id
	else:
		_loose += 1


func remove(id: int) -> void:
	var r: Dictionary = records.get(id, {})
	if r.is_empty():
		return
	if r.kind in ["net", "pot"]:
		gear.index(id, r, false)
		_gear -= 1
		var mine: Dictionary = _by_owner[r.owner]
		mine[r.kind] -= 1
		if mine.get("pot", 0) == 0 and mine.get("net", 0) == 0:
			_by_owner.erase(r.owner)
	elif r.kind == "chest":
		_at_spot.erase(r.spot)
	else:
		_loose -= 1
	records.erase(id)
	_change.rpc(id, {})


func _public(r: Dictionary) -> Dictionary:
	var copy := r.duplicate(true)
	for k: String in ["owner", "item", "next_pull", "cost", "chart", "catch_after"]:
		copy.erase(k)
	if r.kind == "wash":
		copy["item"] = r.item
	if r.kind in ["pot", "net"]:
		copy["buoy"] = str(r.owner).sha256_text().left(16)
	if r.has("chart"):
		copy["chart"] = r.chart if r.kind == "chest" else -1
	return copy


func mine(r: Dictionary) -> bool:
	if r.has("owner"):
		return r.owner == local_owner
	return r.get("buoy", "") == _local_buoy


@rpc("authority", "reliable", "call_local")
func _change(id: int, r: Dictionary) -> void:
	if multiplayer.is_server():
		views.dress(id, r)
	else:
		_show(id, r)


func _show(id: int, r: Dictionary) -> void:
	if r.is_empty():
		var former: Dictionary = records.get(id, {})
		if former.get("kind", "") == "chest":
			_at_spot.erase(former.spot)
		records.erase(id)
	else:
		records[id] = r
		if r.kind == "chest":
			_at_spot[r.spot] = id
	views.dress(id, r)


func craft_kit(item: String, amount: int) -> String:
	if item not in FindData.KITS or amount < 1 or amount > 5:
		return "Check how many you can make"
	var why := Base._recipe_lock(item)
	if not why.is_empty():
		return why
	var player := world.me
	for bench: Base.Piece in world.base.pieces.values():
		if bench.kind != "workbench" or not _bench_near(player, bench):
			continue
		var cost := _kit_cost(item, amount)
		var pay := world.base.split_cost(cost, player.global_position)
		if pay.is_empty():
			return "Not enough materials"
		if rpc_id(1, &"_request", "craft", bench.id, Vector3.ZERO, item, "", float(amount), pay[0]) != OK:
			return "Could not reach the host"
		return ""
	return "Move close to a workbench"


static func _kit_cost(item: String, amount: int) -> Dictionary:
	var unit: Dictionary = FindData.RECIPES[FindData.KITS.find(item)].cost
	var cost := {}
	for id: String in unit:
		cost[id] = int(unit[id]) * amount
	return cost


func _bench_near(player: Player, bench: Base.Piece) -> bool:
	return FindGear.eye(world, player).distance_squared_to(bench.pos + Vector3.UP * 0.76) <= (ARMS + 0.65) ** 2


func use(action: String, id: int = 0, at := Vector3.ZERO, item := "", bait := "", weight := 0.0) -> void:
	if not key.is_empty() and Net.active:
		_request.rpc_id(1, action, id, at, item, bait, weight)


@rpc("any_peer", "reliable", "call_local")
func _request(action: String, id: int, at: Vector3, item: String, bait: String, weight: float, paid := {}) -> void:
	if not world.hosting or not Net.active or key.is_empty() or action.length() > 12 or item.length() > 40 or bait.length() > 20 or not at.is_finite() or not is_finite(weight) or paid.size() > 4:
		return
	var peer := Net.sender()
	var p: Player = world.players.get(peer)
	if p == null or p.asleep or p.frozen or time < float(_ask_after.get(peer, 0.0)):
		return
	_ask_after[peer] = time + 0.14
	match action:
		"dig":
			_dig(peer, p, item)
		"pull":
			_pull(peer, p, id)
		"tie":
			if p.held_item == "drift_net" and Ideas.has("drift_nets") and gear.valid_float(p, at):
				anchors[peer] = {"at": at, "until": time + 45.0}
				_start_float(peer, at)
			else:
				_note.rpc_id(peer, "Look at open water for the first buoy")
		"untie":
			_start_float(peer, Vector3.INF)
		"take", "haul", "pot", "net", "craft":
			_prepare(peer, p, action, id, at, item, bait, weight, paid)


func _dig(peer: int, p: Player, item: String) -> void:
	var chart := FindData.map_index(item)
	var cost := {}
	if FindData.quarter(item) >= 0:
		chart = FindSites.BIG
		for i in 4:
			cost[FindData.FOUR + str(i)] = 1
	elif chart >= 0:
		cost[item] = 1
	if chart < 0 or p.held != "bucket" or time < float(_dig_after.get(peer, 0.0)):
		return
	if p.local and (not Save.has_all(cost) or Save.tool_for("bucket").is_empty()):
		return
	var index := locate(chart)
	if index < 0 or _at_spot.has(index) or not near(p, sites.points[index] + Vector3.UP * 0.22, ARMS, 0.94):
		return
	if not busy.has(index) and busy.size() >= MAX_DIGS:
		return
	_dig_after[peer] = time + 0.52
	var d: Dictionary = busy.get_or_add(index, {"chart": chart, "hits": 0})
	if int(d.chart) != chart:
		return
	d.hits += 1
	d.until = time + 55.0
	_dig_picture.rpc(index, sites.points[index], int(d.hits), chart)
	if int(d.hits) >= STROKES:
		busy.erase(index)
		add({"kind": "chest", "at": sites.points[index], "spot": index, "chart": chart, "born": Clock.now,
			"expires": Clock.now + Clock.DAY * 1.4, "cost": cost})
	else:
		_note.rpc_id(peer, "Dig  %d / %d" % [d.hits, STROKES])


@rpc("authority", "reliable", "call_local")
func _dig_picture(index: int, at: Vector3, strokes: int, chart := -1) -> void:
	if not multiplayer.is_server():
		if at.is_finite() and strokes < STROKES:
			busy[index] = {"chart": chart, "hits": strokes}
		else:
			busy.erase(index)
	views.dig(index, at, strokes)


func _pull(peer: int, p: Player, id: int) -> void:
	var r: Dictionary = records.get(id, {})
	if r.get("kind", "") != "pot" or not near(p, position(r), FindGear.REACH) or r.owner != _owner(peer):
		return
	if float(r.pull) >= 1.0 or time < float(r.get("next_pull", 0.0)) or Clock.now < float(r.born) + 0.35:
		return
	if not r.get("steeped", false) and Clock.now < float(r.born) + maxf(2.0, -r.floor.y / 2.6):
		return
	r.next_pull = time + 0.47
	r.old_pull = r.pull
	r.pull_at = Clock.now
	var progress := float(r.pull)
	r.pull = minf(1.0, progress + lerpf(1.4, 0.62, smoothstep(0.46, 1.0, progress)) / FindGear.haul_work(r))
	publish(id, r)


func _start_float(peer: int, at: Vector3) -> void:
	if not at.is_finite():
		anchors.erase(peer)
	_anchor.rpc_id(peer, at)


@rpc("authority", "reliable", "call_local")
func _anchor(at: Vector3) -> void:
	if world.me != null and world.me.hands != null:
		world.me.hands.finds.set_anchor(at)


func _prepare(peer: int, p: Player, action: String, id: int, at: Vector3, item: String, bait: String, weight: float, paid: Dictionary) -> void:
	var owner := _owner(peer)
	if owner.is_empty():
		return
	var old: Dictionary = _offers.get(peer, {})
	if not old.is_empty() and time < float(old.until):
		return
	var job := _job(peer, p, action, id, at, item, bait, weight, paid)
	if not job.has("gift"):
		if job.has("why"):
			_note.rpc_id(peer, job.why)
		return
	if not job.gift.is_empty() and _mail.get(owner, []).size() >= MAX_MAIL:
		_note.rpc_id(peer, "There are still finds coming to your pack")
		return
	_ticket += 1
	job.merge({"action": action, "id": id, "at": at, "item": item, "bait": bait, "weight": weight, "paid": paid,
		"ticket": _ticket, "until": time + 4.0})
	_offers[peer] = job
	_quote.rpc_id(peer, key, _ticket, job.cost, job.get("fish_bait", []), job.gift)


func _job(peer: int, p: Player, action: String, id: int, at: Vector3, item: String, bait: String, weight: float, paid: Dictionary) -> Dictionary:
	if action == "craft":
		return _craft_job(p, id, item, weight, paid)
	var owner := _owner(peer)
	if action == "pot" or action == "net":
		return _place_job(p, owner, action, at, bait, weight)
	var r: Dictionary = records.get(id, {})
	if r.is_empty() or not near(p, target(r, p), FindGear.REACH if r.kind in ["pot", "net"] else ARMS):
		return {}
	if r.kind in ["pot", "net"] and r.owner != owner:
		return {"why": "This buoy belongs to someone else"}
	var job := {"cost": {}, "gift": {}, "revision": int(r.get("revision", 0))}
	match r.kind:
		"bottle", "beach_bottle", "wash":
			if action != "take":
				return {}
			job.gift = {"items": {r.item: 1}}
		"chest":
			if action != "take" or sites.covered(r.at) or (r.chart == FindSites.BIG and four_done):
				return {}
			job.cost = r.cost
			job.gift = _treasure(r)
		"pot":
			if action != "take" or float(r.pull) < 1.0:
				return {}
			var items := {"crab_pot": 1}
			if r.catch == "bottle":
				items[r.chart] = 1
			elif r.catch in ["crab", "shrimp", "mussel", "sea_boot"]:
				items[r.catch] = 1 if r.catch == "sea_boot" else (2 if r.bait == "fish" or r.floor.y < -10.0 else 1)
			job.gift = {"items": items}
		"net":
			if action == "take" and not r.fish.is_empty():
				job.gift = {"fish": [r.fish.front()]}
			elif action == "haul":
				job.gift = {"items": {"drift_net": 1}, "fish": r.fish.duplicate(true)}
			else:
				return {}
	return job


func _craft_job(player: Player, id: int, item: String, number: float, paid: Dictionary) -> Dictionary:
	if item not in FindData.KITS or number < 1.0 or number > 5.0 or number != float(int(number)):
		return {}
	var bench: Base.Piece = world.base.pieces.get(id)
	if bench == null or bench.kind != "workbench" or not _bench_near(player, bench):
		return {"why": "Move close to a workbench"}
	var why := Base._recipe_lock(item)
	if not why.is_empty():
		return {"why": why}
	var total := _kit_cost(item, int(number))
	var stock := {}
	for material: String in total:
		var count: Variant = paid.get(material, 0)
		if count is not int or count < 0 or count > total[material]:
			return {}
		if count < total[material]:
			stock[material] = total[material] - count
	if not Power.paid_for(total, paid, stock):
		return {}
	if not stock.is_empty():
		var nearby := world.base.stock_near(world.isles.player_pos(player))
		for material: String in stock:
			if int(nearby.get(material, 0)) < int(stock[material]):
				return {"why": "Someone else just used those materials"}
	return {"cost": paid, "stock": stock, "gift": {"items": {item: int(number)}}, "revision": 0}


func _place_job(p: Player, owner: String, action: String, at: Vector3, bait: String, weight: float) -> Dictionary:
	var what := "crab_pot" if action == "pot" else "drift_net"
	var idea := "crab_pots" if action == "pot" else "drift_nets"
	if p.held_item != what or not Ideas.has(idea):
		return {}
	if _gear >= MAX_GEAR or int(_by_owner.get(owner, {}).get(action, 0)) >= int(FindGear.LIMITS[action]):
		return {"why": "Bring in one of your %s first" % ("pots" if action == "pot" else "nets")}
	if not gear.valid_float(p, at):
		return {"why": "Look at open water close by"}
	for id: int in records:
		var r: Dictionary = records[id]
		if r.kind in ["pot", "net"] and (at.distance_squared_to(r.at) < 1.1 or at.distance_squared_to(r.get("end", r.at)) < 1.1):
			return {"why": "Leave space around the other buoy"}
	var job := {"cost": {what: 1}, "gift": {}, "revision": 0}
	if action == "pot":
		var ground := gear.seabed(at)
		if not ground.is_finite() or ground.y > -1.25:
			return {"why": "The pot needs a clear floor 1 to 55 m down"}
		job["floor"] = ground
		if bait in ["weed", "spoiled_fish"]:
			job.cost[bait] = 1
		else:
			var species := FishDB.ids().find(bait)
			if not FindData.is_small_fish(species, weight):
				return {"why": "The pot needs weed, spoiled fish or a small fish"}
			job["fish_bait"] = [bait, weight]
	else:
		var anchor: Dictionary = anchors.get(p.id, {})
		if anchor.is_empty() or not gear.valid_span(anchor.at, at):
			return {"why": "Leave 2.5 to 12 m of open water between the buoys"}
		job["first"] = anchor.at
	return job


func _treasure(r: Dictionary) -> Dictionary:
	if r.chart == FindSites.BIG:
		return {"items": {"crystal": 9, "scrap": 8, "charm_compass": 1}, "money": 220,
			"outfit": "sea_pilot", "plan": "shell_table", "page": 11}
	var n := treasure_count
	var reward := {"items": {}, "money": 16 + posmod(int(r.spot) * 7 + n * 3, 29)}
	match posmod(int(r.spot) + n * 5, 6):
		0: reward.items = {"seed_pumpkin": 2, "seed_flax": 2}
		1: reward.items = {"crystal": 2}
		2: reward.items = {"scrap": 3}
		3: reward.items = {"seed_potato": 3, "seed_tomato": 1}
		4: reward.items = {"crystal": 1, "seed_pea": 1}
		5: reward.items = {"scrap": 2, "charm_shell": 1}
	if n % 3 == 1:
		reward["page"] = (n / 3) % 12
	if n % 7 == 2:
		reward.items["charm_compass"] = 1
	if n % 8 == 3:
		reward["outfit"] = "sea_tailor"
	if n % 6 == 0:
		reward["plan"] = FindData.PLANS[(n / 6) % FindData.PLANS.size()]
	if n % 3 == 0:
		reward.items[PetCatalogue.HATS[(n / 3) % PetCatalogue.HATS.size()]] = 1
	if n % 4 == 2:
		reward.items[ShipLooks.FOUND[(n / 4) % ShipLooks.FOUND.size()]] = 1
	return reward


@rpc("authority", "reliable", "call_local")
func _quote(world_key: String, ticket: int, cost: Dictionary, fish_bait: Array, gift: Dictionary) -> void:
	if world_key != key or world.me == null:
		return
	if Save.finds_payment.has(key):
		_note("A find is still on its way")
		_decline.rpc_id(1, ticket)
		return
	var fish_at := -1
	if not fish_bait.is_empty():
		var species := FishDB.ids().find(fish_bait[0])
		fish_at = Save.bag.find_custom(func(f: Dictionary) -> bool:
			return int(f.species) == species and is_equal_approx(float(f.weight), float(fish_bait[1])))
	if not Save.has_all(cost) or (not fish_bait.is_empty() and fish_at < 0):
		_note("You need the chart or bait in your pack")
		_decline.rpc_id(1, ticket)
		return
	if not _fits(gift, cost):
		_note("Your tackle box is full" if gift.get("fish", []).size() > Save.fish_room() else "Your pack is full")
		_decline.rpc_id(1, ticket)
		return
	_latest_payment = maxi(_latest_payment + 1, int(Time.get_unix_time_from_system() * 1000000.0))
	var reserved: Dictionary = Save.bag.pop_at(fish_at) if fish_at >= 0 else {}
	if not cost.is_empty():
		Save.take(cost)
	Save.finds_payment[key] = {"serial": _latest_payment, "items": cost, "fish": reserved}
	_client_wait = time + 6.0
	Save.store(false)
	if rpc_id(1, &"_commit", ticket, _latest_payment) != OK:
		_settled(key, _latest_payment, false, "Could not reach the host")


@rpc("any_peer", "reliable", "call_local")
func _decline(ticket: int) -> void:
	if world.hosting:
		var peer := Net.sender()
		if int(_offers.get(peer, {}).get("ticket", -1)) == ticket:
			_offers.erase(peer)


@rpc("any_peer", "reliable", "call_local")
func _commit(ticket: int, serial: int) -> void:
	if not world.hosting or not Net.active or serial <= 0 or serial > 9000000000000000:
		return
	var peer := Net.sender()
	var owner := _owner(peer)
	if owner.is_empty() or time < float(_settle_after.get(peer, 0.0)):
		return
	_settle_after[peer] = time + 0.12
	var last: Dictionary = _paid.get(owner, {})
	if serial <= int(last.get("serial", 0)):
		_settled.rpc_id(peer, key, serial, serial == int(last.serial) and last.ok, "")
		return
	var job: Dictionary = _offers.get(peer, {})
	var p: Player = world.players.get(peer)
	if int(job.get("ticket", -1)) != ticket or p == null:
		_settled.rpc_id(peer, key, serial, false, "That request fell through. Try again")
		return
	_offers.erase(peer)
	var current := _job(peer, p, job.action, job.id, job.at, job.item, job.bait, job.weight, job.paid)
	var accepted: bool = (
		time <= float(job.until) and not p.asleep and not p.frozen
		and current.has("gift") and current.revision == job.revision
		and current.cost == job.cost and current.gift == job.gift
		and current.get("first") == job.get("first")
		and current.get("floor") == job.get("floor")
		and current.get("stock") == job.get("stock")
	)
	if accepted and not job.get("stock", {}).is_empty():
		accepted = world.base._pull(job.stock, world.isles.player_pos(p))
	_paid[owner] = {"serial": serial, "ok": accepted}
	if accepted:
		_finish(peer, owner, p, job)
	_settled.rpc_id(peer, key, serial, accepted, "" if accepted else "The tide changed. Try again")


func _finish(peer: int, owner: String, p: Player, job: Dictionary) -> void:
	if job.action == "craft":
		_send_gift(peer, owner, job.gift)
		return
	var color := int(Net.roster.get(peer, {}).get("color", 0))
	if job.action == "pot":
		var bait: String = job.bait if job.bait in ["weed", "spoiled_fish"] else "fish"
		var pot := gear.pot(job.at, job.floor, bait, color)
		pot["owner"] = owner
		pot["who"] = Net.name_of(peer)
		add(pot)
		_note.rpc_id(peer, "Pot on its way down")
		return
	if job.action == "net":
		add({"kind": "net", "at": job.first, "end": job.at, "color": color, "owner": owner,
			"born": Clock.now, "fish": [], "who": Net.name_of(peer)})
		_start_float(peer, Vector3.INF)
		_note.rpc_id(peer, "The net is out")
		return
	var id: int = job.id
	var r: Dictionary = records[id]
	if r.kind == "net" and job.action == "take":
		r.fish.pop_front()
		publish(id, r)
	else:
		if r.kind == "chest":
			opened[r.spot] = Clock.day()
			four_done = four_done or r.chart == FindSites.BIG
			treasure_count += 1
			if job.gift.get("plan", "") in FindData.PLANS and not plans.has(job.gift.plan):
				plans.append(job.gift.plan)
			_mark_opened.rpc(int(r.spot), Clock.day(), four_done, plans)
			views.open_chest(r.at)
			_open_picture.rpc(r.at)
		if r.kind == "pot" and r.catch == "octopus":
			_swim_away.rpc(FindGear.pot_position(r, Clock.now), p.yaw, Clock.now)
		remove(id)
	_send_gift(peer, owner, job.gift)


@rpc("authority", "reliable", "call_local")
func _mark_opened(spot: int, day: int, big: bool, learned: Array) -> void:
	opened[spot] = day
	four_done = big
	plans = learned
	world.ideas_changed.emit()


@rpc("authority", "reliable")
func _open_picture(at: Vector3) -> void:
	views.open_chest(at)


@rpc("authority", "reliable", "call_local")
func _swim_away(at: Vector3, yaw: float, now: float) -> void:
	views.swim_away(at, yaw, now)


@rpc("authority", "reliable", "call_local")
func _note(words: String) -> void:
	world.base.said.emit(words)


func _reconcile_payment() -> void:
	var pending: Dictionary = Save.finds_payment.get(key, {})
	if not pending.is_empty():
		_status.rpc_id(1, int(pending.serial))


@rpc("any_peer", "reliable", "call_local")
func _status(serial: int) -> void:
	if not world.hosting or not Net.active or serial <= 0:
		return
	var peer := Net.sender()
	if not world.players.has(peer) or time < float(_settle_after.get(peer, 0.0)):
		return
	_settle_after[peer] = time + 0.12
	var last: Dictionary = _paid.get(_owner(peer), {})
	_settled.rpc_id(peer, key, serial, int(last.get("serial", 0)) == serial and last.get("ok", false), "")


@rpc("authority", "reliable", "call_local")
func _settled(world_key: String, serial: int, ok: bool, why: String) -> void:
	var pending: Dictionary = Save.finds_payment.get(world_key, {})
	if int(pending.get("serial", 0)) != serial:
		return
	Save.finds_payment.erase(world_key)
	if not ok:
		Save.give(pending.items)
		if not pending.fish.is_empty():
			Save.bag.append(pending.fish)
	Save.store(false)
	if not why.is_empty():
		_note(why)


func _send_gift(peer: int, owner: String, gift: Dictionary, persist := false) -> void:
	_receipt += 1
	var out: Array = _mail.get_or_add(owner, [])
	out.append([_receipt, gift])
	if persist:
		world.save_world()
	_deliver.rpc_id(peer, key, _receipt, gift)


@rpc("authority", "reliable", "call_local")
func _deliver(world_key: String, receipt: int, gift: Dictionary) -> void:
	if world_key != key:
		return
	if receipt > int(Save.finds_delivered.get(key, 0)):
		Save.finds_delivered[key] = receipt
		if _fits(gift):
			_file_gift(gift)
		else:
			Save.finds_parcels.append(gift)
			_note("Make space in your pack for this find")
		Save.store()
	_ack.rpc_id(1, receipt)


@rpc("any_peer", "reliable", "call_local")
func _ack(receipt: int) -> void:
	if not world.hosting or not Net.active:
		return
	var owner := _owner(Net.sender())
	var parcels: Array = _mail.get(owner, [])
	for i in parcels.size():
		if int(parcels[i][0]) == receipt:
			parcels.remove_at(i)
			break
	if parcels.is_empty():
		_mail.erase(owner)


static func _fits(gift: Dictionary, cost := {}) -> bool:
	if gift.get("fish", []).size() > Save.fish_room():
		return false
	var after: Dictionary = Save.pack.duplicate()
	for item: String in cost:
		after[item] = maxi(0, int(after.get(item, 0)) - int(cost[item]))
	for item: String in gift.get("items", {}):
		after[item] = int(after.get(item, 0)) + int(gift.items[item])
	return Save.slots_used(after) <= Save.slots()


func _files_in_pack() -> void:
	if time > _client_wait and Save.finds_payment.has(key):
		_client_wait = time + 6.0
		_reconcile_payment()
	if Save.finds_parcels.is_empty():
		return
	for i in Save.finds_parcels.size():
		var gift: Dictionary = Save.finds_parcels[i]
		if not _fits(gift):
			continue
		Save.finds_parcels.remove_at(i)
		_file_gift(gift)
		Save.store()
		break


func _file_gift(gift: Dictionary) -> void:
	var items: Dictionary = gift.get("items", {})
	if not items.is_empty():
		Save.give(items)
	var fish: Array = gift.get("fish", [])
	var species := FishDB.ids()
	for f: Dictionary in fish:
		var i := species.find(f.id)
		if i >= 0:
			Save._bag_fish(i, f.weight)
		elif gift.get("pet", false):
			Save.missing_fish.append({"species": f.id, "weight": f.weight, "value": f.get("value", 0)})
	Save.money += int(gift.get("money", 0))
	var page := int(gift.get("page", -1))
	if page >= 0:
		Save.finds_pages[str(page)] = true
	var outfit: String = gift.get("outfit", "")
	if outfit in FindData.TROPHIES:
		Save.tally[outfit] = 1
	var words := PackedStringArray()
	if not items.is_empty():
		words.append(Items.list_text(items))
	if not fish.is_empty():
		words.append("%d fish" % fish.size())
	if gift.has("money"):
		words.append("$%d" % gift.money)
	if page >= 0:
		words.append("A page for your Letters")
	if gift.get("plan", "") in FindData.PLANS:
		words.append(Pieces.LIST[gift.plan].name + " plan")
	if not outfit.is_empty():
		words.append("Something to wear")
	_note("  ·  ".join(words))
	Sfx.play("pickup", -8.0)
