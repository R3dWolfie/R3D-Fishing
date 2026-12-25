class_name TradeHands
extends RefCounted
## Paws at the machines. Everything is a look and a click: put in what you hold, hold the button and do the
## thing itself, then one label after the other.

const TAP := 0.20                   # a shorter press puts something in, a longer one stirs
const SEND_EVERY := 0.15
const NEXT_LABEL := 0.24            # keep the button down and the next one follows

var trade: Trade
var _on := 0                        # the machine we're stirring at
var _bench_of := 0                  # the one whose jars get labels
var _phase := Vector2(0.0, 31.0)
var _moved := false
var _sent := -10.0
var _press := 0
var _press_at := 0.0
var _popped := {}                   # machine -> the last bubble our spoon got
var _label_at := -10.0
var _label_on := 0                  # the place on the steps it went to
var _labels_until := -10.0
var _view := 0.0
var _waxing := false                # it's the stick with the candles, not the spoon
var _down := false                  # and it's in the wax
var _dip_at := -10.0
var _push_at := -10.0
var _push_on := 0                   # the jar our paw went to
var _pushes_until := -10.0
var _pushing_at := -10.0            # when there was last something to push
var _pushed := {}                   # tub -> {jar: when we pushed it}


func pause() -> void:
	_on = 0
	_press = 0
	_down = false


## The mouse belongs to the spoon while the button is down.
func mouse(motion: Vector2) -> bool:
	if _on == 0 or _waxing or not Controls.held("reel") or trade.world.me.frozen:
		return false
	var next := (_phase + motion).limit_length(55.0)
	if next.length() > 9.0:
		_phase = next
		_moved = true
	return true


## Both paws are busy: whatever we hold is put away meanwhile.
func busy() -> bool:
	return _on != 0 or labelling() or pushing()


## Paws on a spoon or on the stick with the candles.
func turning() -> bool:
	return _on != 0


## With labels to stick on, that's what's in our paw.
func labelling() -> bool:
	return Clock.now < _labels_until and Clock.now > _labels_until - 1.0


## How far the paw with the label is on its way to the jar, 0 to 1, and which jar that is.
func slap() -> Array:
	var t := (Clock.now - _label_at) / 0.22
	return [sin(PI * clampf(t, 0.0, 1.0)), _label_on]


## At the tub, with our paw over the jars.
func pushing() -> bool:
	return Clock.now < _pushes_until and Clock.now > _pushes_until - 1.0


## The same for the paw that pushes: down fast, and up again.
func shove() -> Array:
	var t := Clock.now - _push_at
	return [smoothstep(-0.02, 0.07, t) * (1.0 - smoothstep(0.15, 0.32, t)), _push_on]


## When our own paw last pushed that jar, so that we needn't wait for the host to see it go down.
func pushed(id: int, jar: int) -> float:
	return _pushed.get(id, {}).get(jar, -10.0)


## Our stick with the candles: [is it in the wax, seconds since], [] when it isn't in our paws.
func dipping(id: int) -> Array:
	return [_down, Clock.now - _dip_at] if _on == id and _waxing else []


func machine() -> Base.Piece:
	return trade.base.pieces.get(_on if _on != 0 else _bench_of)


## Has this player done it that often? Then nobody has to say how.
static func _knows(what: String, often: int) -> bool:
	return float(Save.tally.get(what, 0)) > often


## Where our spoon is, for the machine that's asked about: [angle, seconds since], [] when it isn't ours.
func stirring(id: int) -> Array:
	return [_angle(), 0.0] if _on == id and not _waxing else []


func popped(id: int) -> int:
	return _popped.get(id, -1)


## The spoon's angle in the machine's own space, whichever side of it we stand on.
func _angle() -> float:
	return wrapf(_phase.angle() + _view, -PI, PI)


# ------------------------------------------------------------------ looking at one

