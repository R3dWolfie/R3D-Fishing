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
const NO_END := "Lines go between chests, crabs, moles, cradles, traps, machines and line posts"
const AWAY_ROOM := 48              # stacks in one "put away", more than the biggest pack

## Kept with a player: what they sent off with "put away" until the host has answered.
const FIELDS := ["tidy_away"]
const ACTIONS := ["chest_sign", "gather_take", "gather_wind", "barrel_take", "toy_pet", "toy_seeds"]

enum Pace { FULL, SLOW, WOUND, SPARKS, AWAY, ASLEEP }


## Everything joined by lines, and which chest in it wants what.
class Web:
	var members: Array[int] = []
	var exact := {}                  # item -> chests with its picture on their sign
	var kinds := {}                  # kind of thing -> chests with that sign
	var open: Array[int] = []        # chests without a sign take whatever has none
	var barrels: Array[int] = []
	var needy: Array[int] = []       # moles and machines: they get what they can use before any chest


class Shell:
	var items := {}
	var fish: Array = []
	var path := PackedInt32Array()
	var born := 0.0
	var ends := 0.0
	var waits := false               # hangs at the end, the chest is full
	var brought := {}                # what falls out of it at the end, for the eye only


var base: Base
var lines := {}                    # Vector2i of two piece IDs -> place in the batch
var ends := {}                     # piece ID -> Piece, everything a line can hook on to
var gatherers := {}
var shells := {}                   # number -> Shell
var loose: Array = []              # what no chest has room for yet: {"items", "fish"}
var journal := {}                  # who -> the answer to their last "put away"
var view: TidyView
var finder: TidyFinder
var work := ToyWork.new()
var toys := ToyView.new()
var _night := -1                   # whether it was night a moment ago: toys run down at dusk
var _old_toys := false             # a world from before toys slept: they get one free winding
var _ways := {}                    # piece ID -> where the lines that begin there lead
var _on := {}                      # chest -> the chests at the end of the lines that begin there
var _web_of := {}
var _webs: Array[Web] = []
var _near := {}                    # piece ID -> the pieces its lines go to
var _trees := {}                   # piece ID -> how to get from there to everywhere
var _nodes := {}                   # crab -> what it works at
var _beds := {}                    # toy -> the garden beds it looks after, or the planted tree
var _makers: Array[Base.Piece] = []        # machines with a sign: they keep making that
var _make_left := 2.0
var _soonest := 0.0                # when the next shell gets to its end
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
	work.tidy = self
	toys.tidy = self
	add_child(toys)
	for kind: String in BakeRules.MILLS:
		Works.join(kind, MillFace.new())
	base.piece_changed.connect(_changed)


func clear() -> void:
	for map: Dictionary in [lines, ends, gatherers, shells, journal, _web_of, _near, _trees, _nodes, _beds, _inbound, _wants, _links, _next_look, _since, _busy, _told, _asked, _ways, _on, made, used]:
		map.clear()
	work.clear()
	toys.clear()
	_night = -1
	_soonest = 0.0
	_old_toys = false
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
	_ways.clear()
	_on.clear()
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
	var taken := {}                      # kind of toy -> beds that have one already
	for crab: Base.Piece in gatherers.values():
		if not Toys.is_one(crab.kind):
			continue
		var mine := Toys.beds_at(crab.kind, beds, crab.pos, taken.get_or_add(crab.kind, {}), _old_toys or crab.data.get("plants", false))
		if not mine.is_empty():
			_beds[crab.id] = mine
			_nodes[crab.id] = -1
			for bed in mine:
				taken[crab.kind][bed.id] = true
		if crab.node != null and crab.parts.get("tool", "") != work_of(crab).tool and crab.kind == TidyData.CRAB:
			base._model.call_deferred(crab)           # a bed came or went: other scissors
	lines.clear()
	for id: int in _links:
		if _links[id] is not PackedInt32Array:
			continue
		for to: int in _links[id]:
			if to <= id or not ends.has(to) or lines.size() >= TidyData.MOST_LINES or lines.has(Vector2i(id, to)):
				continue
			if line_count(id) >= TidyData.LINES_PER_END or line_count(to) >= TidyData.LINES_PER_END or not span_ok(ends[id], ends[to], TidyData.MOVED):
				continue
			lines[Vector2i(id, to)] = lines.size()
			_near.get_or_add(id, []).append(to)
			_near.get_or_add(to, []).append(id)
			var way := int(ends[id].data.get("line_ways", {}).get(to, 0))
			if way != 0:
				_ways.get_or_add(id if way > 0 else to, []).append(to if way > 0 else id)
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
	if p.kind == TidyData.MOLE or Works.has(p):
		web.needy.append(p.id)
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


