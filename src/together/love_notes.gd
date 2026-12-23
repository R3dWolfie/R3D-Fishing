class_name LoveNotes
extends Node3D
## A small folded note, left on a bed, a door or a chest for somebody to find. When two belong
## together it's for the other one, and only those two can read it. Otherwise it's for whoever
## finds it. The words are only ever shown, never run or formatted.

const PLACES := ["bed", Bedding.TWO, "door", "gate", "chest", "parts_shelf", "workbench", "kitchen", "table", "dinner_table", "wall", "window", "round_window", "half_wall",
	"bookshelf", "tall_clock", "fireplace", "stove", "sofa", "bench", "sign", "arch", "fence", "farm_stand", "isle_mailbox"]
const LONG := 90                   # characters
const EACH := 8                    # notes one player has out at once
const MOST := 150
const REACH := 3.3
const NEAR := 7.0                  # from here you hear that one is for you

var together: Together
var notes := {}                    # host: id -> {piece, at, n, by, to, from, name, text, day}
var seen := {}                     # id -> {piece, at, n, from, name, text, mine, yours}
var _next := 1
var _nodes := {}                   # id -> Node3D
var _told := {}
var _left := 0.0
var _wait := 0.0
var _spot := {}                    # where the one we write goes: piece, at, n
var _reading := 0                  # the one we look at
var _card: CanvasLayer
var _sheet: PanelContainer
var _settle := 0


func _ready() -> void:
	Net.ended.connect(func(_why: String) -> void:
		for node: Variant in _nodes.values():
			if is_instance_valid(node):
				node.queue_free()
		_nodes.clear()
		seen.clear()
		_told.clear())


func reset() -> void:
	notes = {}
	_next = 1


func save_state() -> Dictionary:
	return notes.duplicate(true)


func load_state(data: Variant) -> void:
	reset()
	if data is not Dictionary:
		return
	for id: Variant in data:
		var row: Variant = data[id]
		if id is int and row is Dictionary and row.has_all(["piece", "at", "n", "by", "to", "from", "name", "text", "day"]) and row.text is String and row.at is Vector3 and row.n is Vector3:
			row.text = clean(row.text)
			notes[id] = row
			_next = maxi(_next, id + 1)


## One line, no more spaces than one at a time, and not too long.
static func clean(text: String) -> String:
	var out := ""
	for i in mini(text.length(), 400):
		var c := text.unicode_at(i)
		out += " " if c < 32 or c == 127 else text[i]
	while out.contains("  "):
		out = out.replace("  ", " ")
	return Base.sign_text(out, LONG)


# ------------------------------------------------------------------ writing one

## Who a note of ours is for.
static func reader() -> String:
	return Pairs.mate_name() if not Pairs.mine().is_empty() else ""


func keys(p: Player) -> String:
	if _reading != 0 and seen.has(_reading) and seen[_reading].text.is_empty():
		return "A note for %s, from %s" % [seen[_reading].name, seen[_reading].from]
	if p.held_item != CoupleThings.NOTE or p.held != "item":
		return ""
	if _spot.is_empty():
		return "Look at a bed, a door or a chest"
	return "LMB  Leave a note for %s" % (reader() if reader() else "whoever finds it")


func hands(h: Hands, delta: float) -> bool:
	_wait -= delta
	_reading = 0
	var p := h.player
	_spot = {}
	if p.held == "item" and p.held_item == CoupleThings.NOTE and not p.sitting:
		var piece := h.aimed_piece()
		if piece != null and piece.kind in PLACES and h._piece_hit.has("normal"):
			var anchor := anchor_of(piece)
			_spot = {"piece": piece.id, "at": anchor.to_local(h._piece_hit.position), "n": (anchor.global_basis.inverse() * (h._piece_hit.normal as Vector3)).normalized()}
			if Controls.tapped("reel") and _wait <= 0.0:
				_wait = 0.4
				h.wants_panel.emit("note", piece.id)
				return true
	_reading = aimed(p)
	var id := _reading
	if id == 0:
		return false
	var it: Dictionary = seen[id]
	if it.text.is_empty():
		return false                # not ours to read, and not in the way of the door it's on
	h.keys = "E  Take it back" if it.mine else "E  Keep it"
	if Controls.tapped("interact") and _wait <= 0.0:
		_wait = 0.4
		_take.rpc_id(1, id)
	return true


## The one we look straight at.
func aimed(p: Player) -> int:
	var eye := p.eye()
	var look := p.look_basis() * Vector3.FORWARD
	var best := 0
	var close := 0.15
	for id: int in _nodes:
		var node: Variant = _nodes[id]
		if not is_instance_valid(node) or not seen.has(id):
			continue
		var to: Vector3 = node.global_position - eye
		var along := to.dot(look)
		if along < 0.2 or along > REACH:
			continue
		var off := (to - look * along).length()
		if off < close and together.world.diving.clear_between(eye, node.global_position - look * 0.10):
			close = off
			best = id
	return best


