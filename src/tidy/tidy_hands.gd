class_name TidyHands
extends RefCounted
## What your paws do with all of this: empty and wind a crab, give a chest its sign, hang a
## line, and the one press that puts everything away.

const LOOK_EVERY := 30              # physics frames between two looks through the chests around

static var _count := 0             # how many things in the pack have a home here
static var _next := 0
static var _from := 0              # the end a line in your paws starts at
static var _preview: TidyPreview
static var _made := [0, "", ""]    # what a machine said last: [when, which, words]


# ------------------------------------------------------------------ put away

## P at home. Returns the words for the line over the hotbar, with how much would go.
static func tick(h: Hands, keys: String) -> String:
	var player := h.player
	var tidy := player.world.base.tidy
	_arrived(h)
	if Controls.tapped("put_away"):
		_next = 0
		var why := tidy.put_away()
		if why:
			h._say(why)
			Sfx.play("tick", -8.0, 0.8)
		else:
			player.swing()
			Sfx.play("pickup", -8.0, 0.8)
	var now := Engine.get_physics_frames()
	if now >= _next or now < _next - LOOK_EVERY:
		_next = now + LOOK_EVERY
		_count = Tidy.held(Tidy.planned(Tidy.plan(player.world.base, player.global_position, Tidy.spare())))
	if Controls.block():
		return keys                    # there's a button for it in the pack
	if _count <= 0 or player.angler.state != Angler.State.IDLE or player.building():
		return keys
	return keys + ("    " if keys else "") + "P  Put %d thing%s away" % [_count, "" if _count == 1 else "s"]


# ------------------------------------------------------------------ gatherers, barrels and signs

## The pieces of this part of the game. False for anything else.
static func use(h: Hands, p: Base.Piece, go: bool) -> bool:
	var tidy := h.player.world.base.tidy
	match p.kind:
		TidyData.CRAB, TidyData.SNAIL, TidyData.MOLE:
			_toy(h, tidy, p, go)
			return true
		TidyData.CRADLE:
			_cradle(h, tidy, p, go)
			return true
		TidyData.BARREL:
			var n: int = p.data.get("fish", []).size()
			var room := mini(n, Save.fish_room())
			if n == 0:
				h.prompt = "Fish barrel, empty" + ("" if tidy._web_of.has(p.id) else ". Hang a basket line here from a fish trap")
			else:
				h.prompt = "Fish barrel, %s\n" % ("full, so the traps wait" if n >= Tidy.FISH_ROOM else "%d of %d fish" % [n, Tidy.FISH_ROOM])
				h.prompt += ("E  Take %d fish" % room) if room else "Your tackle box is full"
			if go and room:
				tidy.base.ask(p.id, "barrel_take", {"n": room})
				Sfx.play("plop", -8.0)
			return true
		TidyData.POST:
			h.prompt = "Line post, %d of %d lines" % [tidy.line_count(p.id), TidyData.LINES_PER_END]
			return true
	return false


## E does what's next: empty its basket (which winds it up as well), wind it up, or pat it.
## Seeds in your paws go into the mole's tub.
static func _toy(h: Hands, tidy: Tidy, p: Base.Piece, go: bool) -> void:
	var out: Dictionary = p.data.get("out", {})
	var fits := PackOrder.fit(Save.pack, out, Save.slots()) if not out.is_empty() else {}
	var words := TidyWords.toy(tidy, p) + "\n"
	if _seeds(h, tidy, p):
		return
	if not fits.is_empty():
		h.prompt = words + "E  Take %s" % (Items.list_text(fits) if fits.size() < 4 else "%d things" % Tidy.held(fits))
		if go:
			tidy.base.ask(p.id, "gather_take", {"items": fits})
			h.player.swing()
	elif not Toys.wound(p) and not Toys.on_sparks(p):
		h.prompt = words + "E  Wind it up"
		if go:
			tidy.base.ask(p.id, "gather_wind")
			h.player.swing()
	else:
		h.prompt = words + "E  Pat it"
		if go:
			tidy.base.ask(p.id, "toy_pet")
			h.player.swing()


