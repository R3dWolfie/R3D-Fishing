class_name SubTools
extends Node
## The Walnut's arm, drill and fish bowl. The pilot aims with the mouse and uses
## them with left mouse; the host checks reach, pace and what may be taken.

const KINDS := ["arm", "drill", "bowl"]
const FIELDS := ["bowl_fish"]           # small fish a player carries home from the bowl
const AXIS := Vector3(0, -0.3874, -0.9219)  # forward and a little down
const CONE := 0.66                      # how far the mouse may turn a tool from AXIS
const AIM_SLACK := 0.55                 # a thing counts as in front within this angle
const ARM_REACH := 3.2
const DRILL_REACH := 2.4
const BOWL_REACH := 2.2
const GRAB_TIME := 2.2                  # out, close the claw, back
const SCOOP_TIME := 0.9
const DRILL_EVERY := 0.27               # a stone pickaxe lands a blow every 0.55 s
const BOWL_ROOM := 3
const HOME_REACH := 14.0                # aquariums this close to the dock fill from the bowl
const ARM_TAKES := ["pebble", "copper", "scrap", "crystal", DeepData.STONE]
const DRILL_MINES := ["boulder", "pebble", "copper", "scrap", "crystal", DeepData.STONE]
const FINDS := ["chest", "bottle", "beach_bottle", "wash", "pot"]
const NAMES := {"arm": "Claw", "drill": "Drill", "bowl": "Fish bowl"}

var yard: Shipyard
var chosen := {}                        # ship id -> the tool our left mouse uses
var _time := 0.0
var _cooldown := 0.0
var _aim_left := 0.0
var _sent_aim := Vector3.ZERO
var _next_at := {}                      # host: peer -> when they may use a tool again
var _claw_until := {}                   # host: peer -> when their claw lets go of a find
var _scoops := {}                       # host: ship id -> {fish, peer, until}
var _homes_left := 0.0
var _releasing := false


func _init(on: Shipyard) -> void:
	yard = on
	name = "SubTools"


static func fitted(ship: Ship, tool: String) -> bool:
	return ship != null and ship.rig != null and tool in KINDS and bool(ship.get(tool))


## The drill needs both hands on the helm; arm and bowl work from either front seat.
static func seat_can(tool: String, seat: int) -> bool:
	return seat == 0 or (seat == 1 and tool != "drill")


static func reach_of(tool: String) -> float:
	match tool:
		"drill":
			return DRILL_REACH
		"bowl":
			return BOWL_REACH
	return ARM_REACH


static func can_fit(ship: Ship, action: String) -> bool:
	return action in KINDS and ship.kind == Ship.WALNUT


## Keeps a direction in ship space inside the cone in front.
static func clamp_aim(look: Vector3) -> Vector3:
	if not look.is_finite() or look.length_squared() < 0.0001:
		return AXIS
	look = look.normalized()
	var angle := AXIS.angle_to(look)
	if angle <= CONE:
		return look
	return AXIS.slerp(look, CONE / angle).normalized()


# ------------------------------------------------------------------ saving

static func card(ship: Ship) -> Dictionary:
	var out := {"arm": ship.arm, "drill": ship.drill, "bowl": ship.bowl}
	if ship.rig != null:
		out["tools"] = {"held": ship.rig.held.duplicate(), "fish": ship.rig.fish.duplicate(true)}
	return out


static func apply(ship: Ship, data: Dictionary) -> void:
	for tool: String in KINDS:
		ship.set(tool, data.get(tool, false) == true and ship.kind == Ship.WALNUT)
	if ship.rig == null:
		return
	var tools: Variant = data.get("tools", {})
	tools = tools if tools is Dictionary else {}
	var held: Variant = tools.get("held", {})
	ship.rig.held = held if held is Dictionary and held.get("what") is String and str(held.what).length() < 24 and ship.arm else {}
	ship.rig.fish = []
	var list: Variant = tools.get("fish", [])
	if list is Array:
		for f: Variant in list.slice(0, BOWL_ROOM):
			if good_fish(f):
				ship.rig.fish.append({"species": int(f.species), "weight": float(f.weight)})
	ship.rig.refresh()


