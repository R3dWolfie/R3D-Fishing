class_name CafeGrow
## How a restaurant grows, on one page: what to do next, what comes later and what's there already.
## Each thing says plainly whether one makes it, buys it first or earns it. Opened with R at the sign.

const KIND := "cafe_grow"
const PAGES := ["Expand", "Seats"]
enum { MAKE, BUY, EARN, HAVE }

## In the order they help: what it is, and in a few words what it's good for.
const THINGS := [
	["cafe_pass", "Plates stay warm, and it has a till"],
	["cafe_board", "Your own prices, names and a special"],
	["stove", "Cook with a pan and a pot"],
	["cafe_tray", "Hold it out to a neighbour, and they work for you"],
	["cafe_icebox", "Your helpers cook from what's in it"],
	["long_stove", "Two pans and two pots at once"],
	["cafe_stage", "Play music, and guests stay longer"],
	["cafe_wanted", "Others bring what your kitchen needs"],
	["nut_belt", "Plates float past, guests help themselves"],
	["cafe_lantern", "A light that looks nice"],
	["fryer", "Fries, fish and chips, tempura"],
	["coffee_machine", "Coffee and cocoa"],
	["coffee_bar", "Guests come just for a coffee"],
	["foam_jug", "Hold it out to a neighbour, and they make the coffee"],
	["electric_stove", "Cooks faster, needs no wood"],
	["waffle_iron", "Waffles"],
	["dishwasher", "Cleans the plates of a whole table"],
	["big_fridge", "Holds three times what an icebox does"],
	["train_station", "A small train brings the plates"],
	["popcorn_cart", "Popcorn from your sweetcorn"],
	["jukebox", "Guests pay for music"],
	["neon_sign", "Draw your own sign of light"],
	["cafe_loft", "A second floor: 4 more guests, 3 more helpers"],
	["cafe_tank", "Two snails and a crab to look at"],
]


## [thing, its name, what it's good for, one of the four above, words for it, the idea to buy or ""]
static func rows(cafe: Cafe, id: int) -> Array:
	var out := []
	var asked := {}
	var rec: Dictionary = cafe.places.get(id, {})
	var at := cafe.sign_at(id)
	for thing: Array in THINGS:
		var kind: String = thing[0]
		var piece: bool = Pieces.LIST.has(kind)
		var idea := Ideas.for_piece(kind) if piece else Ideas.for_recipe(kind)
		var title: String = Pieces.LIST[kind].name if piece else ("A barista" if kind == ElectricData.FOAM_JUG else "A helper")
		var here := false
		if kind == "cafe_tray":
			here = not rec.get("staff", {}).is_empty()
		elif kind == ElectricData.FOAM_JUG:
			here = rec.get("staff", {}).values().any(func(row: Dictionary) -> bool: return row.get("job", "") == Barista.JOB)
		else:
			here = cafe.world.base.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == kind and p.pos.distance_to(at) < CafeData.REACH)
		if here:
			out.append([kind, title, thing[1], HAVE, "You have it", ""])
		elif not Ideas.has(idea):
			if asked.has(idea):
				continue                       # one row for all an idea brings
			asked[idea] = true
			var first := Ideas.needs(idea)
			var what: Dictionary = Ideas.LIST[idea]
			out.append([kind, what.name, what.get("about", thing[1]), BUY, "$%d" % what.price if Ideas.has(first) else "After %s" % Ideas.LIST[first].name, idea])
		elif piece and not cafe.need_shells(kind).is_empty():
			var want := int(CafeData.EARNED[kind])
			out.append([kind, title, thing[1], EARN, "At %d shell%s" % [want, "" if want == 1 else "s"], ""])
		else:
			out.append([kind, title, thing[1], MAKE, "Make it", ""])
	return out


static func fill(panels: Panels) -> void:
	var cafe := panels.world.cafe
	var id := panels.id
	var rec: Dictionary = cafe.places.get(id, {})
	if rec.is_empty():
		panels.close()
		return
	var col := panels._window(PAGES[0], "", PAGES)
	var n := Cafe.shells(rec)
	var words := "All five shells. People row here from all over"
	if n < CafeData.SHELLS.size() - 1:
		words = "%d of 5 shells. Happy guests bring the next: %d more hearts" % [n, ceili(float(CafeData.SHELLS[n + 1]) - float(rec.get("hearts", 0.0)))]
	col.add_child(UiKit.label(words, 21, UiKit.SEA.darkened(0.3), false))
	var list := panels._list(col)
	list.add_theme_constant_override("separation", 6)
	var all := rows(cafe, id)
	for group: Array in [["You can make these now", [MAKE]], ["Buy these ideas at the shop first", [BUY]], ["Happy guests bring these", [EARN]], ["You have these", [HAVE]]]:
		var some := all.filter(func(row: Array) -> bool: return row[3] in group[1])
		if some.is_empty():
			continue
		list.add_child(UiKit.label(group[0], 23, UiKit.INK, false))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 6)
		var room := MarginContainer.new()
		room.add_theme_constant_override("margin_right", 8)
		room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(room)
		room.add_child(grid)
		for row: Array in some:
			_card(panels, grid, row)
	panels._tell("Nothing here has to be done. Your restaurant runs as it is")


static func _card(panels: Panels, grid: Control, row: Array) -> void:
	var line := panels._shop_card(grid)
	var pic := panels.icons.rect("piece:" + row[0] if Pieces.LIST.has(row[0]) else row[0], 46)
	line.add_child(pic)
	line.add_child(panels._shop_words(row[1], row[2], ""))
	match row[3]:
		MAKE, BUY:
			var b := UiKit.button(row[4], UiKit.SEA if row[3] == MAKE else Color("c98a3a"))
			b.custom_minimum_size = Vector2(92, 40)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.add_theme_font_size_override("font_size", 20 if row[4].length() > 8 else 23)
			b.set_meta("grow", row[0])
			if row[3] == BUY:
				b.pressed.connect(panels.open_idea.bind(row[5]))
			else:
				b.pressed.connect(func() -> void:
					Panels.pack_page = 1
					panels.open("pack")
					MakePage.group = "All"
					MakePage.search = str(Pieces.LIST[row[0]].name if Pieces.LIST.has(row[0]) else Items.name_of(row[0])).to_lower()
					panels._show())
			line.add_child(b)
		_:
			var l := UiKit.label(row[4], 18, UiKit.good() if row[3] == HAVE else BookPage.SOFT, false)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(l)