static func span_ok(a: Base.Piece, b: Base.Piece, more := 0.0) -> bool:
	var gap := TidyData.pin(a).distance_squared_to(TidyData.pin(b))
	return gap >= (0.2 if more <= 0.0 else 0.0001) and gap <= (TidyData.SPAN + more) * (TidyData.SPAN + more)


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


func bed_of(p: Base.Piece) -> Base.Piece:
	return _beds[p.id][0] if _beds.has(p.id) else null


func beds_of(p: Base.Piece) -> Array:
	return _beds.get(p.id, [])


## What this crab does where it stands.
func work_of(p: Base.Piece) -> Dictionary:
	return job_at(_beds[p.id][0]) if _beds.has(p.id) else TidyData.work_at(base.world.harvest, node_of(p))


## Beds, nests and fruit trees are picked when they're ripe. A palm or pine gives wood like a wild one.
static func job_at(bed: Base.Piece) -> Dictionary:
	if Garden.bed(bed.kind):
		return TidyData.TEND
	return TidyData.WORK[Trees.species(bed.kind)] if Trees.SECONDS.has(bed.kind) and not Orchard.is_tree(bed.kind) else TidyData.REAPS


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
	if p.kind == DeliveryData.CRATE and not DeliveryData.takes(item):
		return 0
	var after: Dictionary = p.data.get("items", {}).duplicate()
	var coming: Dictionary = _inbound.get(p.id, {})
	for other: String in coming:
		after[other] = int(after.get(other, 0)) + int(coming[other])
	return int(PackOrder.fit(after, {item: want}, Base.CHEST_SLOTS).get(item, 0))


## How many more of a thing a mole or a machine can use, counting what is on its way there.
func needs(p: Base.Piece, item: String) -> int:
	var coming: Dictionary = _inbound.get(p.id, {})
	if p.kind == TidyData.MOLE:
		var seeds: Dictionary = p.data.get("seeds", {})
		var seen: Array = p.parts.get("wishes", [-1.0, {}])       # it goes through its beds once a second, not for every thing in every chest
		if absf(Clock.now - float(seen[0])) >= 1.0:
			seen = [Clock.now, Toys.wishes(beds_of(p))]
			p.parts["wishes"] = seen
		var short := int(seen[1].get(item, 0)) - int(seeds.get(item, 0)) - int(coming.get(item, 0))
		return maxi(0, mini(short, Toys.SEEDS - held(seeds) - held(coming)))
	return maxi(0, Works.accepts(p, item) - held(coming))


## Where a thing from here goes along the lines: [piece, how many fit]. Whoever can use it comes
## first, then a chest with a sign for it, then one that has some already, else the emptiest.
## A piece of 0 means nobody takes it, or [0, the full one] when the right chest has no room.
func choose(from: int, item: String, n: int, above := -1) -> Array:
	var web: Web = _web_of.get(from)
	if web == null:
		return [0, 0]
	var tree := _tree(from)
	var near := INF
	var user := [0, 0]
	for id: int in web.needy:
		var fits := mini(n, needs(ends[id], item)) if id != from else 0
		if fits > 0 and float(tree[id][1]) < near:
			near = tree[id][1]
			user = [id, fits]
	if user[0] != 0:
		return user
	var full := 0
	for tier: Array in [[3, web.exact.get(item, [])], [2, web.kinds.get(PackOrder.kind_of(item), [])]]:
		if int(tier[0]) <= above:
			return [0, full]
		var best := _roomiest(tier[1], from, item, n, tree)
		if best[0] != 0:
			return best
		full = int(best[1]) if full == 0 else full
	if above >= 0 or full != 0:
		return [0, full]               # a full chest with the right sign is worth waiting for
	var last := web.open.filter(func(id: int) -> bool: return leads_to(id).is_empty())
	var found := _roomiest(last, from, item, n, tree)
	if found[0] == 0 and last.size() < web.open.size():
		var between := _roomiest(web.open.filter(func(id: int) -> bool: return not id in last), from, item, n, tree)
		return between if between[0] != 0 else found
	return found


