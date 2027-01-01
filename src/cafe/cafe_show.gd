class_name CafeShow
extends Node3D
## The dinner show. Somebody stands on the little stage and plays one of the instruments from
## src/play/, and the rest happens by itself: the curtain opens, the lamps come up, the room gets a
## little darker, guests turn round, tap a foot, stay a while and tip more. The instruments know
## nothing of it. Who plays on a stage is read from the band on every computer, so nothing is sent
## for that and somebody who joins halfway sees an open curtain. The host counts who listened.
##
##   _on      stage id -> {since, last, keys, best}        host: a show that is going on
##   heard    visit id -> {t, keys, best, paid}            host: how long a guest listened, and to whom
##   act      a neighbour who gets up to play: {stage, home, item, song, since, until}

const KIND := "cafe_stage"
const PIECES := {
	"cafe_stage": {"name": "Little stage", "tab": "Home", "slot": "free", "cost": {"plank": 12, "fibre": 12, "copper": 2, "glass": 2}, "size": Vector3(2.68, 2.44, 2.68), "dry": true,
		"about": "Stand on it and play an instrument. Your guests turn round, stay longer and tip more"},
}
const SHELLS := 2                   # a restaurant with this many earns it
const ABOARD := "It's wider than her deck. Put it ashore"

const STEP := 0.25
const ON := 1.24                    # this close to the middle is on the stage
const ALONG := 4.4                  # friends down here play along
const HEARS := 13.0                 # guests this close listen
const HEAD := 0.95                  # a head goes round this far by itself
const BREATH := 1.8                 # a pause this short is still the same show
const SHORT := 6.0                  # nobody claps for less
const LISTENED := 12.0              # seconds that are worth a coin
const STAYS := 48.0                 # how much longer somebody who has eaten stays for it
const CLAP := 3.4

const SHARE := 0.15                 # of what their dish cost, for one who plays
const SHARE_MORE := 0.05            # and for each other instrument
const TIP_MOST := 10
const HAT_MOST := 40                # coins that fit in the hat, for the eye
const PARTY_MORE := 1.15            # a party that was played for leaves this much more

## A neighbour gets up in the evening, every third day.
const ACT_FROM := 0.50
const ACT_TO := 0.63
const ACT_DAYS := 3
const ACT_LONG := 38.0
const MUSICAL := {"kip": PlayThings.RATTLE, "wisp": PlayThings.FLUTE, "sol": PlayThings.GUITAR, "nell": PlayThings.RATTLE, "tansy": PlayThings.DRUM, "dune": PlayThings.GUITAR, "reed": PlayThings.FLUTE, "mica": PlayThings.DRUM, "fig": PlayThings.GUITAR, "vesper": PlayThings.FLUTE}

# What people say. About a thing, short, and nobody is cross.
const STARTS := ["Is that a drum? My spoon's moving.", "Move your head. I can't see the stage.", "Somebody's playing. Is it for us?"]
const PICKED := ["That one was new. Do it again.", "I liked the wrong one best.", "Was that a B? I had a dog called B.", "That's not how it goes. It's nicer."]
const AFTER := ["Is there another one?", "My foot's asleep. The other one danced.", "I clapped in the soup.", "Can you play the boat one?"]
const BAND := ["There's more of them now. Good.", "Two of them. Who's in charge?"]
const ACTS := ["I'll do the short one. My soup's cold.", "I know one song. It's this one.", "Can somebody hold my spoon?"]
const PARTY_ASK := "There's a stage. Can anybody play?"
const PARTY_LIVE := "Leave the records. We've got a real one."
const HOW := "Stand on it and play. Guests stay longer and tip more"
const FIRST_FLUTE := "Stand on it and play. A reed flute is made by hand, from 3 fibre"

var cafe: Cafe
var act := {}
var heard := {}
var _on := {}
var _claps := {}                    # stage id -> Clock.now until which people clap
var _tick := 0.0
var _said := {}                     # "place what" -> Clock.now
var _acted := {}                    # stage id -> day somebody got up
var _played_for := false            # the party that's here was played for