## True when the machine used the keys.
func piece(h: Hands, p: Base.Piece, _delta: float) -> bool:
	if h.player.swimming or p == null or not p.kind in Goods.PIECES:
		pause()
		return not h.player.swimming and _crate(h)
	if Goods.GROWS.has(p.kind):
		pause()
		return false
	if p.kind == Goods.SIGN:
		pause()
		return _sign(h, p)
	if h.player.building() and h.builder.kind or h.player.held in ["brush", "bucket", "paper_roller"]:
		pause()
		return false
	if _on != p.id or GoodsWork.work(p).is_empty():
		_on = 0
	h.cooking.using_kitchen = true             # the same click doesn't cast the rod
	h.keys = ""
	_view = p.yaw - h.player.yaw
	if _on == 0 and (_at_bench(h, p) or GoodsWork.work(p).is_empty() and GoodsWork.bare(p) > 0):
		_bench(h, p)
	else:
		match p.kind:
			Goods.POT:
				_pot(h, p)
			Goods.BARREL:
				_tub(h, p)
	if h.player.held == "hammer":
		return false
	return true


## Do we look at what's finished, or at the work? Where our look meets the height of the steps says so.
func _at_bench(h: Hands, p: Base.Piece) -> bool:
	if GoodsWork.cleared(p):
		return false
	if p.kind == Goods.BARREL:
		return true
	var back := p.node.global_transform.affine_inverse()
	var eye := back * h.player.eye()
	var dir := back.basis * (h.player.look_basis() * Vector3.FORWARD)
	var t := (0.62 - eye.y) / dir.y if dir.y < -0.05 else 6.0
	var at := eye + dir * minf(t, 6.0)
	return Vector2(at.x - GoodsLooks.POT_AT.x, at.z - GoodsLooks.POT_AT.z).length() > 0.62


# ------------------------------------------------------------------ the finished ones

func _bench(h: Hands, p: Base.Piece) -> void:
	var left := GoodsWork.bare(p)
	if Clock.now - _pushing_at < 0.6:
		_pushes_until = Clock.now + 0.1
		return                           # somebody else had the last one: a push that comes too late is no label
	if left > 0:
		_labels_until = Clock.now + 0.30
		_bench_of = p.id
		if not _knows("labels", 18):
			h.prompt = "%s to go" % ("One" if left == 1 else str(left))
			h.keys = "LMB  Stick your label on"
		if Controls.held("reel") and Clock.now - _label_at > NEXT_LABEL or Controls.tapped("reel"):
			_label_at = Clock.now
			_label_on = GoodsWork.next_bare(p)
			trade.base.ask(p.id, "trade_label", {"spot": _label_on})
			Save.tally_up("labels")
		return
	var out := Works.out(p)
	var fits := PackOrder.fit(Save.pack, out, Save.slots()) if not out.is_empty() else {}
	if fits.is_empty():
		h.prompt = "Your pack is full"
		return
	h.prompt = "E  Take %s" % _list(fits)
	if Controls.tapped("interact"):
		trade.base.ask(p.id, "trade_take", {"items": fits})
		h.player.swing()


static func _list(items: Dictionary) -> String:
	var parts := PackedStringArray()
	for item: String in items:
		var it := Goods.read(item)
		if not it.is_empty():
			parts.append("%s, %s" % [Goods.some(items[item], it.good, it.raw), "★".repeat(it.stars)])
	return " and ".join(parts) if parts.size() < 3 else "%d things" % Tidy.held(items)


# ------------------------------------------------------------------ the pot

func _pot(h: Hands, p: Base.Piece) -> void:
	var w := GoodsWork.work(p)
	var fits := _fits(h, p)
	if w.is_empty():
		_first(h, p, fits, "Big pot", "Hold fruit for jam, or beeswax for candles")
		return
	if float(w.done) >= 1.0:
		h.prompt = "" if GoodsWork.cleared(p) else "It's ready, and needs room on the steps"
		_on = 0
		return
	_waxing = GoodsWork.good(p) == "candle"
	if _waxing:
		_wax(h, p, w, fits)
		return
	# Said until one gets it: gone after two times round, and not said again to anybody who has made three.
	if _knows("pots", 3) or float(w.done) * (GoodsWork.TURNS * int(w.n) + 1.0) > 2.0:
		h.prompt = "" if _on != 0 or fits > 0 else _what_is_in(w)
	else:
		h.prompt = "Pop the fat bubbles with your spoon" if float(w.done) > 0.0 else _what_is_in(w)
		h.keys = "Hold LMB and circle to stir"
	if fits > 0:
		h.keys = _more(h, p, fits, h.keys)
	_tap_or_turn(h, p, h.player.held_item, fits)


