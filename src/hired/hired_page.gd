class_name HiredPage
## The window behind "Workers bring" on a chest: what, who, and the pay. One page, nothing hidden.

const KIND := "hired"

static var _chest := 0
static var _want: Array = []
static var _who := 0
static var _days := 3


static func fits(p: Base.Piece) -> bool:
	return p != null and p.kind in HiredData.CHESTS and Ideas.has(HiredData.IDEA)


## The same questions somewhere else: the counter of the print shop.
static func asks_for(p: Base.Piece, want: Array) -> void:
	if _chest != p.id:
		_chest = p.id
		_who = 0
		_days = 3
	_want = want


static func button(panels: Panels, p: Base.Piece) -> Button:
	var row := HiredData.row_of(p)
	var b := UiKit.button("Workers bring..." if int(row.get("home", 0)) == 0 else "%s brings %s" % [CafePeople.name_of(row.who), HiredData.list(row.want)])
	b.clip_text = true
	b.pressed.connect(panels.open.bind(KIND, p.id))
	return b


static func fill(panels: Panels) -> void:
	var world := panels.world
	var p := world.base.piece_of(panels.id)
	if not fits(p):
		panels.close()
		return
	var row := HiredData.row_of(p)
	var works := int(row.get("home", 0)) > 0
	if _chest != p.id:
		_chest = p.id
		_want = row.get("want", []).duplicate()
		_who = 0
		_days = 3
	if works:
		_want = row.want.duplicate()
	var col := panels._window("Workers bring", "$%d" % Save.money)
	var middle := panels._list(col)
	middle.add_theme_constant_override("separation", 12)
	panels._tell("They bring what the chest has least of, and sleep at night")

	middle.add_child(UiKit.label("What goes in this chest? Up to %d" % HiredData.MOST, 23, UiKit.INK, false))
	var things := GridContainer.new()
	things.columns = 8
	things.add_theme_constant_override("h_separation", 6)
	middle.add_child(things)
	for item: String in HiredData.BRINGS:
		things.add_child(_thing(panels, p, item, works))

	middle.add_child(UiKit.label("Who does it?" if not works else HiredData.words(p).strip_edges(), 23, UiKit.INK, false))
	if works:
		_working(panels, p, row, middle)
	else:
		_asking(panels, p, middle, int(row.get("pay", 0)))
	var back := UiKit.button("Back to the chest", Color("8a6a5c"))
	back.pressed.connect(panels.open.bind("chest", p.id))
	col.add_child(back)


static func _thing(panels: Panels, p: Base.Piece, item: String, works: bool) -> Button:
	var on := item in _want
	var b := Button.new()
	b.custom_minimum_size = Vector2(97, 116)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", UiKit.box(Color("fff6dc") if on else Color("e6d8b4"), UiKit.GOLD if on else Color("c9b78c")))
	b.add_theme_stylebox_override("hover", UiKit.box(Color("fff6dc"), UiKit.GOLD))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color("d8c89e"), UiKit.INK))
	var pic := panels.icons.rect("catch:sprat" if item == HiredData.FISH else item, 62)
	pic.position = Vector2(17, 6)
	b.add_child(pic)
	for line: Array in [[HiredData.name_of(item), 66, 18], ["$%d a day" % HiredData.BRINGS[item].wage, 88, 16]]:
		var l := UiKit.label(line[0], line[2], UiKit.INK, false)
		l.position = Vector2(2, line[1])
		l.size = Vector2(93, 22)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	b.pressed.connect(func() -> void:
		var want := _want.duplicate()
		if item in want:
			want.erase(item)
		elif want.size() < HiredData.MOST:
			want.append(item)
		else:
			panels._tell("%d at most. Click one of the others first" % HiredData.MOST)
			return
		if works:
			if want.is_empty():
				panels._tell("One has to stay")
				return
			panels.world.hired.ask(p.id, "want", {"want": want})
		else:
			_want = want
			panels._stale = true
		Sfx.play("click", -6.0))
	return b


static func _asking(panels: Panels, p: Base.Piece, col: Control, tin: int) -> void:
	var world := panels.world
	var free := world.hired.free_hands(p)
	if free.is_empty():
		var l := UiKit.label("Nobody has time. Somebody new moves in when you put down a welcome mat, and whoever works in the restaurant can stop there first.", 20, UiKit.INK, false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
		return
	if not _who in free:
		_who = free[0]
	var names := HFlowContainer.new()
	names.add_theme_constant_override("h_separation", 8)
	names.add_theme_constant_override("v_separation", 8)
	col.add_child(names)
	for home: int in free:
		var b := UiKit.button(CafePeople.name_of(world.neighbours.homes[home].who), UiKit.SEA if home == _who else Color("8a6a5c"))
		b.pressed.connect(func() -> void:
			_who = home
			panels._stale = true)
		names.add_child(b)
	col.add_child(UiKit.label("How many days do you pay now?", 23, UiKit.INK, false))
	var row := UiKit.row(col, 8)
	var wage := HiredData.wage(_want)
	for n: int in HiredData.DAYS:
		var b := UiKit.button("%d day%s" % [n, "" if n == 1 else "s"], UiKit.SEA if n == _days else Color("8a6a5c"))
		b.pressed.connect(func() -> void:
			_days = n
			panels._stale = true)
		row.add_child(b)
	var cost := maxi(0, wage * _days - tin)
	var go := UiKit.button("Pick something first" if _want.is_empty() else "Hire %s for $%d" % [CafePeople.name_of(world.neighbours.homes[_who].who), cost], UiKit.CORAL)
	go.disabled = _want.is_empty() or Save.money < cost
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(func() -> void:
		world.hired.ask(p.id, "hire", {"want": _want, "home": _who, "pay": cost})
		Sfx.play("coin"))
	row.add_child(go)
	if not _want.is_empty() and Save.money < cost:
		panels._tell("You need $%d for that" % cost)


static func _working(panels: Panels, p: Base.Piece, row: Dictionary, col: Control) -> void:
	var world := panels.world
	var got: Dictionary = row.get("brought", {})
	if int(row.day) == Clock.day() and not got.is_empty():
		col.add_child(UiKit.label("Brought today: %s" % ", ".join(got.keys().map(func(one: String) -> String: return "%d %s" % [got[one], HiredData.name_of(one).to_lower()])), 21, UiKit.INK, false))
	var line := UiKit.row(col, 8)
	var wage := HiredData.wage(row.want)
	for n: int in HiredData.DAYS:
		var b := UiKit.button("Pay %d day%s, $%d" % [n, "" if n == 1 else "s", n * wage])
		b.disabled = Save.money < n * wage or int(row.pay) + n * wage > HiredData.TIN
		b.pressed.connect(func() -> void:
			world.hired.ask(p.id, "pay", {"pay": n * wage})
			Sfx.play("coin"))
		line.add_child(b)
	var off := UiKit.button("Let %s go%s" % [CafePeople.name_of(row.who), ", $%d back" % row.pay if int(row.pay) > 0 else ""], Color("8a6a5c"))
	off.pressed.connect(func() -> void: world.hired.ask(p.id, "let_go"))
	col.add_child(off)
