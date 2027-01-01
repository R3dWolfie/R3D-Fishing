class_name PrintShopPage
## The window at the counter: the slips, the big order, and who helps. Hiring is a page behind it.

const KIND := "print_shop"
const HELP := "print_help"


static func fill(panels: Panels) -> void:
	var world := panels.world
	var p := world.base.piece_of(panels.id)
	if p == null or p.kind != PrintData.COUNTER:
		panels.close()
		return
	if panels.kind == HELP:
		_help(panels, p)
		return
	var today: Dictionary = p.data.get("today", {})
	var col := panels._window("Print shop", "Today %d sold, $%d" % [today.get("n", 0), today.get("sum", 0)] if int(today.get("day", 0)) == Clock.day() else "")
	var list := panels._list(col)
	list.add_theme_constant_override("separation", 8)
	var slips := PrintShopData.slips(p)
	if slips.is_empty() and PrintShopData.big(p).is_empty():
		var why := world.print_shop.quiet(p)
		var l := UiKit.label(why if not why.is_empty() else "No slips yet. People come by day and say what they'd like", 23, UiKit.INK, false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(l)
	var b := PrintShopData.big(p)
	if not b.is_empty():
		_row(panels, list, PrintData.id(b.model, 1, b.colors if not b.colors.is_empty() else [PrintData.PLAIN]), PrintWords.letters()[clampi(int(b.line), 0, PrintWords.letters().size() - 1)].line,
			"In the box: %d of %d  ·  about $%d" % [b.got.size(), b.n, _worth(b)], true, "no_big", b.id)
	for s: Dictionary in slips:
		var ready := PrintShopData.find(p, s) >= 0
		_row(panels, list, PrintData.id(s.model, 1, s.colors), PrintShopData.upper(PrintData.words(s.model, s.colors)),
			CafePeople.name_of(s.who) + ("  ·  on the shelf, they'll come for it" if ready else "  ·  from $%d" % PrintData.price(s.model, 1, s.colors)), false, "drop", s.id)
	panels._tell("Make it and put it on the shelf, or hand it over")
	var row: Dictionary = p.data.get("hired", {})
	var works := int(row.get("home", 0)) > 0
	var help := UiKit.button("Somebody to help here..." if not works else "%s helps here%s" % [CafePeople.name_of(row.who), "" if String(row.why).is_empty() else ", and waits to be paid"], Color("8a6a5c"))
	help.pressed.connect(panels.open.bind(HELP, p.id))
	col.add_child(help)


static func _worth(b: Dictionary) -> int:
	return roundi(PrintData.price(b.model, 2, b.colors if not b.colors.is_empty() else [PrintData.PLAIN]) * int(b.n) * PrintShopData.BIG_MORE)


static func _row(panels: Panels, list: Control, item: String, big: String, small: String, gold: bool, what: String, id: int) -> void:
	PrintLooks.learn(item)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.box(Color("fff6dc"), UiKit.GOLD if gold else Color("c9b78c"), 8))
	list.add_child(card)
	var row := UiKit.row(card, 12)
	var pic := panels.icons.rect(item, 58)
	pic.custom_minimum_size = Vector2(58, 58)
	row.add_child(pic)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	for line: Array in [[big, 23, UiKit.INK], [small, 19, UiKit.SEA.darkened(0.35)]]:
		var l := UiKit.label(line[0], line[1], line[2], false)
		l.clip_text = true
		words.add_child(l)
	var off := UiKit.button("Not this one", Color("8a6a5c"))
	off.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	off.add_theme_font_size_override("font_size", 23)
	off.pressed.connect(func() -> void: panels.world.print_shop.ask(what, id))
	row.add_child(off)


## Who, and the pay. The same questions as for a chest.
static func _help(panels: Panels, p: Base.Piece) -> void:
	var row := HiredData.row_of(p)
	var col := panels._window("Somebody to help", "$%d" % Save.money)
	var list := panels._list(col)
	list.add_theme_constant_override("separation", 12)
	for line: String in ["They put finished prints on the shelf, hand them over and hold loose ones down.", "You start the prints and mind the first layer. They cost $%d a day." % PrintShopData.WAGE]:
		var l := UiKit.label(line, 21, UiKit.INK, false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(l)
	if int(row.get("home", 0)) > 0:
		var left := HiredData.days(row)
		list.add_child(UiKit.label("%s helps here  ·  %s" % [CafePeople.name_of(row.who), "waits to be paid" if row.why == "pay" else ("last day paid" if left == 0 else "%d more day%s paid" % [left, "" if left == 1 else "s"])], 23, UiKit.INK, false))
		HiredPage._working(panels, p, row, list)
	else:
		HiredPage.asks_for(p, [PrintShopData.JOB])
		list.add_child(UiKit.label("Who helps?", 23, UiKit.INK, false))
		HiredPage._asking(panels, p, list, int(row.get("pay", 0)))
	var back := UiKit.button("Back to the orders", Color("8a6a5c"))
	back.pressed.connect(panels.open.bind(KIND, p.id))
	col.add_child(back)
