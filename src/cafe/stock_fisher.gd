class_name StockFisher
extends RefCounted
## A neighbour with a rod. They sit down by the water with a bucket, cast, wait, nod off, pull
## something out and look proud. When the bucket is full they carry it to the icebox, where the
## fish lie cleaned: food for the kitchen, nothing you could sell at the shop. The host decides
## what bites and when; every cast is one message with times on the shared clock, and everybody
## plays it from there.
##
##   row.bucket   the kinds in the bucket, kept with their job, so it's never lost
##   c.line       {spot, face, float, seat, cast, bite, up, done, fish, kilos, bucket, rod, trouble}

const CAST := 1.5                  # seconds from the swing to the plop
const PULL := 2.4                  # from the bite to the fish in the air
const PROUD := 3.6                 # and then a look at it
const SOONEST := 24.0
const POUR := 1.6
const CHECK := 1.0
const TALK_EVERY := 34.0

var stock: CafeStock
var spots := StockSpots.new()
var _rng := RandomNumberGenerator.new()
var _talk := 20.0
var _reply := []                   # [seconds, home, words]


func reset() -> void:
	spots.forget()
	_reply = []
	_rng.randomize()


static func talent(who: String) -> bool:
	return who in StockData.ANGLERS


func _row(c: Dictionary) -> Dictionary:
	return stock.cafe.places[c.place].staff[c.home]


func _bucket(row: Dictionary) -> Array:
	return row.get_or_add("bucket", [])


static func room_in(row: Dictionary) -> int:
	return int(StockData.BUCKET.get(row.get("tool", ""), 4))


# ------------------------------------------------------------------ the host, four times a second

func tick(delta: float) -> void:
	if not _reply.is_empty():
		_reply[0] -= delta
		if _reply[0] <= 0.0:
			if stock.cafe.staff.crew.has(_reply[1]):
				stock.cafe._says.rpc(0, _reply[1], _reply[2])
			_reply = []
		return
	_talk -= delta
	if _talk > 0.0:
		return
	_talk = TALK_EVERY * _rng.randf_range(0.7, 1.4)
	var sat: Array = stock.cafe.staff.crew.values().filter(func(c: Dictionary) -> bool: return c.job == StockData.JOB and c.step == "fish")
	for a: Dictionary in sat:
		for b: Dictionary in sat:
			if int(a.home) != int(b.home) and a.line.spot.distance_to(b.line.spot) < 4.0:
				var lines: Array = StockData.CHATTER[_rng.randi() % StockData.CHATTER.size()]
				stock.cafe._says.rpc(0, a.home, lines[0])
				_reply = [3.2, b.home, lines[1]]
				return


func work(c: Dictionary, s: CafeSite, delta: float) -> void:
	var staff := stock.cafe.staff
	var row := _row(c)
	var rec: Dictionary = stock.cafe.places[c.place]
	var late: bool = not rec.open or Clock.part() > StockData.PACK_UP + CafeData.lights_out(stock.cafe.world) - CafeData.LIGHTS_OUT or Clock.part() < CafeData.OPENS
	match String(c.step):
		"":
			if c.t < 0.5:
				return
			if (late or _bucket(row).size() >= room_in(row) or c.get("early", false)) and not _bucket(row).is_empty() and _bring(c, s, row):
				return
			c.erase("early")
			if late or _bucket(row).size() >= room_in(row):
				_wait_here(c, s)
				return
			_find_spot(c, s, row)
		"to_spot":
			c.check = float(c.get("check", 0.0)) - delta
			if not staff._there(c):
				if c.check <= 0.0:
					c.check = CHECK
					if not spots.stands(c.spot):
						_lose_spot(c)
				return
			if c.t < 0.3:
				return
			if not spots.vacant(c.spot, _others(c)):
				_leave_spot(c)                       # somebody was quicker
				return
			_sit(c)
			_cast(c, s, row)
			staff._next(c, "fish")
		"fish":
			_fish(c, s, row, delta, late)
		"to_box":
			if staff._there(c) and c.t > 0.4:
				staff._set_act(c, "pour", [])
				staff._next(c, "pour")
		"pour":
			if c.t > POUR:
				_pour(c, s, row)
				staff._set_act(c, "", [])
				_tell(c, {"bucket": _bucket(row), "rod": row.tool})
				staff._next(c, "")