static func good_fish(f: Variant) -> bool:
	return f is Dictionary and (f.get("species") is int) and (f.get("weight") is float or f.get("weight") is int) and FindData.is_small_fish(f.species, float(f.weight))


# ------------------------------------------------------------------ the pilot's hands

func _physics_process(delta: float) -> void:
	_time += delta
	_cooldown -= delta
	_aim_left -= delta
	if not Net.active or not multiplayer.is_server():
		return
	for peer: int in _claw_until.keys():
		if _time > float(_claw_until[peer]):
			_claw_until.erase(peer)
			yard.world.finds.claws.erase(peer)
	for id: int in _scoops.keys():
		if _time >= float(_scoops[id].until):
			_end_scoop(id, _scoops[id])
			_scoops.erase(id)
	for ship: Ship in yard.ships.values():
		if ship.rig == null or ship.rig.held.is_empty():
			continue
		var held := ship.rig.held
		var node := int(held.get("node", -1))
		# A find is opened by now; a stone that grew back on the floor isn't in the claw too.
		var done: bool = _time > float(held.get("until", 0.0)) if held.get("kind", "") == "find" else node < 0 or node >= yard.world.harvest.spots.size() or yard.world.harvest.is_there(node)
		if done:
			ship.rig.held = {}
			ship.rig.refresh()
			yard._publish(ship)
	_homes_left -= delta
	if _homes_left <= 0.0:
		_homes_left = 2.0
		for ship: Ship in yard.ships.values():
			if ship.rig != null and not ship.rig.fish.is_empty() and ship.berth == Ship.Berth.HELD:
				_fill_aquariums(ship)


## The tool our left mouse uses on this ship from this seat, or "".
func current(ship: Ship, seat: int) -> String:
	var pick: String = chosen.get(ship.id, "")
	if fitted(ship, pick) and seat_can(pick, seat):
		return pick
	for tool: String in KINDS:
		if fitted(ship, tool) and seat_can(tool, seat):
			return tool
	return ""


func usable(ship: Ship, seat: int) -> Array[String]:
	var out: Array[String] = []
	for tool: String in KINDS:
		if fitted(ship, tool) and seat_can(tool, seat):
			out.append(tool)
	return out


## Called by Hands while we sit in a Walnut: aim, keys, and left mouse.
func hands(h: Hands, ship: Ship) -> void:
	var p := h.player
	var seat := ship.rider(p.id)
	var rig := ship.rig
	if rig == null:
		return
	var tool := current(ship, seat) if seat >= 0 and seat < 2 and not p.deck.up else ""
	if tool.is_empty() or ship.berth == Ship.Berth.BUILDING:
		rig.hide_bead()
		return
	# The tool points at whatever the pilot looks at, as far as its cone allows.
	var space := ship.get_world_3d().direct_space_state
	var eye := p.eye()
	var look := p.look_basis() * Vector3.FORWARD
	var seen := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye + look * 0.9, eye + look * 6.0, World.SOLID))
	var spot: Vector3 = seen.position if not seen.is_empty() else eye + look * 4.0
	var aim := clamp_aim(ship.global_basis.inverse() * (spot - ship.global_transform * SubToolRig.root_of(tool)))
	rig.aim = aim
	rig.aim_tool = tool
	rig.aim_left = 0.5
	if _aim_left <= 0.0 and (aim.distance_squared_to(_sent_aim) > 0.0004 or _aim_left < -0.8):
		_aim_left = 0.12
		_sent_aim = aim
		_aim.rpc_id(1, ship.id, tool, aim)
	var from := ship.global_transform * SubToolRig.root_of(tool)
	var dir := ship.global_basis * aim
	var reach := reach_of(tool)
	var ray := PhysicsRayQueryParameters3D.create(from, from + dir * reach, World.SOLID)
	var hit := space.intersect_ray(ray)
	rig.show_bead(hit.position if not hit.is_empty() else from + dir * reach)
	var at_sea := ship.berth == Ship.Berth.FREE
	var words := ""
	var target := find_target(yard.world, tool, from, dir, false)
	match tool:
		"arm":
			if rig.held.get("kind", "") == "node":
				words = "LMB  Drop in the basket    X  Let go"
			else:
				words = "LMB  Grab"
				if not target.is_empty():
					h.prompt = "LMB  Grab the %s" % target.name
		"drill":
			words = "LMB  Hold to drill"
			if not target.is_empty():
				h.prompt = "LMB  Drill the %s" % target.name
			else:
				var chart := _chart_here(from, dir)
				if not chart.is_empty():
					h.prompt = "LMB  Dig at the cross"
		"bowl":
			words = "LMB  Scoop  %d/%d" % [rig.fish.size(), BOWL_ROOM]
			if not target.is_empty():
				h.prompt = "LMB  Scoop the %s" % target.name
	if usable(ship, seat).size() > 1:
		h.keys = h.keys.replace("RMB  Basket", "RMB  Basket, tools")
	h.keys += "    " + words
	if not at_sea:
		return
	if tool == "arm" and Controls.tapped("take_down") and not rig.held.is_empty() and _cooldown <= 0.0:
		_cooldown = 0.3
		_use.rpc_id(1, ship.id, "let_go", aim, "")
		return
	var go := Controls.held("reel") if tool == "drill" else Controls.tapped("reel")
	if go and _cooldown <= 0.0:
		_cooldown = DRILL_EVERY if tool == "drill" else 0.4
		_use.rpc_id(1, ship.id, tool, aim, _chart_here(from, dir) if tool == "drill" and target.is_empty() else "")


