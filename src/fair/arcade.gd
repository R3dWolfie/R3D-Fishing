class_name Arcade
extends Node3D
## The two cabinets: who stands at them, whose keys count, what's on the screen, and the coins. Only
## keys are sent. Every computer plays the same game from them (ArcadeRun), and the host's word on the
## score is what goes on the list.
##
##   sessions  piece id -> {n, seed, start, state, until, score, who: [place one, place two]}
##             state: wait (for somebody to play against), on, over
##             a place: {} nobody, {peer, name}, {visit: "s12" or "v7", name, skill}, {box: true, name, skill}
##   data.coins, data.top   on the piece itself, so they're saved

const WATCH := Vector3(0.35, 0, 2.25)         # the next one waits here and looks over a shoulder
const STANDS := {FairData.HOOK: [Vector3(0, 0, 0.98)], FairData.CRABS: [Vector3(-0.44, 0, 0.98), Vector3(0.44, 0, 0.98)]}
const WHATS := ["play", "start", "again", "quit", "coins"]
const JOIN_IN := 8.0                # seconds the second place stays free
const COMING := 30.0                # and when somebody from the sea is on their way, so many more at most
const OVER_FOR := 9.0
const GRACE := 0.9                  # keys from far away still count for this long
const LATE := 45                    # steps, and no later than that
const BEHIND := 6                   # steps a watcher sees it later, so that keys are there in time
const CLOSE := 5.0
const SEEN := 17.0
const REACH := 4.2
const DINERS := 22.0                # how far a restaurant's guest walks for a game

var fair: Fair
var sessions := {}
var _runs := {}                     # piece id -> ArcadeRun
var _keen := {}                     # host: piece id -> until when more people come
var _serial := 0
var _screens := {}                  # piece id -> {img, tex, next, demo, cycle}
var _last := -1                     # the keys we said last
var _n := 0                         # how many we said in this game
var _close := 0.0
var _by := 0                        # the cabinet our eyes are at
var _hint := 0.0


func reset() -> void:
	sessions.clear()
	_runs.clear()
	_keen.clear()
	_screens.clear()
	_last = -1
	_n = 0
	_close = 0.0
	_by = 0


func send_to(peer: int) -> void:
	for id: int in sessions:
		_session.rpc_id(peer, id, sessions[id])
		var run: ArcadeRun = _runs.get(id)
		for slot in 2 if run != null else 0:
			for i: int in run.keys[slot].size():
				_keys.rpc_id(peer, id, sessions[id].n, slot, i, run.keys[slot][i][0], run.keys[slot][i][1])


static func stand_at(p: Base.Piece, slot: int) -> Vector3:
	var list: Array = STANDS[p.kind]
	return p.pos + (list[clampi(slot, 0, list.size() - 1)] as Vector3).rotated(Vector3.UP, p.yaw)


static func seats(p: Base.Piece) -> int:
	return STANDS[p.kind].size()


## Has it sparks?
func on(p: Base.Piece) -> bool:
	return not p.data.get("low", false) and Lively.why(fair.world.base.power, p).is_empty()


## The cabinet this player stands at: its id, or 0.
func at(peer: int) -> int:
	for id: int in sessions:
		if slot_of(id, peer) >= 0:
			return id
	return 0


func slot_of(id: int, peer: int) -> int:
	var who: Array = sessions.get(id, {}).get("who", [])
	for i in who.size():
		if int(who[i].get("peer", 0)) == peer:
			return i
	return -1


func plays(peer: int) -> bool:
	return at(peer) != 0


func _step_now(s: Dictionary) -> int:
	return floori((Clock.now - float(s.start)) * ArcadeGame.RATE) if s.state != "wait" else 0


# ------------------------------------------------------------------ on the host

func advance(p: Base.Piece) -> bool:
	fair.sparks(p, true, FairData.SCREEN)
	return fair.changed(p)


func full(p: Base.Piece) -> bool:
	return FairData.coins(p) >= FairData.BOX


