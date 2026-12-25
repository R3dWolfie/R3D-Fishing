class_name ScoopHands
extends RefCounted
## Paws at the ice cream counter. Look at the press or at a tub: a click puts in what you hold, E
## does the next thing there is to do. Then click whoever asked for it.

const TIGHT := 0.94
const GUEST_REACH := 4.6

var scoop: Scoop
var _news := ""                     # why nobody comes, looked up now and then
var _news_at := 0


static func keys(item: String) -> String:
	return "LMB  Drink it" if ScoopData.kind_of(item) != "cone" else "LMB  Lick it"


func _look(p: Player, at: Vector3, reach: float) -> float:
	return scoop.world.cafe.hands._look(p, at, reach)


func _exchange(p: Base.Piece, action: String, lane: String, item: String, spot: int) -> void:
	scoop.world.base.kitchen.exchange(p, action, lane, item, spot)
	scoop.world.me.swing()


# ------------------------------------------------------------------ people

## True when what we look at used the click: a swimmer in the queue, or somebody who could have one.
func people(h: Hands) -> bool:
	var p := h.player
	if p.swimming or p.sitting:
		return false
	# With our eyes on the counter it's about the counter, whoever stands behind it.
	var hit: Object = h._piece_hit.get("collider")
	var piece := scoop.world.base.pieces.get(hit.get_meta("piece")) as Base.Piece if hit != null and hit.has_meta("piece") else null
	if piece != null and piece.kind == ScoopData.BAR:
		return false
	var held := p.held_item if ScoopData.treat(p.held_item) else ""
	var best := {}
	var most := TIGHT
	for v: Dictionary in scoop.swimmers.values():
		if v.phase != "queue":
			continue
		var d := _look(p, scoop.head_of(v) - Vector3.UP * 0.25, GUEST_REACH)
		if d > TIGHT and not held.is_empty() and ScoopData.same(held, v.want):
			d += 0.03                       # whoever wants what's in our paw is easier to find
		if d > most:
			most = d
			best = v
	if not best.is_empty():
		_swimmer(h, best, held)
		return true
	return not held.is_empty() and _give(h, held)


func _swimmer(h: Hands, v: Dictionary, held: String) -> void:
	var name_ := ScoopPeople.name_of(v.who)
	if String(v.want).is_empty():
		h.prompt = "%s is still choosing" % name_
	elif not held.is_empty() and ScoopData.same(held, v.want):
		h.prompt = "LMB  Hand it to %s" % name_
		h.keys = ""
		var p := scoop.world.base.pieces.get(v.bar) as Base.Piece
		if Controls.tapped("reel") and p != null:
			_exchange(p, "serve", "swim", held, v.id)
		return
	else:
		h.prompt = "%s would like %s, %s" % [name_, ScoopData.one(v.want), _how(v)]
		h.keys = ""
	h.prompt += "\nE  Say hello"
	if Controls.tapped("interact"):
		scoop.greet(v.id)


## Where it's made, in a few words.
func _how(v: Dictionary) -> String:
	var parts := ScoopData.parts(v.want)
	match ScoopData.kind_of(v.want):
		"juice":
			return "from the press"
		"warm":
			return "from the press and then the copper plate"
	if parts.size() == 1:
		return "from the tub"
	return "twice from the tub" if parts[0] == parts[1] else "from one tub and then the other"