# On this computer.
var _open := {}                     # stage id -> {open, lit, level, beat, light, stars, node}
var _clapping := {}                 # visit id -> until
var _turned := {}                   # visit id -> {on, body, to}: how far the head and the body are round
var _dim := 0.0
var _acting := 0                    # key of the neighbour we put in the band


func _ready() -> void:
	process_priority = 64                # after the paws of everybody else


func reset() -> void:
	_stop_act()
	act = {}
	heard.clear()
	_on.clear()
	_claps.clear()
	_said.clear()
	_acted.clear()
	_played_for = false
	for row: Dictionary in _open.values():
		for part: String in ["light", "stars", "lanterns"]:
			if is_instance_valid(row.get(part)):
				row[part].queue_free()
	_open.clear()
	_clapping.clear()
	_turned.clear()
	_dim = 0.0


func send_to(peer: int) -> void:
	if not act.is_empty():
		_act.rpc_id(peer, act)


# ------------------------------------------------------------------ who plays

func stages() -> Array:
	cafe.world.neighbours.rooms.index()
	return cafe.world.neighbours.rooms.kinds.get(KIND, [])


## The stage of a restaurant, null without one.
func stage_of(place: int) -> Base.Piece:
	for p: Base.Piece in stages():
		if cafe.place_of(p) == place:
			return p
	return null


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _over(p: Base.Piece, at: Vector3) -> bool:
	return at.is_finite() and _flat(at, p.pos) < ON and at.y > p.pos.y - 0.3 and at.y < p.pos.y + 1.5


## Everybody who plays on this stage, and friends below it in the same song. Empty when nobody is up there.
func players_on(p: Base.Piece) -> Array:
	var band := cafe.world.play.band
	var lead: Band.Player_ = null
	for it: Band.Player_ in band.on.values():
		if _over(p, band.where(it)) and (lead == null or it.began < lead.began):
			lead = it
	if lead == null:
		return []
	return band.on.values().filter(func(it: Band.Player_) -> bool:
		return it == lead or not Jukebox.is_key(it.key) and it.song == lead.song and it.since == lead.since and band.where(it).distance_to(p.pos) < ALONG)


## Different instruments at once: one is a song, four are a band.
static func level_of(list: Array) -> int:
	var kinds := {}
	for it: Band.Player_ in list:
		kinds[it.item] = true
	return kinds.size()


func playing(place: int) -> bool:
	var p := stage_of(place)
	return p != null and not players_on(p).is_empty()


# ------------------------------------------------------------------ the host