## A click puts as many in as there's room for. True when that's what is on the screen.
static func _seeds(h: Hands, tidy: Tidy, p: Base.Piece) -> bool:
	var item := h.player.held_item
	if p.kind != TidyData.MOLE or h.player.held != "item" or not Toys.is_seed(item):
		return false
	var n := mini(Save.count(item), Toys.SEEDS - Toys.seeds_in(p))
	if n <= 0:
		h.prompt = "It has enough seeds, %d" % Toys.seeds_in(p)
		return true
	h.prompt = h.put_line("Give it %s" % Items.list_text({item: n})) + "\n" + TidyWords.toy(tidy, p)
	if Controls.tapped("reel") and Save.take({item: n}):
		var base := tidy.base
		base._send_paid_use(p.id, "toy_seeds", {"item": item, "n": n}, base._hold_payment({item: n}, []))
		h.player.swing()
		Sfx.play("plop", -8.0, 1.2)
	return true


static func _cradle(h: Hands, tidy: Tidy, p: Base.Piece, go: bool) -> void:
	var out: Dictionary = p.data.get("out", {})
	var fits := PackOrder.fit(Save.pack, out, Save.slots()) if not out.is_empty() else {}
	var words := TidyWords.gatherer(tidy, p)
	if not fits.is_empty():
		h.prompt = "%s\nE  Take %s" % [words if words else "Wood cradle", Items.list_text(fits) if fits.size() < 4 else "%d things" % Tidy.held(fits)]
		if go:
			tidy.base.ask(p.id, "gather_take", {"items": fits})
	else:
		h.prompt = "Your pack is full" if not out.is_empty() else "Wood cradle, empty so far. " + words


## A thing in your paws and a chest in front of you: one click hangs its picture over the
## lid, another makes that its whole kind, one more takes it off. True when it was clicked.
static func sign(h: Hands, p: Base.Piece) -> bool:
	var item := h.player.held_item
	if h.player.held != "item" or not Tidy.carries(item) or not Controls.tapped("reel"):
		return false
	var machine := Base.is_machine(p.kind)
	if machine and TidyWords.maker_key(p, item).is_empty():
		return false
	var next := TidyWords.next_sign(p, item) if not machine else ("" if str(p.data.get("wants", "")) == item else item)
	h.player.world.base.ask(p.id, "chest_sign", {"wants": next})
	h.player.swing()
	Sfx.play("nut_knock", -6.0, 1.2 if next else 0.8)
	h._say(TidyWords.sign_said(next) if not machine else TidyWords.maker_said(item, not next.is_empty()))
	return true


## For after a machine's name: "keeps making glass", or what it waits for. "" without a sign.
static func maker_words(base: Base, p: Base.Piece) -> String:
	if not p.data.has("wants"):
		return ""
	# It looks through the chests around, so not on every frame.
	var now := Engine.get_physics_frames()
	var about := "%d %s" % [p.id, p.data.wants]
	if _made[1] != about or now > int(_made[0]) + LOOK_EVERY or now < int(_made[0]):
		_made = [now, about, PowerWords._lower(TidyWords.maker(base.tidy, p))]
	return _made[2]


## The second line: what a click with this in your paws would make of the machine.
static func maker_key(h: Hands, p: Base.Piece) -> String:
	var key := TidyWords.maker_key(p, h.player.held_item) if h.player.held == "item" else ""
	return "\n" + key if key else ""


## In a machine's window, beside Start: a switch that lets it go on by itself.
static func keep_button(panels: Panels, list: VBoxContainer, p: Base.Piece, recipe: Dictionary) -> void:
	if Tidy.job_for(p.kind, recipe.gives).is_empty() or not Ideas.has(Ideas.for_recipe(recipe.gives)) or list.get_child_count() == 0:
		return
	var rows := list.get_child(-1).find_children("*", "HFlowContainer", true, false)       # beside the costs, where it wraps
	if rows.is_empty():
		return
	var on: bool = str(p.data.get("wants", "")) == str(recipe.gives)
	var b := UiKit.button("Keeps on" if on else "Keep on", UiKit.GOLD.darkened(0.12) if on else Color("4d8f86"))
	b.custom_minimum_size = Vector2(74, 26)
	b.add_theme_font_size_override("font_size", 18)
	for look: Array in [["normal", 0.0], ["hover", 0.14], ["pressed", -0.12]]:
		var tone := UiKit.GOLD.darkened(0.2) if on else Color("4d8f86")
		b.add_theme_stylebox_override(look[0], UiKit.box(tone.lightened(look[1]) if look[1] >= 0.0 else tone.darkened(-look[1]), UiKit.INK, 2))
	b.set_meta("keep", recipe.gives)
	b.pressed.connect(func() -> void:
		panels.world.base.ask(p.id, "chest_sign", {"wants": "" if on else recipe.gives})
		Sfx.play("nut_knock", -6.0, 0.8 if on else 1.2)
		panels._stale = true)
	b.mouse_entered.connect(func() -> void: panels._tell(TidyWords.maker_said(recipe.gives, not on)))
	rows[0].add_child(b)


