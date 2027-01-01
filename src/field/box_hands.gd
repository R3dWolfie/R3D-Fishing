class_name BoxHands
extends RefCounted
## Paws at the packing table. What you hold goes where you look in the box, E takes out what you look at, closes
## the lid, turns to another card or empties the tin. The host checks every one of them.

const GAP := 0.22

var boxes: FarmBoxes
var _receipt := 0
var _wait := 0.0
var _turn := 0


func reset() -> void:
	_receipt = 0
	_turn = 0


## Our look in the table's own space: [from, way].
static func look(h: Hands, p: Base.Piece) -> Array:
	var inv := p.node.global_transform.affine_inverse()
	return [inv * h.player.eye(), (inv.basis * (h.player.look_basis() * Vector3.FORWARD)).normalized()]


## Where a look meets something lying flat, from the middle of the box. INF when it doesn't.
static func on_floor(ray: Array, high: float) -> Vector2:
	if ray[1].y > -0.05:
		return Vector2.INF
	var at: Vector3 = ray[0] + ray[1] * ((high - ray[0].y) / ray[1].y) - BoxLooks.BOX
	return Vector2(at.x, at.z)


static func _past(ray: Array, at: Vector3) -> float:
	var to: Vector3 = at - ray[0]
	return to.cross(ray[1]).length() if to.dot(ray[1]) > 0.0 else INF


## The thing in the box we look at, -1 for none.
static func thing_at(ray: Array, box: Array) -> int:
	var best := -1
	var least := 1.0
	for i in box.size():
		var wide := BoxData.wide(box[i].i)
		var far := _past(ray, BoxLooks.BOX + Vector3(box[i].x, BoxLooks.FLOOR + box[i].y + wide * 0.35, box[i].z)) / (wide * 0.62)
		if far < least and not FarmBoxes.under(box, i):
			least = far
			best = i
	return best


func use(h: Hands, p: Base.Piece, go: bool) -> void:
	_wait -= h.get_physics_process_delta_time()
	var d := p.data
	var ray := look(h, p)
	var cards: Array = d.get("cards", [])
	var box: Array = d.get("box", [])
	var mine := int(d.get("tin", {}).get(FarmStand.my_key(), 0))
	var item := h.player.held_item if h.player.held == "item" else ""
	h.keys = ""
	if mine > 0 and (_past(ray, BoxLooks.TIN + Vector3.UP * 0.08) < 0.16 or cards.is_empty() and box.is_empty()):
		h.prompt = "E  Take $%d out of the tin" % mine
		if go:
			_ask(p, "box_tin", {})
		return
	if ray[0].y + ray[1].y * 1.4 > BoxLooks.TOP + 0.40 and _board(h, p, cards, go):
		return
	if cards.is_empty():
		h.prompt = "Packing table\nNobody has asked for a box right now"
		return
	var card: Dictionary = cards[0]
	var left := BoxData.missing(card, box)
	var still := "Missing: " + BoxData.list_words(left) if not left.is_empty() else "All they asked for is in it"
	var on := on_floor(ray, BoxLooks.TOP + BoxLooks.FLOOR + 0.05)
	var inside := absf(on.x) < BoxData.SIZE.x + 0.06 and absf(on.y) < BoxData.SIZE.y + 0.06
	if _past(ray, BoxLooks.LID_AT) < 0.20 and not inside:
		_lid(h, p, card, box, go)
		return
	if not item.is_empty() and BoxData.takes(item) and Save.count(item) > 0:
		if box.size() >= BoxData.MOST:
			h.prompt = "The box is full\nLook at the lid to close it"
			return
		if Controls.tapped("turn"):
			_turn = (_turn + 1) % 8
		var at := BoxData.hold(item, on.x, on.y) if inside else Vector2.INF
		if not at.is_finite():
			h.prompt = "For %s: %s\nLook into the box to put it in" % [CafePeople.name_of(card.who), BoxData.list_words(card.asks)]
			return
		var y := BoxData.lie(box, item, at.x, at.y)
		var r := wrapf(h.player.yaw - p.yaw + _turn * PI / 4, 0.0, TAU)
		boxes.view_.ghost(p, item, Vector3(at.x, y if is_finite(y) else BoxData.HIGH, at.y), r, is_finite(y))
		h.prompt = (h.put_line("Put it in", true) if is_finite(y) else "It's too high there") + "\n" + still
		h.keys = "R  Turn it"
		if is_finite(y) and h.puts_in(go) and _wait <= 0.0 and _free():
			_pay(p, item, at, r)
		return
	var n := thing_at(ray, box)
	if n >= 0:
		h.prompt = "E  Take the %s out\n%s" % [Items.name_of(box[n].i).to_lower(), still]
		if go:
			if Save.room_for({box[n].i: 1}):
				_ask(p, "box_out", {"n": n, "item": box[n].i})
				Sfx.play("box_put", -12.0, 1.25)
			else:
				h._say("Your pack is full")
		return
	if not box.is_empty():
		h.prompt = "%d in it, %d fit\n%s" % [box.size(), BoxData.MOST, still]
	else:
		h.prompt = "For %s: %s\n%s" % [CafePeople.name_of(card.who), BoxData.list_words(card.asks), "Hold something you grew and put it in the box" if item.is_empty() else "Only what grows goes in, and jars and eggs"]