func _others(c: Dictionary) -> Array:
	var out: Array = []
	for o: Dictionary in stock.cafe.staff.crew.values():
		if int(o.home) != int(c.home) and o.has("spot"):
			out.append(o.spot)
	return out


func _find_spot(c: Dictionary, s: CafeSite, row: Dictionary) -> void:
	var staff := stock.cafe.staff
	# Asked now and then: the place by the water may be free in a moment.
	if Clock.now < float(c.get("again", -1.0)) and float(c.again) - Clock.now < 6.0:
		_wait_here(c, s)
		return
	var spot := spots.pick(s, s.layout, staff._at(c), _others(c))
	if spot.has("wait"):
		return
	if spot.is_empty():
		c["again"] = Clock.now + 5.0
		_trouble(c, "pool" if s.under else "spot")
		_wait_here(c, s)
		return
	if not staff._walk(c, spot.at, spot.face):
		spot["no_way"] = true
		return
	c["spot"] = spot
	_trouble(c, "")
	staff._set_act(c, "", [])
	_tell(c, {"bucket": _bucket(row), "rod": row.tool})
	staff._next(c, "to_spot")


## Down on the planks with their feet over the edge, or on the chair.
func _sit(c: Dictionary) -> void:
	var spot: Dictionary = c.spot
	var plan := NeighbourPose.still(spot.at, NeighbourPose.SIT if int(spot.seat) > 0 else NeighbourPose.FISH, spot.seat, spot.face)
	if int(spot.seat) > 0:
		plan["rest"] = spot.rest
	plan["stock"] = true
	stock.cafe.world.neighbours._set_plan(c.home, plan)


func _leave_spot(c: Dictionary) -> void:
	c.erase("spot")
	_tell(c, {"bucket": _bucket(_row(c)), "rod": _row(c).tool})
	stock.cafe.staff._next(c, "")


func _lose_spot(c: Dictionary) -> void:
	stock.cafe._says.rpc(0, c.home, StockData.GONE_SPOT)
	_leave_spot(c)


## Out of the way with a full bucket, or with nothing to do: near the kitchen, looking at the room.
func _wait_here(c: Dictionary, s: CafeSite) -> void:
	c.erase("spot")
	var post := s.before(s.sign_piece, 1.25, 0.9)
	if not post.is_finite():
		post = s.beside(s.sign_piece, stock.cafe.staff._at(c))
	stock.cafe.staff._idle(c, post, post - s.sign_piece.pos)


func _tell(c: Dictionary, line: Dictionary) -> void:
	line["trouble"] = c.get("trouble", "")
	if c.get("line", {}) != line:
		c["line"] = line
		stock.cafe.staff._tell(c)


## What's wrong, said once and shown on the sign until it's put right. "" is nothing.
func _trouble(c: Dictionary, what: String) -> void:
	if c.get("trouble", "") == what:
		return
	c["trouble"] = what
	var words: String = {"spot": StockData.NO_SPOT, "pool": StockData.NO_POOL, "box": StockData.NO_BOX, "full": StockData.FULL_BOX}.get(what, "")
	if not words.is_empty():
		stock.cafe._says.rpc(0, c.home, words)
	var line: Dictionary = c.get("line", {}).duplicate()
	line["trouble"] = what
	_tell(c, line)


# ------------------------------------------------------------------ on the line