func tick(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = STEP
	var up := {}
	for p: Base.Piece in stages():
		up[p.id] = true
		_mind(p)
	for id: int in _on.keys():
		if not up.has(id):
			_on.erase(id)
	for id: int in heard.keys():
		if not cafe.visits.has(id):
			heard.erase(id)
	if _played_for and cafe.party.run.is_empty():
		_played_for = false                  # that party broke off, the next one starts anew
	_mind_act(up)


## Guests in their chairs who can hear this stage.
func audience(p: Base.Piece) -> Array:
	return cafe.visits.values().filter(func(v: Dictionary) -> bool:
		return not v.has("on") and v.plan.has("rest") and v.phase in ["choosing", "waiting", "eating", "enjoying", "listening", "party"] and NeighbourPose.finished(v.plan) and (v.plan.rest as Vector3).distance_to(p.pos) < HEARS)


func _mind(p: Base.Piece) -> void:
	var list := players_on(p)
	var run: Dictionary = _on.get(p.id, {})
	if list.is_empty():
		if not run.is_empty() and Clock.now - float(run.last) > BREATH or not run.is_empty() and Clock.now < float(run.last):
			_on.erase(p.id)
			_end(p, run)
		return
	if run.is_empty():
		run = {"since": Clock.now, "last": Clock.now, "keys": {}, "best": 1}
		_on[p.id] = run
	var level := level_of(list)
	if level > int(run.best) and Clock.now - float(run.since) > 3.0:
		_remark(p, BAND, "band", 60.0)
	run.last = Clock.now
	run.best = maxi(int(run.best), level)
	for it: Band.Player_ in list:
		var key := Cafe.key_of(it.key) if it.key > 0 else ""
		if not key.is_empty():
			run.keys[key] = float(run.keys.get(key, 0.0)) + STEP
		if it.note != Band.NONE and Clock.now - float(run.since) > 6.0:
			_remark(p, PICKED, "picked", 45.0)            # notes of one's own are always welcome
	if Clock.now - float(run.since) > 2.0:
		_remark(p, STARTS, "start", 240.0)
	for v: Dictionary in audience(p):
		var row: Dictionary = heard.get_or_add(v.id, {"t": 0.0, "keys": {}, "best": 1, "paid": false})
		row.t = float(row.t) + STEP
		row.best = maxi(int(row.best), level)
		for it: Band.Player_ in list:
			var key := Cafe.key_of(it.key) if it.key > 0 else ""
			if not key.is_empty():
				row.keys[key] = true


## One of the guests says something, not too often.
func _remark(p: Base.Piece, lines: Array, what: String, every: float) -> void:
	var tag := "%d %s" % [p.id, what]
	if Clock.now < float(_said.get(tag, -9999.0)) + every and Clock.now >= float(_said.get(tag, -9999.0)):
		return
	var list := audience(p).filter(func(v: Dictionary) -> bool: return not v.has("party") or v.phase == "party")
	if list.is_empty():
		return
	_said[tag] = Clock.now
	var n := roundi(Clock.now / 3.0)
	var v: Dictionary = list[n % list.size()]
	cafe._says.rpc(v.id, v.home, lines[n % lines.size()])


## It's over. Whoever listened claps, and somebody would like another one.
func _end(p: Base.Piece, run: Dictionary) -> void:
	if float(run.last) - float(run.since) < SHORT:
		return
	var ids := PackedInt32Array()
	for v: Dictionary in audience(p):
		if heard.has(v.id):
			ids.append(int(v.id))
	_claps[p.id] = Clock.now + CLAP
	_applaud.rpc(p.id, ids)
	if not ids.is_empty():
		_remark(p, AFTER, "after", 20.0)


func _clapping_at(place: int) -> bool:
	var p := stage_of(place)
	return p != null and Clock.now < float(_claps.get(p.id, -1.0)) and Clock.now > float(_claps.get(p.id, -1.0)) - 60.0


## Would somebody who has eaten rather stay for this? Only while there's a chair free for the next one.
func keeps(v: Dictionary, s: CafeSite) -> bool:
	if v.has("on") or v.has("party") or s == null or not heard.has(v.id) or not cafe.places.get(v.place, {}).get("open", false):
		return false
	if _clapping_at(v.place):
		return true
	v["listens"] = float(v.get("listens", 0.0)) + STEP
	return playing(v.place) and float(v.listens) < STAYS and Clock.part() < CafeData.lights_out(cafe.world) - 0.055 and not cafe.guests._free_places(v.place, s).is_empty()


## They pay for their dinner, and put something in the hat: once each, for whoever they heard.
func paid(v: Dictionary, price: int) -> void:
	var row: Dictionary = heard.get(v.id, {})
	if row.is_empty() or row.paid or float(row.t) < LISTENED or row.keys.is_empty() or not cafe.places.has(v.place):
		return
	row.paid = true
	var sum := clampi(roundi(price * (SHARE + SHARE_MORE * (int(row.best) - 1))), 1, TIP_MOST)
	var rec: Dictionary = cafe.places[v.place]
	var each := ceili(float(sum) / row.keys.size())
	for key: String in row.keys:
		rec.share[key] = int(rec.share.get(key, 0)) + each
	rec.today.tips = int(rec.today.tips) + each * row.keys.size()
	cafe.tell(v.place)
	var p := stage_of(v.place)
	if p != null:
		var hat: Dictionary = p.data.get("hat", {})
		p.data["hat"] = {"day": Clock.day(), "sum": each * row.keys.size() + (int(hat.get("sum", 0)) if int(hat.get("day", 0)) == Clock.day() else 0)}
		cafe.world.base._tell(p)
		_coin.rpc(p.id, int(v.id))


# ------------------------------------------------------------------ a party is played for

## The party's song: with a stage in the place they'd rather have somebody on it. True while that goes on.
func party_song(place: int, host: Dictionary, t: float) -> bool:
	var p := stage_of(place)
	if p == null:
		return false
	var live := not players_on(p).is_empty()
	if live:
		if not _played_for:
			_played_for = true
			cafe._says.rpc(host.id, host.home, PARTY_LIVE)
		return t < 40.0
	if _clapping_at(place):
		return true
	if _played_for or t > 11.0:
		return false
	if t < 0.5 and cafe.party._near_players(cafe.site(place)).size() > 0 and Clock.now > float(_said.get("%d ask" % p.id, -99.0)) + 30.0:
		_said["%d ask" % p.id] = Clock.now
		cafe._says.rpc(host.id, host.home, PARTY_ASK)
	return Clock.now < float(_said.get("%d ask" % p.id, -99.0)) + 11.0


func played_for() -> bool:
	return _played_for


func party_over() -> float:
	var more := PARTY_MORE if _played_for else 1.0
	_played_for = false
	return more


# ------------------------------------------------------------------ a neighbour gets up

func _mind_act(up: Dictionary) -> void:
	if not act.is_empty():
		if not up.has(act.stage) or not cafe.world.neighbours.homes.has(act.home) or Clock.now > float(act.until) or Clock.now < float(act.from) - 5.0:
			_act_over(up.has(act.stage))
		return
	if Clock.part() < ACT_FROM or Clock.part() > ACT_TO:
		return
	for p: Base.Piece in stages():
		var place := cafe.place_of(p)
		if int(_acted.get(p.id, 0)) == Clock.day() or posmod(Clock.day() + place, ACT_DAYS) != 0 or not cafe.places.get(place, {}).get("open", false):
			continue
		if _on.has(p.id) or cafe.party.on(place) or audience(p).size() < 2 or Clock.now < float(_claps.get(p.id, -99.0)) + 40.0 and Clock.now > float(_claps.get(p.id, -99.0)):
			continue
		var home := _musician(p)
		if home > 0 and send_up(p, home):
			return
		_acted[p.id] = Clock.day()


## One of those who live here and like music, with nothing better to do.
func _musician(p: Base.Piece) -> int:
	var village := cafe.world.neighbours
	for id: int in village.homes:
		var record: Dictionary = village.homes[id]
		var pose := NeighbourPose.read(record.plan)
		if not MUSICAL.has(record.who) or record.leaving or village.company.busy(id) or cafe.staff.busy(id) or cafe.world.play.pastimes.at_play(id):
			continue
		if pose.job in [NeighbourPose.SLEEP, NeighbourPose.BOAT, NeighbourPose.ARRIVE, NeighbourPose.LEAVE] or record.phase in ["rowing", "arriving", "sleep", "rain", "to_boat", "rowing_home", "home"] or (pose.at as Vector3).distance_to(p.pos) > 50.0:
			continue
		return id
	return 0


## In front of the stage, a step away from it, on the side nearest to them.
func _foot(p: Base.Piece, from: Vector3) -> Dictionary:
	var village := cafe.world.neighbours
	for a: float in [0.0, 0.6, -0.6, 1.1, -1.1]:
		var spot := p.pos + Vector3(sin(a), 0, cos(a)).rotated(Vector3.UP, p.yaw) * 1.95
		var cell := NeighbourRoom.cell_at(spot)
		var foot := village.walk.surface(cell, Vector2(spot.x - Pieces.center(cell).x, spot.z - Pieces.center(cell).z))
		if not foot.is_finite() or absf(foot.y - p.pos.y) > 0.5 or not village.walk.clear_at(foot):
			continue
		var route := village.walk.route(from, foot)
		if not route.is_empty():
			return route
	return {}


func send_up(p: Base.Piece, home: int) -> bool:
	var village := cafe.world.neighbours
	var record: Dictionary = village.homes[home]
	var route := _foot(p, NeighbourPose.read(record.plan).at)
	if route.is_empty():
		return false
	_acted[p.id] = Clock.day()
	var points: PackedVector3Array = route.points
	points.append(p.pos + Vector3.UP * ShowLooks.HIGH)
	var front := Vector3(0, 0, 1).rotated(Vector3.UP, p.yaw)
	var plan := NeighbourPose.make({"points": points, "doors": route.doors}, NeighbourPose.VISIT, 0, front)
	var since := Clock.now + float(plan.times[-1]) + 1.6
	record.phase = ""
	record.chat_until = (since + ACT_LONG + 4.0) / Clock.DAY
	village._set_plan(home, plan)
	act = {"stage": p.id, "home": home, "item": MUSICAL[record.who], "song": posmod(Clock.day(), 4), "from": Clock.now, "since": since, "until": since + ACT_LONG}
	_act.rpc(act)
	return true


## Down again, and on with the evening.
func _act_over(there: bool) -> void:
	var village := cafe.world.neighbours
	var record: Dictionary = village.homes.get(act.home, {})
	if not record.is_empty():
		var at: Vector3 = NeighbourPose.read(record.plan).at
		var p: Base.Piece = cafe.world.base.pieces.get(act.stage)
		if there and p != null and _over(p, at):
			var down := p.pos + Vector3(0, 0, 1.95).rotated(Vector3.UP, p.yaw)
			var points: PackedVector3Array = record.plan.points
			if points.size() > 1:
				down = points[-2]
			village._set_plan(act.home, NeighbourPose.make({"points": PackedVector3Array([at, down]), "doors": {}}, NeighbourPose.WAIT, 0, (down - at).slide(Vector3.UP)))
			record.chat_until = (Clock.now + 3.0) / Clock.DAY
		elif not there:
			at.y = cafe.world.ground_at(at + Vector3.UP) if not cafe.world.base.slots.has(Base.key(NeighbourRoom.cell_at(at), 0)) else Pieces.center(NeighbourRoom.cell_at(at)).y
			village._set_plan(act.home, NeighbourPose.still(at, NeighbourPose.WAIT))
			record.chat_until = Clock.now / Clock.DAY
	act = {}
	_act.rpc({})


# ------------------------------------------------------------------ what everybody hears

@rpc("authority", "reliable", "call_local")
func _act(row: Dictionary) -> void:
	if row.is_empty():
		_stop_act()
	act = row


func _stop_act() -> void:
	if _acting != 0:
		cafe.world.play.band.neighbour_stops(_acting)
		_acting = 0


@rpc("authority", "reliable", "call_local")
func _applaud(id: int, who: PackedInt32Array) -> void:
	if Net.dedicated:
		return
	var p := cafe.world.base.pieces.get(id) as Base.Piece
	if p == null:
		return
	_open.get_or_add(id, _fresh())["claps"] = Clock.now + CLAP
	for one: int in who:
		_clapping[one] = Clock.now + CLAP + float(one % 5) * 0.12
	if who.size() > 0:
		Sfx.play_at("show_clap" if who.size() > 3 else "show_clap_few", p.pos + Vector3.UP, -7.0, 1.0, 30.0)
		for i in mini(who.size(), 4):
			if cafe.visits.has(who[i]):
				cafe.view.burst(cafe.guests.head_of(cafe.visits[who[i]]) + Vector3.UP * 0.2, 1)


@rpc("authority", "unreliable", "call_local")
func _coin(id: int, visit: int) -> void:
	var p := cafe.world.base.pieces.get(id) as Base.Piece
	if p == null or p.node == null or Net.dedicated or not cafe.visits.has(visit):
		return
	var from := cafe.guests.head_of(cafe.visits[visit]) - Vector3.UP * 0.2
	var to: Vector3 = p.node.to_global(ShowLooks.HAT + Vector3.UP * 0.12)
	var m := MeshInstance3D.new()
	m.mesh = CafeLooks.coin()
	m.material_override = Scenery.material()
	add_child(m)
	var tw := m.create_tween()
	tw.tween_method(func(t: float) -> void:
		m.global_position = from.lerp(to, t) + Vector3.UP * 1.1 * sin(PI * t)
		m.rotation = Vector3(t * 11.0, t * 7.0, 0), 0.0, 1.0, 0.85)
	tw.tween_callback(func() -> void:
		Sfx.play_at("coin", to, -12.0, 1.2, 16.0)
		m.queue_free())


# ------------------------------------------------------------------ on this computer

func _fresh() -> Dictionary:
	return {"open": 0.0, "lit": 0.0, "level": 0.0, "claps": -9.0, "light": null, "stars": null, "lanterns": null, "node": null, "coins": -1, "wants": 0.0}


func _process(delta: float) -> void:
	if not Net.active:
		return
	_play_act()
	if Net.dedicated or cafe.world.me == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var dark := 0.0
	var seen := {}
	var shows: Array = []
	for p: Base.Piece in stages():
		seen[p.id] = true
		if p.node == null or p.pos.distance_squared_to(eye) > 60.0 ** 2:
			continue
		var row: Dictionary = _open.get_or_add(p.id, _fresh())
		var list := players_on(p)
		_dress(p, row, list, delta)
		if not list.is_empty() or row.lit > 0.0:
			shows.append([p, list])
			var room := 0.42 if cafe.world.neighbours.rooms.covered(NeighbourRoom.cell_at(p.pos)) else 0.20
			dark = maxf(dark, row.lit * room * (1.0 - smoothstep(9.0, 16.0, p.pos.distance_to(eye))))
	for id: int in _open.keys():
		if not seen.has(id):
			_open.erase(id)
	_dim = move_toward(_dim, dark, delta * 0.5)
	_listen(shows, delta)


## The curtain, the lamps along the edge, lanterns for three and paper stars for four.
func _dress(p: Base.Piece, row: Dictionary, list: Array, delta: float) -> void:
	if row.node != p.node:
		row.node = p.node
		row.coins = -1
		for part: String in ["light", "stars", "lanterns"]:
			row[part] = null
	var on := not list.is_empty()
	var near := false
	for who: Player in cafe.world.players.values():
		near = near or _flat(who.global_position, p.pos) < 1.95 and absf(who.global_position.y - p.pos.y) < 1.6
	if not act.is_empty() and act.stage == p.id:
		var actor: NeighbourActor = cafe.world.neighbours.actors.get(act.home)
		near = near or actor != null and _flat(actor.position, p.pos) < 1.95
	var wants := 1.0 if on or Clock.now < float(row.claps) else (0.42 if near else 0.0)
	if wants != row.wants:
		if maxf(wants, row.wants) > 0.9 and absf(wants - row.open) > 0.3:       # not each time somebody walks by
			Sfx.play_at("show_curtain", p.pos + Vector3.UP * 1.6, -11.0, 1.0 if wants > row.open else 0.92, 24.0)
		row.wants = wants
	row.open = move_toward(row.open, wants, delta * (0.85 if wants > row.open else 0.55))
	row.lit = move_toward(row.lit, 1.0 if on else 0.0, delta * (0.9 if on else 0.45))
	row.level = move_toward(row.level, float(level_of(list)) if on else 0.0, delta * 1.6)
	var beat := 0.0
	if on:
		var it: Band.Player_ = list[0]
		beat = fposmod(cafe.world.play.band.place(it) / Tunes.tap(it.song), 2.0)
	var curtain: MeshInstance3D = p.parts.get("curtain")
	if curtain != null:
		curtain.set_instance_shader_parameter("open", smoothstep(0.0, 1.0, row.open))
		curtain.set_instance_shader_parameter("lit", row.lit)
	for odd in 2:
		var lamps: MeshInstance3D = p.parts.get("lamps%d" % odd)
		if lamps != null:
			# One plays: they burn. Two: every other one, on the beat.
			var turn := 1.0 if row.level < 1.5 else (0.45 + 0.75 * pow(1.0 - fposmod(beat + odd, 2.0) * 0.5, 2.0))
			lamps.set_instance_shader_parameter("lit", row.lit * turn)
	_light(p, row)
	_extras(p, row)
	var hat: Dictionary = p.data.get("hat", {})
	var coins := clampi(ceili(int(hat.get("sum", 0)) * 0.7), 0, HAT_MOST) if int(hat.get("day", 0)) == Clock.day() else 0
	if coins != row.coins:
		row.coins = coins
		if is_instance_valid(row.get("pile")):
			row.pile.queue_free()
			row.pile = null
		if coins > 0:
			row["pile"] = _put(p.node, ShowLooks.coins(coins), Scenery.material())


func _put(on: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(m, 50.0)
	on.add_child(m)
	return m


func _light(p: Base.Piece, row: Dictionary) -> void:
	if row.lit <= 0.0:
		if is_instance_valid(row.light):
			row.light.queue_free()
			row.light = null
		return
	if not is_instance_valid(row.light):
		var light := OmniLight3D.new()
		light.light_color = Color("ffd39a")
		light.omni_range = 4.6
		light.omni_attenuation = 1.3
		light.position = Vector3(0, 1.15, 1.15)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 30.0
		light.distance_fade_length = 10.0
		p.node.add_child(light)
		row.light = light
	row.light.light_energy = 1.35 * row.lit


func _extras(p: Base.Piece, row: Dictionary) -> void:
	if row.level > 2.05 or is_instance_valid(row.lanterns):
		if not is_instance_valid(row.lanterns):
			row.lanterns = _put(p.node, ShowLooks.lanterns(), ShowLooks._mat("lamps", preload("res://shaders/show_lamps.gdshader")))
		var on := smoothstep(2.0, 3.0, row.level)
		row.lanterns.set_instance_shader_parameter("lit", on)
		row.lanterns.scale = Vector3.ONE * maxf(on, 0.001)
		row.lanterns.position.y = ShowLooks.RAIL * (1.0 - maxf(on, 0.001))
		if on <= 0.0:
			row.lanterns.queue_free()
			row.lanterns = null
	if row.level > 3.05 or is_instance_valid(row.stars):
		if not is_instance_valid(row.stars):
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.mesh = ShowLooks.paper_star()
			many.instance_count = 22
			var m := MultiMeshInstance3D.new()
			m.multimesh = many
			m.material_override = Scenery.material()
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.custom_aabb = AABB(Vector3(-3, 0, -2), Vector3(6, 4, 7))
			p.node.add_child(m)
			row.stars = m
		var on := smoothstep(3.0, 4.0, row.level)
		for i in 22:
			var life := fposmod(Clock.now * (0.11 + 0.012 * (i % 5)) + i * 0.618, 1.0)
			var a := i * 2.399
			# Beside the stage and before it, not in anybody's face.
			var s := -1.0 if i % 2 else 1.0
			var at := Vector3(s * (0.95 + 1.35 * fposmod(i * 0.37, 1.0)) + 0.16 * sin(Clock.now * 1.3 + i), 2.32 - 2.1 * life, 0.2 + 1.9 * fposmod(a, 1.0))
			var big := on * smoothstep(0.0, 0.12, life) * (1.0 - smoothstep(0.86, 1.0, life))
			row.stars.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(Clock.now * 1.1 + i, Clock.now * 0.9 + i * 2.0, 0)).scaled(Vector3.ONE * maxf(big, 0.001)), at))
		if on <= 0.0:
			row.stars.queue_free()
			row.stars = null