## A cone or a glass for a neighbour, or for an islander on their island.
func _give(h: Hands, held: String) -> bool:
	var p := h.player
	var world := scoop.world
	var spot := 0
	for home: int in world.neighbours.homes:
		var actor: NeighbourActor = world.neighbours.actors.get(home)
		if actor != null and actor.visible and _look(p, actor.position + Vector3.UP * 0.75, GUEST_REACH) > 0.93 and scoop.taker_at(home).is_finite():
			spot = home
	for site: IsleSite in world.isles.sites.values():
		if site.actor != null and site.actor.critter != null and site.actor.critter.visible and _look(p, site.actor.position + Vector3.UP * 0.8, GUEST_REACH) > 0.93 and scoop.taker_at(-1 - site.index).is_finite():
			spot = -1 - site.index
	if spot == 0 or world.base.pieces.is_empty():
		return false
	if spot > 0:
		h.prompt = world.neighbours.talk.hands(p)
	h.prompt = "LMB  Give %s the %s" % [scoop.taker_name(spot), "cone" if ScoopData.kind_of(held) == "cone" else "juice"] + ("\n" + h.prompt if not h.prompt.is_empty() else "")
	h.keys = ""
	if Controls.tapped("reel"):
		# Receipts are for pieces, and any piece of the world will do.
		_exchange(world.base.pieces.values()[0], "serve", "treat", held, spot)
	return true


# ------------------------------------------------------------------ the counter

## Which part we look at: 0 the press, 1 and 2 the tubs, 3 the warm plate in winter.
func part(h: Hands, p: Base.Piece) -> int:
	var eye := h.player.eye()
	var dir := h.player.look_basis() * Vector3.FORWARD
	var most := -1.0
	var out := 0
	for i in (4 if Scoop.cold_out() else 3):
		var d := dir.dot((p.node.to_global(ScoopLooks.PARTS[i]) - eye).normalized())
		if d > most:
			most = d
			out = i
	return out


## True when the counter used the keys. With the brush, a bucket or a piece on the hammer it doesn't.
## A hammer with nothing on it still reads what the counter says, and X is still the hammer's.
func piece(h: Hands, p: Base.Piece) -> bool:
	var hammer := h.player.held == "hammer"
	if hammer and h.builder.kind and not Controls.tapped("interact") or h.player.held in ["brush", "bucket", "paper_roller"]:
		return false
	var at := part(h, p)
	scoop.view.point(p.id, at)
	h.keys = ""
	match at:
		0: _press(h, p)
		3: _warm(h, p)
		_: _tub(h, p, at)
	if h.keys:
		h.prompt = h.prompt.get_slice("\n", 0)       # how much is in it can be seen
	var news := why_nobody(p) if h.keys.is_empty() else ""
	if not news.is_empty() and not h.prompt.contains("\n"):
		h.prompt += "\n" + news
	if hammer and not Controls.tapped("interact"):
		h.keys = "RMB  Pieces    X  Take away"
		return false
	return true


func _press(h: Hands, p: Base.Piece) -> void:
	var pr := ScoopData.press(p)
	var held := h.player.held_item
	var id := ScoopData.flavour(held)
	var whole := int(pr.whole)
	var glasses := int(pr.glasses)
	var go := Controls.tapped("interact")
	var fits: bool = ScoopData.juicy(id) and whole < ScoopData.WHOLE_MOST and (pr.fruit == id or whole + glasses <= 0)
	if glasses > 0:
		h.prompt = "E  Pour a glass of %s juice" % ScoopData.word(pr.fruit)
		h.prompt += "\n%s in the jar%s" % ["One glass" if glasses == 1 else "%d glasses" % glasses, ", and fruit for more" if whole > 0 else ""]
	elif whole > 0:
		h.prompt = "E  Press the %s" % _fruit(pr.fruit, whole)
	if fits:
		var line := h.put_line("Put %s in the press" % _one(held))
		if h.prompt.is_empty():
			h.prompt = line
		else:
			h.keys = line if line.begins_with("LMB") else ""
		if h.puts_in(go and whole + glasses <= 0):
			_exchange(p, "serve", "scoop", held, 0)
			return
	elif h.prompt.is_empty():
		h.prompt = "The press makes juice. Put fruit in: a coconut, a lemon, a tomato"
		if ScoopData.creamy(id):
			h.prompt = "%s goes in a tub, for ice cream" % ScoopData._big(ScoopData.word(id))
	elif ScoopData.juicy(id) and pr.fruit != id:
		h.keys = "There's still %s in it" % ScoopData.word(pr.fruit)
	if go and glasses > 0:
		_exchange(p, "take", "scoop", "juice_" + str(pr.fruit), 0)
	elif go and whole > 0:
		scoop.squeeze(p)
		h.player.swing()