func _cast(c: Dictionary, s: CafeSite, row: Dictionary) -> void:
	var spot: Dictionary = c.spot
	var kind := _bites(spot, s, row)
	var lvl := CafeStaff.level(row)
	var gap: float = StockData.BITE * (1.0 - StockData.BITE_LEVEL * lvl) * _rng.randf_range(1.0 - StockData.BITE_SPREAD, 1.0 + StockData.BITE_SPREAD)
	if kind >= 0:
		# The better the fish, the longer it thinks about it.
		gap *= clampf(0.85 + CafeMenu.value_of("catch:" + str(FishDB.get_species(kind).id)) / 45.0, 0.9, 1.8)
	if stock.cafe.world.weather.is_raining() and spot.kind != "pool":
		gap *= 0.82
	gap /= stock.cafe.world.base.deck.bite_rate(spot.float, 0.0)          # a bait hut helps them too, and they don't use it up
	var now := Clock.now
	var bite := now + CAST + maxf(SOONEST, gap)
	var weight: Vector2 = FishDB.get_species(maxi(kind, 0)).weight
	# Nice ones, never the biggest of their kind: those are for you.
	var kilos := snappedf(lerpf(weight.x, weight.y, _rng.randf_range(0.12, 0.62)), 0.1)
	_tell(c, {"spot": spot.at, "face": spot.face, "float": spot.float, "seat": spot.seat, "pool": spot.kind == "pool", "back": spot.get("back", false), "cast": now, "bite": bite, "up": bite + PULL,
		"done": bite + PULL + PROUD, "fish": kind, "kilos": kilos, "bucket": _bucket(row).duplicate(), "rod": row.tool})


## The kinds that live where this line reaches, by the same table as yours, and how likely each is.
## What the kitchen asks for comes first. Nothing rare, and not today's wish of the shop.
func chances(spot: Dictionary, s: CafeSite, rod: String) -> Dictionary:
	var deepest := minf(float(StockData.REACH[rod]), float(spot.deep) - 0.5)
	var pool := -float(spot.float.y) if spot.kind == "pool" else 0.0          # the line begins down there
	return kinds(deepest, pool, float(StockData.DEAREST[rod]), stock.asked_for(s.sign_piece.id, s))


func kinds(deepest: float, pool: float, dearest: float, asked: Dictionary) -> Dictionary:
	var world := stock.cafe.world
	var wish := ShopDay.wanted(world)
	var out := {}
	for i in FishDB.LIST.size():
		var f := FishDB.get_species(i)
		if f.get("glow", false) or f.get("cave", false) or f.has("isle") or f.has("zone") or f.get("festival", false) or int(f.count) <= 0 or i == wish:
			continue
		if f.value.y > dearest:
			continue
		var fits := false
		for k in 9:
			fits = fits or world.shoal.wants(i, pool + lerpf(1.0, maxf(1.0, deepest), k / 8.0), false)
		if not fits:
			continue
		var much := sqrt(float(f.count))
		if Seasons.fish_pull(f.id) > 0.0:
			much *= 1.6
		if f.get("act", "") == "night":
			much *= 1.5 if Clock.part() > 0.55 else 0.6
		if asked.has("catch:" + str(f.id)):
			much *= 5.0
		out[i] = much
	return out


func _bites(spot: Dictionary, s: CafeSite, row: Dictionary) -> int:
	var able := chances(spot, s, row.tool)
	var sum := 0.0
	for i: int in able:
		sum += able[i]
	var pick := _rng.randf() * sum
	for i: int in able:
		pick -= able[i]
		if pick <= 0.0:
			return i
	return -1                          # only what we'd never keep: they try again