## A chart in our pack whose cross lies in front of the drill.
func _chart_here(from: Vector3, dir: Vector3) -> String:
	var sea := yard.world.finds
	if sea.sites.points.is_empty():
		return ""
	for item: String in Save.pack:
		if not FindData.is_chart(item):
			continue
		var chart := FindSites.BIG if FindData.quarter(item) >= 0 else FindData.map_index(item)
		var index := sea.locate(chart)
		if index >= 0 and in_front(from, dir, sea.sites.points[index] + Vector3.UP * 0.22, DRILL_REACH):
			return item
	return ""


static func in_front(from: Vector3, dir: Vector3, at: Vector3, reach: float) -> bool:
	var to := at - from
	return to.length_squared() <= reach * reach and (to.length() < 0.3 or dir.angle_to(to) < AIM_SLACK)


## The best thing in front of a tool: {kind, name, node | id | fish, at}.
static func find_target(world: World, tool: String, from: Vector3, dir: Vector3, host: bool, slack := 0.0) -> Dictionary:
	var reach := reach_of(tool) + slack
	var best := {}
	var best_score := INF
	if tool in ["arm", "drill"]:
		var h := world.harvest
		var c := Vector2i(floori(from.x / 8.0), floori(from.z / 8.0))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for i: int in h._near.get(c + Vector2i(dx, dz), []):
					var kind := h.kinds[i]
					if not h.is_there(i) or not kind in (ARM_TAKES if tool == "arm" else DRILL_MINES):
						continue
					var at := h.middle(i)
					if not in_front(from, dir, at, reach + (0.6 if kind == "boulder" else 0.0)):
						continue
					var score := dir.angle_to(at - from) + from.distance_to(at) * 0.12
					if score < best_score:
						best_score = score
						best = {"kind": "node", "node": i, "what": kind, "name": Harvest.KINDS[kind].name.to_lower(), "at": at}
	if tool == "arm":
		var sea := world.finds
		for id: int in sea.records:
			var r: Dictionary = sea.records[id]
			if not r.get("kind", "") in FINDS:
				continue
			var at := sea.position(r)
			if r.kind == "pot" and r.has("floor"):
				at = Geometry3D.get_closest_point_to_segment(from + dir * minf(reach, 1.5), at, r.floor + Vector3.UP * 0.3)
			if not in_front(from, dir, at, reach):
				continue
			var score := dir.angle_to(at - from) + from.distance_to(at) * 0.12
			if score < best_score:
				best_score = score
				best = {"kind": "find", "id": id, "what": r.kind, "name": "crab pot" if r.kind == "pot" else ("chest" if r.kind == "chest" else "bottle" if "bottle" in r.kind else "find"), "at": at}
	if tool == "bowl":
		if host:
			for f: Shoal.Fish in world.shoal.fish.values():
				if f.mode != Shoal.Mode.SWIM or not FindData.is_small_fish(f.species, f.weight) or not in_front(from, dir, f.pos, reach):
					continue
				var score := dir.angle_to(f.pos - from) + from.distance_to(f.pos) * 0.12
				if score < best_score:
					best_score = score
					best = {"kind": "fish", "fish": f.id, "name": FishDB.LIST[f.species].name, "at": f.pos}
		else:
			for id: int in world.shoal.views:
				var v: FishView = world.shoal.views[id]
				if not FindData.is_small_fish(v.species, v.weight) or not in_front(from, dir, v.global_position, reach):
					continue
				var score := dir.angle_to(v.global_position - from) + from.distance_to(v.global_position) * 0.12
				if score < best_score:
					best_score = score
					best = {"kind": "fish", "fish": id, "name": FishDB.LIST[v.species].name, "at": v.global_position}
	return best