## Added under a chest's own prompt.
static func store_words(h: Hands, p: Base.Piece) -> String:
	var tidy := h.player.world.base.tidy
	if h.player.held == "item" and Tidy.carries(h.player.held_item):
		return "\n" + TidyWords.sign_key(p, h.player.held_item)
	if not waiting(h, p) and not tidy.leads_to(p.id).is_empty():
		return "\nWhat's in here rides on to the %s" % TidyWords.store_name(tidy.ends[tidy.leads_to(p.id)[0]]).to_lower()
	return HiredData.words(p) if p.kind != DeliveryData.CRATE else "\n" + DeliveryData.words(p)


## ", full, 3 planks wait on the line", which matters more than what's in it. "" when nothing waits.
static func waiting(h: Hands, p: Base.Piece) -> String:
	var items := _waiting(h.player.world.base.tidy, p.id)
	return ", full, %s wait on the line" % items if items else ""


static func _waiting(tidy: Tidy, id: int) -> String:
	var items := {}
	for n: int in tidy.shells:
		var s: Tidy.Shell = tidy.shells[n]
		if s.waits and not s.path.is_empty() and s.path[-1] == id:
			for item: String in s.items:
				if Items.LIST.has(item):
					items[item] = int(items.get(item, 0)) + int(s.items[item])
	return Items.list_text(items) if items.size() < 3 else "%d things" % Tidy.held(items)


# ------------------------------------------------------------------ hanging a line

## With a basket line in your paws. Ends are picked by where you look, not by what the look
## hits, so a crab outside can be tied to a chest behind glass.
static func line(h: Hands) -> void:
	var player := h.player
	var base := player.world.base
	var tidy := base.tidy
	if _preview == null or not is_instance_valid(_preview):
		_preview = TidyPreview.new()
		tidy.add_child(_preview)
	if Controls.tapped("pick_piece"):
		_from = 0
		h.wants_panel.emit("build", 0)
		return
	if Controls.tapped("take_down") or _from > 0 and not tidy.ends.has(_from):
		_from = 0
	tidy.fresh()
	var eye := player.eye()
	var look := player.look_basis() * Vector3.FORWARD
	var aimed := aim(tidy, eye, look, _from)
	h.prompt = "LMB  Pick a chest, a crab or another glowing end" if _from == 0 else "LMB  Pick the other end"
	var said := _preview.run(tidy, _from, aimed, eye, look)
	if said:
		h.prompt = said
	if not Controls.tapped("reel"):
		return
	if aimed == 0:
		h._say(Tidy.NO_END)
	elif _from == 0:
		_from = aimed
		Sfx.play("click", -6.0)
	else:
		var no := PieceItems.pay_with(TidyData.LINE, tidy.hang.bind(_from, aimed))
		if no:
			h._say(no)
			Sfx.play("tick", -4.0, 0.6)
		else:
			_from = 0
			player.swing()
			Sfx.play("build", -7.0, 1.15)


static func aim(tidy: Tidy, eye: Vector3, look: Vector3, from: int) -> int:
	var best := 0
	var best_score := 0.3
	for id: int in tidy.ends:
		if id == from:
			continue
		var p: Base.Piece = tidy.ends[id]
		var to := TidyData.pin(p) - eye
		var far := to.length()
		if far > TidyData.END_REACH + 4.0:
			continue
		# The piece itself counts as much as its hook.
		var angle := minf(look.angle_to(to), look.angle_to(p.pos + Vector3.UP * 0.5 - eye) + 0.03)
		var score := angle + far * 0.008
		if score < best_score:
			best = id
			best_score = score
	return best


static func let_go() -> void:
	_from = 0
	if _preview != null and is_instance_valid(_preview):
		_preview.visible = false


# ------------------------------------------------------------------ setting a toy down

