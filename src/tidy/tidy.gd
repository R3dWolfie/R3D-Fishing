class_name Tidy
extends Node3D
## The house helps you. The host runs the gatherers, the shells on the basket lines and
## what goes where; everyone else mirrors it. A thing is always in exactly one place: a
## basket, a chest, a shell on its way, or, if its chest and its line are both gone, kept
## safe until some chest has room.

signal said_away(line: String)       # one line for each chest after "put away"

const STEP := 1.0
const SPEED := 2.3                 # metres a second along a line
const LOAD := 10                   # things in one shell
const SEND_GAP := 1.6              # seconds between two shells from one place
const APART := 0.5                 # and between two on the same stretch, wherever they came from
const LOOK_GAP := 3.0              # how often a chest is looked through for things with a sign elsewhere
const PATIENCE := 18.0             # a crab waits this long for a fuller shell
const MOST_SHELLS := 160
const FISH_ROOM := 20
const TAKE_REACH := 6.0
const AWAY_ROOM := 48              # stacks in one "put away", more than the biggest pack

## Kept with a player: what they sent off with "put away" until the host has answered.
const FIELDS := ["tidy_away"]
const ACTIONS := ["chest_sign", "gather_take", "gather_wind", "barrel_take"]

enum Pace { FULL, SLOW, WOUND, SPARKS, AWAY }


## Everything joined by lines, and which chest in it wants what.
class Web:
	var members: Array[int] = []
	var exact := {}                  # item -> chests with its picture on their sign
	var kinds := {}                  # kind of thing -> chests with that sign
	var open: Array[int] = []        # chests without a sign take whatever has none
	var barrels: Array[int] = []


class Shell:
	var items := {}
	var fish: Array = []
	var path := PackedInt32Array()
	var born := 0.0
	var ends := 0.0
	var waits := false               # hangs at the end, the chest is full


var base: Base
var lines := {}                    # Vector2i of two piece IDs -> place in the batch
var ends := {}                     # piece ID -> Piece, everything a line can hook on to
var gatherers := {}
var shells := {}                   # number -> Shell
var loose: Array = []              # what no chest has room for yet: {"items", "fish"}
var journal := {}                  # who -> the answer to their last "put away"
var view: TidyView
var finder: TidyFinder
var _web_of := {}
var _webs: Array[Web] = []
var _near := {}                    # piece ID -> the pieces its lines go to
var _trees := {}                   # piece ID -> how to get from there to everywhere
var _nodes := {}                   # crab -> what it works at
var _beds := {}                    # crab -> the garden bed or planted tree it tends
var _makers: Array[Base.Piece] = []        # machines with a sign: they keep making that
var _make_left := 2.0
var _inbound := {}                 # chest -> what is on its way there
var _wants := {}                   # chest -> its sign, to notice a new one
var _links := {}
var _next_look := {}
var _since := {}
var _busy := {}                    # stretch of line -> when the last shell got on
var _told := {}
var _number := 1
var _dirty := true
var _elapsed := 0.0
var _left := STEP
var _feed_left := 2.0
var _seq := 0
var _asked := {}


func _ready() -> void:
	base = get_parent()
	view = TidyView.new()
	view.tidy = self
	add_child(view)
	finder = TidyFinder.new()
	finder.tidy = self
	add_child(finder)
	base.piece_changed.connect(_changed)


func clear() -> void:
	for map: Dictionary in [lines, ends, gatherers, shells, journal, _web_of, _near, _trees, _nodes, _beds, _inbound, _wants, _links, _next_look, _since, _busy, _told, _asked]:
		map.clear()
	_webs.clear()
	_makers.clear()
	loose.clear()
	_number = 1
	_dirty = true
	_elapsed = 0.0
	_left = STEP
	_seq = 0
	view.clear()


func invalidate() -> void:
	_dirty = true


func _changed(id: int) -> void:
	var p: Base.Piece = base.pieces.get(id)
	if p == null or p.data.get("wants", "") != _wants.get(id, "") or p.data.get("line_links") != _links.get(id):
		_dirty = true


# ------------------------------------------------------------------ who hangs together

func rebuild() -> void:
	_dirty = false
	ends.clear()
	gatherers.clear()
	_web_of.clear()
	_webs.clear()
	_near.clear()
	_trees.clear()
	_nodes.clear()
	_beds.clear()
	_makers.clear()
	_wants.clear()
	_links.clear()
	var beds: Array[Base.Piece] = []
	for p: Base.Piece in base.pieces.values():
		if TidyData.has_end(p.kind):
			ends[p.id] = p
			if p.data.has("wants"):
				_wants[p.id] = p.data.wants
				if Base.is_machine(p.kind):
					_makers.append(p)
			if p.data.has("line_links"):
				_links[p.id] = p.data.line_links
		if p.kind in TidyData.GATHERERS:
			gatherers[p.id] = p
			if p.kind == TidyData.CRAB:
				_nodes[p.id] = node_near(base.world.harvest, p.pos)
		if tends(p.kind):
			beds.append(p)
	for crab: Base.Piece in gatherers.values():
		var bed := bed_near(beds, crab.pos) if crab.kind == TidyData.CRAB else null
		if bed != null:
			_beds[crab.id] = bed
			_nodes[crab.id] = -1
		if crab.node != null and crab.parts.get("tool", "") != work_of(crab).tool and crab.kind == TidyData.CRAB:
			base._model.call_deferred(crab)           # a bed came or went: other scissors
	lines.clear()
	for id: int in _links:
		if _links[id] is not PackedInt32Array:
			continue
		for to: int in _links[id]:
			if to <= id or not ends.has(to) or lines.size() >= TidyData.MOST_LINES or lines.has(Vector2i(id, to)):
				continue
			if line_count(id) >= TidyData.LINES_PER_END or line_count(to) >= TidyData.LINES_PER_END or not span_ok(ends[id], ends[to]):
				continue
			lines[Vector2i(id, to)] = lines.size()
			_near.get_or_add(id, []).append(to)
			_near.get_or_add(to, []).append(id)
	for first: int in _near:
		if _web_of.has(first):
			continue
		var web := Web.new()
		_webs.append(web)
		var todo: Array[int] = [first]
		_web_of[first] = web
		while not todo.is_empty():
			var id: int = todo.pop_back()
			_join(web, ends[id])
			for to: int in _near[id]:
				if not _web_of.has(to):
					_web_of[to] = web
					todo.append(to)
		web.members.sort()
	if multiplayer.is_server():
		for n: int in shells.keys():
			if not _whole(shells[n].path):
				_rescue(n)
	view.lines_changed()