func keen(p: Base.Piece) -> bool:
	return Clock.now < float(_keen.get(p.id, -1.0)) and float(_keen[p.id]) < Clock.now + 400.0


func tick(_delta: float) -> void:
	for kind: String in FairData.CABINETS:
		for p: Base.Piece in fair.pieces(kind):
			if sessions.has(p.id):
				_mind(p, sessions[p.id])
			else:
				_next_in_line(p)
	for id: int in sessions.keys():
		if not fair.world.base.pieces.has(id):
			_send_home(id, null)
			_end(id)


## Somebody from the queue, alone or with their friend.
func _next_in_line(p: Base.Piece) -> void:
	if not on(p) or full(p):
		return
	var who := fair.crowd.ready(p.id)
	if who.is_empty():
		return
	var places: Array = [{}, {}]
	for i in mini(who.size(), seats(p)):
		places[i] = _visitor(who[i])
		fair.crowd.step_up(who[i], p, i)
		_coin(p)
	if places[1].is_empty() and seats(p) > 1:
		places[1] = _box(1)
	_begin(p.id, places)


func _visitor(v: Dictionary) -> Dictionary:
	return {"visit": "s%d" % v.id, "name": ScoopPeople.name_of(v.who), "skill": absi(String(v.who).hash()) % 4}


static func _box(skill: int) -> Dictionary:
	return {"box": true, "name": "The cabinet", "skill": skill}


func _coin(p: Base.Piece, n := FairData.COIN) -> void:
	p.data["coins"] = FairData.coins(p) + n
	fair.world.base._tell(p)
	_clink.rpc(p.id)


func _begin(id: int, places: Array, state := "on") -> void:
	_serial += 1
	var s := {"n": _serial, "kind": fair.world.base.pieces[id].kind, "seed": randi() & 0x7fffffff, "start": Clock.now + 0.2, "state": state, "until": Clock.now + JOIN_IN, "score": [0, 0], "who": places}
	_session.rpc(id, s)
	for i in 2:
		if not places[i].has("peer"):
			_keys.rpc(id, s.n, i, 0, 0, ArcadeGame.BRAIN)


func _end(id: int) -> void:
	_session.rpc(id, {})


func _mind(p: Base.Piece, s: Dictionary) -> void:
	if p.data.get("low", false):                    # dark in the middle of a game: whoever paid gets their coin back
		for row: Dictionary in s.who:
			if row.has("visit"):
				p.data["coins"] = maxi(0, FairData.coins(p) - FairData.COIN)
			elif row.has("peer"):
				fair._no.rpc_id(row.peer, "The sparks ran out")
		fair.world.base._tell(p)
		_send_home(p.id, p)
		_end(p.id)
		return
	# Whoever left, sat down or went away doesn't play any more.
	for i in 2:
		var peer := int(s.who[i].get("peer", 0))
		if peer != 0:
			var who: Player = fair.world.players.get(peer)
			if who == null or who.frozen or who.asleep or who.sitting or Together.where(who).distance_to(stand_at(p, i)) > REACH:
				_gone(p, i)
				return
	match String(s.state):
		"wait":
			var late := Clock.now - float(s.until)
			if late > (COMING if not fair.crowd.queue_of(p.id).is_empty() and not full(p) else 0.0) or late < -JOIN_IN - 2.0:
				_against_the_box(p, s)
			elif not full(p):
				var who := fair.crowd.ready(p.id)
				if not who.is_empty():           # somebody from the queue plays against you
					var places: Array = s.who.duplicate(true)
					var free := 0 if places[0].is_empty() else 1
					places[free] = _visitor(who[0])
					fair.crowd.step_up(who[0], p, free)
					_coin(p)
					_begin(p.id, places)
		"on":
			if Clock.now < float(s.start) - 5.0:
				_send_home(p.id, p)
				_end(p.id)
			elif Clock.now > float(s.start) + ArcadeGame.TOTAL / float(ArcadeGame.RATE) + GRACE:
				_done(p, s)
		"over":
			if Clock.now > float(s.until) or Clock.now < float(s.until) - OVER_FOR - 2.0:
				_end(p.id)