## The part of a piece a note hangs on: a door's leaf moves.
static func anchor_of(piece: Base.Piece) -> Node3D:
	var leaf: Variant = piece.parts.get("leaf")
	return leaf if leaf is Node3D and is_instance_valid(leaf) else piece.node


## The little window to write in.
static func page(panel: Panels) -> void:
	var notes_: LoveNotes = panel.world.together.notes
	var to := reader()
	var spot := notes_._spot.duplicate()
	# One line to write in, and no more window than that.
	var col := UiKit.card(panel, 660)
	col.add_child(UiKit.label("A note for %s" % to if to else "A note for whoever finds it", 28, UiKit.INK, false))
	var write := func(words: String) -> void:
		notes_.leave(spot, words)
		panel.close()
	panel._write_field(col, "", "Write something kind", LONG, "Leave it", write).grab_focus.call_deferred()
	PairPage._words(col, "%s. Esc puts it away" % ("Only %s and you can read it" % to if to else "Everybody who walks by can read it"), 18)


func leave(spot: Dictionary, words: String) -> void:
	words = clean(words)
	if spot.is_empty() or words.is_empty() or not Save.take({CoupleThings.NOTE: 1}):
		return
	Sfx.play("brush", -10.0, 1.3)
	_stick.rpc_id(1, spot.piece, spot.at, spot.n, words)


# ------------------------------------------------------------------ on the host

@rpc("any_peer", "reliable", "call_local")
func _stick(piece: int, at: Vector3, n: Vector3, words: String) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var token := Pets.owner_token(peer)
	var p: Base.Piece = together.world.base.pieces.get(piece)
	var text := clean(words)
	var why := ""
	if together.world.base.power.limited(peer, "love note", 0.8):
		why = "One note at a time"
	elif p == null or p.kind not in PLACES or token.is_empty() or text.is_empty() or not at.is_finite() or not n.is_finite() or at.length() > 4.0 or n.length() < 0.5 or not Homely.near(together.world.players.get(peer), p, Hands.ARM + 1.4):
		why = "It doesn't stick there"
	elif notes.size() >= MOST or notes.values().filter(func(row: Dictionary) -> bool: return row.by == token).size() >= EACH:
		why = "Enough notes for now. Let them be found first"
	if why:
		_returned.rpc_id(peer, why)
		return
	var row := {"piece": piece, "at": at, "n": n.normalized(), "by": token, "to": "", "from": Net.name_of(peer), "name": "", "text": text, "day": Pairs.now()}
	# Whoever we say it's for, and nobody else, also before they've ever been in this world.
	var pair := together.pairs._of(token, false)
	if not pair.is_empty():
		row.to = pair.b if pair.a == token else pair.a
		row.name = pair.bn if pair.a == token else pair.an
	var id := _next
	_next += 1
	notes[id] = row
	for other: int in Net.roster:
		_hang.rpc_id(other, id, _for(other, row))


## What this player may know of a note: the words are only for the two it's between.
func _for(peer: int, row: Dictionary) -> Dictionary:
	var token := Pets.owner_token(peer)
	var mine: bool = row.by == token
	var yours: bool = row.to == token
	return {"piece": row.piece, "at": row.at, "n": row.n, "from": row.from, "name": row.name, "text": row.text if mine or yours or row.to == "" else "", "day": row.day, "mine": mine, "yours": yours}


@rpc("any_peer", "reliable", "call_local")
func _take(id: int) -> void:
	if not multiplayer.is_server() or not notes.has(id):
		return
	var peer := Net.sender()
	var row: Dictionary = notes[id]
	var token := Pets.owner_token(peer)
	var p: Base.Piece = together.world.base.pieces.get(row.piece)
	if token.is_empty() or token not in [row.by, row.to] and row.to != "" or p == null or not Homely.near(together.world.players.get(peer), p, Hands.ARM + 1.4):
		return
	notes.erase(id)
	_gone.rpc(id)
	if row.by == token:
		_returned.rpc_id(peer, "")
	else:
		_kept.rpc_id(peer, row.from, row.text, row.day)


## Somebody lost everything and is known again under a new key.
func moved(was: String, now: String) -> void:
	for id: int in notes:
		for key: String in ["by", "to"]:
			if notes[id][key] == was:
				notes[id][key] = now
		for peer: int in Net.roster:
			_hang.rpc_id(peer, id, _for(peer, notes[id]))


func send_to(peer: int) -> void:
	for id: int in notes:
		_hang.rpc_id(peer, id, _for(peer, notes[id]))


# ------------------------------------------------------------------ everyone

@rpc("authority", "reliable", "call_local")
func _hang(id: int, row: Dictionary) -> void:
	seen[id] = row
	_left = 0.0
	if row.mine and together.world.me != null and DisplayServer.get_name() != "headless":
		Sfx.play("click", -12.0, 1.4)