## Among these chests the nearest that has some already, else the emptiest.
func _roomiest(ids: Array, from: int, item: String, n: int, tree: Dictionary) -> Array:
	var full := 0
	var best := 0
	var best_n := 0
	var best_far := INF
	for id: int in ids:
		if id == from:
			continue
		var p: Base.Piece = ends[id]
		var fits := space(p, item, n)
		if fits <= 0:
			full = id if full == 0 else full
			continue
		var inside: Dictionary = p.data.get("items", {})
		var far: float = tree[id][1]
		if not inside.has(item) and not _inbound.get(id, {}).has(item):
			far += 1000.0 * (1 + Save.slots_used(inside))
		if far < best_far:
			best = id
			best_n = fits
			best_far = far
	return [best, best_n] if best != 0 else [0, full]


## A line from one chest to another takes everything along: the chests at its end. None when it
## leads round in a circle.
func leads_to(id: int) -> Array:
	if not _on.has(id):
		var ahead := _reach(id)
		_on[id] = ahead.filter(func(to: int) -> bool: return Base.is_store(ends[to].kind) and not id in _reach(to))
	return _on[id]


func _reach(id: int) -> Array:
	var seen: Array = []
	var todo: Array = [id]
	while not todo.is_empty():
		for to: int in _ways.get(todo.pop_back(), []):
			if not to in seen:
				seen.append(to)
				todo.append(to)
	return seen


## For things without a sign anywhere, out of a chest whose line leads on.
func _onward(id: int, item: String, n: int) -> Array:
	var ahead := leads_to(id)
	if ahead.is_empty():
		return [0, 0]
	var last := ahead.filter(func(to: int) -> bool: return leads_to(to).is_empty() and wish(ends[to], item) >= 0)
	return _roomiest(last, id, item, n, _tree(id))


# ------------------------------------------------------------------ the host's slow tick

func tick(delta: float) -> void:
	_elapsed += delta
	_left -= delta
	if Clock.now >= _soonest and not _dirty:
		_arrivals()                      # right when a shell gets there, or the chest answers late
	if _left > 0.0:
		return
	_left += STEP
	fresh()
	_dusk()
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


## In the evening every toy runs down, and stays so until somebody winds it up.
func _dusk() -> void:
	if _old_toys:
		_old_toys = false
		for p: Base.Piece in gatherers.values():
			if p.kind == TidyData.CRAB:
				p.data["wound"] = Toys.until_evening()
				if _beds.has(p.id):
					p.data["plants"] = true
	var night := int(Clock.is_night())
	if night == 1 and _night == 0:
		for p: Base.Piece in gatherers.values():
			if Toys.is_one(p.kind) and Toys.wound(p):
				p.data["wound"] = 0.0
	_night = night


## Everybody slept, and so did the toys. What sank into a cradle is where it belongs.
func fast_forward(seconds: float) -> void:
	fresh()
	var left := seconds
	while left > 0.0:
		var span := minf(left, 30.0)
		left -= span
		for p: Base.Piece in gatherers.values():
			if not Toys.is_one(p.kind):
				gather(p, span, true)
		_departures(true)
		_keep_making()


static func held(items: Dictionary) -> int:
	var n := 0
	for item: Variant in items:
		n += int(items[item])
	return n