func _against_the_box(p: Base.Piece, s: Dictionary) -> void:
	var places: Array = s.who.duplicate(true)
	for i in 2:
		if places[i].is_empty():
			places[i] = _box(1 if FairData.best(p).is_empty() else 2)
	_begin(p.id, places)


## The minute is over. The list, and a coin more from somebody who had you to play against.
func _done(p: Base.Piece, s: Dictionary) -> void:
	var run: ArcadeRun = _runs.get(p.id)
	if run == null:
		_end(p.id)
		return
	run.run_to(ArcadeGame.TOTAL, 99999)
	var score: Array = run.game.score.duplicate()
	var list := FairData.best(p)
	var ours := false
	var theirs := false
	for i in seats(p):
		var who: Dictionary = s.who[i]
		ours = ours or who.has("peer")
		theirs = theirs or who.has("visit")
		if not who.has("box") and int(score[i]) > 0:
			list.append([int(score[i]), str(who.name).left(FairData.NAME_MOST)])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	p.data["top"] = list.slice(0, FairData.TOP)
	if ours:
		_keen[p.id] = Clock.now + 150.0
		if theirs:
			_coin(p, FairData.GOOD)
	fair.world.base._tell(p)
	var over := s.duplicate(true)
	over.state = "over"
	over.until = Clock.now + (OVER_FOR if ours else 3.0)
	over.score = score
	_send_home(p.id, p, score)
	for i in 2:
		if over.who[i].has("visit"):
			over.who[i] = {"name": over.who[i].name}
	_session.rpc(p.id, over)


func _send_home(id: int, p: Base.Piece, score := [0, 0]) -> void:
	for i in 2:
		var who: Dictionary = sessions[id].who[i]
		var visit: String = who.get("visit", "")
		if visit.begins_with("s"):
			var v: Dictionary = fair.crowd.swimmers.get(visit.to_int(), {})
			if not v.is_empty() and p != null and v.phase == "playing":
				fair.crowd.step_back(v, p, score[i] > score[1 - i] if seats(p) > 1 else score[i] >= 12)
		elif visit.begins_with("v"):
			var v: Dictionary = fair.world.cafe.visits.get(visit.to_int(), {})
			if not v.is_empty():
				v["played"] = true


## A player lets go of it. Alone that's the end, for two the cabinet takes over.
func _gone(p: Base.Piece, slot: int) -> void:
	var s: Dictionary = sessions[p.id]
	var other: Dictionary = s.who[1 - slot]
	if s.state != "on" or not (other.has("peer") or other.has("visit")):
		if s.state == "over" and other.has("peer"):
			var kept := s.duplicate(true)
			kept.who[slot] = {"name": s.who[slot].name}
			_session.rpc(p.id, kept)
			return
		_send_home(p.id, p)
		_end(p.id)
		return
	var changed := s.duplicate(true)
	changed.who[slot] = _box(1)
	_session.rpc(p.id, changed)
	_keys.rpc(p.id, s.n, slot, _runs[p.id].keys[slot].size(), maxi(_step_now(s), 0), ArcadeGame.BRAIN)


func ask(peer: int, p: Base.Piece, what: String) -> String:
	var who: Player = fair.world.players[peer]
	var s: Dictionary = sessions.get(p.id, {})
	var mine := slot_of(p.id, peer)
	if what == "quit":
		if mine >= 0:
			_gone(p, mine)
		return "-"
	if who.sitting or not fair.by(who, p.pos + Vector3.UP, REACH):
		return "Come closer"
	match what:
		"coins":
			var n := FairData.coins(p)
			if not fair.pay(peer, n, "out of the coin box"):
				return "-"
			p.data.erase("coins")
			return ""
		"start":
			if mine >= 0 and s.state == "wait":
				_against_the_box(p, s)
			return "-"
	if not on(p):
		return "It needs sparks"
	var me := {"peer": peer, "name": Net.name_of(peer)}
	match what:
		"play":
			if plays(peer):
				return "-"
			if s.is_empty() or s.state == "over" and not s.who.any(func(row: Dictionary) -> bool: return row.has("peer")):
				_begin(p.id, [me, {}], "wait" if seats(p) > 1 else "on")
			elif s.state == "wait":
				var places: Array = s.who.duplicate(true)
				places[0 if places[0].is_empty() else 1] = me
				_begin(p.id, places)
			else:
				return "Somebody is playing"
		"again":
			if mine < 0 or s.state != "over":
				return "-"
			var places: Array = [{}, {}]
			for i in 2:
				if s.who[i].has("peer"):
					places[i] = s.who[i]
			_begin(p.id, places, "on" if seats(p) < 2 or not places[1 - mine].is_empty() else "wait")
	return "-"


