class_name Pairs
extends Node
## Two people who told the game they belong together, by giving each other something small. The word
## is theirs: sweethearts, partners or best friends. The host writes it in the world, and both keep a
## copy in their own save, so it's still true in another world, on another computer, or when one of
## them starts over. Nothing in the game is locked behind it, and either can end it at any time.

const FIELDS := ["pair", "pairs_paid", "pairs_over", "love_notes"]
const WORDS := ["sweethearts", "partners", "best friends"]
const KEEPSAKES := ["woven_bracelet", "heart_locket"]
const WEAVE := 4                   # fibre for a bracelet made on the spot
const KEEP := 40                   # notes one player keeps
const MOST_OVER := 300             # ended ones the world remembers
const BIRTHDAYS := {7: "A week together today", 100: "100 days together today", 500: "500 days together today", 1000: "1000 days together today"}

static var time_shift := 0         # tests look into the future with it

var together: Together
var book := {}                     # host: id -> {id, a, b, an, bn, ga, gb, word, since, ok}
var over := []                     # host: ids of pairs that have ended
var mates := {}                    # peer -> peer, the same for everyone
var word := 0                      # the one we'd use when we ask
var _not_them := {}                # peers with our other half's name who we've asked, or who aren't
var _greet := 0.0
var _shaken := -9.0


func _ready() -> void:
	Net.started.connect(_show_mine)
	Net.ended.connect(func(_why: String) -> void:
		mates.clear()
		_not_them.clear())
	Net.roster_changed.connect(_people_changed)


func reset() -> void:
	book = {}
	over = []
	mates.clear()


func save_state() -> Dictionary:
	return {"book": book.duplicate(true), "over": over.duplicate()}


func load_state(data: Variant) -> void:
	reset()
	if data is not Dictionary:
		return
	var rows: Variant = data.get("book")
	if rows is Dictionary:
		for id: Variant in rows:
			var row := tidy(rows[id])
			if not row.is_empty() and row.id == id:
				row["ok"] = rows[id].get("ok") == true
				book[id] = row
	var ended: Variant = data.get("over")
	if ended is Array:
		over = ended.filter(func(id: Variant) -> bool: return is_id(id)).slice(-MOST_OVER)


# ------------------------------------------------------------------ what a pair is

static func is_id(id: Variant) -> bool:
	return id is String and id.length() == 24 and id.is_valid_hex_number()


static func _is_token(value: Variant) -> bool:
	return value is String and value.length() == 64 and value.is_valid_hex_number()


static func _name(value: Variant) -> String:
	var out := str(value).strip_edges().replace("\n", " ").left(16) if value is String else ""
	return out if out else "Someone"


## Only what a pair may be, whoever sent it. {} when it isn't one.
static func tidy(raw: Variant) -> Dictionary:
	if raw is not Dictionary or not is_id(raw.get("id")) or not _is_token(raw.get("a")) or not _is_token(raw.get("b")) or raw.a == raw.b:
		return {}
	var since: Variant = raw.get("since")
	var say: Variant = raw.get("word")
	if not (since is int or since is float) or not is_finite(float(since)) or not (say is int or say is float) or not is_finite(float(say)):
		return {}
	return {"id": raw.id, "a": raw.a, "b": raw.b, "an": _name(raw.get("an")), "bn": _name(raw.get("bn")),
		"ga": raw.ga if raw.get("ga") in KEEPSAKES else KEEPSAKES[0], "gb": raw.gb if raw.get("gb") in KEEPSAKES else KEEPSAKES[0],
		"word": clampi(int(say), 0, WORDS.size() - 1), "since": clampi(int(since), 0, 4102444800)}