## World asks after the light of the day is set: the room gets a little darker while somebody plays.
func hush(mood: Mood) -> void:
	if _dim > 0.0:
		mood.env.ambient_light_energy *= 1.0 - _dim
		mood.sun.light_energy *= 1.0 - _dim * 0.7


## Guests turn their heads to it, and clap when it's over.
func _listen(shows: Array, delta: float) -> void:
	for id: int in _turned.keys():
		if not cafe.visits.has(id):
			_turned.erase(id)
	for id: int in _clapping.keys():
		if Clock.now > float(_clapping[id]) or not cafe.visits.has(id):
			_clapping.erase(id)
	if shows.is_empty() and _turned.is_empty() and _clapping.is_empty():
		return
	for v: Dictionary in cafe.visits.values():
		var actor := cafe.view._body(v)
		if v.has("on") or actor == null or actor.critter == null or not actor.visible or not actor.critter.sitting:
			continue
		var best: Base.Piece = null
		for show: Array in shows:
			if not show[1].is_empty() and actor.position.distance_to(show[0].pos) < HEARS and (best == null or actor.position.distance_to(show[0].pos) < actor.position.distance_to(best.pos)):
				best = show[0]
		var c := actor.critter
		var clap: bool = _clapping.has(v.id)
		if best == null and not clap and not _turned.has(v.id):
			continue
		var row: Dictionary = _turned.get_or_add(v.id, {"on": 0.0, "body": 0.0, "to": actor.position})
		if best != null:
			row.to = best.pos
		var looks := best != null or clap
		row.on = move_toward(row.on, 1.0 if looks else 0.0, delta * 1.4)
		if v.plan.has("rest"):
			# First the head goes round, then whoever has nothing on the plate sits sideways for it.
			var to: Vector3 = row.to - actor.position
			var face: Vector3 = v.plan.face
			var sits := atan2(-face.x, -face.z)
			var turn := wrapf(atan2(-to.x, -to.z) - sits, -PI, PI)
			var body := 0.0 if not looks or v.phase in ["eating", "enjoying"] or absf(turn) < HEAD else clampf(turn - signf(turn) * HEAD * 0.8, -1.4, 1.4)
			row.body = move_toward(row.body, body, delta * 2.2)
			actor.rotation.y = sits + row.body
			if c.backrest < INF:
				# Sideways a round belly needs a bit more room from the back of the chair. The body
				# slides forward by itself, but that would be off the side of the seat now.
				var ahead := face.slide(Vector3.UP).normalized()
				var wide := clampf(c.fig.girth(0.41).x * Critter.SCALE * c.scale.x + 0.05 - c.backrest, 0.0, 0.24) * absf(sin(row.body))
				var slid := c._slid * c.scale.x
				actor.position += ahead * maxf(wide, slid) - ahead.rotated(Vector3.UP, row.body) * slid
			c.head.rotation.y = lerp_angle(c.head.rotation.y, clampf(turn - row.body, -1.15, 1.15), smoothstep(0.0, 1.0, row.on))
		if row.on <= 0.0 and absf(row.body) < 0.01:
			_turned.erase(v.id)
		if clap:
			_clap_paws(c, float(_clapping[v.id]) - Clock.now, int(v.id))
			CritterMoods.of(c).be_glad(0.12)