## One gatherer, one stretch of time. Its pace is told so everyone sees it work or wait.
func gather(p: Base.Piece, seconds: float, _quiet := false) -> void:
	var d := p.data
	var out: Dictionary = d.get_or_add("out", {})
	var room: int = TidyData.BASKET[p.kind] - held(out)
	var pace := Pace.SLOW
	var speed := 1.0
	var each := TidyData.CRADLE_SECONDS
	var node := -1
	var bed := bed_of(p)
	if Toys.is_one(p.kind):
		pace = _awake(p, seconds)
		if pace == Pace.ASLEEP:
			work.drop(p)
			_pace(p, pace)
			return
		if p.kind != TidyData.CRAB or bed != null and Garden.bed(bed.kind):
			work.step(p)
			_pace(p, Pace.FULL if p.kind == TidyData.CRAB and held(out) >= TidyData.BASKET[p.kind] else pace)
			return
		node = node_of(p)
		each = work_of(p).seconds
		speed = TidyData.DIG_PACE
	else:
		speed = 1.0 + TidyData.RAIN * Weather.intensity(Clock.now)
	var reaps := bed != null and job_at(bed) == TidyData.REAPS
	if room <= 0:
		pace = Pace.FULL
	elif node >= 0 and not base.world.harvest.is_there(node) or bed != null and not reaps and Trees.stage(bed) < 3:
		pace = Pace.AWAY                 # somebody took it by hand; it grows back
	var made_some := false
	if reaps and pace != Pace.FULL:
		# A nest or a fruit tree has its own pace: whatever is ripe now, one at a time.
		d["work"] = float(d.get("work", 0.0)) + seconds / each
		while float(d.work) >= 1.0:
			d.work = float(d.work) - 1.0
			if held(out) >= TidyData.BASKET[p.kind] or not _reap(bed, out):
				d.work = 0.0
				pace = Pace.AWAY
				break
			made_some = true
		if not made_some and int(d.get("pace", Pace.AWAY)) == Pace.AWAY:
			pace = Pace.AWAY              # nothing ripe yet
	elif pace not in [Pace.FULL, Pace.AWAY]:
		d["work"] = float(d.get("work", 0.0)) + seconds * speed * Rules.much("growth") / each
		while float(d.work) >= 1.0 and room > 0:
			d.work = float(d.work) - 1.0
			room -= 1
			var item := _dug(p, node)
			came({item: 1})
			out[item] = int(out.get(item, 0)) + 1
			made_some = true
		if room <= 0:
			d.work = 0.0
	_pace(p, pace, made_some)


## Whether a toy is awake, and what on: its spring or sparks. By day sparks save the winding.
func _awake(p: Base.Piece, seconds: float) -> Pace:
	if Clock.is_night():
		return Pace.ASLEEP
	var want := float(TidyData.POWER.draw) * seconds
	if Power.take(p.id, want) > want * 0.4:
		return Pace.SPARKS
	if not Toys.wound(p):
		return Pace.ASLEEP
	p.data["wound"] = maxf(0.0, float(p.data.wound) - seconds)
	return Pace.WOUND


## A grid that flickers doesn't make a toy stutter, or the wire busy.
func _pace(p: Base.Piece, pace: Pace, now := false) -> void:
	if now or int(p.data.get("pace", -1)) != pace and _elapsed - float(_told.get(p.id, -9.0)) > 2.5:
		p.data["pace"] = pace
		_told[p.id] = _elapsed
		base._tell(p)


## An egg out of a nest, or an apple off a tree.
func _reap(bed: Base.Piece, out: Dictionary) -> bool:
	var item := ""
	if bed.kind == "duck_house" and int(bed.data.get("eggs", 0)) > 0:
		bed.data["eggs"] = int(bed.data.eggs) - 1
		item = "egg"
	elif Orchard.is_tree(bed.kind) and Orchard.fruit_on(bed) > 0:
		bed.data["fruit"] = int(bed.data.fruit) - 1
		item = Orchard.FRUIT[bed.kind]
	if item.is_empty():
		return false
	came({item: 1})
	out[item] = int(out.get(item, 0)) + 1
	base._tell(bed)
	return true


## Everything the toys and the cradle ever took out of the world or put back into it, so a test
## can count that nothing is lost or doubled on the way.
var made := {}
var used := {}

func came(items: Dictionary) -> void:
	for item: String in items:
		made[item] = int(made.get(item, 0)) + int(items[item])