## What we hold and could put in, how many of it.
func _fits(h: Hands, p: Base.Piece) -> int:
	var held := h.player.held_item if h.player.held == "item" else ""
	return mini(Works.accepts(p, held), Save.count(held)) if held else 0


## A machine with nothing in it.
func _first(h: Hands, p: Base.Piece, fits: int, name_: String, wants: String) -> void:
	if fits <= 0:
		h.prompt = name_
		h.keys = wants
		TidyHands.fetch(h, _wanted(p), Controls.tapped("interact"), 20)
		return
	h.prompt = h.put_line("Put in %s" % _some(fits, h.player.held_item), true)
	if h.puts_in(Controls.tapped("interact")):
		_put(h, p, h.player.held_item, fits)


static func _more(_h: Hands, _p: Base.Piece, fits: int, keys: String) -> String:
	return "LMB  Put in %s more" % ("one" if fits == 1 else str(fits)) + ("    " + keys if not keys.is_empty() else "")


## "3 cherries, that's 6 jars".
static func _what_is_in(w: Dictionary) -> String:
	var said := _some(w.n, w.raw)
	return "%s in, that's %d %s" % [said.left(1).to_upper() + said.substr(1), int(w.n) * Goods.EACH, "candles" if w.raw in Goods.WAX else "jars"]


# ------------------------------------------------------------------ candles in the pot

## The button is the paw: down with it, and up when it's let go.
func _wax(h: Hands, p: Base.Piece, w: Dictionary, fits: int) -> void:
	var since := Clock.now - _dip_at
	if not _knows("waxes", 3) and int(w.all) < 3:
		h.prompt = "Let it drip" if _on == p.id and not _down and int(w.all) > 0 and since < Candles.DRIPS else (_what_is_in(w) if int(w.all) == 0 else "Once more")
		h.keys = "Hold LMB to dip, let go to lift it out"
	elif _on == 0 and fits <= 0:
		h.prompt = _what_is_in(w)
	if fits > 0:
		h.keys = _more(h, p, fits, h.keys)
	if Controls.tapped("reel"):
		_press = p.id
		_press_at = Clock.now
	var hold := Controls.held("reel") and _press == p.id
	if fits > 0 and _press == p.id and not _down:
		if not hold:
			_press = 0
			_put(h, p, h.player.held_item, fits)
			return
		if Clock.now - _press_at < TAP:
			return
	if hold and not _down:
		if int(w.all) == 0 and _on != p.id:
			Save.tally_up("waxes")
		_down = true
		_on = p.id
		_dip_at = Clock.now
		trade.beat(p, "dip", 0.0)
	elif not hold and _down and since > Candles.UNDER + 0.04:           # a short click is a whole dip too
		_down = false
		_dip_at = Clock.now
		trade.beat(p, "lift", 0.0)
	elif not _down and _on == p.id and since > Candles.KEPT:
		_on = 0


# ------------------------------------------------------------------ the pickle tub