# ------------------------------------------------------------------ keys

@rpc("any_peer", "reliable", "call_local")
func _key(id: int, n: int, i: int, step: int, what: int) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var s: Dictionary = sessions.get(id, {})
	var slot := slot_of(id, Net.sender())
	var run: ArcadeRun = _runs.get(id)
	if s.is_empty() or slot < 0 or run == null or s.n != n or s.state != "on" or what < 0 or what > 31 or i < 0 or i > ArcadeGame.TOTAL:
		return
	# In order, one after the other. The host's own are in the game already.
	if i != run.keys[slot].size() - int(Net.sender() == Net.my_id()):
		return
	var last: int = run.keys[slot][i - 1][0] if i > 0 else 0
	var now := _step_now(s)
	_keys.rpc(id, n, slot, i, clampi(step, maxi(last, now - LATE), maxi(last, now + LATE)), what)


@rpc("authority", "reliable", "call_local")
func _keys(id: int, n: int, slot: int, i: int, step: int, what: int) -> void:
	var run: ArcadeRun = _runs.get(id)
	if run != null and sessions.has(id) and sessions[id].n == n and slot in [0, 1]:
		run.known(slot, i, step, what)


@rpc("authority", "reliable", "call_local")
func _session(id: int, s: Dictionary) -> void:
	var me := fair.world.me
	var was := slot_of(id, me.id) if me != null else -1
	var old: int = sessions.get(id, {}).get("n", 0)
	if s.is_empty():
		sessions.erase(id)
		_runs.erase(id)
	else:
		sessions[id] = s
		if old != s.n:
			_runs[id] = ArcadeRun.new(s.kind, s.seed, s.who.map(func(row: Dictionary) -> int: return int(row.get("skill", 1))))
			if me != null and slot_of(id, me.id) >= 0:
				_last = 0
				_n = 0
	if me == null:
		return
	var is_ := slot_of(id, me.id) if not s.is_empty() else -1
	if was < 0 and is_ >= 0:
		me.rest_paws()
		me.velocity = Vector3.ZERO
		_by = id
	elif was >= 0 and is_ < 0:
		me.take_up_again()


@rpc("authority", "unreliable", "call_local")
func _clink(id: int) -> void:
	var p: Base.Piece = fair.world.base.pieces.get(id)
	if p != null and not Net.dedicated:
		Sfx.play_at("fair_coin", p.pos + Vector3.UP, -14.0, randf_range(0.95, 1.08), 14.0)


# ------------------------------------------------------------------ our own paws

## Every tick while we play: the feet stay, and the keys go into the game.
func holds(p: Player, delta: float) -> bool:
	var id := at(p.id)
	if id == 0:
		return false
	var piece: Base.Piece = fair.world.base.pieces.get(id)
	if piece == null or p.frozen:
		return false
	var slot := slot_of(id, p.id)
	var to := stand_at(piece, slot)
	to.y = p.global_position.y if absf(p.global_position.y - to.y) < 0.6 else to.y
	p.swimming = false
	p.velocity = Vector3.ZERO
	if p.global_position.distance_to(to) > REACH:
		fair.ask_again(id, "quit", 0.5)          # somebody put us somewhere else
		return false
	p.global_position = p.global_position.move_toward(to, delta * 3.0)
	p.yaw = lerp_angle(p.yaw, piece.yaw, 1.0 - exp(-9.0 * delta))
	p.pitch = lerpf(p.pitch, -0.22, 1.0 - exp(-9.0 * delta))
	p._facing = p.yaw
	p._breathe(delta)
	p._get_hungry(delta)
	var s: Dictionary = sessions[id]
	if s.state == "on":
		_say_keys(id, s, slot)
	return true