static func tidy_notes(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for note: Variant in raw.slice(0, KEEP):
			if note is Dictionary and note.get("text") is String and not note.text.strip_edges().is_empty():
				out.append({"from": _name(note.get("from")), "text": LoveNotes.clean(note.text), "day": clampi(int(note.get("day", 0)) if note.get("day") is int or note.get("day") is float else 0, 0, 4102444800)})
	return out


static func now() -> int:
	return int(Time.get_unix_time_from_system()) + time_shift


static func _zone() -> int:
	return int(Time.get_time_zone_from_system().bias) * 60


## Mornings since then, by the calendar on the wall.
static func days(since: int, at := -1) -> int:
	at = now() if at < 0 else at
	return maxi(0, floori(float(at + _zone()) / 86400.0) - floori(float(since + _zone()) / 86400.0))


static func date(at: int) -> String:
	var d := Time.get_date_dict_from_unix_time(at + _zone())
	return "%d %s %d" % [d.day, ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"][int(d.month) - 1], d.year]


static func day_words(n: int) -> String:
	return "since today" if n == 0 else ("for a day" if n == 1 else "for %d days" % n)


## What today is to the two of them, or "".
static func occasion(since: int, at := -1) -> String:
	at = now() if at < 0 else at
	var n := days(since, at)
	if BIRTHDAYS.has(n):
		return BIRTHDAYS[n]
	if n < 27:
		return ""
	var from := Time.get_date_dict_from_unix_time(since + _zone())
	var today := Time.get_date_dict_from_unix_time(at + _zone())
	# Born on the 31st: on the last day of a shorter month.
	var next := Time.get_date_dict_from_unix_time(at + _zone() + 86400)
	if int(from.day) != int(today.day) and not (int(next.month) != int(today.month) and int(from.day) > int(today.day)):
		return ""
	var months := (int(today.year) - int(from.year)) * 12 + int(today.month) - int(from.month)
	if months < 1:
		return ""
	if months % 12 == 0:
		return "A year together today" if months == 12 else "%d years together today" % (months / 12)
	return "A month together today" if months == 1 else "%d months together today" % months


# ------------------------------------------------------------------ who

func are(a: int, b: int) -> bool:
	return b != 0 and mates.get(a, 0) == b


## Our other half, when they're here.
func mate() -> int:
	return mates.get(Net.my_id(), 0)


static func mine() -> Dictionary:
	return Save.pair


static func mate_name() -> String:
	var m := mine()
	return "" if m.is_empty() else (m.bn if m.a == my_token() else m.an)


static func my_token() -> String:
	return Save.token.left(64).sha256_text()


func _of(token: String, sure := true) -> Dictionary:
	for id: String in book:
		var row: Dictionary = book[id]
		if token in [row.a, row.b] and (row.ok or not sure):
			return row
	return {}


func _peer_of(token: String) -> int:
	for peer: int in Net.roster:
		if Pets.owner_token(peer) == token:
			return peer
	return 0


# ------------------------------------------------------------------ asking

func can_ask(what: int, a: int, b: int, more: String) -> bool:
	var ta := Pets.owner_token(a)
	var tb := Pets.owner_token(b)
	if ta.is_empty() or tb.is_empty():
		return false
	var mine_ := _of(ta)
	var theirs := _of(tb)
	if what == Sweet.AGAIN:
		return not mine_.is_empty() and theirs.is_empty() and _lost(mine_, ta, b)
	var said := _split(more)
	return not said.is_empty() and (mine_.is_empty() and theirs.is_empty() or not mine_.is_empty() and mine_ == theirs)


## Our other half isn't here, and somebody with their name is: they may have started over.
func _lost(row: Dictionary, token: String, peer: int) -> bool:
	var gone: String = row.b if row.a == token else row.a
	var called: String = row.bn if row.a == token else row.an
	return _peer_of(gone) == 0 and Net.name_of(peer).to_lower() == called.to_lower()


## The same question on our own computer, for the choices of a raised paw.
func lost_me(to: int) -> bool:
	return not mine().is_empty() and mate() == 0 and not mates.has(to) and Net.name_of(to).to_lower() == mate_name().to_lower()


## "woven_bracelet|0": what they give, and the word.
static func _split(more: String) -> Array:
	var parts := more.split("|")
	if parts.size() != 2 or parts[0] not in KEEPSAKES or not parts[1].is_valid_int() or parts[1].to_int() < 0 or parts[1].to_int() >= WORDS.size():
		return []
	return [parts[0], parts[1].to_int()]


func asked_words(what: int, peer: int, more: String) -> String:
	if what == Sweet.AGAIN:
		return "%s thinks they know you" % Net.name_of(peer)
	var said := _split(more)
	return "" if said.is_empty() else "%s holds out a %s: %s?" % [Net.name_of(peer), Items.name_of(said[0]).to_lower(), WORDS[said[1]]]


func asking_words(what: int, to: int, more: String) -> String:
	if what == Sweet.AGAIN:
		return "Asking %s whether it's them" % Net.name_of(to)
	var said := _split(more)
	return "" if said.is_empty() else "Asking %s to be %s" % [Net.name_of(to), WORDS[said[1]]]


## Something to give back: one we have, or a bracelet woven right now.
static func to_give() -> String:
	for item: String in KEEPSAKES:
		if Save.count(item) > 0:
			return item
	return KEEPSAKES[0] if Save.count("fibre") >= WEAVE else ""


## Somebody asks us, and we look at them.
func answer_hands(h: Hands, what: int, peer: int, more: String) -> bool:
	var who := Net.name_of(peer)
	var yes := ""
	if what == Sweet.AGAIN:
		h.prompt = "%s belongs with somebody of your name\nE  It's me" % who
		yes = "again"
	else:
		var said := _split(more)
		if said.is_empty():
			return false
		var give := to_give()
		if are(Net.my_id(), peer):
			h.prompt = "%s would like to call you two %s\nE  Yes" % [who, WORDS[said[1]]]
			yes = KEEPSAKES[0]
		elif give.is_empty():
			h.prompt = "%s asks: %s?\nTo say yes, give something back: %d fibre make a bracelet" % [who, WORDS[said[1]], WEAVE]
		else:
			h.prompt = "%s asks: %s?\nE  Yes, and give them your %s" % [who, WORDS[said[1]], Items.name_of(give).to_lower() if Save.count(give) > 0 else "own bracelet, woven now"]
			yes = give
	h.keys = "X  Not now"
	if yes and Controls.tapped("interact"):
		together.sweet.answer(peer, true, yes)
	elif Controls.tapped("take_down"):
		together.sweet.answer(peer, false)
	return true


## A keepsake in the paw, and a friend in front of us.
func offer_hands(h: Hands, friend: Player) -> bool:
	var p := h.player
	var item := p.held_item if p.held == "item" else ""
	if lost_me(friend.id) and not _not_them.has(friend.id):
		# Their name, and our other half is nowhere: did they start over?
		h.prompt = "E  Ask %s whether it's them" % Net.name_of(friend.id)
		h.keys = "X  It's somebody else"
		if Controls.tapped("interact"):
			together.sweet.ask(Sweet.AGAIN, friend.id)
		if Controls.tapped("interact") or Controls.tapped("take_down"):
			_not_them[friend.id] = true
		return true
	if item not in KEEPSAKES or not together.sweet.may(p.id, friend.id):
		return false
	var ours := are(p.id, friend.id)
	if not ours and (mates.has(p.id) or mates.has(friend.id) or not mine().is_empty()):
		return false
	if ours:
		word = (int(mine().word) + 1) % WORDS.size() if word == int(mine().word) else word
	var who := Net.name_of(friend.id)
	h.prompt = "E  Ask %s to be %s" % [who, WORDS[word]] if not ours else "E  Ask %s to call it %s" % [who, WORDS[word]]
	h.keys = "R  Another word    RMB  Just give it away"
	if Controls.tapped("turn"):
		word = (word + 1) % WORDS.size()
		Sfx.play("click", -12.0, 1.3)
	elif Controls.tapped("interact"):
		together.sweet.ask(Sweet.KEEP, friend.id, "%s|%d" % [item, word])
	elif Controls.tapped("pick_piece"):
		h.wants_panel.emit("give", friend.id)
	return true


# ------------------------------------------------------------------ on the host

## Both said yes.
func agreed(what: int, a: int, b: int, asked: String, answered: String) -> bool:
	if not can_ask(what, a, b, asked):
		return false
	var ta := Pets.owner_token(a)
	var tb := Pets.owner_token(b)
	var row := _of(ta)
	if what == Sweet.AGAIN:
		# The one who started over takes their old place, and finds the notes that waited for them.
		together.notes.moved(row.b if row.a == ta else row.a, tb)
		if row.a == ta:
			row.b = tb
			row.bn = Net.name_of(b)
		else:
			row.a = tb
			row.an = Net.name_of(b)
	else:
		if answered not in KEEPSAKES:
			return false
		var said := _split(asked)
		if row.is_empty():
			row = {"id": Crypto.new().generate_random_bytes(12).hex_encode(), "a": ta, "b": tb, "an": Net.name_of(a), "bn": Net.name_of(b),
				"ga": said[0], "gb": answered, "word": said[1], "since": now(), "ok": true}
			# What either of them claimed about somebody else is over.
			for id: String in book.keys():
				if ta in [book[id].a, book[id].b] or tb in [book[id].a, book[id].b]:
					book.erase(id)
			book[row.id] = row
			_together.rpc(a, b, row.word)
		else:
			row.word = said[1]
	for peer: int in [a, b]:
		_yours.rpc_id(peer, _copy(row))
	_tell_mates()
	_fill_all(row.id)
	return true


static func _copy(row: Dictionary) -> Dictionary:
	var out := row.duplicate()
	out.erase("ok")
	return out


## Everybody says what's in their own save when a world opens.
func _show_mine() -> void:
	if Net.dedicated:
		return
	await get_tree().process_frame
	if Net.active:
		_my_book.rpc_id(1, Save.pair, Save.pairs_over)


@rpc("any_peer", "reliable", "call_local")
func _my_book(raw: Dictionary, ended: Array) -> void:
	if not multiplayer.is_server() or not Net.active or together.world.base.power.limited(Net.sender(), "pair book", 0.5):
		return
	var peer := Net.sender()
	var token := Pets.owner_token(peer)
	if token.is_empty():
		return
	# What they ended elsewhere is ended here.
	for id: Variant in ended.slice(-60):
		if is_id(id) and book.has(id) and token in [book[id].a, book[id].b]:
			_close(id)
	var theirs := tidy(raw)
	if not theirs.is_empty() and token not in [theirs.a, theirs.b]:
		theirs = {}
	var known := _of(token)
	if not theirs.is_empty() and theirs.id in over:
		_ended.rpc_id(peer, theirs.id, theirs.bn if theirs.a == token else theirs.an)
		theirs = {}
	if not theirs.is_empty() and known.is_empty():
		var same: Dictionary = book.get(theirs.id, {})
		if same.is_empty():
			# Only one of them says so yet. It's true for the world once the other one says it too.
			theirs["ok"] = false
			theirs["by"] = token
			book[theirs.id] = theirs
		elif same.a == theirs.a and same.b == theirs.b and same.get("by", "") != token:
			same.ok = true
			same.erase("by")
			known = same
	if not known.is_empty():
		_yours.rpc_id(peer, _copy(known))
		var other := _peer_of(known.b if known.a == token else known.a)
		if other != 0:
			_yours.rpc_id(other, _copy(known))
	_tell_mates()


func _tell_mates() -> void:
	var all := {}
	for id: String in book:
		var row: Dictionary = book[id]
		if row.ok:
			var a := _peer_of(row.a)
			var b := _peer_of(row.b)
			if a != 0 and b != 0:
				all[a] = b
				all[b] = a
	_mates.rpc(all)


func _people_changed() -> void:
	if Net.active and multiplayer.is_server():
		_tell_mates()


func send_to(peer: int) -> void:
	_mates.rpc_id(peer, mates)


## One of them goes their own way. Nobody has to say yes to that.
@rpc("any_peer", "reliable", "call_local")
func _part(id: String) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var token := Pets.owner_token(Net.sender())
	if book.has(id) and token in [book[id].a, book[id].b]:
		_close(id)


func _close(id: String) -> void:
	var row: Dictionary = book[id]
	book.erase(id)
	over.append(id)
	over = over.slice(-MOST_OVER)
	for side: Array in [[row.a, row.bn], [row.b, row.an]]:
		var peer := _peer_of(side[0])
		if peer != 0:
			_ended.rpc_id(peer, id, side[1])
	_tell_mates()
	for p: Base.Piece in together.world.base.pieces.values():
		if p.kind == CoupleThings.HEARTS and p.data.get("id", "") == id:
			p.data.clear()
			together.world.base._tell(p)


# ------------------------------------------------------------------ each of the two

## The world says we belong with somebody. What we gave for it is paid once, whenever this comes.
@rpc("authority", "reliable", "call_local")
func _yours(row: Dictionary) -> void:
	var clean := tidy(row)
	if clean.is_empty() or my_token() not in [clean.a, clean.b]:
		return
	var fresh: bool = Save.pair.get("id", "") != clean.id
	var renamed: bool = not fresh and Save.pair.get("word", 0) != clean.word
	Save.pair = clean
	word = clean.word
	if clean.id not in Save.pairs_paid:
		var gave: String = clean.ga if clean.a == my_token() else clean.gb
		if not Save.take({gave: 1}) and gave == KEEPSAKES[0]:
			Save.take({"fibre": WEAVE})
		Save.pairs_paid.append(clean.id)
		Save.pairs_paid = Save.pairs_paid.slice(-60)
		_put_on(clean.gb if clean.a == my_token() else clean.ga)
		PetPayments._save_pack()
	else:
		Save.touch()
	if renamed:
		together.noted.emit("%s and you, %s" % [mate_name(), WORDS[clean.word]])
	_greet = 5.0


## Both keepsakes to wear, in the colour of whoever gave them, and theirs right away.
func _put_on(given: String) -> void:
	var other := mate_name()
	var dye := 9
	for peer: int in Net.roster:
		if Net.name_of(peer) == other:
			dye = int(Net.character_of(Net.roster[peer]).fur)
	for id: String in CoupleThings.CLOTHES:
		if id not in Save.owned:
			Save.owned.append(id)
			if id not in Save.unseen_clothes:
				Save.unseen_clothes.append(id)
	var worn: String = CoupleThings.WORN[given]
	var slot: String = CoupleThings.CLOTHES[worn].slot
	var next := Save.look_of_me.duplicate(true)
	if not next.wear.has(slot) or slot == "neck" and next.wear[slot][0] == "scarf":
		next.wear[slot] = [worn, dye]
		Save.set_look(next)


@rpc("authority", "reliable", "call_local")
func _ended(id: String, who: String) -> void:
	if id not in Save.pairs_over:
		Save.pairs_over.append(id)
		Save.pairs_over = Save.pairs_over.slice(-60)
	if Save.pair.get("id", "") == id:
		Save.pair = {}
		together.noted.emit("You and %s go your own ways. What you gave each other stays" % who)
	Save.store()


@rpc("authority", "reliable", "call_local")
func _mates(all: Dictionary) -> void:
	mates = all
	if mate() != 0:
		_greet = maxf(_greet, 4.0)


## Everybody who's near sees it happen.
@rpc("authority", "reliable", "call_local")
func _together(a: int, b: int, say: int) -> void:
	var p: Player = together.world.players.get(a)
	var q: Player = together.world.players.get(b)
	var me := Net.my_id()
	if me in [a, b]:
		together.noted.emit("%s and you, %s" % [Net.name_of(b if me == a else a), WORDS[say]])
		together.told.emit("/together in the chat shows the two of you")
		Save.tally_up("together")
	if p == null or q == null or DisplayServer.get_name() == "headless":
		return
	var at := (p.global_position + q.global_position) * 0.5 + Vector3.UP * 1.5
	together.gestures.burst(at, true)
	Sfx.play_at("jingle", at, -7.0, 0.94, 20.0)


## Go separate ways: from the window, by whoever wants to.
func part() -> void:
	if mine().is_empty():
		return
	var id: String = Save.pair.id
	if Net.active:
		_part.rpc_id(1, id)
	_ended(id, mate_name())


func _process(delta: float) -> void:
	if _greet <= 0.0 or not Net.active or together.world.me == null or mine().is_empty():
		return
	_greet -= delta
	if _greet > 0.0 or mate() == 0:
		return
	# The two of them are here on a day that means something: said once that day.
	var today := days(0)
	var line := occasion(int(mine().since))
	if line and int(Save.tally.get("anniversary", 0)) != today:
		Save.tally["anniversary"] = today
		Save.touch()
		together.noted.emit("%s and you. %s" % [mate_name(), line])
		Sfx.play("jingle", -10.0, 0.9)


# ------------------------------------------------------------------ the jar of days

## The jar takes the two names and the day from whoever fills it.
@rpc("any_peer", "reliable", "call_local")
func _fill_jar(id: int) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var p: Base.Piece = together.world.base.pieces.get(id)
	if p == null or p.kind != CoupleThings.HEARTS or not Homely.near(together.world.players.get(Net.sender()), p, Hands.ARM + 0.7):
		return
	var row := for_all_to_see(Net.sender())
	if row.is_empty() or p.data.has("id") and book.has(p.data.id):
		return
	_write_jar(p, row)


## Two names where everybody reads them: only once both of them have said so here. Whoever's own
## world it is may put them up before that.
func for_all_to_see(peer: int) -> Dictionary:
	var token := Pets.owner_token(peer)
	var row := _of(token, peer != 1)
	if row.is_empty() and not _of(token, false).is_empty():
		_wait_for.rpc_id(peer)
	return row


@rpc("authority", "reliable", "call_local")
func _wait_for() -> void:
	together.noted.emit("That waits until %s has been here too" % mate_name())


func _write_jar(p: Base.Piece, row: Dictionary) -> void:
	p.data["id"] = row.id
	p.data["names"] = [row.an, row.bn]
	p.data["since"] = row.since
	p.data["word"] = row.word
	together.world.base._tell(p)


func _fill_all(id: String) -> void:
	for p: Base.Piece in together.world.base.pieces.values():
		if p.kind == CoupleThings.HEARTS and p.data.get("id", "") == id:
			_write_jar(p, book[id])


## As many paper hearts as there have been days.
func fill(p: Base.Piece) -> void:
	if p.parts.has("hearts"):
		var n := days(int(p.data.since)) + 1 if p.data.get("since") is int else 0
		p.parts.hearts.multimesh.visible_instance_count = clampi(n, 0, CoupleLooks.FULL)


func jar_hands(h: Hands, p: Base.Piece, go: bool) -> void:
	var names: Variant = p.data.get("names")
	if names is not Array or names.size() != 2 or p.data.get("since") is not int:
		h.prompt = h.put_line("Put your first heart in") if not mine().is_empty() else "An empty jar, for two who are together"
		if not mine().is_empty() and h.puts_in(go):
			_fill_jar.rpc_id(1, p.id)
			Sfx.play("pickup", -8.0, 1.2)
		return
	fill(p)
	h.prompt = "%s and %s, %s\nTogether %s" % [names[0], names[1], WORDS[clampi(int(p.data.get("word", 0)), 0, WORDS.size() - 1)], day_words(days(p.data.since))]
	if p.data.get("id", "") == mine().get("id", "-"):
		h.keys = "E  Shake it    RMB  The two of you"
		if Controls.tapped("pick_piece"):
			h.wants_panel.emit("pair", 0)
	else:
		h.keys = "E  Shake it"
	if go and Clock.now - _shaken > 0.8:
		_shaken = Clock.now
		_shake.rpc(p.id)


@rpc("any_peer", "reliable", "call_local")
func _shake(id: int) -> void:
	var p: Base.Piece = together.world.base.pieces.get(id)
	if p == null or p.node == null or not p.parts.has("hearts") or DisplayServer.get_name() == "headless" or Clock.now - float(p.parts.get("shook", -9.0)) < 0.5:
		return
	p.parts["shook"] = Clock.now
	Sfx.play_at("jingle", p.pos + Vector3.UP * 0.3, -16.0, 1.5, 10.0)
	var hearts: MultiMeshInstance3D = p.parts.hearts
	var t := hearts.create_tween()
	for i in 5:
		t.tween_property(hearts, "rotation:y", (0.35 if i % 2 == 0 else -0.35) * (1.0 - i * 0.18), 0.075)
	t.tween_property(hearts, "rotation:y", 0.0, 0.08)
	var hop := hearts.create_tween()
	hop.tween_property(hearts, "position:y", 0.055, 0.12).set_trans(Tween.TRANS_SINE)
	hop.tween_property(hearts, "position:y", 0.0, 0.26).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