func _fish(c: Dictionary, s: CafeSite, row: Dictionary, delta: float, late: bool) -> void:
	var line: Dictionary = c.line
	if not line.has("cast"):
		_leave_spot(c)
		return
	c.check = float(c.get("check", 0.0)) - delta
	if c.check <= 0.0:
		c.check = CHECK
		if not spots.stands(c.spot):
			_lose_spot(c)
			return
	var now := Clock.now
	if now < float(line.cast) - 1.0 or float(line.bite) - now > StockData.BITE * 2.5:
		_cast(c, s, row)                         # the clock was put back
		return
	# Time to go home: the line comes in empty, unless something is on it.
	if late and now < float(line.bite):
		_pack_up(c)
		return
	if now >= float(line.up) and not c.get("shown", false):
		c["shown"] = true
		if int(line.fish) >= 0:
			var asked: bool = stock.asked_for(c.place, s).has("catch:" + str(FishDB.get_species(line.fish).id))
			var first: bool = int(row.get("fished", 0)) != Clock.day()
			row["fished"] = Clock.day()
			stock.cafe._says.rpc(0, c.home, StockData.CAUGHT_FIRST if first else (StockData.WANTED_ONE if asked else CafeWords.pick(StockData.CAUGHT, int(now))))
	if now < float(line.done):
		return
	c.erase("shown")
	if int(line.fish) >= 0:
		_bucket(row).append(str(FishDB.get_species(line.fish).id))
		row["caught"] = int(row.get("caught", 0)) + 1
		stock.cafe.staff._practice(row)
	if late or _bucket(row).size() >= room_in(row) or _bucket(row).size() >= 2 and missed(_bucket(row), s):
		c["early"] = true
		_pack_up(c)
	else:
		_cast(c, s, row)


## Is the kitchen out of something that's in this bucket? Then it goes now, not when it's full.
func missed(bucket: Array, s: CafeSite) -> bool:
	var likes := StockNeeds.likes(stock.cafe.places[s.sign_piece.id].menu)
	var have := StockNeeds.stock(s)
	return bucket.any(func(id: String) -> bool: return likes.has("catch:" + id) and int(have.get("catch:" + id, 0)) == 0) and StockNeeds.fish_box(s) != null


## Up from the edge. The bucket comes along.
func _pack_up(c: Dictionary) -> void:
	c.erase("shown")
	stock.cafe.world.neighbours._set_plan(c.home, NeighbourPose.still(c.spot.at, NeighbourPose.WAIT, 0, c.spot.face))
	_leave_spot(c)


# ------------------------------------------------------------------ the icebox

func _bring(c: Dictionary, s: CafeSite, row: Dictionary) -> bool:
	var staff := stock.cafe.staff
	if Clock.now < float(c.get("again", -1.0)) and float(c.again) - Clock.now < 6.0:
		return false
	var box := StockNeeds.fish_box(s, Cookbook.chopped("catch:" + str(_bucket(row)[0])))
	if box == null:
		c["again"] = Clock.now + 4.0
		_trouble(c, "full" if StockNeeds.fish_box(s) != null else "box")
		return false
	_trouble(c, "")
	if not staff._go_to(c, s, box, box.pos):
		c["again"] = Clock.now + 4.0
		return false
	c.task = {"box": box.id}
	staff._set_act(c, "carry", [])
	staff._next(c, "to_box")
	return true


## Cleaned and laid on ice, as when you do it. What doesn't fit stays in the bucket.
func _pour(c: Dictionary, s: CafeSite, row: Dictionary) -> void:
	c.task = {}
	var left: Array = []
	var put := 0
	for id: String in _bucket(row):
		var item := Cookbook.chopped("catch:" + id)
		if not Items.LIST.has(item):
			continue                         # a mod's fish that's gone
		if stock.store(s, item, StockNeeds.fish_box(s, item)):
			put += 1
		else:
			left.append(id)
	row["bucket"] = left
	if put > 0:
		stock.view_plop(c.home)
		if _rng.randf() < 0.6:
			stock.cafe._says.rpc(0, c.home, CafeWords.pick(StockData.DELIVERED, int(Clock.now)))


## Let go, or moved away: what's in the bucket goes in the icebox, or waits by the till.
func leaves(id: int, row: Dictionary) -> void:
	var s := stock.cafe.site(id)
	var rec: Dictionary = stock.cafe.places[id]
	for one: String in row.get("bucket", []):
		var item := Cookbook.chopped("catch:" + one)
		if Items.LIST.has(item) and (s == null or not stock.store(s, item, StockNeeds.fish_box(s, item))):
			rec.returns[item] = int(rec.returns.get(item, 0)) + 1
	row.erase("bucket")


## Somebody says hello: they stay where they sit, and look round.
func stays(c: Dictionary) -> bool:
	return c.job == StockData.JOB and c.step in ["fish", "pour"]