func _lid(h: Hands, p: Base.Piece, card: Dictionary, box: Array, go: bool) -> void:
	if box.size() < BoxData.LEAST:
		h.prompt = "The lid. Put at least %d things in first" % BoxData.LEAST
		return
	if p.data.get("shut", []).size() >= BoxData.SHUT:
		h.prompt = "Somebody has to fetch the others first"
		return
	var pay := BoxData.worth(card, box)
	h.prompt = "E  Close the lid, $%d" % pay.sum
	if pay.met < card.asks.size():
		h.prompt += "\nMissing: " + BoxData.list_words(BoxData.missing(card, box))
	elif box.size() < BoxData.FULL or BoxData.kinds(box) < 6:
		h.prompt += "\nA full box with many kinds brings more"
	if go:
		_ask(p, "box_shut", {})


## The cards over the table. True when that's what we look at.
func _board(h: Hands, p: Base.Piece, cards: Array, go: bool) -> bool:
	var ray := look(h, p)
	var best := -1
	var least := 0.24
	for i in BoxData.CARDS:
		var far := _past(ray, BoxLooks.card_at(i))
		if far < least:
			least = far
			best = i
	if best < 0:
		return false
	if best >= cards.size():
		var note: Dictionary = p.data.get("note", {})
		h.prompt = "“%s”\n%s" % [note.words, CafePeople.name_of(note.who)] if not note.is_empty() else "Room for another card"
		return true
	var card: Dictionary = cards[best]
	var n := int(p.data.get("folk", {}).get(card.who, {}).get("n", 0))
	h.prompt = "%s, %s\n%s" % [CafePeople.name_of(card.who), "box number %d" % (n + 1) if n > 0 else "the first time", BoxData.list_words(card.asks)]
	if best > 0:
		h.prompt = "E  Turn to the next card\nFor %s: %s" % [CafePeople.name_of(card.who), BoxData.list_words(card.asks)]
		if go:
			_ask(p, "box_next", {})
			Sfx.play("tear", -20.0, 1.5)
	return true


func _free() -> bool:
	return _receipt == 0 or not boxes.world.base._use_pending.has(_receipt)


func _ask(p: Base.Piece, what: String, data: Dictionary) -> void:
	boxes.world.base.ask(p.id, what, data)
	boxes.world.me.swing()


## It's held for us until the host says yes.
func _pay(p: Base.Piece, item: String, at: Vector2, r: float) -> void:
	var base := boxes.world.base
	_wait = GAP
	_receipt = base._hold_payment({item: 1}, [])
	Save.take({item: 1})
	base._send_paid_use(p.id, "box_put", {"item": item, "x": at.x, "z": at.y, "r": r}, _receipt)
	boxes.world.me.swing()
	Sfx.play("box_put", -8.0, randf_range(0.92, 1.1))