func _say_keys(id: int, s: Dictionary, slot: int) -> void:
	var run: ArcadeRun = _runs[id]
	var now := clampi(_step_now(s), 0, ArcadeGame.TOTAL)
	if now >= ArcadeGame.TOTAL:
		return
	var what := 0
	if not Controls.menu_open:
		var move := Controls.move_vector()
		what = (ArcadeGame.LEFT if move.x < -0.3 else 0) | (ArcadeGame.RIGHT if move.x > 0.3 else 0) | (ArcadeGame.UP if move.y < -0.3 else 0) | (ArcadeGame.DOWN if move.y > 0.3 else 0)
		if Controls.held("up") or Controls.held("hit" if Controls.block() else "reel"):
			what |= ArcadeGame.BUTTON
	if what == _last:
		return
	_last = what
	var step := maxi(now, run.game.tick)
	var i := _n
	_n += 1
	run.known(slot, i, step, what)
	_key.rpc_id(1, id, s.n, i, step, what)


## The one button of a cabinet is Space, and the left mouse button does the same.
static func _button() -> bool:
	return Controls.tapped("up") or Controls.tapped("hit" if Controls.block() else "reel")


func playing_hands(h: Hands) -> bool:
	var me := h.player
	var id := at(me.id)
	if id == 0:
		return false
	var p: Base.Piece = fair.world.base.pieces.get(id)
	if p == null:
		return true
	var s: Dictionary = sessions[id]
	h.cooking.using_kitchen = true
	h.prompt = ""
	match String(s.state):
		"wait":
			h.prompt = "Who plays the other crab? %d" % ceili(float(s.until) - Clock.now) if Clock.now < float(s.until) else "Somebody comes over to play the other crab"
			h.keys = "Space  Play the cabinet    E  Stop"
			if _button():
				fair.ask(id, "start")
		"on":
			h.keys = ("Space  Hold to let the hook down    E  Stop" if p.kind == FairData.HOOK else "%s  Jump    Space  Shove    E  Stop" % Controls.key("forward")) if _step_now(s) < ArcadeGame.INTRO + 150 else "E  Stop"
		"over":
			h.prompt = _over_words(p, s, slot_of(id, me.id))
			h.keys = "Space  Once more    E  Stop"
			if _button() and Clock.now > float(s.until) - OVER_FOR + 0.8:
				fair.ask(id, "again")
	if Controls.tapped("interact") or Controls.tapped("take_down"):
		fair.ask(id, "quit")
	return true


func _over_words(p: Base.Piece, s: Dictionary, slot: int) -> String:
	var mine := int(s.score[slot])
	if seats(p) == 1:
		var list := FairData.best(p)
		return "%d. The best one yet" % mine if not list.is_empty() and mine >= int(list[0][0]) and mine > 0 else "%d" % mine
	var other := int(s.score[1 - slot])
	var who := str(s.who[1 - slot].get("name", "the cabinet")).replace("The cabinet", "the cabinet")
	return "%d to %d against %s" % [mine, other, who]