## Aim at or near a rock or a bed and the toy stands beside it by itself, facing it. R walks it round.
static func stand_by(b: Builder, at: Vector3) -> bool:
	var base := b.player.world.base
	var harvest := b.player.world.harvest
	var eye := b.player.eye()
	var aimed: Base.Piece = base.pieces.get(b.target)
	if aimed == null or not Toys.serves(b.kind, aimed):
		aimed = null
		for bed in _beds(base):
			if Toys.serves(b.kind, bed) and Toys.gap(bed, at) < 0.9 and (aimed == null or Toys.gap(bed, at) < Toys.gap(aimed, at)):
				aimed = bed
	if aimed != null:
		_stand_by_bed(b, aimed, at)
		if b.why.is_empty():
			var n := Toys.beds_at(b.kind, _beds(base), b._pos, _taken(base, b.kind)).size()
			b.player.hands.prompt = "%s%s" % [Toys.SAYS[b.kind], " in %d beds" % n if n > 1 else ""] if Garden.bed(aimed.kind) else ""
		return true
	if b.kind != TidyData.CRAB:
		return false
	var node := harvest.aimed(eye, b.player.look_basis() * Vector3.FORWARD)
	if node < 0 or not TidyData.WORK.has(harvest.kinds[node]):
		node = -1
		var best := 2.0
		for i: int in _around(harvest, at):
			var gap := harvest.spots[i].distance_to(at)
			if TidyData.WORK.has(harvest.kinds[i]) and harvest.is_there(i) and gap < best:
				best = gap
				node = i
	if node < 0:
		return false
	var spot := harvest.spots[node]
	var away: float = TidyData.WORK[harvest.kinds[node]].away
	var start := atan2(eye.x - spot.x, eye.z - spot.z) + b._turns * PI / 4.0
	b.why = ""
	for i in 8:
		var a := start + (PI / 4.0) * ((i + 1) / 2) * (1.0 if i % 2 else -1.0)
		var pos := spot + Vector3(sin(a), 0, cos(a)) * away
		pos.y = base._surface_under(Vector3(pos.x, spot.y + 0.3, pos.z))
		var why := base.why_not(b.kind, Vector3i.ZERO, 0, pos, a + PI)
		if i == 0 or why.is_empty():
			b._pos = pos
			b._yaw = a + PI                 # its face to the rock
			b.why = why
		if why.is_empty():
			return true
	return true


static func _beds(base: Base) -> Array[Base.Piece]:
	var out: Array[Base.Piece] = []
	for p: Base.Piece in base.pieces.values():
		if Tidy.tends(p.kind):
			out.append(p)
	return out


## The beds that have a toy of this kind already.
static func _taken(base: Base, kind: String) -> Dictionary:
	var out := {}
	for p: Base.Piece in base.tidy.gatherers.values():
		if p.kind == kind and base.pieces.has(p.id):
			for bed: Base.Piece in base.tidy.beds_of(p):
				out[bed.id] = true
	return out


## Aimed at a garden bed: beside the side that is nearest. The crab and the mole face it, the
## snail stands along it.
static func _stand_by_bed(b: Builder, bed: Base.Piece, at: Vector3) -> void:
	var base := b.player.world.base
	var half: Vector3 = Pieces.LIST[bed.kind].size * 0.5
	var eye := (b.player.eye() - bed.pos).rotated(Vector3.UP, -bed.yaw)
	var look := (at - bed.pos).rotated(Vector3.UP, -bed.yaw)
	var first := (0 if eye.z > 0.0 else 2) if absf(eye.z) - half.z > absf(eye.x) - half.x else (1 if eye.x > 0.0 else 3)
	var off: float = {TidyData.CRAB: ToyWays.AWAY, TidyData.MOLE: 0.5, TidyData.SNAIL: 0.5}[b.kind]
	for i in 4:
		var side := posmod(first + b._turns + i, 4)
		var out: Vector3 = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][side]
		var room := half.x - 0.35 if side % 2 == 0 else half.z - 0.35
		var where := clampf(look.x if side % 2 == 0 else look.z, -room, room)
		for step: float in [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9]:
			var along := where + step
			if absf(along) > room + 0.12:
				continue
			var local := out * ((half.z if side % 2 == 0 else half.x) + off) + (Vector3(along, 0, 0) if side % 2 == 0 else Vector3(0, 0, along))
			var pos := bed.pos + local.rotated(Vector3.UP, bed.yaw)
			pos.y = base._surface_under(pos)
			var yaw := bed.yaw + atan2(-out.x, -out.z) + (PI / 2 if b.kind == TidyData.SNAIL else 0.0)
			var why := base.why_not(b.kind, Vector3i.ZERO, 0, pos, yaw)
			if i == 0 and step == 0.0 or why.is_empty():
				b._pos = pos
				b._yaw = yaw
				b.why = why
			if why.is_empty() or why.begins_with("Another"):
				return