# ------------------------------------------------------------------ network

@rpc("any_peer", "unreliable_ordered", "call_local")
func _aim(id: int, tool: String, aim: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var ship := yard.aboard(peer)
	if ship == null or ship.id != id or not fitted(ship, tool) or not seat_can(tool, ship.rider(peer)) or not aim.is_finite():
		return
	if _time < float(_next_at.get(-peer, 0.0)):
		return
	_next_at[-peer] = _time + 0.08
	aim = clamp_aim(aim)
	for other: int in yard._guests():
		var them: Player = yard.world.players.get(other)
		if other != peer and them != null and them.net_position.distance_squared_to(ship.global_position) < SubToolRig.FAR * SubToolRig.FAR:
			_aimed.rpc_id(other, id, tool, aim)
	if peer != 1:
		_aimed(id, tool, aim)


@rpc("authority", "unreliable_ordered")
func _aimed(id: int, tool: String, aim: Vector3) -> void:
	var ship: Ship = yard.ships.get(id)
	if ship == null or ship.rig == null or ship.crew.has(Net.my_id()) and ship.rider(Net.my_id()) < 2:
		return
	ship.rig.aim = clamp_aim(aim)
	ship.rig.aim_tool = tool
	ship.rig.aim_left = 0.6


func _show_work(ship: Ship, tool: String, at: Vector3) -> void:
	_worked(ship.id, tool, at)
	for peer: int in yard._guests():
		var them: Player = yard.world.players.get(peer)
		if them != null and them.net_position.distance_squared_to(ship.global_position) < SubToolRig.FAR * SubToolRig.FAR:
			_worked.rpc_id(peer, ship.id, tool, at)


@rpc("authority", "reliable")
func _worked(id: int, tool: String, at: Vector3) -> void:
	var ship: Ship = yard.ships.get(id)
	if ship != null and ship.rig != null and at.is_finite():
		ship.rig.worked(tool, at)


@rpc("any_peer", "reliable", "call_local")
func _use(id: int, tool: String, aim: Vector3, item: String) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Player = yard.world.players.get(peer)
	var ship := yard.aboard(peer)
	if p == null or ship == null or ship.id != id or item.length() > 40 or not aim.is_finite() or p.frozen or p.asleep:
		return
	var seat := ship.rider(peer)
	var which := "arm" if tool == "let_go" else tool
	if not fitted(ship, which) or not seat_can(which, seat) or ship.berth != Ship.Berth.FREE:
		return
	# The drill turns over steadily; anything else waits for the last move to finish.
	if _time < float(_next_at.get(peer, 0.0)):
		return
	_next_at[peer] = _time + (DRILL_EVERY * 0.9 if tool == "drill" else 0.35)
	aim = clamp_aim(aim)
	var from := ship.global_transform * SubToolRig.root_of(which)
	var dir := ship.global_basis * aim
	match tool:
		"arm":
			_arm(peer, p, ship, from, dir)
		"let_go":
			_let_go(ship)
		"drill":
			_drill(peer, p, ship, from, dir, item)
		"bowl":
			_scoop(peer, ship, from, dir)


func _note(peer: int, words: String) -> void:
	yard._result(peer, 0, words)


func _room(ship: Ship) -> int:
	return ship.slots() - ship.cargo_reserved


func _arm(peer: int, p: Player, ship: Ship, from: Vector3, dir: Vector3) -> void:
	var rig := ship.rig
	if rig.held.get("kind", "") == "node":
		# Back over the bow and into the basket: that counts as mining it.
		var what := str(rig.held.what)
		var gives := Harvest.loot(what) if Harvest.KINDS.has(what) else {}
		var after := Base.store_put(ship.items, gives, _room(ship))
		if gives.is_empty() or after.is_empty():
			_note(peer, "The basket is full")
			return
		ship.items = after
		rig.held = {}
		rig.refresh()
		yard._publish(ship)
		_show_work(ship, "arm", ship.global_transform * Vector3(0, 0.4, 0.7))
		Sfx.play_at("plop", ship.global_position, -10.0, 0.9, 16.0)
		Net.ask_mods("on_harvest", [peer, what])
		var first: String = gives.keys()[0]
		_note(peer, "%d %s in the basket" % [gives[first], Items.name_of(first).to_lower()])
		return
	if not rig.held.is_empty():
		_note(peer, "The claw is busy")
		return
	var target := find_target(yard.world, "arm", from, dir, true, 0.5)
	if target.is_empty():
		_note(peer, "Nothing the claw can reach")
		return
	if not yard._visible_from(from, target.at + (from - target.at).normalized() * 0.35, World.SOLID):
		_note(peer, "Something is in the way")
		return
	if target.kind == "node":
		var h := yard.world.harvest
		var i: int = target.node
		h.away[i] = Harvest.KINDS[target.what].again * randf_range(0.85, 1.15)
		h._hp.erase(i)
		h._show(i, false)
		h._set_gone.rpc(PackedInt32Array([i]))
		rig.held = {"kind": "node", "what": target.what, "node": i}
	else:
		if not _grab_find(peer, p, target):
			return
		rig.held = {"kind": "find", "what": target.what, "id": target.id, "until": _time + GRAB_TIME + 0.4}
	rig.refresh()
	yard._publish(ship)
	_show_work(ship, "arm", target.at)


## Finds open just as they do by hand, with the claw standing in for our paws.
func _grab_find(peer: int, p: Player, target: Dictionary) -> bool:
	var sea := yard.world.finds
	var id: int = target.id
	var r: Dictionary = sea.records.get(id, {})
	if r.is_empty():
		return false
	if r.kind == "pot":
		if r.owner != sea._owner(peer):
			_note(peer, "This buoy belongs to someone else")
			return false
		if not r.get("steeped", false) and Clock.now < float(r.born) + maxf(2.0, -r.floor.y / 2.6):
			_note(peer, "Let the pot soak a little longer")
			return false
		if float(r.pull) < 1.0:
			r.old_pull = r.pull
			r.pull_at = Clock.now
			r.pull = 1.0
			sea.publish(id, r)
	sea.claws[peer] = sea.target(r, p)
	_claw_until[peer] = _time + 6.0
	sea._prepare(peer, p, "take", id, Vector3.ZERO, "", "", 0.0, {})
	return true


## X: a rock or ore goes back where it was.
func _let_go(ship: Ship) -> void:
	var rig := ship.rig
	if rig.held.get("kind", "") == "node":
		var i := int(rig.held.get("node", -1))
		var h := yard.world.harvest
		if i >= 0 and i < h.spots.size() and h.away.has(i):
			h.away.erase(i)
			h._set_there.rpc(i, true)
	rig.held = {}
	rig.refresh()
	yard._publish(ship)


func _drill(peer: int, p: Player, ship: Ship, from: Vector3, dir: Vector3, item: String) -> void:
	var target := find_target(yard.world, "drill", from, dir, true, 0.5)
	if target.is_empty():
		if not item.is_empty() and _drill_dig(peer, p, item, from, dir):
			_show_work(ship, "drill", from + dir * DRILL_REACH * 0.8)
		return
	var h := yard.world.harvest
	var i: int = target.node
	var kind: Dictionary = Harvest.KINDS[h.kinds[i]]
	if Base.store_put(ship.items, kind.gives, _room(ship)).is_empty():
		_note(peer, "The basket is full")
		return
	if not yard._visible_from(from, target.at + (from - target.at).normalized() * 0.5, World.SOLID):
		_note(peer, "Something is in the way")
		return
	_show_work(ship, "drill", target.at)
	h._hp[i] = h._hp.get(i, kind.hp) - 1
	if h._hp[i] > 0:
		h._struck.rpc(i)
		return
	h._hp.erase(i)
	h.away[i] = kind.again * randf_range(0.85, 1.15)
	h._set_there.rpc(i, false)
	var got := Harvest.loot(h.kinds[i])
	var after := Base.store_put(ship.items, got, _room(ship))
	ship.items = after if not after.is_empty() else Base.store_put(ship.items, kind.gives, _room(ship))
	yard._publish(ship)
	Net.ask_mods("on_harvest", [peer, h.kinds[i]])


## Like three strokes of the bucket at a chart's cross, but from the drill.
func _drill_dig(peer: int, p: Player, item: String, from: Vector3, dir: Vector3) -> bool:
	var sea := yard.world.finds
	var chart := FindData.map_index(item)
	var cost := {}
	if FindData.quarter(item) >= 0:
		chart = FindSites.BIG
		for i in 4:
			cost[FindData.FOUR + str(i)] = 1
	elif chart >= 0:
		cost[item] = 1
	if chart < 0 or sea.key.is_empty() or p.local and not Save.has_all(cost):
		return false
	var index := sea.locate(chart)
	if index < 0 or sea._at_spot.has(index):
		return false
	var spot := sea.sites.points[index]
	if not in_front(from, dir, spot + Vector3.UP * 0.22, DRILL_REACH + 0.5):
		return false
	if not sea.busy.has(index) and sea.busy.size() >= SeaFinds.MAX_DIGS:
		return false
	var d: Dictionary = sea.busy.get_or_add(index, {"chart": chart, "hits": 0})
	if int(d.chart) != chart:
		return false
	d.hits += 1
	d.until = sea.time + 55.0
	sea._dig_picture.rpc(index, spot, int(d.hits), chart)
	if int(d.hits) >= SeaFinds.STROKES:
		sea.busy.erase(index)
		sea.add({"kind": "chest", "at": spot, "spot": index, "chart": chart, "born": Clock.now,
			"expires": Clock.now + Clock.DAY * 1.4, "cost": cost})
		_note(peer, "A chest came up")
	return true


func _scoop(peer: int, ship: Ship, from: Vector3, dir: Vector3) -> void:
	var rig := ship.rig
	if _scoops.has(ship.id):
		return
	if rig.fish.size() >= BOWL_ROOM:
		_note(peer, "The bowl is full. Bring them home to an aquarium")
		return
	if not yard.world.base.is_wet(from):
		_note(peer, "Dip the bowl in the water first")
		return
	var target := find_target(yard.world, "bowl", from, dir, true, 0.3)
	if target.is_empty():
		_note(peer, "Only small fish fit the bowl. Aim at a sprat")
		return
	_scoops[ship.id] = {"fish": target.fish, "peer": peer, "until": _time + SCOOP_TIME}
	_show_work(ship, "bowl", target.at)


## The scoop comes back: the fish is in it if it didn't swim off meanwhile.
func _end_scoop(id: int, scoop: Dictionary) -> void:
	var ship: Ship = yard.ships.get(id)
	var f: Shoal.Fish = yard.world.shoal.fish.get(scoop.fish)
	var peer: int = scoop.peer
	if ship == null or ship.rig == null or not ship.bowl or ship.rig.fish.size() >= BOWL_ROOM:
		return
	var from := ship.global_transform * SubToolRig.BOWL_ROOT
	if f == null or f.mode != Shoal.Mode.SWIM or f.pos.distance_to(from) > BOWL_REACH + 0.8:
		_note(peer, "It slipped away")
		return
	yard.world.shoal._take(f)
	ship.rig.fish.append({"species": f.species, "weight": f.weight})
	ship.rig.refresh()
	yard._publish(ship)
	Sfx.play_at("plop", from, -9.0, 1.2, 16.0)
	_note(peer, "A %s swims in the bowl" % FishDB.LIST[f.species].name)


# ------------------------------------------------------------------ home again

## At its own dock the bowl empties into the aquariums and empty tanks close by.
func _fill_aquariums(ship: Ship) -> void:
	var dock := yard.dock_piece(ship.dock)
	if dock == null:
		return
	var moved := 0
	for p: Base.Piece in yard.world.base.pieces.values():
		if ship.rig.fish.is_empty():
			break
		if not p.kind in ["aquarium", "tank"] or p.pos.distance_squared_to(dock.at()) > HOME_REACH * HOME_REACH:
			continue
		if _let_in(p, ship.rig.fish[0], ship.crew[0] if ship.crew[0] > 0 else 1):
			ship.rig.fish.pop_front()
			moved += 1
			yard.world.base._tell(p)
	if moved > 0:
		ship.rig.refresh()
		yard._publish(ship)
		for peer: int in ship.crew:
			if peer > 0:
				_note(peer, "%s from the bowl in the aquarium" % ("A fish swims" if moved == 1 else "%d fish swim" % moved))


## Puts one fish in an aquarium with room or an empty tank. Host only.
func _let_in(p: Base.Piece, f: Dictionary, peer: int) -> bool:
	var d := p.data
	if p.kind == "aquarium":
		if d.get("fish", []).size() >= Cute.room_for_fish(d):
			return false
		var fish := {"id": Cute.next_fish_id(d), "species": int(f.species), "weight": float(f.weight)}
		PetTarget.mark_home(fish, peer)
		d.fish.append(fish)
		return true
	if p.kind == "tank" and int(d.get("species", -1)) < 0:
		d["pet_fish_serial"] = int(d.get("pet_fish_serial", 0)) + 1
		PetFish.clear_care(d)
		PetTarget.mark_home(d, peer)
		d["species"] = int(f.species)
		d["weight"] = float(f.weight)
		d["who"] = Net.name_of(peer)
		return true
	return false


## From the basket window: the bowl's fish come along in our paws.
func carry(ship: Ship) -> String:
	var room := BOWL_ROOM - Save.bowl_fish.size()
	if room <= 0:
		return "Your paws are full of fish already"
	_carry.rpc_id(1, ship.id, room)
	return ""


@rpc("any_peer", "reliable", "call_local")
func _carry(id: int, room: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var p: Player = yard.world.players.get(peer)
	var ship: Ship = yard.ships.get(id)
	if p == null or ship == null or ship.rig == null or ship.rig.fish.is_empty() or room < 1 or room > BOWL_ROOM:
		return
	var dock := yard.dock_piece(ship.dock)
	var aboard := ship.rider(peer) >= 0
	if not aboard and (dock == null or ship.berth != Ship.Berth.HELD or not Shipyard.near(p, ShipDock.control_at(dock), 5.0)):
		_note(peer, "Go to the ship")
		return
	var given: Array = ship.rig.fish.slice(0, room)
	ship.rig.fish = ship.rig.fish.slice(room)
	ship.rig.refresh()
	yard._publish(ship)
	_carried.rpc_id(peer, given)


@rpc("authority", "reliable", "call_local")
func _carried(list: Array) -> void:
	for f: Variant in list:
		if good_fish(f) and Save.bowl_fish.size() < BOWL_ROOM:
			Save.bowl_fish.append({"species": int(f.species), "weight": float(f.weight)})
	Save.store(false)
	yard.said.emit("Carrying %d fish. Press E at an aquarium" % Save.bowl_fish.size())


## Hands: E on an aquarium or empty tank while carrying the bowl's fish.
func aquarium_hands(h: Hands, p: Base.Piece, go: bool) -> bool:
	Save.bowl_fish = Save.bowl_fish.filter(good_fish)
	if Save.bowl_fish.is_empty() or not p.kind in ["aquarium", "tank"]:
		return false
	if p.kind == "tank" and int(p.data.get("species", -1)) >= 0:
		return false
	h.prompt = "E  Let the fish from the bowl in"
	if go and not _releasing:
		_releasing = true
		_release.rpc_id(1, p.id, Save.bowl_fish[0])
	return true


@rpc("any_peer", "reliable", "call_local")
func _release(piece: int, f: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var p: Base.Piece = yard.world.base.pieces.get(piece)
	var ok := false
	if p != null and good_fish(f) and yard.world.base.power._near(peer, p, Builder.REACH + 0.5) and _time >= float(_next_at.get(peer, 0.0)):
		_next_at[peer] = _time + 0.2
		ok = _let_in(p, f, peer)
		if ok:
			yard.world.base._tell(p)
	_released.rpc_id(peer, f, ok)


@rpc("authority", "reliable", "call_local")
func _released(f: Dictionary, ok: bool) -> void:
	_releasing = false
	if not ok:
		yard.said.emit("No room for it in there")
		return
	for i in Save.bowl_fish.size():
		var mine: Dictionary = Save.bowl_fish[i]
		if int(mine.species) == int(f.species) and is_equal_approx(float(mine.weight), float(f.weight)):
			Save.bowl_fish.remove_at(i)
			break
	Save.store(false)
	Sfx.play("plop", -6.0, 1.1)


# ------------------------------------------------------------------ windows

## The tool choice and the bowl, in the ship's basket window.
func basket_row(panels: Panels, col: Control, ship: Ship) -> void:
	if ship.rig == null or not (ship.arm or ship.drill or ship.bowl):
		return
	var row := UiKit.row(col, 8)
	var seat := ship.rider(Net.my_id())
	if seat >= 0 and seat < 2:
		var now := current(ship, seat)
		for tool: String in usable(ship, seat):
			var b := UiKit.button(NAMES[tool], UiKit.SEA if tool == now else Color("a08a78"))
			b.custom_minimum_size.y = 38
			b.add_theme_font_size_override("font_size", 20)
			b.pressed.connect(func() -> void:
				chosen[ship.id] = tool
				panels.close())
			row.add_child(b)
	if ship.bowl:
		var names := PackedStringArray()
		for f: Dictionary in ship.rig.fish:
			names.append(FishDB.LIST[int(f.species)].name)
		var l := UiKit.label("Bowl: %s" % (", ".join(names) if names else "empty"), 19, UiKit.INK, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		row.add_child(l)
		if not ship.rig.fish.is_empty():
			var take := UiKit.button("Carry them", Color("a08a78"))
			take.custom_minimum_size.y = 38
			take.add_theme_font_size_override("font_size", 20)
			take.pressed.connect(func() -> void: panels._try(carry(ship)))
			row.add_child(take)


## The three tools in the dock window, side by side so it still fits.
func dock_row(panels: Panels, col: Control, ship: Ship) -> void:
	if not can_fit(ship, "arm"):
		return
	var row := UiKit.row(col, 10)
	for tool: String in KINDS:
		var spec: Dictionary = Shipyard.UPGRADES[tool]
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 2)
		row.add_child(cell)
		if ship.get(tool):
			cell.add_child(UiKit.label("%s fitted" % spec.name, 20, UiKit.good(), false))
			continue
		var cost := Shipyard.price(spec.cost)
		var button := UiKit.button(spec.name)
		button.tooltip_text = spec.detail
		button.custom_minimum_size.y = 38
		button.add_theme_font_size_override("font_size", 20)
		cell.add_child(button)
		var line := UiKit.row(cell, 4)
		button.disabled = not panels._costs(line, cost, 18.0)
		button.pressed.connect(func() -> void: panels._try(yard.buy(ship.id, tool, cost)))