func hands(h: Hands, p: Base.Piece) -> void:
	h.cooking.using_kitchen = true
	h.keys = ""
	var s: Dictionary = sessions.get(p.id, {})
	var coins := FairData.coins(p)
	var keys := PackedStringArray()
	var why := Lively.why(fair.world.base.power, p)
	var list := FairData.best(p)
	h.prompt = "%s. Best: %s, %d" % [str(Pieces.LIST[p.kind].name).trim_suffix(" cabinet"), str(list[0][1]).left(18), list[0][0]] if not list.is_empty() else str(Pieces.LIST[p.kind].name).trim_suffix(" cabinet")
	if not why.is_empty():
		h.prompt = why
	elif not s.is_empty() and s.state == "wait":
		h.prompt = "%s looks for somebody to play against" % _names(s)
		keys.append("E  Be the other crab")
	elif not s.is_empty() and s.state == "on":
		h.prompt = "%s play%s" % [_names(s), "s" if s.who.filter(func(row: Dictionary) -> bool: return row.has("peer") or row.has("visit")).size() == 1 else ""]
	else:
		keys.append("E  Play")
	if why.is_empty() and not keys.is_empty() and Controls.tapped("interact"):
		fair.ask(p.id, "play")
	if coins > 0:
		keys.append("LMB  Empty the coin box, $%d" % coins)
		if Controls.tapped("reel"):
			fair.ask(p.id, "coins")
			h.player.swing()
	h.keys = "    ".join(keys)


static func _names(s: Dictionary) -> String:
	return " and ".join(s.who.filter(func(row: Dictionary) -> bool: return row.has("peer") or row.has("visit")).map(func(row: Dictionary) -> String: return str(row.name).left(14)))


## Our eyes go close to the screen, and come back.
func lean(p: Player, delta: float) -> void:
	var id := at(p.id)
	_close = move_toward(_close, 1.0 if id != 0 else 0.0, delta * 2.2)
	if _close <= 0.0:
		return
	var piece: Base.Piece = fair.world.base.pieces.get(_by)
	if piece == null or piece.node == null:
		_close = 0.0
		return
	var mid := piece.node.global_transform * ArcadeLooks.screen_at(piece.kind)
	var far := ArcadeLooks.HIGH * 0.5 / tan(deg_to_rad(p.camera.fov) * 0.5) * 1.40
	var there := Transform3D(mid.basis, mid.origin + mid.basis.z * maxf(far, 0.34) - mid.basis.y * 0.028)
	p.camera.global_transform = p.camera.global_transform.interpolate_with(there, smoothstep(0.0, 1.0, _close))


# ------------------------------------------------------------------ the restaurant's guests

## Host, from CafeGuests: on the way out somebody stops at a cabinet. True when they do.
func lures(v: Dictionary, s: CafeSite, from: Vector3) -> bool:
	if s == null or s is CafeDeck or v.has("on") or v.has("party") or v.has("played") or int(v.home) > 0 or int(v.boat) > 0 or randf() > FairData.AFTER_DINNER:
		return false
	for kind: String in FairData.CABINETS:
		for p: Base.Piece in fair.pieces(kind):
			if sessions.has(p.id) and sessions[p.id].state != "wait" or not on(p) or full(p) or p.pos.distance_to(from) > DINERS or not fair.crowd.ready(p.id).is_empty() or _expects(p.id):
				continue
			var slot := 0 if not sessions.has(p.id) or sessions[p.id].who[0].is_empty() else 1
			var trail := s.route(from, stand_at(p, slot))
			if trail.is_empty():
				continue
			var plan := NeighbourPose.make(trail, NeighbourPose.WAIT, 0, Vector3.FORWARD.rotated(Vector3.UP, p.yaw))
			if v.plan.has("moored"):
				plan.moored = v.plan.moored
			v["cabinet"] = p.id
			v["slot"] = slot
			v.key = ""
			fair.world.cafe.guests._go(v, "arcade", plan)
			return true
	return false


## Is another guest on their way to it?
func _expects(id: int) -> bool:
	return fair.world.cafe.visits.values().any(func(v: Dictionary) -> bool: return v.phase == "arcade" and int(v.get("cabinet", 0)) == id)