func _tub(h: Hands, p: Base.Piece) -> void:
	var w := GoodsWork.work(p)
	var fits := _fits(h, p)
	if w.is_empty():
		_first(h, p, fits, "Pickle tub", "Hold vegetables for pickles")
		return
	var hits := int(w.get("hits", 0))
	_bench_of = p.id
	_pushes_until = Clock.now + 0.30
	_pushing_at = Clock.now
	if not _knows("tubs", 3) and hits < 3:
		h.prompt = _what_is_in(w) if hits == 0 else "They come up again"
		h.keys = "LMB  Push it down"
	if fits > 0:
		h.keys = "E  Put in %s more" % ("one" if fits == 1 else str(fits)) + ("    " + h.keys if not h.keys.is_empty() else "")
		if Controls.tapped("interact"):
			_put(h, p, h.player.held_item, fits)
			return
	if not Controls.tapped("reel") or Clock.now - _push_at < 0.13:
		return
	var jar := Pickles.aim(h.player, p)
	if jar < 0:
		return
	_push_at = Clock.now
	_push_on = jar
	if w.get("up", []).any(func(one: Array) -> bool: return int(one[0]) == jar and Clock.now >= float(one[1])) and pushed(p.id, jar) < Clock.now - 0.3:
		if hits == 0:
			Save.tally_up("tubs")
		_pushed.get_or_add(p.id, {})[jar] = Clock.now
		trade.beat(p, "push", jar)
		h.player.shake = maxf(h.player.shake, 0.16)
	else:
		Sfx.play("goods_in", -14.0, 1.5)


# ------------------------------------------------------------------ jam in the pot

func _tap_or_turn(h: Hands, p: Base.Piece, held: String, fits: int) -> void:
	if Controls.tapped("reel"):
		_press = p.id
		_press_at = Clock.now
	if _press == p.id and fits > 0:
		if not Controls.held("reel"):
			_press = 0
			_put(h, p, held, fits)
			return
		if Clock.now - _press_at < TAP:
			return
	if not Controls.held("reel") or _press != p.id:
		_on = 0
		return
	if _on != p.id and float(GoodsWork.work(p).done) <= 0.0:
		Save.tally_up("pots")
	if _on != p.id:
		_on = p.id
		_moved = true
		_phase = Vector2.from_angle(_phase.angle()) * 31.0
	if _moved and Clock.now - _sent > SEND_EVERY:
		_sent = Clock.now
		_moved = false
		trade.beat(p, "stir", _angle())
	var k := GoodsWork.bubble_now()
	var age := Clock.now - k * GoodsWork.BUBBLE
	if GoodsWork.done(p) > 0.0 and age > 0.22 and age < GoodsWork.BUBBLE_LIVES and int(_popped.get(p.id, -1)) < k and absf(wrapf(_angle() - GoodsWork.bubble_angle(p, k), -PI, PI)) < GoodsWork.POP_REACH:
		_popped[p.id] = k
		trade.beat(p, "pop", k)
		h.player.shake = maxf(h.player.shake, 0.18)


func _put(h: Hands, p: Base.Piece, item: String, n: int) -> void:
	trade.pay(p, "trade_fill", {item: n})
	h.player.swing()
	Sfx.play("goods_in", -5.0, randf_range(0.94, 1.08))


static func _some(n: int, raw: String) -> String:
	return "one %s" % ("lump of beeswax" if raw in Goods.WAX else Goods.word(raw)) if n == 1 else "%d %s" % [n, Goods.words(raw)]


## What this machine can use, the things we carry first.
func _wanted(p: Base.Piece) -> Array:
	var out: Array = Save.pack.keys().filter(func(item: String) -> bool: return Works.accepts(p, item) > 0)
	for raw: String in Goods.JAMS + Goods.WAX if p.kind == Goods.POT else Goods.PICKLES:
		if not raw in out:
			out.append(raw)
	return out


# ------------------------------------------------------------------ the sign

func _sign(h: Hands, p: Base.Piece) -> bool:
	if h.player.building() and h.builder.kind:
		return false
	h.cooking.using_kitchen = true
	h.keys = ""
	var code: String = p.data.get("company", "")
	var r := Companies.row(code)
	var mine := Companies.mine()
	var go := Controls.tapped("interact")
	if r.is_empty():
		h.prompt = "E  Give your company a name and a label"
		if go:
			CompanyPage.begin(p.id, mine)
			h.wants_panel.emit(CompanyPage.KIND, p.id)
	elif code != mine:
		h.prompt = r.name
		h.keys = "E  Sign it, and it's your company too"
		if go:
			trade.base.ask(p.id, "trade_sign")
			h.player.swing()
			Sfx.play("brush", -6.0, 1.3)
	else:
		var letter := OrderMail.next(trade)
		h.prompt = _news(code, letter)
		h.keys = ("E  Read %s's letter    " % letter[1] if not letter.is_empty() else "") + "RMB  Name and label"
		if go and not letter.is_empty():
			LetterPage._open = letter[0]
			h.wants_panel.emit("read_letter", 0)
		elif go:
			trade.view.wobble(p)
			Sfx.play("creak", -14.0, 1.5)
		elif Controls.tapped("pick_piece"):
			CompanyPage.begin(p.id, code)
			h.wants_panel.emit(CompanyPage.KIND, p.id)
	return h.player.held != "hammer"