func _tub(h: Hands, p: Base.Piece, spot: int) -> void:
	var t: Dictionary = ScoopData.tubs(p)[spot - 1]
	var held := h.player.held_item
	var id := ScoopData.flavour(held)
	var n := int(t.n)
	var go := Controls.tapped("interact")
	var more := ScoopData.kind_of(held) == "cone" and ScoopData.parts(held).size() == 1
	if n > 0:
		h.prompt = ("E  Another scoop on top, %s" if more else "E  A scoop of %s on a cone") % ScoopData.word(t.id)
		h.prompt += "\n%s left" % ("One scoop" if n == 1 else "%d scoops" % n)
	if ScoopData.creamy(id) and (n <= 0 or t.id == id) and n + ScoopData.EACH <= ScoopData.TUB:
		var line := h.put_line("Make %s ice cream" % ScoopData.word(id))
		if h.prompt.is_empty():
			h.prompt = line
		else:
			h.keys = line if line.begins_with("LMB") else ""
		if h.puts_in(go and n <= 0):
			_exchange(p, "serve", "scoop", held, spot)
			return
	elif h.prompt.is_empty():
		h.prompt = "There's ice in it. Put fruit, honey or chocolate in"
		if ScoopData.juicy(id):
			h.prompt = "%s goes in the press, for juice" % ScoopData._big(ScoopData.word(id))
	elif ScoopData.creamy(id) and t.id != id:
		h.keys = "There's still %s in it" % ScoopData.word(t.id)
	if go and n > 0:
		if more:
			var both := "%s.%s" % [held, t.id]
			if scoop.world.base.kitchen._room_for(both, held):
				_exchange(p, "serve", "scoop", held, spot)
			else:
				h._say("Your pack is full")
		else:
			_exchange(p, "take", "scoop", "cone_" + str(t.id), spot)


func _warm(h: Hands, p: Base.Piece) -> void:
	var held := h.player.held_item
	if ScoopData.kind_of(held) != "juice":
		h.prompt = "The copper plate warms a glass of juice"
		return
	h.prompt = "E  Warm it up"
	if Controls.tapped("interact"):
		if scoop.world.base.kitchen._room_for("warm_" + ScoopData.parts(held)[0], held):
			_exchange(p, "serve", "scoop", held, 3)
		else:
			h._say("Your pack is full")


## Why there's nobody in the queue, "" when there's no reason worth a line.
func why_nobody(p: Base.Piece) -> String:
	if Time.get_ticks_msec() < _news_at and Time.get_ticks_msec() > _news_at - 900:
		return _news
	_news_at = Time.get_ticks_msec() + 800
	var w := scoop.way(p)
	if not w.why.is_empty():
		_news = w.why
	elif not scoop.queue_of(p.id).is_empty():
		_news = ""
	elif not Scoop.open_now():
		_news = "Nobody swims at night. They come in the morning"
	elif ScoopData.empty(p):
		_news = "Swimmers come when there's something in it"
	elif scoop.world.weather.is_raining():
		_news = "Few people swim in the rain"
	elif Scoop.cold_out():
		_news = "Few people swim in winter, and they like it warm"
	else:
		_news = ""
	return _news


static func _one(item: String) -> String:
	return StockData.count_words(Honey.plain(item), 1)


static func _fruit(id: String, n: int) -> String:
	if id in ["cherry", "sea_grapes"]:
		return "cherries" if id == "cherry" else "sea grapes"
	var one := ScoopData.word(id)
	return one if n == 1 else (one + ("es" if one == "tomato" else "s"))