## One look at a guest who went there. True when they're done and go home.
func guest_step(v: Dictionary, done: bool) -> bool:
	var p: Base.Piece = fair.world.base.pieces.get(int(v.get("cabinet", 0)))
	if p == null or v.has("played"):
		return true
	var key := "v%d" % v.id
	var s: Dictionary = sessions.get(p.id, {})
	if not s.is_empty() and s.who.any(func(row: Dictionary) -> bool: return row.get("visit", "") == key):
		return false
	if not done:
		return float(v.t) > 40.0
	v["played"] = true                      # once is enough, whatever comes of it
	if not on(p) or full(p) or not s.is_empty() and s.state != "wait":
		return true
	var me := {"visit": key, "name": CafePeople.name_of(v.who), "skill": absi(String(v.who).hash()) % 4}
	var places: Array = s.who.duplicate(true) if not s.is_empty() else [{}, {}]
	places[0 if places[0].is_empty() else 1] = me
	v.erase("played")
	_coin(p)
	if places[1].is_empty() and seats(p) > 1:
		places[1] = _box(1)
	_begin(p.id, places)
	return false


# ------------------------------------------------------------------ what's on the screens

func view(eye: Vector3, _delta: float) -> void:
	for kind: String in FairData.CABINETS:
		for p: Base.Piece in fair.pieces(kind):
			_screen(p, eye)
	for id: int in _screens.keys():
		if not fair.world.base.pieces.has(id):
			_screens.erase(id)


func _screen(p: Base.Piece, eye: Vector3) -> void:
	var s: Dictionary = sessions.get(p.id, {})
	var run: ArcadeRun = _runs.get(p.id)
	var mine := fair.world.me != null and slot_of(p.id, fair.world.me.id) >= 0
	var heard: Array[String] = []
	if run != null and s.state == "on":
		heard = run.run_to(_step_now(s) - (0 if mine or fair.world.hosting else BEHIND))
	if Net.dedicated or p.node == null or not p.parts.has("screen"):
		return
	var far := p.pos.distance_to(eye)
	for what: String in heard if far < 14.0 else []:
		Sfx.play_at(what, p.pos + Vector3.UP * 1.3, -12.0 if mine else -19.0, 1.0, 13.0)
	ArcadeLooks.move(self, p, s, run)
	var row: Dictionary = _screens.get_or_add(p.id, {"next": 0.0})
	var t := Time.get_ticks_msec() / 1000.0
	if far > SEEN or t < float(row.next):
		return
	row.next = t + (0.030 if far < CLOSE or mine else 0.1)
	if not row.has("img"):
		row["img"] = Image.create_empty(ArcadeGame.W, ArcadeGame.H, false, Image.FORMAT_RGBA8)
	paint(row.img, p, s, run, row)
	if not row.has("tex"):
		row["tex"] = ImageTexture.create_from_image(row.img)
	else:
		(row.tex as ImageTexture).update(row.img)
	var mat: StandardMaterial3D = p.parts.screen
	if mat.albedo_texture != row.tex:
		mat.albedo_texture = row.tex
		mat.emission_texture = row.tex


## The picture for this moment: the game, who won, or what an idle cabinet does to be noticed.
func paint(img: Image, p: Base.Piece, s: Dictionary, run: ArcadeRun, row := {}) -> void:
	if not on(p):
		img.fill(Color("1d1a26"))
		return
	if run != null and s.get("state", "") in ["on", "over"]:
		run.game.draw(img)
		if s.state == "over":
			_paint_over(img, p, s)
		return
	if s.get("state", "") == "wait":
		_paint_title(img, p)
		img.fill_rect(Rect2i(8, 42, 80, 20), Pixels.INK.k)
		Pixels.middle(img, "A SECOND CRAB?", 46, Pixels.INK.w)
		Pixels.middle(img, str(maxi(0, ceili(float(s.until) - Clock.now))), 54, Pixels.INK.y)
		return
	var cycle := floori(Clock.now / 24.0)
	var part := Clock.now - cycle * 24.0
	if part < 6.0 or part < 12.0 and FairData.best(p).is_empty():
		_paint_title(img, p)
	elif part < 12.0:
		_paint_list(img, p)
	else:
		if row.get("cycle", -1) != cycle:
			row["cycle"] = cycle
			row["demo"] = ArcadeRun.new(p.kind, cycle * 7919 + 3, [2, 2])
			row.demo.game.tick = ArcadeGame.INTRO
			row.demo.known(0, 0, 0, ArcadeGame.BRAIN)
			row.demo.known(1, 0, 0, ArcadeGame.BRAIN)
		(row.demo as ArcadeRun).run_to(ArcadeGame.INTRO + floori((part - 12.0) * ArcadeGame.RATE))
		row.demo.game.draw(img)