@rpc("authority", "reliable", "call_local")
func _gone(id: int) -> void:
	seen.erase(id)
	if _nodes.has(id):
		if is_instance_valid(_nodes[id]):
			_nodes[id].queue_free()
		_nodes.erase(id)


## The paper is ours again: it didn't stick, or we took it back.
@rpc("authority", "reliable", "call_local")
func _returned(why: String) -> void:
	Save.give({CoupleThings.NOTE: 1})
	if why:
		together.noted.emit(why)


@rpc("authority", "reliable", "call_local")
func _kept(from: String, text: String, day: int) -> void:
	Save.love_notes.push_front({"from": from, "text": clean(text), "day": day})
	Save.love_notes = Pairs.tidy_notes(Save.love_notes)
	Save.touch()
	Save.tally_up("notes")
	Sfx.play("pickup", -8.0, 1.15)
	together.noted.emit("Kept. You'll find it again with /together")


## The words are on a slip of paper at the side, clear of the chat, the prompts and the hotbar,
## however long they are.
func _show_card() -> void:
	var on: bool = _reading != 0 and seen.has(_reading) and not seen[_reading].text.is_empty() and Net.active and not Controls.menu_open and not Controls.clean
	if not on:
		if _card != null:
			_card.hide()
		return
	if _card == null:
		_card = CanvasLayer.new()
		_card.layer = 8
		add_child(_card)
		_sheet = PanelContainer.new()
		_sheet.add_theme_stylebox_override("panel", UiKit.box(CoupleLooks.PAPER, UiKit.INK, 12))
		_sheet.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_sheet.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_sheet.offset_right = -24
		_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.add_child(_sheet)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		_sheet.add_child(col)
		for size: int in [16, 19, 14]:
			var l := UiKit.label("", size, UiKit.INK, false)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(l)
	var it: Dictionary = seen[_reading]
	var view := _sheet.get_viewport_rect().size
	var now := hash([it, view])
	if _card.visible and _sheet.get_meta("now", 0) == now:
		if _settle > 0:
			_settle -= 1            # labels know their height a frame or two after their width
			_sheet.reset_size()
		return
	_sheet.set_meta("now", now)
	_settle = 4
	var wide := clampf(view.x - 556.0, 210.0, 300.0)          # the chat ends at 500
	_sheet.offset_top = roundf(view.y * 0.43)
	var lines: Array = _sheet.get_child(0).get_children()
	if it.mine:
		lines[0].text = "Your note for %s" % (it.name if it.name else "whoever finds it")
	else:
		lines[0].text = "%s wrote" % it.from
	lines[1].text = it.text
	lines[2].text = Pairs.date(int(it.day)) if int(it.get("day", 0)) > 0 else ""
	lines[2].visible = not lines[2].text.is_empty()
	for l: Label in lines:
		# A label only knows how high it is once it knows how wide: tell it both.
		l.custom_minimum_size = Vector2(wide - 32.0, 0)
		l.size = Vector2(wide - 32.0, 0)
	_sheet.custom_minimum_size.x = wide
	_sheet.reset_size()
	_card.show()


func _process(delta: float) -> void:
	_left -= delta
	if not Net.dedicated:
		_show_card()
	if not Net.active:
		return
	var me := together.world.me
	if _left <= 0.0:
		_left = 0.5
		if multiplayer.is_server():
			for id: int in notes.keys():
				if not together.world.base.pieces.has(notes[id].piece):
					notes.erase(id)
					_gone.rpc(id)
		if Net.dedicated:
			return
		for id: int in seen:
			var piece: Base.Piece = together.world.base.pieces.get(seen[id].piece)
			if piece == null or piece.node == null:
				continue
			if not is_instance_valid(_nodes.get(id)):
				_nodes[id] = _make(seen[id], anchor_of(piece))
			if me != null and seen[id].yours and not _told.has(id) and me.global_position.distance_to(_nodes[id].global_position) < NEAR:
				_told[id] = true
				together.noted.emit("%s left you a note, on the %s" % [seen[id].from, Pieces.LIST[piece.kind].name.to_lower()])
				Sfx.play("ask", -10.0, 1.1)
	# The ones for us stir a little, so they catch the eye.
	for id: int in _nodes:
		if seen.has(id) and seen[id].yours and is_instance_valid(_nodes[id]):
			_nodes[id].get_child(0).rotation.z = 0.10 * sin(Clock.now * 3.1 + id) * maxf(0.0, sin(Clock.now * 0.9 + id))


func _make(row: Dictionary, anchor: Node3D) -> Node3D:
	var node := Node3D.new()
	anchor.add_child(node)
	var n: Vector3 = row.n
	var up := Vector3.UP if absf(n.y) < 0.8 else Vector3.FORWARD
	node.transform = Transform3D(Basis.looking_at(n, up, true), (row.at as Vector3) + n * 0.012)
	var mi := MeshInstance3D.new()
	mi.mesh = CoupleLooks.note()
	mi.material_override = Critter.felt()
	node.add_child(mi)
	return node