func went(items: Dictionary) -> void:
	for item: String in items:
		used[item] = int(used.get(item, 0)) + int(items[item])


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
	var faced := not store and Works.has(p)          # the mill, a jam pot: they know themselves what's done
	var from: Dictionary = Works.out(p) if faced else p.data.get("items" if store else "out", {})
	if from.is_empty():
		_since.erase(p.id)
		return false
	if p.kind in TidyData.GATHERERS and not at_once and held(from) < 4:
		if _elapsed - float(_since.get_or_add(p.id, _elapsed)) < PATIENCE:
			return false
	for item: Variant in from:
		if not carries(item):
			continue
		var n := mini(LOAD, int(from[item]))
		var found := choose(p.id, item, n, maxi(wish(p, item), 0) if store else -1)
		if store and found[0] == 0 and found[1] == 0 and wish(p, item) <= 0:
			found = _onward(p.id, item, n)
		if found[0] == 0 and found[1] != 0 and not at_once and (not store or not leads_to(p.id).is_empty()) and not _inbound.has(found[1]):
			found = [found[1], n]          # one basket goes and waits at the full chest, where one sees it
		if found[0] == 0:
			continue
		n = found[1]
		if faced:
			n = Works.take(p, item, n)
			if n <= 0:
				continue
		else:
			from[item] = int(from[item]) - n
			if from[item] <= 0:
				from.erase(item)
		if store:
			PackOrder.settle_chest(p)
		_since.erase(p.id)
		if at_once:
			var over := _put(ends[found[0]], {item: n})
			if not over.is_empty():
				loose.append({"items": over, "fish": [], "at": TidyData.pin(p), "to": found[0], "from": p.id})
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
	_soonest = minf(_soonest, shell.ends)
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
	_soonest = INF
	for n: int in shells.keys():
		var shell: Shell = shells.get(n)
		if shell == null or shell.ends > Clock.now:
			_soonest = minf(_soonest, shell.ends) if shell != null else _soonest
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
		shell.brought = shell.items
		shell.items = _put(to, shell.items)
		base._tell(to)
		if shell.items.is_empty() and shell.fish.is_empty():
			_arrived.rpc(n)
			shells.erase(n)
			continue
		# Somebody filled the chest meanwhile: on to another, or wait here for room.
		var moved := false
		for item: String in shell.items.keys():
			var found := choose(to.id, item, int(shell.items[item]), 1 if wish(to, item) > 0 else -1)
			if found[0] == 0 and Base.is_store(to.kind) and wish(to, item) <= 0:
				found = _onward(to.id, item, int(shell.items[item]))
			if found[0] != 0:
				_send(to.id, found[0], {item: found[1]}, [])
				shell.items[item] = int(shell.items[item]) - int(found[1])
				if shell.items[item] <= 0:
					shell.items.erase(item)
				moved = true
		if shell.items.is_empty() and shell.fish.is_empty():
			_arrived.rpc(n)
			shells.erase(n)
			continue
		shell.ends = Clock.now + 4.0
		_soonest = minf(_soonest, shell.ends)
		_expect(shell, 1)
		if not shell.waits or moved:
			shell.waits = true
			_went.rpc(n, _card(shell))


## Puts things in a chest, a machine or a mole's tub and gives back what didn't fit.
func _put(p: Base.Piece, items: Dictionary) -> Dictionary:
	if items.is_empty():
		return items
	if p.kind == TidyData.MOLE or Works.has(p) and not Base.is_store(p.kind):
		var over := {}
		for item: String in items:
			var n := mini(int(items[item]), needs(p, item))
			if n > 0 and p.kind == TidyData.MOLE:
				var seeds: Dictionary = p.data.get_or_add("seeds", {})
				seeds[item] = int(seeds.get(item, 0)) + n
			elif n > 0:
				n = Works.put(p, item, n)
			if int(items[item]) > n:
				over[item] = int(items[item]) - n
		return over
	if not Base.is_store(p.kind):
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
		elif not shell.items.is_empty() and from.kind != TidyData.POST and not Works.has(from):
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
		_no(peer, with, "It's gone")
		return
	base.world.deeds.acted(peer)
	if not _close(who, p) or not who.local and base.power.limited(peer, what, 0.12):
		_no(peer, with, "Come closer" if not _close(who, p) else "Give it a moment")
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
			if Toys.is_one(p.kind):
				_wind(p, who)                   # whoever empties the basket gives the key a turn
			if not got.is_empty():
				base._give.rpc_id(peer, got)
		"gather_wind":
			if not Toys.is_one(p.kind):
				return
			_wind(p, who)
		"toy_pet":
			if Toys.is_one(p.kind) and (who.local or not base.power.limited(peer, "pet a toy", 0.8)):
				_petted.rpc(p.id, peer)
			return
		"toy_seeds":
			var why := _feed(p, with)
			base._use_answer.rpc_id(peer, int(with.receipt) if with.get("receipt") is int else 0, why)
			if why:
				return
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


## Refused before anything happened: what somebody sent along goes back into their pack.
func _no(peer: int, with: Dictionary, why: String) -> void:
	if with.get("receipt") is int:
		base._use_answer.rpc_id(peer, int(with.receipt), why)
	else:
		base._refund.rpc_id(peer, {}, why)