static func title(kind: String) -> String:
	return CrabGame.NAME if kind == FairData.CRABS else HookGame.NAME


func _paint_title(img: Image, p: Base.Piece) -> void:
	var t := Clock.now
	img.fill(Color("25425c"))
	for i in 6:
		img.fill_rect(Rect2i(0, 42 + i * 5, ArcadeGame.W, 5), Color("25425c").lerp(Color("4fa9b4"), (i + 1) / 6.0))
	for i in 9:
		img.set_pixel((i * 37 + 11) % ArcadeGame.W, (i * 13 + 3) % 30, Pixels.INK.w if (i + int(t)) % 4 else Pixels.INK.v)
	var words := title(p.kind).split(" ")
	for i in words.size():
		var x := (ArcadeGame.W - Pixels.wide(words[i]) * 3) / 2
		var y := 2 + i * 20 + roundi(sin(t * 2.0 + i) * 1.0)
		Pixels.write(img, words[i], x + 1, y + 1, Pixels.INK.k, 3)
		Pixels.write(img, words[i], x, y, Pixels.INK.y if i == 0 else Pixels.INK.o, 3)
	if p.kind == FairData.CRABS:
		for i in 2:
			var pic := Pixels.figure(CrabGame.CRAB if int(t * 4.0) % 2 == i else CrabGame.CRAB_TWO, false, CrabGame.SWAP[i])
			Pixels.put(img, pic, 30 + i * 26 + roundi(sin(t * 3.0) * 3.0) * (1 - i * 2), 54)
	else:
		for i in 4:
			var pic := Pixels.figure(HookGame.FISH[i % 3], true)
			Pixels.put(img, pic, posmod(int(t * (9.0 + i * 3.0)) + i * 31, ArcadeGame.W + 16) - 10, 44 + i * 6)


func _paint_list(img: Image, p: Base.Piece) -> void:
	img.fill(Color("2b2238"))
	Pixels.middle(img, "THE BEST", 5, Pixels.INK.y, 2)
	var list := FairData.best(p)
	for i in list.size():
		var n := str(list[i][0])
		var name_ := Pixels.plain(list[i][1]).left(13)
		var col: Color = [Pixels.INK.o, Pixels.INK.w, Pixels.INK.w, Pixels.INK.c, Pixels.INK.c][i]
		Pixels.write(img, str(i + 1), 6, 22 + i * 9, Pixels.INK.v)
		Pixels.write(img, name_ if not name_.is_empty() else "A GUEST", 14, 22 + i * 9, col)
		Pixels.write(img, n, 90 - Pixels.wide(n), 22 + i * 9, col)


func _paint_over(img: Image, p: Base.Piece, s: Dictionary) -> void:
	img.fill_rect(Rect2i(6, 18, 84, 36), Pixels.INK.k)
	img.fill_rect(Rect2i(7, 19, 82, 34), Color("3b3050"))
	if seats(p) == 1:
		Pixels.middle(img, Pixels.plain(s.who[0].get("name", "")).left(18), 23, Pixels.INK.w)
		Pixels.middle(img, str(s.score[0]), 31, Pixels.INK.y, 3)
		return
	var a := int(s.score[0])
	var b := int(s.score[1])
	var first := 0 if a > b else 1
	Pixels.middle(img, "A DRAW" if a == b else Pixels.plain(s.who[first].get("name", "")).left(14) + " WINS", 23, Pixels.INK.w)
	Pixels.middle(img, "%d-%d" % [a, b], 31, Pixels.INK.y, 3)