static func _around(harvest: Harvest, at: Vector3) -> Array:
	var out: Array = []
	var c := Vector2i(floori(at.x / 8.0), floori(at.z / 8.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			out.append_array(harvest._near.get(c + Vector2i(dx, dz), []))
	return out


## Why one of these can't stand here, on top of what holds for every piece.
static func why_not(base: Base, kind: String, pos: Vector3) -> String:
	base.tidy.fresh()                  # somebody may have set one down a moment ago
	match kind:
		TidyData.CRAB, TidyData.SNAIL, TidyData.MOLE:
			if Toys.count(base, pos) >= Toys.MOST:
				return "Six toys are enough for one home"
			var beds := _beds(base)
			var mine := Toys.beds_at(kind, beds, pos, _taken(base, kind))
			if not mine.is_empty():
				return ""
			if not Toys.beds_at(kind, beds, pos).is_empty():
				return "Another %s works here already" % str(Pieces.LIST[kind].name).trim_prefix("Wind-up ")
			if kind != TidyData.CRAB:
				var glass := beds.any(func(bed: Base.Piece) -> bool: return bed.kind == Greenhouse.KIND and Toys.gap(bed, pos) < Toys.BESIDE)
				return "A greenhouse is for paws" if glass else "Set it beside a garden bed"
			var node := Tidy.node_near(base.world.harvest, pos)
			for p: Base.Piece in base.tidy.gatherers.values():
				if p.kind != kind or not base.pieces.has(p.id) or base.tidy.bed_of(p) != null:
					continue
				if node >= 0 and base.tidy.node_of(p) == node:
					return "Another crab works here already"
				if node < 0 and p.pos.distance_to(pos) < 3.0:
					return "Leave 3 m to the next crab"
			var c := Pieces.cell_of(pos + Vector3(0, 0.2, 0))
			if node < 0 and (base.is_room(c) or base.slots.has(Base.key(c, 0)) or absf(base.world.ground_at(pos + Vector3.UP * 0.6) - pos.y) > 0.3):
				return "Set it beside a rock, ore, sand, kelp, a tree or a garden bed, or on open ground"
		TidyData.CRADLE:
			for p: Base.Piece in base.tidy.gatherers.values():
				if p.kind == kind and base.pieces.has(p.id) and p.pos.distance_to(pos) < TidyData.CRADLE_APART:
					return "Leave 5 m to the next cradle"
			if not base.under_sky(pos):
				return "Needs open water above it"
	return ""


# ------------------------------------------------------------------ out of a chest into your paws

static var _fetching := ""         # asked for, on its way into your paws
static var _fetch_until := 0
static var _source := [0, "", 0]   # looked up now and then: [when, for what, chest]

## A stove wants wood in your paws and there's some in a chest close by: E gets it, no window.
## Puts its line in front of the others and says what E does.
static func fetch(h: Hands, items: Array, take: bool, many := 5) -> void:
	for item: String in items:
		if Save.count(item) > 0:
			h.keys = "E  Take out %s    " % TidyWords.lower(item) + h.keys
			if take:
				h.player.hold_item(item)
			return
	var now := Engine.get_physics_frames()
	if _source[1] != str(items) or now > int(_source[0]) + LOOK_EVERY or now < int(_source[0]):
		_source = [now, str(items), 0, ""]
		for item: String in items:
			var rows := TidyFinder.having(h.player.world.base, h.player.global_position, item, 6.5)
			if not rows.is_empty():
				_source[2] = rows[0][0].id
				_source[3] = item
				break
	var p: Base.Piece = h.player.world.base.pieces.get(_source[2])
	if p == null:
		return
	var item: String = _source[3]
	h.keys = "E  Get %s from the chest    " % TidyWords.lower(item) + h.keys
	if not take:
		return
	var n := mini(many, int(p.data.get("items", {}).get(item, 0)))
	if n <= 0 or not Save.room_for({item: n}):
		h._say("Your pack is full" if n > 0 else "Someone else just took it")
		return
	_source[1] = ""
	_fetching = item
	_fetch_until = now + 120
	h.player.world.base.ask(p.id, "get", {"items": {item: n}})


static func _arrived(h: Hands) -> void:
	if _fetching.is_empty():
		return
	if Save.count(_fetching) > 0:
		h.player.hold_item(_fetching)
		_fetching = ""
	elif Engine.get_physics_frames() > _fetch_until:
		_fetching = ""