## One line: what's to do next.
func _news(code: String, letter: Array) -> String:
	if not letter.is_empty() and String(letter[0]).ends_with(":ask"):
		var words := OrderLetters.wants(OrderMail.waiting(trade).kind)
		return words.left(1).to_upper() + words.substr(1)
	for r: Dictionary in trade.orders.of(code, ["open"]):
		return "%s wants %s, %d are in the crate" % [OrderLetters.name_of(r.kind), OrderLetters.wants(r.kind, r.raw), Orders.filled(r)]
	if not trade.orders.of(code, ["full"]).is_empty():
		return "Your crate on the pier wants its lid"
	if not trade.orders.of(code, ["packed"]).is_empty():
		return "The market boat comes for your crate"
	var orders := int(Companies.row(code).get("orders", 0))
	if orders == 0:
		return "People will write when they want something"
	# What it could be next.
	for kind: String in Goods.GROWS:
		if not trade.stands(code, kind):
			var left: int = Goods.GROWS[kind] - orders
			return "You can build %s now" % Goods.GROWS_TO[kind] if left <= 0 else "%s, and you can build %s" % ["One more order" if left == 1 else "%d more orders" % left, Goods.GROWS_TO[kind]]
	return "%d orders sent off so far" % orders


# ------------------------------------------------------------------ the crates on the pier

func _crate(h: Hands) -> bool:
	if h.player.building() and h.builder.kind or h.player.sitting:
		return false
	for r: Dictionary in trade.orders.list:
		if not r.state in ["open", "full", "packed"] or not trade.world.isles.aimed(h.player, Orders.crate_at(r.spot) + Vector3.UP * 0.3, Orders.REACH, 0.955, false):
			continue
		h.cooking.using_kitchen = true
		h.keys = ""
		var name_ := OrderLetters.name_of(r.kind)
		if r.state == "packed":
			h.prompt = "For %s. The market boat comes for it" % name_
			return true
		if r.state == "full":
			h.prompt = "LMB  Put the lid on"
			if Controls.tapped("reel"):
				trade.base.ask(0, "trade_lid", {"order": r.id})
			return true
		var missing := int(r.n) - Orders.filled(r)
		h.prompt = "For %s: %s" % [name_, OrderLetters.wants(r.kind, r.raw) if missing == int(r.n) else ("one to go" if missing == 1 else "%d to go" % missing)]
		var held := h.player.held_item if h.player.held == "item" else ""
		if Goods.is_one(held) and Save.count(held) > 0:
			var why := Orders.why_not(r, held)
			if why:
				h.prompt = why
				return true
			var n := mini(missing, Save.count(held))
			h.keys = h.put_line("Put in %s" % Goods.some(n, Goods.read(held).good, Goods.read(held).raw), true)
			if h.puts_in(Controls.tapped("interact")):
				trade.pay_crate(r, held, n)
				h.player.swing()
			return true
		if held == "candle" and OrderLetters.spec(r.kind).good == "candle":
			h.prompt = "They want fat ones, out of the big pot"
			return true
		var fits: Array = Save.pack.keys().filter(func(item: String) -> bool: return Goods.is_one(item) and Orders.why_not(r, item).is_empty())
		if not fits.is_empty():
			TidyHands.fetch(h, fits, Controls.tapped("interact"), missing)
		return true
	return false