func _join(web: Web, p: Base.Piece) -> void:
	web.members.append(p.id)
	if p.kind == TidyData.BARREL:
		web.barrels.append(p.id)
	if not Base.is_store(p.kind):
		return
	var sign := str(p.data.get("wants", ""))
	if sign.begins_with("kind:"):
		web.kinds.get_or_add(sign.trim_prefix("kind:").to_int(), []).append(p.id)
	elif sign:
		web.exact.get_or_add(sign, []).append(p.id)
	else:
		web.open.append(p.id)


func fresh() -> void:
	if _dirty:
		rebuild()


func line_count(id: int) -> int:
	return _near.get(id, []).size()


static func span_ok(a: Base.Piece, b: Base.Piece) -> bool:
	var gap := TidyData.pin(a).distance_squared_to(TidyData.pin(b))
	return gap >= 0.2 and gap <= TidyData.SPAN * TidyData.SPAN


## The thing in the world a crab at this spot works at, or -1 for the bare ground.
static func node_near(harvest: Harvest, at: Vector3, slack := 0.65) -> int:
	var best := -1
	var best_gap := INF
	var c := Vector2i(floori(at.x / 8.0), floori(at.z / 8.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for i: int in harvest._near.get(c + Vector2i(dx, dz), []):
				var work: Dictionary = TidyData.WORK.get(harvest.kinds[i], {})
				if work.is_empty() or harvest._under_isles[i] == 1 or absf(harvest.spots[i].y - at.y) > 1.8:
					continue
				var gap := Vector2(harvest.spots[i].x - at.x, harvest.spots[i].z - at.z).length()
				if gap < float(work.away) + slack and gap < best_gap:
					best = i
					best_gap = gap
	return best


static func tends(kind: String) -> bool:
	return Garden.bed(kind) or Trees.SECONDS.has(kind) or kind == "duck_house"


## The garden bed or planted tree a crab at this spot tends: one it can nearly touch.
static func bed_near(beds: Array[Base.Piece], at: Vector3) -> Base.Piece:
	var best: Base.Piece = null
	var best_gap := 0.95
	for bed in beds:
		if absf(bed.pos.y - at.y) > 0.8:
			continue
		var half: Vector3 = Pieces.LIST[bed.kind].size * 0.5
		var local := (at - bed.pos).rotated(Vector3.UP, -bed.yaw)
		var gap := Vector2(maxf(0.0, absf(local.x) - half.x), maxf(0.0, absf(local.z) - half.z)).length()
		if gap < best_gap:
			best = bed
			best_gap = gap
	return best


func bed_of(p: Base.Piece) -> Base.Piece:
	return _beds.get(p.id)


## What this crab does where it stands.
func work_of(p: Base.Piece) -> Dictionary:
	return job_at(_beds[p.id]) if _beds.has(p.id) else TidyData.work_at(base.world.harvest, node_of(p))


## Beds and fruit trees are picked when they're ripe. A palm or pine gives wood like a wild one.
static func job_at(bed: Base.Piece) -> Dictionary:
	return TidyData.WORK[Trees.species(bed.kind)] if Trees.SECONDS.has(bed.kind) and not Orchard.is_tree(bed.kind) else TidyData.TEND


func node_of(p: Base.Piece) -> int:
	if not _nodes.has(p.id):
		_nodes[p.id] = node_near(base.world.harvest, p.pos)
	return _nodes[p.id]


## Where to and how far, from one end to every other. Worked out once, until a line changes.
func _tree(from: int) -> Dictionary:
	if _trees.has(from):
		return _trees[from]
	var tree := {from: [0, 0.0]}
	var todo: Array[int] = [from]
	while not todo.is_empty():
		var id: int = todo.pop_front()
		for to: int in _near.get(id, []):
			var far: float = tree[id][1] + TidyData.pin(ends[id]).distance_to(TidyData.pin(ends[to]))
			if not tree.has(to) or far < tree[to][1] - 0.01:
				tree[to] = [id, far]
				todo.append(to)
	_trees[from] = tree
	return tree


func _path(from: int, to: int) -> PackedInt32Array:
	var tree := _tree(from)
	var path := PackedInt32Array([to])
	while path[-1] != from and path.size() <= tree.size():
		path.append(tree[path[-1]][0])
	path.reverse()
	return path


func _whole(path: PackedInt32Array) -> bool:
	for i in path.size() - 1:
		if not lines.has(Vector2i(mini(path[i], path[i + 1]), maxi(path[i], path[i + 1]))):
			return false
	return path.size() > 1 and ends.has(path[-1])


# ------------------------------------------------------------------ what a chest wants

## How much this chest wants a thing: 3 its own sign, 2 a sign for its kind, 0 no sign,
## -1 a sign for something else.
static func wish(p: Base.Piece, item: String) -> int:
	var sign := str(p.data.get("wants", ""))
	if sign.is_empty():
		return 0
	if sign == item:
		return 3
	return 2 if sign == "kind:%d" % PackOrder.kind_of(item) else -1


static func carries(item: Variant) -> bool:
	return item is String and not Present.is_one(item) and Items.LIST.has(item) and not Items.is_gear(item) and item != "glow_bait" and item != AnimalHome.BASKET


## How many of a thing still fit, counting what is already on its way.
func space(p: Base.Piece, item: String, want: int) -> int:
	var after: Dictionary = p.data.get("items", {}).duplicate()
	var coming: Dictionary = _inbound.get(p.id, {})
	for other: String in coming:
		after[other] = int(after.get(other, 0)) + int(coming[other])
	return int(PackOrder.fit(after, {item: want}, Base.CHEST_SLOTS).get(item, 0))


## The right chest along the lines for a thing from here: [chest, how many fit]. A chest of 0
## means nobody takes it, or [0, the full one] when the right chest has no room.
func choose(from: int, item: String, n: int, above := -1) -> Array:
	var web: Web = _web_of.get(from)
	if web == null:
		return [0, 0]
	var tree := _tree(from)
	var full := 0
	for tier: Array in [[3, web.exact.get(item, [])], [2, web.kinds.get(PackOrder.kind_of(item), [])], [0, web.open]]:
		if int(tier[0]) <= above or tier[0] == 0 and full != 0:
			break                      # a full chest with the right sign is worth waiting for
		var best := 0
		var best_n := 0
		var best_far := INF
		for id: int in tier[1]:
			if id == from:
				continue
			var p: Base.Piece = ends[id]
			var fits := space(p, item, n)
			if fits <= 0:
				full = id if full == 0 else full
				continue
			var far: float = tree[id][1]
			if tier[0] == 0 and p.data.get("items", {}).has(item):
				far -= 1000.0              # beside its own kind first
			if far < best_far:
				best = id
				best_n = fits
				best_far = far
		if best != 0:
			return [best, best_n]
	return [0, full]


# ------------------------------------------------------------------ the host's slow tick

func tick(delta: float) -> void:
	_elapsed += delta
	_left -= delta
	if _left > 0.0:
		return
	_left += STEP
	fresh()
	for p: Base.Piece in gatherers.values():
		gather(p, STEP)
	_arrivals()
	_departures()
	_make_left -= STEP
	if _make_left <= 0.0:
		_make_left = 2.0
		_keep_making()
	_feed_left -= STEP
	if _feed_left <= 0.0:
		_feed_left = 5.0
		_fetch_for_machines()
		_house_loose()


## Everybody slept: the crabs worked on, and what they dug is where it belongs.
func fast_forward(seconds: float) -> void:
	fresh()
	var left := seconds
	while left > 0.0:
		var span := minf(left, 30.0)
		left -= span
		for p: Base.Piece in gatherers.values():
			gather(p, span, true)
		_departures(true)
		_keep_making()


static func held(items: Dictionary) -> int:
	var n := 0
	for item: Variant in items:
		n += int(items[item])
	return n


## One gatherer, one stretch of time. Its pace is told so everyone sees it work or wait.
func gather(p: Base.Piece, seconds: float, quiet := false) -> void:
	var d := p.data
	var out: Dictionary = d.get_or_add("out", {})
	var room: int = TidyData.BASKET[p.kind] - held(out)
	var pace := Pace.SLOW
	var speed := 1.0
	var each := TidyData.CRADLE_SECONDS
	var node := -1
	var bed: Base.Piece = _beds.get(p.id)
	var picks: bool = bed != null and job_at(bed) == TidyData.TEND
	if p.kind == TidyData.CRAB:
		node = node_of(p)
		each = work_of(p).seconds
	if room <= 0:
		pace = Pace.FULL
	elif node >= 0 and not base.world.harvest.is_there(node) or bed != null and not picks and Trees.stage(bed) < 3:
		pace = Pace.AWAY                 # somebody took it by hand; it grows back
	elif p.kind == TidyData.CRAB:
		if float(d.get("wound", 0.0)) > 0.0:
			d["wound"] = maxf(0.0, float(d.wound) - seconds)
			pace = Pace.WOUND
			speed = TidyData.FAST_WOUND
		var want := float(TidyData.POWER.draw) * seconds
		var share := 0.0 if quiet else Power.take(p.id, want) / want
		if share > 0.4:
			pace = Pace.SPARKS
			speed = maxf(speed, 1.0 + (TidyData.FAST_SPARKS - 1.0) * share)
	else:
		speed = 1.0 + TidyData.RAIN * Weather.intensity(Clock.now)
	var made := false
	if picks and pace != Pace.FULL:
		# A bed has its own pace: whatever is ripe now, one place at a time.
		d["work"] = float(d.get("work", 0.0)) + seconds * speed / each
		while float(d.work) >= 1.0:
			d.work = float(d.work) - 1.0
			if held(out) >= TidyData.BASKET[p.kind] or not _tend(bed, out):
				d.work = 0.0
				pace = Pace.AWAY
				break
			made = true
		if not made and int(d.get("pace", Pace.AWAY)) == Pace.AWAY:
			pace = Pace.AWAY              # nothing ripe yet
	elif pace not in [Pace.FULL, Pace.AWAY]:
		d["work"] = float(d.get("work", 0.0)) + seconds * speed * Rules.much("growth") / each
		while float(d.work) >= 1.0 and room > 0:
			d.work = float(d.work) - 1.0
			room -= 1
			var item := _dug(p, node)
			out[item] = int(out.get(item, 0)) + 1
			made = true
		if room <= 0:
			d.work = 0.0
	# A grid that flickers doesn't make the crab stutter, or the wire busy.
	if made or int(d.get("pace", -1)) != pace and _elapsed - float(_told.get(p.id, -9.0)) > 2.5:
		d["pace"] = pace
		_told[p.id] = _elapsed
		base._tell(p)


## Picks one ripe place in a bed and plants the same again, or pulls a weed. Giants and new
## flowers that grew from two others are left standing for whoever lives here.
func _tend(bed: Base.Piece, out: Dictionary) -> bool:
	if bed.kind == "duck_house":
		if int(bed.data.get("eggs", 0)) <= 0:
			return false
		bed.data["eggs"] = int(bed.data.eggs) - 1
		out["egg"] = int(out.get("egg", 0)) + 1
		base._tell(bed)
		return true
	if Orchard.is_tree(bed.kind):
		if Orchard.fruit_on(bed) <= 0:
			return false
		bed.data["fruit"] = int(bed.data.fruit) - 1
		var fruit: String = Orchard.FRUIT[bed.kind]
		out[fruit] = int(out.get(fruit, 0)) + 1
		base._tell(bed)
		return true
	for slot in Garden.PLACES:
		var plot: Dictionary = bed.data.plots[slot]
		var got := {}
		var crop: String = plot.get("crop", "")
		if plot.get("weed", false):
			plot.weed = false
			got = {"weed": 1}
			base._garden_pop.rpc(bed.id, slot, 0)
		elif Items.CROPS.has(crop) and float(plot.grown) >= 1.0 and not plot.has("giant") and not plot.get("crossed", false):
			got = Garden.loot(plot)
			base.animals.improve(Garden.at(bed, slot), got)
			base._garden_pop.rpc(bed.id, slot, Garden.stars(plot))
			Garden.harvest(bed, slot)
			var seed := Items.seed_of(crop)
			var after: Dictionary = bed.data.plots[slot]
			if not after.has("crop") and int(got.get(seed, 0)) > 0:
				got[seed] = int(got[seed]) - 1
				bed.data.plots[slot] = Garden.plant(crop, int(after.rev) + 1)
				bed.data.plots[slot]["sown_at"] = Clock.now
				if after.get("weed", false):
					bed.data.plots[slot]["weed"] = true
		if got.is_empty():
			continue
		for item: String in got:
			if int(got[item]) > 0:
				out[item] = int(out.get(item, 0)) + int(got[item])
		base._tell(bed)
		return true
	return false


func _dug(p: Base.Piece, node: int) -> String:
	var n := int(p.data.get("dug", 0))
	p.data["dug"] = n + 1                # how many it ever brought
	if p.kind == TidyData.CRADLE:
		return TidyData.sunk(randf(), randf())
	var gives: Array = work_of(p).gives
	return gives[n % gives.size()]


# ------------------------------------------------------------------ shells on the lines

## Here is what I made, take it to the right chest. For any part of the game with a piece on
## a line: gives back what nobody could take, which stays with whoever made it. Host only.
func offer(p: Base.Piece, items: Dictionary) -> Dictionary:
	fresh()
	var rest := items.duplicate()
	if not multiplayer.is_server() or not _web_of.has(p.id):
		return rest
	for item: Variant in items:
		if not carries(item):
			continue
		var found := choose(p.id, item, mini(LOAD, int(items[item])))
		if found[0] == 0 or shells.size() >= MOST_SHELLS:
			continue
		_send(p.id, found[0], {item: found[1]}, [])
		rest[item] = int(rest[item]) - int(found[1])
		if rest[item] <= 0:
			rest.erase(item)
	return rest


func _departures(at_once := false) -> void:
	for web in _webs:
		for id in web.members:
			var p: Base.Piece = ends[id]
			if at_once:
				for again in 40:
					if not _depart(p, true):
						break
			elif not _next_look.has(id) and web.members.size() > 20:
				_next_look[id] = _elapsed + id % 4         # a big net isn't looked through all in one go
			elif float(_next_look.get(id, 0.0)) <= _elapsed:
				_next_look[id] = _elapsed + (SEND_GAP if _depart(p, false) else LOOK_GAP)


## Sends one shell on its way from here, if something here belongs somewhere else.
func _depart(p: Base.Piece, at_once: bool) -> bool:
	if shells.size() >= MOST_SHELLS and not at_once:
		return false
	if p.kind == "trap":
		return _depart_fish(p, at_once)
	var store := Base.is_store(p.kind)
	var from: Dictionary = p.data.get("items" if store else "out", {})
	if from.is_empty():
		_since.erase(p.id)
		return false
	if p.kind in TidyData.GATHERERS and not at_once and held(from) < 4:
		if _elapsed - float(_since.get_or_add(p.id, _elapsed)) < PATIENCE:
			return false
	for item: Variant in from:
		if not carries(item):
			continue
		var found := choose(p.id, item, mini(LOAD, int(from[item])), maxi(wish(p, item), 0) if store else -1)
		if found[0] == 0:
			continue
		var n: int = found[1]
		from[item] = int(from[item]) - n
		if from[item] <= 0:
			from.erase(item)
		if store:
			PackOrder.settle_chest(p)
		_since.erase(p.id)
		if at_once:
			_put(ends[found[0]], {item: n})
			base._tell(ends[found[0]])
		else:
			_send(p.id, found[0], {item: n}, [])
		base._tell(p)
		return true
	return false


func _depart_fish(p: Base.Piece, at_once: bool) -> bool:
	var fish: Array = p.data.get("fish", [])
	if fish.is_empty():
		return false
	for id in (_web_of[p.id] as Web).barrels:
		var barrel: Base.Piece = ends[id]
		var coming: Array = _inbound.get(id, {}).get("fish", [])
		if barrel.data.get("fish", []).size() + coming.size() >= FISH_ROOM:
			continue
		var one: Dictionary = fish.pop_front()
		if at_once:
			barrel.data.get_or_add("fish", []).append(one)
			base._tell(barrel)
		else:
			_send(p.id, id, {}, [one])
		base._tell(p)
		return true
	return false


func _send(from: int, to: int, items: Dictionary, fish: Array) -> void:
	var shell := Shell.new()
	shell.items = items
	shell.fish = fish
	shell.path = _path(from, to)
	var all: float = _tree(from)[to][1]
	var rides := maxf(1.2, all / SPEED)
	# Where two lines meet it lets the other one go first, so no two hang in each other.
	var wait := 0.0
	for turn in 2:
		var gone := 0.0
		for i in shell.path.size() - 1:
			var stretch := Vector2i(shell.path[i], shell.path[i + 1])
			var on := Clock.now + rides * gone / maxf(all, 0.01)
			if turn == 0:
				wait = maxf(wait, float(_busy.get(stretch, -100.0)) + APART - on)
			else:
				_busy[stretch] = on + wait
			gone += TidyData.pin(ends[shell.path[i]]).distance_to(TidyData.pin(ends[shell.path[i + 1]]))
	wait = minf(wait, 6.0)                 # the clock may have been set back
	shell.born = Clock.now + wait
	shell.ends = shell.born + rides
	_add_shell(shell)


func _add_shell(shell: Shell) -> void:
	var n := _number
	_number += 1
	shells[n] = shell
	_expect(shell, 1)
	_went.rpc(n, _card(shell))


static func _card(s: Shell) -> Array:
	return [s.items, s.fish, s.path, s.born, s.ends, s.waits]


## Keeps count of what is on its way, so a chest never gets promised more than it holds.
func _expect(shell: Shell, way: int) -> void:
	var to: int = shell.path[-1] if not shell.path.is_empty() else 0
	var coming: Dictionary = _inbound.get_or_add(to, {})
	if not shell.fish.is_empty():
		var fish: Array = coming.get_or_add("fish", [])
		for f: Dictionary in shell.fish:
			if way > 0:
				fish.append(f)
			else:
				fish.pop_back()
		if fish.is_empty():
			coming.erase("fish")
	for item: String in shell.items:
		coming[item] = int(coming.get(item, 0)) + int(shell.items[item]) * way
		if coming[item] <= 0:
			coming.erase(item)
	if coming.is_empty():
		_inbound.erase(to)


func _arrivals() -> void:
	for n: int in shells.keys():
		var shell: Shell = shells.get(n)
		if shell == null or shell.ends > Clock.now:
			continue
		_expect(shell, -1)
		var to: Base.Piece = base.pieces.get(shell.path[-1])
		if to == null:
			_expect(shell, 1)
			_rescue(n)
			continue
		if not shell.fish.is_empty():
			var fish: Array = to.data.get_or_add("fish", [])
			while not shell.fish.is_empty() and fish.size() < FISH_ROOM:
				fish.append(shell.fish.pop_front())
		shell.items = _put(to, shell.items)
		base._tell(to)
		if shell.items.is_empty() and shell.fish.is_empty():
			shells.erase(n)
			_arrived.rpc(n)
			continue
		# Somebody filled the chest meanwhile: on to another, or wait here for room.
		var moved := false
		for item: String in shell.items.keys():
			var found := choose(to.id, item, int(shell.items[item]), 1 if wish(to, item) > 0 else -1)
			if found[0] != 0:
				_send(to.id, found[0], {item: found[1]}, [])
				shell.items[item] = int(shell.items[item]) - int(found[1])
				if shell.items[item] <= 0:
					shell.items.erase(item)
				moved = true
		if shell.items.is_empty() and shell.fish.is_empty():
			shells.erase(n)
			_arrived.rpc(n)
			continue
		shell.ends = Clock.now + 4.0
		_expect(shell, 1)
		if not shell.waits or moved:
			shell.waits = true
			_went.rpc(n, _card(shell))


## Puts things in a chest and gives back what didn't fit.
func _put(p: Base.Piece, items: Dictionary) -> Dictionary:
	if items.is_empty() or not Base.is_store(p.kind):
		return items
	var inside: Dictionary = p.data.get_or_add("items", {})
	var fits := PackOrder.fit(inside, items, Base.CHEST_SLOTS)
	var rest := {}
	for item: String in items:
		var n := int(fits.get(item, 0))
		if n > 0:
			inside[item] = int(inside.get(item, 0)) + n
		if int(items[item]) > n:
			rest[item] = int(items[item]) - n
	PackOrder.settle_chest(p)
	return rest


## A line was taken down with a shell on it: back to where it came from, else to the chest
## it was going to, else to any chest around. What fits nowhere is kept until there's room.
func _rescue(n: int) -> void:
	var shell: Shell = shells[n]
	shells.erase(n)
	_expect(shell, -1)
	var at := shell_at(shell)
	_arrived.rpc(n)
	var flew: Array = []
	var from: Base.Piece = base.pieces.get(shell.path[0]) if not shell.path.is_empty() else null
	if from != null and not Base.is_store(from.kind):
		if not shell.fish.is_empty() and from.kind == "trap":
			from.data.get_or_add("fish", []).append_array(shell.fish)
			shell.fish = []
		elif not shell.items.is_empty() and from.kind != TidyData.POST:
			var out: Dictionary = from.data.get_or_add("out", {})
			for item: String in shell.items:
				out[item] = int(out.get(item, 0)) + int(shell.items[item])
				flew.append([from.id, item, int(shell.items[item])])
			shell.items = {}
		base._tell(from)
	if not shell.items.is_empty() or not shell.fish.is_empty():
		loose.append({"items": shell.items, "fish": shell.fish, "at": at, "to": shell.path[-1] if not shell.path.is_empty() else 0, "from": from.id if from != null else 0})
		_house_loose(flew)
	if not flew.is_empty() and at.is_finite():
		_flew.rpc(at, flew)


## Finds room for whatever lost its way.
func _house_loose(flew: Array = []) -> void:
	for i in range(loose.size() - 1, -1, -1):
		var row: Dictionary = loose[i]
		var at: Vector3 = row.get("at", Vector3.ZERO)
		var homes: Array = base.pieces.values().filter(func(p: Base.Piece) -> bool: return Base.is_store(p.kind) or p.kind == TidyData.BARREL)
		homes.sort_custom(func(a: Base.Piece, b: Base.Piece) -> bool: return _lure(a, row, at) < _lure(b, row, at))
		for p: Base.Piece in homes:
			if p.kind == TidyData.BARREL:
				var fish: Array = p.data.get_or_add("fish", [])
				var before := fish.size()
				while not row.fish.is_empty() and fish.size() < FISH_ROOM:
					fish.append(row.fish.pop_front())
				if fish.size() != before:
					base._tell(p)
			elif not row.items.is_empty():
				var was: Dictionary = row.items
				row.items = _put(p, row.items)
				if row.items != was:
					for item: String in was:
						if int(was[item]) > int(row.items.get(item, 0)):
							flew.append([p.id, item, int(was[item]) - int(row.items.get(item, 0))])
					base._tell(p)
		if row.items.is_empty() and row.fish.is_empty():
			loose.remove_at(i)


## Smaller is better: its own chests first, then by how near.
static func _lure(p: Base.Piece, row: Dictionary, at: Vector3) -> float:
	return p.pos.distance_to(at) - (2000.0 if p.id == row.get("from") else (1000.0 if p.id == row.get("to") else 0.0))


## Where a shell is right now.
func shell_at(shell: Shell) -> Vector3:
	var pins: Array[Vector3] = []
	for id in shell.path:
		var p: Base.Piece = base.pieces.get(id, ends.get(id))
		if p != null:
			pins.append(TidyData.pin(p))
	if pins.is_empty():
		return Vector3.INF
	var all := 0.0
	for i in pins.size() - 1:
		all += pins[i].distance_to(pins[i + 1])
	var along := clampf((Clock.now - shell.born) / maxf(shell.ends - shell.born, 0.1), 0.0, 1.0) * all
	for i in pins.size() - 1:
		var leg := pins[i].distance_to(pins[i + 1])
		if along <= leg:
			return pins[i].lerp(pins[i + 1], along / maxf(leg, 0.01))
		along -= leg
	return pins[-1]


@rpc("authority", "reliable", "call_local")
func _went(n: int, card: Array) -> void:
	if not multiplayer.is_server():
		if card.size() != 6:
			return
		var s := Shell.new()
		s.items = card[0]
		s.fish = card[1]
		s.path = card[2]
		s.born = card[3]
		s.ends = card[4]
		s.waits = card[5]
		shells[n] = s
	view.shells_changed(n)


@rpc("authority", "reliable", "call_local")
func _arrived(n: int) -> void:
	view.landed(n)
	if not multiplayer.is_server():
		shells.erase(n)
	view.shells_changed()


## Little arcs through the air (or the water): what was put away, and where it went.
@rpc("authority", "reliable", "call_local")
func _flew(from: Vector3, went: Array) -> void:
	view.fly(from, went)


# ------------------------------------------------------------------ machines that ask for things

## A kettle takes wood and a filter takes its filling from a chest in reach, the way
## building and crafting always have.
func _fetch_for_machines() -> void:
	if base.water._dirty:
		base.water._rebuild()
	for p: Base.Piece in base.water._units:
		var need := wanted(base, p)
		if not need.is_empty() and base._pull(need, p.pos):
			if p.kind == "kettle_still":
				p.data["wood"] = int(p.data.get("wood", 0)) + 1
			else:
				p.data["media"] = Waterworks.CARTRIDGE
			base._tell(p)


static func wanted(at: Base, p: Base.Piece) -> Dictionary:
	if p.kind == "kettle_still" and int(p.data.get("wood", 0)) < 1 and float(p.data.get("charge", 0.0)) <= 0.5 and float(p.data.get("brine", 0.0)) >= 1.0:
		return {"wood": 1}
	if p.kind == "water_filter" and float(p.data.get("media", 0.0)) <= 0.01 and Waterworks.room(p) > 0 and Waterworks.sea_intake(at.world, p.pos):
		return Waterworks.REFILL
	return {}


## The job that makes this at that machine, if it can go on by itself: no fish, no tools.
static func job_for(kind: String, item: String) -> Dictionary:
	if not carries(item):
		return {}
	for r: Dictionary in Items.RECIPES:
		if r.at == kind and r.gives == item and r.has("seconds") and not r.cost.keys().any(func(id: String) -> bool: return id.begins_with("fish:") or Items.is_gear(id)):
			return r
	return {}


## Machines with a sign keep making that from the chests around, until there is enough.
func _keep_making() -> void:
	for p in _makers:
		var queue: Array = p.data.get("queue", [])
		if queue.size() >= 2 or not base.pieces.has(p.id):
			continue
		var r := job_for(p.kind, str(p.data.get("wants", "")))
		if r.is_empty() or not Base._recipe_lock(r.gives).is_empty() or why_waits(p, r) != "" or not base._pull(r.cost, p.pos):
			continue
		if queue.is_empty():
			p.data["left"] = r.seconds
		queue.append(StationJobs.id_of(r))
		p.data["queue"] = queue
		base._tell(p)


## Why a machine that keeps going has stopped for now, or "". Everybody can work it out.
func why_waits(p: Base.Piece, r: Dictionary) -> String:
	var stock := base.stock_near(p.pos)
	var web: Web = _web_of.get(p.id)
	var have := int(stock.get(r.gives, 0)) + int(p.data.get("out", {}).get(r.gives, 0))
	if web != null:
		for id: int in web.exact.get(r.gives, []) + web.kinds.get(PackOrder.kind_of(r.gives), []):
			if ends[id].pos.distance_to(p.pos) >= Base.NEARBY:
				have += int(ends[id].data.get("items", {}).get(r.gives, 0))
	if have >= TidyData.ENOUGH:
		return "Enough for now, %d %s here" % [have, TidyWords.lower(r.gives)]
	if held(p.data.get("out", {})) >= 40:
		return "Take out what's done first"
	for item: String in r.cost:
		if int(stock.get(item, 0)) < int(r.cost[item]):
			return "Waits for %s in a chest close by" % TidyWords.lower(item)
	return ""


# ------------------------------------------------------------------ what people ask of the host

func request(peer: int, p: Base.Piece, who: Player, what: String, with: Dictionary) -> void:
	if p == null or who == null:
		base._refund.rpc_id(peer, {}, "It's gone")
		return
	base.world.deeds.acted(peer)
	if not _close(who, p) or not who.local and base.power.limited(peer, what, 0.12):
		base._refund.rpc_id(peer, {}, "Come closer" if not _close(who, p) else "Give it a moment")
		return
	match what:
		"chest_sign":
			var sign: Variant = with.get("wants")
			if sign is not String or not good_sign(sign):
				return
			if not Base.is_store(p.kind) and (not Base.is_machine(p.kind) or sign != "" and job_for(p.kind, sign).is_empty()):
				return
			if sign:
				p.data["wants"] = sign
			else:
				p.data.erase("wants")
			_next_look.clear()
		"gather_take":
			var want: Variant = with.get("items")
			if not p.kind in TidyData.GATHERERS or not Shipyard._good_items(want, AWAY_ROOM):
				return
			var got := Base.store_take(p.data.get_or_add("out", {}), want)
			if p.kind == TidyData.CRAB:
				p.data["wound"] = TidyData.WOUND       # whoever empties the basket gives the key a turn
				_wound_up.rpc(p.id)
			if not got.is_empty():
				base._give.rpc_id(peer, got)
		"gather_wind":
			if p.kind != TidyData.CRAB:
				return
			p.data["wound"] = TidyData.WOUND
			_wound_up.rpc(p.id)
		"barrel_take":
			var n: Variant = with.get("n")
			if p.kind != TidyData.BARREL or n is not int:
				return
			var fish: Array = p.data.get("fish", [])
			for i in clampi(n, 0, fish.size()):
				var f: Dictionary = fish.pop_front()
				if base._tracks_character(peer):
					base._progress.trapped.rpc_id(peer, f.species, f.weight)
				else:
					base._give_fish.rpc_id(peer, f.species, f.weight)
	base._tell(p)


static func _close(who: Player, p: Base.Piece) -> bool:
	return not who.asleep and not who.frozen and who.eye().distance_squared_to(p.pos + Vector3.UP * 0.5) <= TAKE_REACH * TAKE_REACH


static func good_sign(sign: String) -> bool:
	if sign.begins_with("kind:"):
		var n := sign.trim_prefix("kind:")
		return n.is_valid_int() and n.to_int() >= 0 and n.to_int() < PackOrder.KIND_WORDS.size()
	return sign.is_empty() or sign.length() <= 64 and carries(sign)


@rpc("authority", "unreliable", "call_local")
func _wound_up(id: int) -> void:
	view.wound(id)


# Lines, hung like the spark cable: click one end, click the other

func line_why(a: int, b: int) -> String:
	fresh()
	var first: Base.Piece = ends.get(a)
	var last: Base.Piece = ends.get(b)
	if first == null or last == null:
		return "Lines go between chests, crabs, cradles, traps, machines and line posts"
	if a == b:
		return "Pick a different end"
	if not span_ok(first, last):
		return "Those ends are too far apart"
	var who := base.world.me
	if who != null and (not _reaches(who, first) or not _reaches(who, last)):
		return "Stand within reach of both ends"
	if not lines.has(Power.pair(a, b)) and (lines.size() >= TidyData.MOST_LINES or line_count(a) >= TidyData.LINES_PER_END or line_count(b) >= TidyData.LINES_PER_END):
		return "There is no room for another line"
	return ""


static func _reaches(who: Player, p: Base.Piece) -> bool:
	return not who.asleep and not who.frozen and who.eye().distance_to(TidyData.pin(p)) <= TidyData.END_REACH


## Hangs a line, or takes it down when it's already there.
func hang(a: int, b: int) -> String:
	var why := line_why(a, b)
	if why:
		return why
	var line := Power.pair(a, b)
	var remove := lines.has(line)
	var cost := _line_cost(line) if remove else Base.price(TidyData.LINE, 0)
	var pay := [{}, {}] if remove else base.split_cost(cost, base.world.me.global_position)
	if pay.is_empty():
		return "Not enough materials"
	if remove and not Save.room_for(cost):
		return "Your pack is full"
	Save.take(pay[0])
	if rpc_id(1, &"_line", line.x, line.y, remove, pay[0], pay[1]) != OK:
		Save.give(pay[0])
		return "Could not reach the host"
	return ""


@rpc("any_peer", "reliable", "call_local")
func _line(a: int, b: int, remove: bool, paid: Dictionary, from: Dictionary) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	var peer := Net.sender()
	var who: Player = base.world.players.get(peer)
	if who == null:
		return
	var cost := Base.price(TidyData.LINE, 0)
	if not Power.paid_for({} if remove else cost, paid, from):
		base._refund.rpc_id(peer, paid if Shipyard._good_items(paid, 8) else {}, "Check the materials")
		return
	fresh()
	var first: Base.Piece = ends.get(a)
	var last: Base.Piece = ends.get(b)
	var line := Vector2i(a, b)
	var why := ""
	if base.power.limited(peer, "basket line"):
		why = "Give it a moment"
	elif not Ideas.has(Ideas.for_piece(TidyData.LINE)):
		why = Ideas.price_text(Ideas.for_piece(TidyData.LINE))
	elif a >= b or first == null or last == null or not span_ok(first, last):
		why = "Those ends cannot be joined"
	elif not _reaches(who, first) or not _reaches(who, last):
		why = "Stand within reach of both ends"
	elif lines.has(line) != remove:
		why = "The line has already changed"
	elif not remove and (lines.size() >= TidyData.MOST_LINES or line_count(a) >= TidyData.LINES_PER_END or line_count(b) >= TidyData.LINES_PER_END):
		why = "There is no room for another line"
	if why.is_empty():
		var veto: Variant = Net.ask_mods("on_take_down" if remove else "on_build", [peer, TidyData.LINE] if remove else [peer, TidyData.LINE, (TidyData.pin(first) + TidyData.pin(last)) * 0.5])
		if veto is String:
			why = veto
	if why.is_empty() and not remove and not base._pull(from, who.global_position):
		why = "Someone else just used those materials"
	if why:
		base._refund.rpc_id(peer, paid, why)
		return
	var links: PackedInt32Array = first.data.get("line_links", PackedInt32Array())
	var costs: Dictionary = first.data.get_or_add("line_costs", {})
	if remove:
		cost = _line_cost(line)
		links.remove_at(links.find(b))
		costs.erase(b)
	else:
		links.append(b)
		costs[b] = cost
	first.data["line_links"] = links
	base._tell(first)
	_dirty = true
	_next_look.clear()
	fresh()                            # shells on a line that's gone fly home now
	if remove:
		base._give.rpc_id(peer, cost)


func _line_cost(line: Vector2i) -> Dictionary:
	return base.pieces[line.x].data.get("line_costs", {}).get(line.y, Pieces.cost_of(TidyData.LINE, 0))


## Lines come down with the piece they hang on, and are paid back with it.
func add_line_refunds(id: int, cost: Dictionary) -> void:
	fresh()
	for line: Vector2i in lines:
		if id == line.x or id == line.y:
			var paid := _line_cost(line)
			for item: String in paid:
				cost[item] = int(cost.get(item, 0)) + int(paid[item])


func forget_piece(piece: Base.Piece) -> void:
	_next_look.erase(piece.id)
	_since.erase(piece.id)
	_told.erase(piece.id)
	for id: int in _near.get(piece.id, []):
		var p: Base.Piece = base.pieces.get(id)
		var links: PackedInt32Array = p.data.get("line_links", PackedInt32Array()) if p != null else PackedInt32Array()
		var i := links.find(piece.id)
		if i >= 0:
			links.remove_at(i)
			p.data["line_links"] = links
			if p.data.has("line_costs"):
				p.data.line_costs.erase(piece.id)
	_dirty = true


# ------------------------------------------------------------------ put away: one press

## Where these things belong in the chests around: [[chest, {item: n}], ...]. A sign with its
## picture first, then a sign for its kind, then a chest without a sign that has some already.
## The host and the hint over the hotbar use the same sum.
static func plan(at: Base, where: Vector3, items: Dictionary) -> Array:
	var chests := at.chests_near(where)
	chests.sort_custom(func(a: Base.Piece, b: Base.Piece) -> bool: return a.pos.distance_squared_to(where) < b.pos.distance_squared_to(where))
	var inside := {}
	var out := {}
	for p: Base.Piece in chests:
		inside[p.id] = p.data.get("items", {}).duplicate()
	for item: String in PackOrder.tidy_order(items):
		var left := int(items[item])
		for level: int in [3, 2, 0]:
			for p: Base.Piece in chests:
				if left <= 0:
					break
				if wish(p, item) != level or level == 0 and not inside[p.id].has(item):
					continue
				var n := int(PackOrder.fit(inside[p.id], {item: left}, Base.CHEST_SLOTS).get(item, 0))
				if n <= 0:
					continue
				left -= n
				inside[p.id][item] = int(inside[p.id].get(item, 0)) + n
				var row: Dictionary = out.get_or_add(p.id, {})
				row[item] = int(row.get(item, 0)) + n
	return chests.filter(func(p: Base.Piece) -> bool: return out.has(p.id)).map(func(p: Base.Piece) -> Array: return [p, out[p.id]])


## What "put away" may take: the pack, but never what sits on the hotbar, and no charts.
static func spare() -> Dictionary:
	var out := {}
	for item: String in Save.pack:
		if carries(item) and (not Save.hotbar.has(item) or Hotbar.lent(item)) and not FindData.is_chart(item) and Save.count(item) > 0:
			out[item] = Save.count(item)
	return out


static func planned(rows: Array) -> Dictionary:
	var out := {}
	for row: Array in rows:
		for item: String in row[1]:
			out[item] = int(out.get(item, 0)) + int(row[1][item])
	return out


func _world_key() -> String:
	return base.world.isles.world_id


## The one press. What goes leaves the pack at once and is written down in the save, so a
## lost connection can neither eat it nor double it.
func put_away() -> String:
	var me := base.world.me
	var key := _world_key()
	if me == null or not Net.active:
		return ""
	if _seq <= 0 or Save.tidy_away.has(key):
		return "Give it a moment"
	if base.chests_near(me.global_position).is_empty():
		return "No chest near here"
	var mine := spare()
	var going := planned(plan(base, me.global_position, mine))
	if going.is_empty():
		return TidyWords.nothing_goes(base, me.global_position, mine)
	if not Save.take(going):
		return "Check your pack"
	var ticket := Crypto.new().generate_random_bytes(8).hex_encode()
	Save.tidy_away[key] = {"seq": _seq, "ticket": ticket, "items": going}
	base.kitchen._save_pack()
	if rpc_id(1, &"_put_away", _seq, ticket, going) != OK:
		_settle(key, {"seq": _seq, "ticket": ticket, "back": going, "why": "Could not reach the host"})
	return ""


@rpc("any_peer", "reliable", "call_local")
func _put_away(seq: int, ticket: String, items: Dictionary) -> void:
	if not multiplayer.is_server() or not Net.active or seq <= 0 or ticket.length() != 16:
		return
	var peer := Net.sender()
	var who: Player = base.world.players.get(peer)
	var actor := base.kitchen._actor(peer)
	var last: Dictionary = journal.get(actor, {})
	if actor.is_empty() or who == null:
		return
	if seq <= int(last.get("seq", 0)):
		if seq == int(last.seq) and ticket == last.ticket:
			_away_answer.rpc_id(peer, _world_key(), last)       # asked twice, answered twice, done once
		return
	if seq != int(last.get("seq", 0)) + 1:
		return
	var reply := {"seq": seq, "ticket": ticket, "back": {}, "went": [], "why": ""}
	if not Shipyard._good_items(items, AWAY_ROOM):
		reply.why = "That can't be put away"
		reply.back = items if Shipyard._good_items(items, 500, true) else {}
	elif who.asleep or who.frozen or not who.local and base.power.limited(peer, "put away", 0.3):
		reply.why = "Give it a moment"
		reply.back = items
	else:
		var rows := plan(base, base.world.isles.player_pos(who), items)
		var went := planned(rows)
		for row: Array in rows:
			var p: Base.Piece = row[0]
			_put(p, row[1])
			base._tell(p)
			for item: String in row[1]:
				reply.went.append([p.id, item, int(row[1][item])])
		for item: String in items:
			var rest := int(items[item]) - int(went.get(item, 0))
			if rest > 0:
				reply.back[item] = rest
		if not reply.went.is_empty():
			_flew.rpc(base.world.isles.player_pos(who) + Vector3.UP * 1.1, reply.went)
	journal[actor] = reply
	_away_answer.rpc_id(peer, _world_key(), reply)


@rpc("authority", "reliable", "call_local")
func _away_answer(key: String, reply: Dictionary) -> void:
	if key != _world_key():
		return
	_seq = maxi(_seq, int(reply.seq) + 1)
	_settle(key, reply)


func _settle(key: String, reply: Dictionary) -> void:
	var sent: Dictionary = Save.tidy_away.get(key, {})
	if sent.is_empty() or int(sent.seq) != int(reply.seq) or sent.ticket != reply.ticket:
		return
	Save.tidy_away.erase(key)
	Save.give(reply.get("back", {}))
	base.kitchen._save_pack()
	if reply.get("why", ""):
		base.said.emit(reply.why)
	elif not reply.get("went", []).is_empty():
		TidyWords.tell_away(self, reply.went)


## Somebody came in. If their last "put away" was cut off, now it gets its answer.
func greet(peer: int) -> void:
	var actor := base.kitchen._actor(peer)
	if not actor.is_empty():
		_resume.rpc_id(peer, _world_key(), journal.get(actor, {}))
	if peer != 1:
		for n: int in shells:
			_went.rpc_id(peer, n, _card(shells[n]))


@rpc("authority", "reliable", "call_local")
func _resume(key: String, last: Dictionary) -> void:
	if key != _world_key():
		return
	_seq = int(last.get("seq", 0)) + 1
	var sent: Dictionary = Save.tidy_away.get(key, {})
	if sent.is_empty():
		return
	if int(sent.seq) == int(last.get("seq", 0)) and sent.ticket == last.get("ticket"):
		_settle(key, last)
	else:
		_settle(key, {"seq": sent.seq, "ticket": sent.ticket, "back": sent.items, "why": "Your things are back in your pack"})


# ------------------------------------------------------------------ saving

func save() -> Dictionary:
	var list: Array = []
	for n: int in shells:
		var s: Shell = shells[n]
		list.append({"items": s.items, "fish": s.fish, "path": s.path, "gone": Clock.now - s.born, "left": s.ends - Clock.now, "waits": s.waits})
	return {"shells": list, "loose": loose, "journal": journal}


## After the pieces are in: whatever was on its way is on its way again.
func load_saved(data: Dictionary) -> void:
	journal = data.get("journal", {})
	loose = data.get("loose", [])
	for row: Dictionary in data.get("shells", []):
		var s := Shell.new()
		s.items = row.get("items", {})
		s.fish = row.get("fish", [])
		s.path = row.get("path", PackedInt32Array())
		s.born = Clock.now - float(row.get("gone", 0.0))
		s.ends = Clock.now + float(row.get("left", 0.0))
		s.waits = row.get("waits", false)
		if s.path.is_empty():
			loose.append({"items": s.items, "fish": s.fish})
			continue
		shells[_number] = s
		_number += 1
		_expect(s, 1)
	_dirty = true


## The clock was set to other day lengths: shells stay where they are on their line.
func shift_times(by: float) -> void:
	for s: Shell in shells.values():
		s.born += by
		s.ends += by
	view.shells_changed()