func _wind(p: Base.Piece, who: Player) -> void:
	p.data["wound"] = Toys.until_evening()
	p.data["by"] = Net.name_of(who.id).left(16)
	_wound_up.rpc(p.id, who.id)


## Seeds into the mole's tub, out of somebody's paws. All of them or none.
func _feed(p: Base.Piece, with: Dictionary) -> String:
	var item: Variant = with.get("item")
	var n: Variant = with.get("n")
	if p.kind != TidyData.MOLE or item is not String or n is not int or n <= 0 or n > Toys.SEEDS or not Toys.is_seed(item):
		return "It only takes seeds"
	var seeds: Dictionary = p.data.get_or_add("seeds", {})
	if held(seeds) + n > Toys.SEEDS:
		return "There's no room for more seeds"
	seeds[item] = int(seeds.get(item, 0)) + n
	return ""


static func _close(who: Player, p: Base.Piece) -> bool:
	return not who.asleep and not who.frozen and who.eye().distance_squared_to(p.pos + Vector3.UP * 0.5) <= TAKE_REACH * TAKE_REACH


static func good_sign(sign: String) -> bool:
	if sign.begins_with("kind:"):
		var n := sign.trim_prefix("kind:")
		return n.is_valid_int() and n.to_int() >= 0 and n.to_int() < PackOrder.KIND_WORDS.size()
	return sign.is_empty() or sign.length() <= 64 and carries(sign)


@rpc("authority", "reliable", "call_local")
func _wound_up(id: int, by: int) -> void:
	toys.wound(id, by)


@rpc("authority", "unreliable", "call_local")
func _petted(id: int, by: int) -> void:
	toys.petted(id, by)


## Where a toy is off to, and what came of it.
func tell_toy(id: int, act: ToyWork.Act, job: Dictionary) -> void:
	_toy.rpc(id, act, job)


@rpc("authority", "reliable", "call_local")
func _toy(id: int, act: int, job: Dictionary) -> void:
	toys.act(id, act, job)


# Lines, hung like the spark cable: click one end, click the other

func line_why(a: int, b: int) -> String:
	fresh()
	var first: Base.Piece = ends.get(a)
	var last: Base.Piece = ends.get(b)
	if first == null or last == null:
		return NO_END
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
	if rpc_id(1, &"_line", line.x, line.y, remove, pay[0], pay[1], 1 if a < b else -1) != OK:
		Save.give(pay[0])
		return "Could not reach the host"
	return ""


@rpc("any_peer", "reliable", "call_local")
func _line(a: int, b: int, remove: bool, paid: Dictionary, from: Dictionary, way: int) -> void:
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
	var ways: Dictionary = first.data.get_or_add("line_ways", {})        # from the end that was clicked first
	if remove:
		cost = _line_cost(line)
		links.remove_at(links.find(b))
		costs.erase(b)
		ways.erase(b)
	else:
		links.append(b)
		costs[b] = cost
		ways[b] = -1 if way < 0 else 1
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
	if base.pieces.has(id):
		Toys.add_refund(base.pieces[id], cost)          # a mole's seeds come along too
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
	work.forget(piece.id)
	toys.forget(piece.id)
	for id: int in _near.get(piece.id, []):
		var p: Base.Piece = base.pieces.get(id)
		var links: PackedInt32Array = p.data.get("line_links", PackedInt32Array()) if p != null else PackedInt32Array()
		var i := links.find(piece.id)
		if i >= 0:
			links.remove_at(i)
			p.data["line_links"] = links
			for about: String in ["line_costs", "line_ways"]:
				if p.data.has(about):
					p.data[about].erase(piece.id)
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
	return {"shells": list, "loose": loose, "journal": journal, "toys": true}


## After the pieces are in: whatever was on its way is on its way again.
func load_saved(data: Dictionary) -> void:
	journal = data.get("journal", {})
	_old_toys = not data.get("toys", false)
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
	_soonest = 0.0
	_dirty = true


## The clock was set to other day lengths: shells stay where they are on their line.
func shift_times(by: float) -> void:
	for s: Shell in shells.values():
		s.born += by
		s.ends += by
	work.shift(by)
	_soonest = 0.0
	view.shells_changed()