## Both paws up in front, and together again and again.
static func _clap_paws(c: Critter, left: float, who: int) -> void:
	var on := smoothstep(0.0, 0.25, left) * smoothstep(0.0, 0.3, CLAP + 0.6 - left)
	var gap := 0.040 + 0.11 * absf(sin(Clock.now * (10.0 + who % 3) + who))
	var front := PlayPose.belly(c) + 0.14
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		ClosePose.arm_to(c, i, c._body.global_transform * Vector3(gap * s, 0.60, -front), on)
	c.head.rotation.x = 0.05 * absf(sin(Clock.now * 5.0 + who))


## The neighbour on the stage plays by the world's time, the same on every computer.
func _play_act() -> void:
	if act.is_empty() or Clock.now < float(act.since) or Clock.now > float(act.until):
		_stop_act()
		return
	var actor: NeighbourActor = cafe.world.neighbours.actors.get(act.home)
	var key: int = Pastimes.HOME - int(act.home)
	if _acting == 0:
		_acting = key
		if actor != null and not Net.dedicated:
			actor.speak(ACTS[posmod(Clock.day(), ACTS.size())])
	cafe.world.play.band.neighbour(key, act.item, act.song, act.since, actor.critter if actor != null else null)


# ------------------------------------------------------------------ what it says when you look at it

func look(h: Hands, p: Base.Piece) -> bool:
	if h.player.held == "hammer" and not h.builder.kind.is_empty():
		return false
	var own: bool = PlayThings.SOUNDS.keys().any(func(id: String) -> bool: return Save.count(id) > 0)
	h.prompt = HOW if own else FIRST_FLUTE
	var hat: Dictionary = p.data.get("hat", {})
	if int(hat.get("day", 0)) == Clock.day() and int(hat.get("sum", 0)) > 0:
		h.prompt = "$%d in the hat today. It's in the till already" % hat.sum
	return false


static func all_lines() -> Array:
	return STARTS + PICKED + AFTER + BAND + ACTS + [PARTY_ASK, PARTY_LIVE]
