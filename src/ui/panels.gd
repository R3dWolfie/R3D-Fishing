class_name Panels
extends Control
## The windows: pack, crafting, stations, chests, planting, building, shop, log.
## They all share one frame, so nothing jumps around when you switch.

const SIZE := Vector2(900, 600)      # every window, always
const PACK_WIDE := 374
const INFO_SIZES := [23, 21, 20, 19, 18, 17]       # the letters of the line at the foot
const PACK_ACROSS := 9
const SHOP_PAGES := ["Shop", "Ideas", "Gear"]
const IDEA_SIZE := Vector2(174, 46)
const IDEA_STEP := Vector2(186, 51)
const IDEA_LEFT := 99
const IDEA_WIDTH := 835

var world: World
var icons: Icons
var hud: Hud
var _hover := ""                 # what the mouse is on, for the number keys
var kind := ""                   # which window is open, "" for none
var id := 0                      # the piece it belongs to
var tab := "Structure"
var _info: Label
var _fitted := ""                # what _info said when its letters were last measured
var _bar: ProgressBar
var _scroll: ScrollContainer
var _stale := false
var _note := ""                  # said about a press just now: it stays at the foot when the window is drawn again
var _noted := 0
var _opened_at := 0
var _idea_focus := ""
var _idea_row := ""              # the row a grey piece led to
var _idea_notice := ""
var _ideas_shop := false
var _rod_tab := "Rods"
var _ideas_tab := "Ideas"
var gear_group := "Tackle"
var _gear_order := {}            # what stands where on the gear pages, from when the window was opened
var _pw: PackWindow              # dragging, tidying and quick moves for the pack and chests
var _fresh: Array = []           # pieces an idea or a shell just brought: the hammer's window opens on them
var _fresh_made: Array = []      # and what can be made since then stands first at the workbench, once


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	Save.changed.connect(func() -> void:
		if kind not in ["companion", "animal_name", "cafe_name", "cafe_dish", CafePlan.KIND, CafeGrow.KIND, Blueprint.KIND, "write_letter", "read_letter", "drawing", OwnPlantPage.KIND, CompanyPage.KIND, NeonPage.KIND]:
			_stale = true)
	world.isles.changed.connect(func() -> void:
		if kind in ["letters", "map"]:
			_stale = true)
	world.neighbours.plans_changed.connect(func() -> void:
		if kind == "build":
			_stale = true)
	world.ideas_changed.connect(func() -> void:
		if kind in ["ideas", "build", "workbench", "pack", "station"]:
			_stale = true)
	world.idea_message.connect(func(line: String) -> void:
		if kind == "ideas":
			_idea_notice = line
			_tell(line))
	world.base.piece_changed.connect(func(which: int) -> void:
		if (which == id and kind not in ["sign", "animal_name", "cafe_name", "cafe_dish", CafePlan.KIND, CafeGrow.KIND, CompanyPage.KIND, PrintPage.KIND, NeonPage.KIND, BrassPage.KIND]) or kind in ["workbench", "pack", "build", "station"] and _near_me(which):
			_stale = true
		if which == id and not world.base.pieces.has(id) and kind not in ["", "basket", "boat_chest"]:
			close())
	world.shipyard.changed.connect(func(ship: int, dock: int) -> void:
		var home: Ship = world.shipyard.home_ship(id) if kind in ["dock", "ship_looks"] else null
		if (kind in ["dock", "ship_looks"] and (id == dock or (home != null and home.id == ship))) or (kind == "basket" and id == ship):
			_stale = true
		if kind == "boat_chest" and id >> 16 == ship:
			_stale = true)
	world.shipyard.said.connect(func(words: String) -> void:
		if kind in ["dock", "basket", "ship_looks", "boat_chest"]:
			_try(words))


## Only pieces near enough to lend from a chest can change these windows. A rebuild takes
## a few milliseconds, too much for every machine and planter in a big shared world.
func _near_me(which: int) -> bool:
	var p: Base.Piece = world.base.pieces.get(which)
	var me := world.me
	return p == null or me == null or p.pos.distance_squared_to(me.global_position) < (Base.NEARBY + 6.0) * (Base.NEARBY + 6.0)


func open(what: String, piece := 0) -> void:
	_idea_focus = ""
	_idea_row = ""
	_idea_notice = ""
	_open(what, piece)


## The shop is one window with three pages. Away from it there are only the last two.
func _shop_page(t: String) -> void:
	if t == "Shop":
		open("shop")
		return
	if kind == "shop":
		open_idea()
	_scroll = null
	_gear_order = {}
	_ideas_tab = t
	_show()


func open_idea(idea := "") -> void:
	_ideas_tab = "Ideas"
	_idea_focus = idea
	_idea_row = Ideas.LIST[idea].branch if Ideas.LIST.has(idea) else ""
	_idea_notice = ""
	_scroll = null
	_open("ideas", 0)


func _open(what: String, piece: int) -> void:
	if what != kind:
		_scroll = null               # another page starts at its top
	_gear_order = {}
	if what == "rod":
		Save.tally_most("rods_seen", Save.rods.size())
		if kind != "rod":
			_rod_tab = "Rods"
	kind = what
	id = piece
	_opened_at = Time.get_ticks_msec()
	if what == "build" and not _fresh.is_empty():
		tab = Pieces.LIST[_fresh[0]].tab
	_show()


## The next time the hammer's window opens, it opens on these, with a gold rim round them.
func brings(pieces: Array) -> void:
	var new := pieces.filter(func(p: String) -> bool: return Pieces.LIST.has(p) and Pieces.LIST[p].has("tab"))
	if not new.is_empty():
		_fresh = new
	_fresh_made = pieces.filter(func(p: String) -> bool: return Items.LIST.has(p) or Items.is_gear(p))


func close() -> void:
	if kind.is_empty():
		return
	if kind == "build":
		_fresh = []
	elif kind == "workbench":
		_fresh_made = []
	MakePage.left()
	kind = ""
	_note = ""
	visible = false
	_scroll = null
	UiKit.clear(self)
	Controls.set_menu_open(false)


func _input(event: InputEvent) -> void:
	if kind.is_empty() or Time.get_ticks_msec() - _opened_at < 120:
		return
	var typing := get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit
	var picker := kind in ["build", "rod", "paint", "paper", "kite"] and event.is_action_pressed("choose" if Controls.block() else "pick_piece")
	if _hover and not typing:
		for i in Hotbar.SIZE:
			if event.is_action_pressed("slot%d" % (i + 1)):
				_keep(i, _hover)
				get_viewport().set_input_as_handled()
				return
	if event is InputEventMouseButton and not picker:
		return                      # someone can put "use" on a mouse button, but here clicks are clicks
	if event.is_action_pressed("map") and not typing and kind in BookPage.BOOK and kind != "map":
		open("map")                  # the book is open already: its key turns to the map
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("menu") or not typing and (event.is_action_pressed("interact") or event.is_action_pressed("log") or event.is_action_pressed("friends") or event.is_action_pressed("map") or picker):
		close()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_fit_info()
	if kind == "ideas" and world.at_shop(world.me) != _ideas_shop:
		_stale = true
	if _stale and kind:
		_stale = false
		_show()
	if kind == "station" and _bar != null and world.base.pieces.has(id):
		var d: Dictionary = world.base.pieces[id].data
		var q: Array = d.get("queue", [])
		var job := {} if q.is_empty() else StationJobs.recipe_for(q[0])
		_bar.value = 0.0 if job.is_empty() else 1.0 - d.get("left", job.seconds) / job.seconds
	elif kind == "dock" and _bar != null:
		var ship: Ship = world.shipyard.moored(id)
		if ship != null:
			_bar.value = 1.0 - ship.build_left / float(ship.spec.seconds)


func _own_plants_changed() -> void:
	if kind == OwnPlantPage.KIND:
		_stale = true


func _show() -> void:
	var at := _scroll.scroll_vertical if is_instance_valid(_scroll) else 0
	_scroll = null
	_bar = null
	_hover = ""
	UiKit.clear(self)
	_pw = PackWindow.new(self)
	visible = true
	Controls.set_menu_open(true)
	match kind:
		"pack": _pack_pages()
		"workbench": _pack_and("Workbench", func(col: VBoxContainer) -> void: _recipes(col, "workbench"))
		"station": _pack_and(Pieces.LIST[world.base.pieces[id].kind].name, _station)
		"chest": _pack_and(Pieces.LIST[world.base.pieces[id].kind].name if world.base.pieces.has(id) else "Chest", _chest)
		"boat_chest":
			if Houseboat.chest(world, id) == null:
				close()
			else:
				_pack_and(Pieces.LIST[Houseboat.chest(world, id).kind].name, _chest)
		"basket":
			var ship: Ship = world.shipyard.ships.get(id)
			if ship != null and (ship.rider(Net.my_id()) >= 0 or ship.berth == Ship.Berth.HELD or ship is Tractor):
				_pack_and("Trailer" if ship is Tractor else "%s's basket" % ship.title, _chest)
			else:
				close()
		"dock": _ship_dock()
		"ship_looks": ShipLooksPage.fill(self)
		"planter": _planter()
		"build": _build()
		"shop": _shop()
		"ideas": _ideas()
		"goal": _goal()
		"tree", "map", "log", "letters": BookPage.fill(self, kind)
		"drawing": DrawingPage.fill(self)
		"write_letter": LetterPage.write(self)
		"read_letter": LetterPage.read(self)
		"paint": _colors()
		"paper": RoomPicker.paper(self)
		"vase": _vase()
		"sign": _sign()
		"animal_name": _name_animal()
		"aquarium": _aquarium()
		"rod": _rod()
		"companion": _companion()
		"sand": _sand_shapes()
		"give": GivePage.fill(self)
		"wrap": WrapPage.fill(self)
		"kite": KitePage.fill(self)
		"cafe_name", "cafe_dish": CafePanels.fill(self)
		CafeGrow.KIND: CafeGrow.fill(self)                  # what a restaurant has and what comes next
		CafePlan.KIND: CafePlan.fill(self)                  # where guests may sit, from above
		Blueprint.KIND: BlueprintPage.fill(self)            # a home on paper
		OwnPage.KIND: OwnPage.fill(self)
		HiredPage.KIND: HiredPage.fill(self)
		PrintShopPage.KIND, PrintShopPage.HELP: PrintShopPage.fill(self)
		NeonPage.KIND: NeonPage.fill(self)                  # a neon sign: src/lively
		CompanyPage.KIND: CompanyPage.fill(self)            # a company's name and label: src/trade
		PrintPage.KIND: PrintPage.fill(self)                # what to print: src/printing
		BrassPage.KIND: BrassPage.fill(self)                # what to turn or carve: src/brass
		OwnPlantPage.KIND: OwnPlantPage.fill(self)
		"pair": PairPage.fill(self)
		"note": LoveNotes.page(self)
		"letter": Aloft.page(self)
		"star": StarSky.page(self)
	if is_instance_valid(_scroll) and at > 0:
		_scroll.set_deferred("scroll_vertical", at)
	if _note and Time.get_ticks_msec() - _noted < 2500:
		_tell(_note)
	if kind:
		add_child(_pw)           # after the card, which stays the first child
	else:
		_pw.free()


# Pieces of windows

## The frame: a title, a line of help at the bottom and an X. Returns the middle.
func _window(text: String, right := "", tabs: Array = []) -> VBoxContainer:
	var col := UiKit.card(self, int(SIZE.x))
	col.custom_minimum_size = SIZE - Vector2(44, 44)
	var top := UiKit.row(col)
	if tabs.is_empty():
		var l := UiKit.label(text, 34, UiKit.INK, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(l)
	if tabs.size() > 7:
		top.add_theme_constant_override("separation", 4)         # eight tabs still fit a small window
	for t: String in tabs:
		var b := UiKit.button(t, UiKit.SEA if t == text else Color("8a6a5c"))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if tabs.size() > 7:
			b.add_theme_font_size_override("font_size", 25)         # eight of them still fit a 900 px window
		b.pressed.connect(func() -> void:
			if kind == "rod":
				_rod_tab = t
				_scroll = null
			elif kind == "paper":
				world.me.hands.room.page = t
				world.me.hands.room.palette_slot = -1
			elif kind in ["shop", "ideas"]:
				_shop_page(t)
				return
			elif kind in [CafeGrow.KIND, CafePlan.KIND]:
				kind = CafePlan.KIND if t == CafeGrow.PAGES[1] else CafeGrow.KIND
				_scroll = null
			elif kind == "pack":
				if t == PACK_PAGES[3]:
					_open("map", 0)
					return
				pack_page = PACK_PAGES.find(t.split(",")[0])
				_scroll = null
			elif kind in ["dock", "ship_looks"]:
				kind = "ship_looks" if t == "Looks" else "dock"
				_scroll = null
			else:
				tab = t
			_show())
		top.add_child(b)
	if right:
		top.add_child(UiKit.label(right, 28, UiKit.SEA.darkened(0.3), false))
	var x := UiKit.button("X", Color("8a6a5c"))
	x.custom_minimum_size = Vector2(46, 46)
	x.pressed.connect(close)
	top.add_child(x)
	var middle := VBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 10)
	col.add_child(middle)
	_info = UiKit.label(" ", 20, UiKit.INK.lightened(0.1), false)
	_info.custom_minimum_size = Vector2(SIZE.x - 44, 26)
	_fitted = ""
	_info.clip_text = true
	col.add_child(_info)
	return middle


## The line at the foot of a window gets smaller letters when it's long. What doesn't fit even then
## is left out, whole sentences from the end.
func _fit_info() -> void:
	if _info == null or not is_instance_valid(_info) or _info.text == _fitted:
		return
	for size: int in INFO_SIZES:
		_info.add_theme_font_size_override("font_size", size)
		if _info_wide(_info.text, size) <= _info.custom_minimum_size.x - 2.0:
			break
	_info.text = whole_sentences(_info.text, _info.custom_minimum_size.x - 2.0)
	_fitted = _info.text


static func _info_wide(text: String, size: int) -> float:
	return UiKit.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func whole_sentences(text: String, wide := SIZE.x - 46.0) -> String:
	while _info_wide(text, INFO_SIZES[-1]) > wide and text.contains(". "):
		text = text.left(text.rfind(". "))
	return text


## Something that would be written over the world, while a window is open: at its foot, for a while.
func foot(text: String) -> void:
	if kind and is_instance_valid(_info):
		_info.text = Controls.plain(text.replace("\n", ". "))


func _tell(text: String) -> void:
	if text and is_instance_valid(_info):
		_info.text = Controls.plain(text)


func _try(result: String) -> void:
	if result:
		Sfx.play("tick", -4.0, 0.6)
		_tell(result)
	else:
		Sfx.play("pickup", -8.0)


## For a line about what was just done: the host's answer draws the window again a moment later.
func note(text: String) -> void:
	_note = text
	_noted = Time.get_ticks_msec()
	_tell(text)


func _list(col: Control) -> VBoxContainer:
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	_scroll.add_child(list)
	return list


## Food you may want in your paws: to chop, or for the animals.
static func _holdable(item: String) -> bool:
	return Cookbook.fresh(item) or item == "egg" or item in AnimalHome.FOOD


## Cooked food goes in your paws first, from the stove or from a campfire: it may be for a table.
static func _dinner(item: String) -> bool:
	return Controls.block() and CrumpetData.likes(item) or Cookbook.serving(item) or Items.LIST.get(item, {}).has("food") and Items.recipes_at("campfire").any(func(r: Dictionary) -> bool: return r.gives == item)


static func describe(item: String) -> String:
	if item == "hammer":
		return "Takes things apart in half the time" if Controls.block() else "For building, and for taking things apart"
	var text := Items.name_of(item)
	var info: Dictionary = Items.TOOLS.get(item, Items.LIST.get(item, {}))
	if _dinner(item):
		text += ". Click to take it in hand"
	elif info.has("food"):
		text += ". Click to eat"
		if _holdable(item):
			text += ". Right click to hold"
	if info.has("place") and not info.has("piece"):
		text += ". Click to take it in hand and place it"
	if info.has("charm"):
		text += ". Hang it on your rod, under Your rod"
	if info.has("flower"):
		text += ". Plant it, put it in a vase, or paint with it"
	elif info.has("crop") and not info.has("food"):
		text += ". Click to take it in hand and plant it"
	if info.has("about"):
		text += ". " + Cosy.on_food(info.about, info)
	return GrowWords.with_uses(text, item)          # what a crop or ingredient goes into


func _slot(item: String, n: int, act: Callable, size_px := 64.0) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(size_px, size_px)
	b.add_theme_stylebox_override("normal", UiKit.box(Color("e6d8b4"), Color("c9b78c")))
	b.add_theme_stylebox_override("hover", UiKit.box(Color("fff6dc"), UiKit.GOLD))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color("d8c89e"), UiKit.INK))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", UiKit.box(Color("ddd0ac"), Color("cfc096")))
	if item.is_empty():
		b.disabled = true
		return b
	var pic := icons.rect(item, size_px - 12.0)
	pic.position = Vector2(6, 4)
	b.add_child(pic)
	if n > 1:
		var l := UiKit.label(str(n), 18, UiKit.FOAM)
		l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		l.grow_vertical = Control.GROW_DIRECTION_BEGIN
		l.offset_right = -4
		l.offset_bottom = 0
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	NameTip.give(self, b, Items.name_of(item))
	b.mouse_entered.connect(func() -> void: _tell(describe(item)))
	b.pressed.connect(act)
	if kind == "pack" and _holdable(item) and Items.LIST[item].has("food"):
		b.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and world.me.hold_item(item):
				get_viewport().set_input_as_handled()
				close()
				Controls.spent())
	_draggable(b, Items.TOOLS[item].get("better", item) if Items.TOOLS.has(item) else item)
	return b


## The hotbar in a window: drag things onto it, or point at something and press its number.
func _hot_row(col: Control) -> void:
	_pw.hot_row(col)


## Lets something in a window be dragged to the hotbar.
func _draggable(node: Control, entry: String) -> void:
	if not Hotbar.fits(entry):
		return
	node.set_drag_forwarding(_lift.bind(entry, node), _can_drop, func(_at: Vector2, _data: Variant) -> void: pass)
	node.mouse_entered.connect(func() -> void: _hover = entry)
	node.mouse_exited.connect(func() -> void:
		if _hover == entry:
			_hover = "")


func _lift(_at: Vector2, entry: String, from: Control) -> Variant:
	if entry.is_empty():
		return null
	var pic := icons.rect(Hotbar.icon(entry), 48.0)
	var holder := Control.new()
	holder.add_child(pic)
	pic.position = Vector2(-24, -24)
	from.set_drag_preview(holder)
	return {"hotbar": entry}


func _can_drop(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("hotbar")


func _keep(place: int, entry: String) -> void:
	if Hotbar.put(place, entry):
		Sfx.play("click", -8.0)
		_stale = true


func _costs(parent: Control, cost: Dictionary, size_px := 28.0) -> bool:
	## Little pictures with have/need. Returns whether we can afford it.
	var stock := world.base.stock_near(world.me.global_position)
	var enough := true
	for item: String in cost:
		var have: int = Honey.count(item, Save.count) + Honey.count(item, func(id: String) -> int: return stock.get(id, 0))
		var ok: bool = have >= cost[item]
		enough = enough and ok
		# Kept together, so a long list wraps between items and never inside one.
		var pair := UiKit.row(parent, 2)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pic := icons.rect(item, size_px)
		pic.mouse_filter = Control.MOUSE_FILTER_PASS
		pic.mouse_entered.connect(world.base.tidy.finder.seek.bind(item))        # shows which chests have it
		pic.mouse_entered.connect(func() -> void: _tell(describe(item)))         # what it is and where to get it
		NameTip.give(self, pic, Items.name_of(item))
		pair.add_child(pic)
		pair.add_child(UiKit.label("%d/%d" % [mini(have, 99), cost[item]], 17, UiKit.good() if ok else UiKit.bad(), false))
	return enough


const PACK_PAGES := ["Pack", "Make", "My fish", "Book"]
static var pack_page := 0           # it opens where you left it

## The window of the E key: one thing to a page. What's in the pack, what one can make, the fish on
## the way to the shop, and the book with the map.
func _pack_pages() -> void:
	if not (_fresh.is_empty() and _fresh_made.is_empty()):
		pack_page = 1                                # something new to make
	var names := PACK_PAGES.duplicate()
	if not Save.bag.is_empty():
		names[2] = "My fish, %d" % Save.bag.size()
	var middle := _window(names[pack_page], "", names)
	match pack_page:
		1:
			var right := VBoxContainer.new()
			right.size_flags_vertical = Control.SIZE_EXPAND_FILL
			middle.add_child(right)
			_recipes(right, "hand")
			_hot_row(middle)
		2:
			_my_fish(middle)
		_:
			_pw.caption(middle, "pack")
			var keep := _scroll
			var bag := _list(middle)
			_scroll = keep
			_pw.pack_grid(bag, PACK_ACROSS)
			_worn(middle)
			_hot_row(middle)


## The fish you have with you, the best first. A click holds one up.
func _my_fish(col: VBoxContainer) -> void:
	if Save.bag.is_empty():
		var l := UiKit.label("No fish right now. What you catch is here until you sell it", 22, BookPage.SOFT, false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		col.add_child(l)
		return
	col.add_child(UiKit.label("$%d for all of them at the shop" % (Save.bag_value() + ShopDay.extra(world, Save.bag)), 23, UiKit.SEA.darkened(0.3), false))
	var list := _list(col)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	list.add_child(grid)
	var fish := Save.bag.duplicate()
	fish.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.value > b.value)
	for f: Dictionary in fish:
		var info: Dictionary = FishDB.get_species(int(f.species))
		var b := Button.new()
		b.custom_minimum_size = Vector2(266, 84)
		b.focus_mode = Control.FOCUS_NONE
		for look: Array in [["normal", Color("f1e4c0"), Color("d3a982")], ["hover", Color("fff6dc"), UiKit.GOLD], ["pressed", Color("d8c89e"), UiKit.INK]]:
			b.add_theme_stylebox_override(look[0], UiKit.box(look[1], look[2], 6))
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 8
		row.offset_right = -8
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(row)
		row.add_child(icons.rect("fish:%d" % int(f.species), 66))
		row.add_child(_shop_words(info.name, Hud.kilos(float(f.weight)), "$%d" % int(f.value)))
		b.mouse_entered.connect(func() -> void: _tell("Click to hold it up"))
		b.pressed.connect(func() -> void:
			if world.me.hold_item("catch:" + str(info.id)):
				close())
		grid.add_child(b)


## Tools have no place of their own in the pack: they lie under it.
func _worn(left: Control) -> void:
	var worn := HFlowContainer.new()
	worn.add_theme_constant_override("h_separation", 5)
	left.add_child(worn)
	for t: String in Save.tools:
		var place := _slot(t, 1, _take_tool.bind(t), 42.0)
		_tool_choices(place, Items.TOOLS[t].get("better", t))
		worn.add_child(place)
	var baskets := Save.count(AnimalHome.BASKET)
	if baskets > 0:
		worn.add_child(_slot(AnimalHome.BASKET, baskets, _on_pack_click.bind(AnimalHome.BASKET, baskets), 42.0))
	if not Save.companion.is_empty():
		var friend := UiKit.button("Your %s" % Save.companion.kind)
		friend.pressed.connect(open.bind("companion"))
		worn.add_child(friend)


## Two columns: the pack on the left, something else on the right.
func _pack_and(title: String, fill: Callable) -> void:
	var middle := _window(title)
	var both := UiKit.row(middle, 24)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = PACK_WIDE
	left.add_theme_constant_override("separation", 10)
	both.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	both.add_child(right)
	_pw.caption(left, "pack")
	var keep := _scroll
	var bag := _list(left)
	_scroll = keep
	_pw.pack_grid(bag)
	fill.call(right)
	_hot_row(middle)


func _on_pack_click(item: String, n: int) -> void:
	if kind in ["chest", "basket", "boat_chest"]:
		_put_in_store({item: n})
	elif _dinner(item):
		if world.me.hold_item(item):
			close()
	elif Items.LIST[item].has("food"):
		if Save.food > 97.0 and not Items.LIST[item].has("buff"):
			_tell("You're full")
		elif Save.eat(item):
			Sfx.play("eat", -4.0)
	elif world.me.hold_item(item):
		close()


## Right click on a tool in the pack: its colours, shapes or rods, without the key for it.
func _tool_choices(place: Button, tool: String) -> void:
	var page: String = {"rod": "rod", "brush": "paint", "paper_roller": "paper", "bucket": "sand", "hammer": "build"}.get(tool, "")
	if page.is_empty():
		return
	place.mouse_entered.connect(func() -> void: _tell("%s. Click to take it in hand, right click for %s" % [Items.name_of(tool), {"rod": "your rods", "paint": "its colours", "paper": "its patterns", "sand": "its shapes", "build": "what to build"}[page]]))
	place.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			if page != "rod":
				world.me.hold(tool)
			_open.call_deferred(page, 0))


func _take_tool(gear: String) -> void:
	if world.me.hold(Items.TOOLS[gear].get("better", gear)):
		close()


# Windows

func _recipes(col: VBoxContainer, station: String) -> void:
	if Controls.block():
		MakePage.fill(self, col, station)          # everything you can make, pieces of a house too
		return
	var list := _list(col)
	# Planks first, that's what everybody comes here for. What an idea still has to open goes last.
	var order: Array = range(Items.RECIPES.size()).filter(func(i: int) -> bool:
		var r: Dictionary = Items.RECIPES[i]
		return (r.at == station or station == "workbench" and r.at == "hand") and not (Items.is_gear(r.gives) and Save.tools.has(r.gives) or SubFittings.hidden(world, r.gives)) and Topics.recipe(world, r.gives))
	var open := order.filter(func(i: int) -> bool: return Ideas.has(Ideas.for_recipe(Items.RECIPES[i].gives)))
	var first := open.filter(func(i: int) -> bool: return Items.RECIPES[i].gives in _fresh_made) + open.filter(func(i: int) -> bool: return Items.RECIPES[i].gives == "plank")
	for i: int in first + open.filter(func(i: int) -> bool: return not i in first):
		_recipe(list, i)
	if station == "workbench":
		for rod: String in Rods.LIST:
			if Rods.LIST[rod].has("cost") and not Save.rods.has(rod):
				_rod_listing(list, rod)
	for i: int in order.filter(func(i: int) -> bool: return not i in open):
		_recipe(list, i)


func _recipe(list: VBoxContainer, i: int) -> void:
	var r: Dictionary = Items.RECIPES[i]
	_recipe_row(list, r, "Make", func(times: int) -> void: _try(world.base.craft(i, times, id)), not Items.is_gear(r.gives) and SubFittings.of_item(r.gives).is_empty())


func _recipe_row(list: VBoxContainer, r: Dictionary, verb: String, act: Callable, many: bool, seconds := 0) -> void:
	var idea := Ideas.for_recipe(r.gives)
	if not Ideas.has(idea):
		var b := Button.new()
		b.custom_minimum_size.y = 64
		b.clip_contents = true
		_locked_card(b, idea)
		list.add_child(b)
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 6
		row.offset_right = -6
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(row)
		var pic := icons.rect(r.gives, 48)
		pic.modulate.a = 0.58
		row.add_child(pic)
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_theme_constant_override("separation", 0)
		row.add_child(words)
		words.add_child(UiKit.label(Items.name_of(r.gives), 21, Color("5a5a51"), false))
		_idea_lock(words, idea)
		return
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(Color("ece0bd"), Color.TRANSPARENT, 6))
	panel.mouse_entered.connect(func() -> void: _tell(describe(r.gives)))
	list.add_child(panel)
	var row := UiKit.row(panel, 8)
	row.add_child(icons.rect(r.gives, 48))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var n: int = r.get("count", 1)
	words.add_child(UiKit.label(Items.name_of(r.gives) + (" x%d" % n if n > 1 else ""), 21, UiKit.INK, false))
	var fitting := SubFittings.of_item(r.gives)
	if fitting:
		var does := UiKit.label(SubFittings.sentence(fitting), 16, UiKit.INK.lightened(0.15), false)
		does.clip_text = true
		does.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.add_child(does)
	var costs := HFlowContainer.new()
	costs.add_theme_constant_override("h_separation", 4)
	costs.add_theme_constant_override("v_separation", 0)
	words.add_child(costs)
	var ok := _costs(costs, r.cost)
	if seconds > 0:
		costs.add_child(UiKit.label("  %d s" % seconds, 18, UiKit.INK.lightened(0.2), false))
	if many:
		var five := UiKit.button("x5")
		five.custom_minimum_size = Vector2(46, 40)
		five.disabled = not ok
		five.pressed.connect(func() -> void: act.call(5))
		row.add_child(five)
	var one := UiKit.button(verb)
	one.custom_minimum_size = Vector2(76, 40)
	one.disabled = not ok
	one.pressed.connect(func() -> void: act.call(1))
	row.add_child(one)


func _station(col: VBoxContainer) -> void:
	var p: Base.Piece = world.base.pieces[id]
	var d := p.data
	var list := _list(col)
	var later := 0
	for i in Items.RECIPES.size():
		var recipe: Dictionary = Items.RECIPES[i]
		if recipe.at == p.kind and not Topics.dish(world, recipe):
			later += 1
		elif recipe.at == p.kind:
			_recipe_row(list, recipe, "Start", func(times: int) -> void: _try(world.base.queue_up(id, i, times)), not DiveGear.TOOLS.has(recipe.gives), PowerWords.seconds(world.base.power, p, recipe))
			TidyHands.keep_button(self, list, p, recipe)          # lets it go on by itself
	if later > 0:
		list.add_child(UiKit.label("More to cook once you have other things in your pack", 20, UiKit.INK.lightened(0.2), false))
	var queue: Array = d.get("queue", [])
	var boost: float = Power.KINDS.get(p.kind, {}).get("speed", 1.0)
	if boost > 1.0 and Power.available():
		col.add_child(PowerWords.Line.new(world.base.power, p))
	if world.base.idle(p) and (not Power.available() or not Power.KINDS.get(p.kind, {}).has("speed")):
		col.add_child(UiKit.label(world.base.idle(p), 21, UiKit.CORAL.darkened(0.15), false))
	var jobs := "Nothing running"
	if not queue.is_empty():
		var job := StationJobs.recipe_for(queue[0])
		jobs = "Waiting for a recipe, %d queued" % queue.size() if job.is_empty() else "Making %s, %d to go" % [Items.name_of(job.gives).to_lower(), queue.size()]
	col.add_child(UiKit.label(jobs, 21, UiKit.INK, false))
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 16
	_bar.add_theme_stylebox_override("background", UiKit.box(Color("cfc096"), Color.TRANSPARENT, 0))
	_bar.add_theme_stylebox_override("fill", UiKit.box(UiKit.SEA, Color.TRANSPARENT, 0))
	col.add_child(_bar)
	var out: Dictionary = d.get("out", {})
	var ready := {}
	var row := UiKit.row(col, 6)
	row.custom_minimum_size.y = 64
	for item: String in out:
		if not Items.LIST.has(item) and not Items.is_gear(item) and item != "glow_bait":
			continue
		ready[item] = out[item]
		if ready.size() <= 4:
			row.add_child(_slot(item, out[item], _collect.bind({item: out[item]})))
	if not ready.is_empty():
		var all := UiKit.button("Take all", UiKit.CORAL)
		all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		all.pressed.connect(_collect.bind(ready))
		row.add_child(all)


func _collect(items: Dictionary) -> void:
	var fits := {}
	var after := Save.pack.duplicate()
	for item: String in items:
		if DiveGear.TOOLS.has(item):
			if not Save.tools.has(item):
				fits[item] = 1
			continue
		if item == "glow_bait" or Items.is_gear(item):          # those take no place in the pack
			fits[item] = items[item]
			continue
		var n := int(PackOrder.fit(after, {item: items[item]}, Save.slots()).get(item, 0))
		if n > 0:
			fits[item] = n
			after[item] = int(after.get(item, 0)) + n
	if fits.is_empty():
		var owned := items.keys().any(func(item: String) -> bool: return DiveGear.TOOLS.has(item) and Save.tools.has(item))
		_try("You already have one" if owned else "Your pack is full")
	else:
		if PackWindow._total(fits) < PackWindow._total(items):
			note("Your pack is full. The rest stays here")
		world.base.ask(id, "collect", {"items": fits})


func _put_in_store(items: Dictionary) -> void:
	if kind == "basket":
		_try(world.shipyard.basket_put(id, items))
	elif kind == "boat_chest":
		_try(Houseboat.chest_put(world, id, items))
	elif Save.take(items):
		world.base.ask(id, "put", {"paid": items})
		Sfx.play("pickup", -10.0, 0.8)


func _chest(col: VBoxContainer) -> void:
	var ship: Ship = world.shipyard.ships.get(id) if kind == "basket" else null
	_pw.caption(col, "chest")
	_pw.chest_grid(_list(col))
	if kind == "chest" and world.base.pieces.has(id) and world.base.pieces[id].kind == DeliveryData.CRATE:
		_delivery(col, world.base.pieces[id])
		return
	var ice: bool = kind == "chest" and world.base.pieces.has(id) and BigFridge.is_icebox(world.base.pieces[id].kind)
	var all := UiKit.button("Put in all you can cook with" if ice else "Put in everything but food")
	all.pressed.connect(func() -> void:
		var put := {}
		for item: String in Save.pack:
			if (Cookbook.fresh(item) or item.begins_with("chopped_")) if ice else not Items.LIST[item].has("food") and not FindData.is_chart(item):          # a chart is on its way somewhere
				put[item] = Save.pack[item]
		_pw.put(put))
	col.add_child(all)
	if kind == "chest":
		var both := [HiredPage.button(self, world.base.piece_of(id)) if HiredPage.fits(world.base.piece_of(id)) else null, world.cafe.stock.room.button(self, world.base.piece_of(id))].filter(func(b: Control) -> bool: return b != null)
		var line := UiKit.row(col, 8) if not both.is_empty() else null
		for b: Control in both:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(b)
	if ship != null:
		world.shipyard.tools.basket_row(self, col, ship)


## Under the grid of the delivery crate: what the boat does with it, and what's in the tin.
func _delivery(col: VBoxContainer, p: Base.Piece) -> void:
	var words := UiKit.label(DeliveryData.words(p), 21, UiKit.INK, false)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(words)
	var till := DeliveryData.till(p)
	var take := UiKit.button("Take $%d" % till if till > 0 else "Nothing in the tin", UiKit.CORAL)
	take.disabled = till <= 0
	take.pressed.connect(world.delivery.take)
	col.add_child(take)


func _planter() -> void:
	var col := _list(_window("Seeds"))
	var p := world.base.piece_of(id)
	if p == null:
		close()
		return
	var spot: int = world.me.hands.garden.place_for(p)
	var any := false
	for crop: String in Items.CROPS:
		var c: Dictionary = Items.CROPS[crop]
		if not Garden.can_plant(world.base, p, c).is_empty():
			continue
		var seed_item := Items.seed_of(crop)
		if seed_item.is_empty():
			continue
		var n := Save.count(seed_item)
		if n == 0 and seed_item in Items.FLOWERS:
			continue
		any = any or n > 0
		var row := UiKit.row(col, 10)
		row.add_child(icons.rect(seed_item, 43))
		var l := UiKit.label("%s  ·  %d in pack" % [Items.name_of(seed_item), n], 21, UiKit.INK, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := UiKit.button("Hold")
		b.custom_minimum_size.x = 110
		b.disabled = n == 0
		b.pressed.connect(func() -> void:
			var who := world.me
			if who.has_method("hold_item"):
				who.hold_item(seed_item)
			else:
				who.hands.garden.order(p, spot, "plant", seed_item)
			close())
		row.add_child(b)
	if any:
		_tell("Take a seed in hand and look at loose earth to plant it")
	else:
		_tell("The shop has sea grapes and noodle kelp. Pearl barley grows wild where it's dark" if Ideas.has("sea_beds") and world.base.is_wet(p.pos + Garden.WET_OFFSET) else "Dive for glow bait first" if world.base.is_wet(p.pos + Garden.WET_OFFSET) else "Find seeds at the shop or pick flowers in the grass")


func _build() -> void:
	var tabs := Pieces.TABS if Power.available() else Pieces.TABS.slice(0, -1)
	if not tab in tabs:
		tab = tabs[0]
	var middle := _window(tab, "", tabs)
	_info.text = "Put something that makes sparks near your rooms or machines, and they run on it" if tab == "Power" else "Taking a piece down gives everything back. Point at one and press 1 to 9 to keep it at hand"
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_list(middle).add_child(grid)
	var shown := Pieces.LIST.keys().filter(func(piece: String) -> bool:
		return Pieces.LIST[piece].get("tab", "") == tab and (not ShipDock.is_dock(piece) or Shipyard.supported()) \
			and Topics.piece(world, piece) and world.neighbours.knows(piece) and world.little.knows(piece) and world.cafe.need_shells(piece).is_empty())       # a restaurant brings its own one by one
	# What you can build comes first, what still needs an idea or a plan after it.
	var can := shown.filter(func(piece: String) -> bool: return Ideas.has(Ideas.for_piece(piece)) and world.isles.knows_plan(piece))
	for piece: String in can + shown.filter(func(piece: String) -> bool: return not piece in can):
		var info: Dictionary = Pieces.LIST[piece]
		var idea := Ideas.for_piece(piece)
		var isle_lock := not world.isles.knows_plan(piece)
		var locked := not Ideas.has(idea) or isle_lock
		var b := Button.new()
		b.custom_minimum_size = Vector2(271, 104)
		b.clip_contents = true
		b.add_theme_stylebox_override("normal", UiKit.box(Color("fff6dc"), UiKit.GOLD) if piece in _fresh else UiKit.box(Color("ece0bd"), Color("c9b78c")))
		b.add_theme_stylebox_override("hover", UiKit.box(Color("fff6dc"), UiKit.GOLD))
		b.add_theme_stylebox_override("pressed", UiKit.box(Color("d8c89e"), UiKit.INK))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		if not _fresh.is_empty() and piece == _fresh[0]:
			_bring_up(b, _scroll)
			_info.text = Controls.plain(info.get("about", info.name))
		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 8
		row.offset_right = -6
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		b.add_child(row)
		var pic := icons.rect("piece:" + piece, 64 if locked else 72)
		pic.modulate.a = 0.58 if locked else 1.0
		row.add_child(pic)
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation", 0)
		row.add_child(words)
		words.add_child(UiKit.label(info.name, 22, Color("5a5a51") if locked else UiKit.INK, false))
		grid.add_child(b)
		if isle_lock:
			var hint := "Find its plan in a buried chest" if not world.finds.knows_plan(piece) else world.isles.need_plan(piece)
			words.add_child(UiKit.label(hint, 17, UiKit.INK, false))
			b.pressed.connect(_tell.bind(hint))
			continue
		if locked:
			_locked_card(b, idea)
			_idea_lock(words, idea)
			continue
		var costs := HFlowContainer.new()
		costs.add_theme_constant_override("h_separation", 6)
		costs.add_theme_constant_override("v_separation", 0)
		costs.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(costs)
		_costs(costs, info.cost, 24.0)
		b.mouse_entered.connect(func() -> void: _info.text = Controls.plain(info.get("about", info.name)))
		_draggable(b, "piece:" + piece)
		b.pressed.connect(func() -> void:
			world.me.hands.builder.choose(piece)
			Sfx.play("click", -6.0)
			close())
	_hot_row(middle)


## Scrolls to a card once the window has its size.
func _bring_up(card: Control, scroll: ScrollContainer) -> void:
	await get_tree().process_frame
	if is_instance_valid(card) and is_instance_valid(scroll):
		scroll.ensure_control_visible(card)


func _shop() -> void:
	var col := _window("Shop", "$%d" % Save.money, SHOP_PAGES)
	var sell := UiKit.button("Sell %d fish for $%d" % [Save.bag.size(), Save.bag_value() + ShopDay.extra(world, Save.bag)] if Save.bag.size() else "No fish to sell", UiKit.CORAL)
	sell.disabled = Save.bag.is_empty()
	sell.pressed.connect(func() -> void:
		Save.sell_all(ShopDay.extra(world, Save.bag))
		Sfx.play("coin"))
	col.add_child(sell)
	ShopDay.fill(col, world)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	var list := _list(col)
	var room := MarginContainer.new()                     # the cards stood against the scroll bar
	room.add_theme_constant_override("margin_right", 8)
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(room)
	room.add_child(grid)
	for item: String in Items.SEED_PRICES:
		if not Ideas.has(Items.LIST.get(item, {}).get("idea", "")):
			continue                    # saplings wait for their idea
		if not Topics.seed(world, item):
			continue
		var row := _shop_card(grid)
		row.add_child(icons.rect(item, 48))
		var shop_note: String = Items.LIST.get(item, {}).get("shop", "")        # a word on the bag, like cocoa's
		row.add_child(_shop_words(Items.name_of(item), shop_note, "You have %d" % Save.count(item) if Save.count(item) > 0 else ""))
		var b := UiKit.button("$%d" % Items.SEED_PRICES[item])
		b.custom_minimum_size.x = 76
		b.disabled = Save.money < Items.SEED_PRICES[item]
		b.pressed.connect(func() -> void:
			if Save.buy_seeds(item):
				Sfx.play("coin", -6.0))
		row.add_child(b)

	list.add_child(UiKit.label("Rods", 25, UiKit.INK, false))
	for rod: String in Rods.LIST:
		if Rods.LIST[rod].has("price"):
			_rod_listing(list, rod)


## Every thing for sale has a card of its own.
func _shop_card(grid: Control) -> HBoxContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_FILL
	var look := UiKit.box(Color("f1e4c0"), Color("d3a982"), 8)
	look.set_border_width_all(2)
	look.set_corner_radius_all(8)
	look.anti_aliasing = true
	card.add_theme_stylebox_override("panel", look)
	grid.add_child(card)
	return UiKit.row(card, 10)


## Its name large, what it's like small and grey under it, and how many you have.
func _shop_words(title: String, note: String, have: String) -> VBoxContainer:
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.custom_minimum_size.x = 150
	words.add_theme_constant_override("separation", -2)
	for row: Array in [[title, 21, UiKit.INK], [note, 15, BookPage.SOFT], [have, 15, UiKit.good()]]:
		if row[0]:
			var l := UiKit.label(row[0], row[1], row[2], false)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART        # a long note wraps instead of widening the window
			l.add_theme_constant_override("line_spacing", -3)
			words.add_child(l)
	return words


func _locked_card(b: Button, idea: String) -> void:
	b.add_theme_stylebox_override("normal", UiKit.box(Color("e5dbbf"), Color("c9bda1")))
	b.add_theme_stylebox_override("hover", UiKit.box(Color("f0e5c8"), Color("ae8954")))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color("d8c89e"), UiKit.INK))
	b.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, UiKit.INK))
	b.mouse_entered.connect(func() -> void: _tell(Ideas.price_text(idea)))
	b.pressed.connect(open_idea.bind(idea))


func _idea_lock(parent: Control, idea: String) -> void:
	var row := UiKit.row(parent, 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(12, 16)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void:
		mark.draw_arc(Vector2(6, 7), 3.5, PI, TAU, 8, Color("77613e"), 2.0, true)
		mark.draw_rect(Rect2(1, 7, 10, 7), Color("77613e")))
	row.add_child(mark)
	var words := UiKit.label(Ideas.price_text(idea), 16, Color("5f4c31"), false)
	words.clip_text = true
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for size: int in [18, 17, 16, 15, 14]:       # a long name gets smaller letters, or its price is cut off
		words.add_theme_font_size_override("font_size", size)
		if UiKit.FONT.get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= 166.0:
			break
	row.add_child(words)


func _ideas() -> void:
	_ideas_shop = world.at_shop(world.me)
	var col := _window(_ideas_tab, "$%d" % Save.money, SHOP_PAGES if _ideas_shop else SHOP_PAGES.slice(1))
	if _ideas_tab == "Gear":
		GearPage.fill(col, self)
		return
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	_scroll = scroll
	var tree := Control.new()
	tree.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(tree)
	var positions := {}
	var stripes := {}
	var y := 0.0
	world.deeds.look()                   # the first sale was a moment ago
	# In a row nobody has bought anything in only its first card shows, and what the next
	# steps talk about. A grey piece or recipe that leads here opens its whole row.
	var asked := ["cafe"] + world.deeds.ideas()
	for branch: String in Ideas.BRANCHES:
		if branch == "Power" and not Power.available():
			continue
		if branch != _idea_row and not Topics.branch(world, branch):
			continue
		var lanes := 0
		if branch == _idea_row or Ideas.row_open(branch):
			for key: String in Ideas.LIST:
				var idea: Dictionary = Ideas.LIST[key]
				if idea.branch != branch or branch != _idea_row and not Topics.idea(world, key):
					continue
				var card: Vector2i = idea.card
				positions[key] = Vector2(IDEA_LEFT, y + 4.0) + Vector2(card) * IDEA_STEP
				lanes = maxi(lanes, card.y + 1)
		else:
			var cards := Ideas.first_cards(branch, asked) if Topics.everything() else Topics.cards(world, branch)
			for i in cards.size():
				positions[cards[i]] = Vector2(IDEA_LEFT, y + 4.0) + Vector2(i, 0) * IDEA_STEP
			lanes = mini(cards.size(), 1)
			if cards.is_empty():
				continue
			_idea_more(tree, Vector2(IDEA_LEFT + IDEA_STEP.x * cards.size(), y + 4.0), branch, cards.size())
		if lanes == 0:
			continue
		var height := IDEA_STEP.y * lanes + 3.0
		stripes[branch] = Rect2(0, y, IDEA_WIDTH, height)
		y += height + 3.0              # so all seven rows fit when none is open
	tree.custom_minimum_size = Vector2(IDEA_WIDTH, y - 3.0)
	tree.draw.connect(_draw_idea_tree.bind(tree, stripes, positions))
	for key: String in positions:
		_idea_card(tree, key, positions[key])
	if not _ideas_shop:
		col.add_child(UiKit.label("Buy these at the shop", 18, UiKit.INK, false))
	if _idea_notice:
		_tell(_idea_notice)
	else:
		_idea_hint(_idea_focus)


## Behind the first cards of a row: how many more there are, and what brings them.
func _idea_more(tree: Control, at: Vector2, branch: String, shown: int) -> void:
	var more := Ideas.LIST.values().filter(func(i: Dictionary) -> bool: return i.branch == branch).size() - shown
	if more <= 0:
		return
	var words := UiKit.label("%s once you have %s" % ["%d more" % more if Topics.everything() else "More", "one of these" if shown > 1 else "this one"], 18, Color(UiKit.INK, 0.6), false)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.position = at + Vector2(8, 0)
	words.size = Vector2(IDEA_WIDTH - at.x - 16.0, IDEA_SIZE.y)
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tree.add_child(words)


func _draw_idea_tree(tree: Control, stripes: Dictionary, positions: Dictionary) -> void:
	for branch: String in stripes:
		var area: Rect2 = stripes[branch]
		tree.draw_rect(area, Color("ebe0c4"))
		var baseline := area.position + Vector2(10, area.size.y * 0.5 + 7.0)
		var size := 22                       # a long name gets smaller letters, so it stays off the cards
		while size > 14 and UiKit.FONT.get_string_size(branch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > 86.0:
			size -= 1
		tree.draw_string(UiKit.FONT, baseline, branch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UiKit.INK)
	var leads := {}
	for key: String in positions:
		var need := Ideas.needs(key)
		if positions.has(need) and is_equal_approx(positions[key].x - positions[need].x, IDEA_STEP.x):
			leads.get_or_add(need, []).append(key)
	for siblings: Array in leads.values():
		siblings.sort_custom(func(a: String, b: String) -> bool: return positions[a].y < positions[b].y)
	for key: String in positions:
		var need := Ideas.needs(key)
		if not positions.has(need) or Ideas.LIST[need].branch != Ideas.LIST[key].branch:
			continue                    # a line into another row would run through the cards between them
		# Nor behind the cards in between: the Willow looked as if it came after the submarine pool.
		if positions.values().any(func(at: Vector2) -> bool: return is_equal_approx(at.y, positions[key].y) and at.x > positions[need].x + 1.0 and at.x < positions[key].x - 1.0):
			continue
		var start: Vector2 = positions[need] + Vector2(IDEA_SIZE.x, IDEA_SIZE.y * 0.5)
		var end: Vector2 = positions[key] + Vector2(0, IDEA_SIZE.y * 0.5)
		var bend := (start.x + end.x) * 0.5
		var siblings: Array = leads.get(need, [])
		var lane := siblings.find(key)
		if lane >= 0 and siblings.size() > 1:
			# Give each line its own elbow in the gap between cards.
			start.y += 7.0 * (lane - (siblings.size() - 1) * 0.5)
			var across := float(lane + 1) / (siblings.size() + 1)
			bend = lerpf(start.x, end.x, across if end.y < start.y else 1.0 - across)
		var points := PackedVector2Array([start, Vector2(bend, start.y), Vector2(bend, end.y), end])
		tree.draw_polyline(points, Color("788d7b") if Ideas.has(need) else Color("b7a88c"), 2.0, true)


func _idea_card(tree: Control, key: String, at: Vector2) -> void:
	var idea: Dictionary = Ideas.LIST[key]
	var done := Ideas.has(key)
	var reachable := Ideas.has(Ideas.needs(key))
	var affordable: bool = Save.money >= idea.price
	var fill := Color("f6ecd2")
	var rim := Color("c6ae80")
	var ink := UiKit.INK
	if done:
		fill = Color("dbe8d5")
		rim = Color("819d7b")
	elif not reachable:
		fill = Color("e2d7bd")
		rim = Color("cbbda0")
		ink = Color("6d6253")
	elif affordable:
		fill = Color("d7eae2")
		rim = UiKit.SEA.darkened(0.2)
	var b := Button.new()
	b.position = at
	b.size = IDEA_SIZE
	b.clip_contents = true
	b.set_meta("idea", key)
	b.add_theme_stylebox_override("normal", UiKit.box(fill, UiKit.INK if key == _idea_focus else rim))
	b.add_theme_stylebox_override("hover", UiKit.box(fill.lightened(0.22), UiKit.INK if key == _idea_focus else rim.darkened(0.3)))
	b.add_theme_stylebox_override("pressed", UiKit.box(fill.darkened(0.1), rim))
	b.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, UiKit.INK))
	tree.add_child(b)
	if key == _idea_focus:
		_bring_up(b, _scroll)         # whoever comes from a grey piece sees what opens it
	var parts: Array = idea.get("pieces", [])
	var recipes: Array = idea.get("recipes", [])
	if parts or recipes:
		var pic := icons.rect(ShipPicture.name_for(str(parts[0])) if parts else str(recipes[0]), 33)
		pic.position = Vector2(3, 6)
		pic.modulate.a = 1.0 if reachable or done else 0.55
		b.add_child(pic)
	var words := VBoxContainer.new()
	words.position = Vector2(41, 4)
	words.size.x = IDEA_SIZE.x - 44
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", -2)
	b.add_child(words)
	var name_label := UiKit.label(idea.name, 17, ink, false)
	name_label.clip_text = true
	# Long names step down until they fit the card instead of being cut off.
	var font := name_label.get_theme_font("font")
	var room := IDEA_SIZE.x - 47.0
	for size: int in [17, 15, 14, 13, 12]:
		name_label.add_theme_font_size_override("font_size", roundi(size * 1.15))
		if font == null or font.get_string_size(idea.name, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size * 1.15)).x <= room:
			break
	words.add_child(name_label)
	var price := "$%d" % idea.price
	if done:
		price = "Yours"                     # "Open $15" read as if one still had to pay
	words.add_child(UiKit.label(price, 16, Color("3f634a") if done else ink, false))
	b.focus_entered.connect(_idea_hint.bind(key))
	b.mouse_entered.connect(_idea_hint.bind(key))
	b.pressed.connect(func() -> void:
		_idea_focus = key
		if not done:
			var why := world.buy_idea(key) if _ideas_shop else "Buy these at the shop"
			if why:
				_idea_notice = why
				_try(why)
			else:
				brings(idea.get("pieces", []) + idea.get("recipes", [])))


func _idea_hint(key: String) -> void:
	_idea_notice = ""
	var hint := " "
	if Ideas.LIST.has(key):
		var idea: Dictionary = Ideas.LIST[key]
		var names := PackedStringArray()
		for piece: String in idea.get("pieces", []):
			names.append(Pieces.LIST.get(piece, {}).get("name", piece))
		for item: String in idea.get("recipes", []):
			names.append(Items.name_of(item))
		var need := Ideas.needs(key)
		var after: String = "  |  Needs " + Ideas.LIST[need].name if not Ideas.has(need) and not Ideas.has(key) else ""
		var about: String = Toys.reason(key, idea.get("about", ""))
		var also := Ideas.also_text(key)
		if also and _info_wide("%s  |  %s%s" % [about, also, after], INFO_SIZES[-1]) > _info.custom_minimum_size.x - 6.0:
			also = Ideas.also_text(key, true)
		if also:
			after = "  |  " + also + after
		hint = _as_many_as_fit(about, names, after)
	_info.text = Controls.plain(hint)


## What it's for, what it opens and what comes first, on one line. A long list ends in "and 4 more",
## so nothing is cut off, least of all what you need first.
func _as_many_as_fit(about: String, names: PackedStringArray, after: String) -> String:
	var font := _info.get_theme_font("font")
	var size := 23
	var line := ""
	for n in range(names.size(), 0, -1):
		var left := names.size() - n
		line = (about + ".  " if about else "") + "Opens " + ", ".join(names.slice(0, n)) + (" and %d more" % left if left else "") + after
		if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= _info.custom_minimum_size.x - 6.0:
			return line
	return about + after if about else line


func _goal() -> void:
	var g := world.goal
	var page := _window("Lighthouse", "%d/4" % g.count())
	var col := _list(page)
	col.add_theme_constant_override("separation", 10)
	if g.burning:
		col.add_child(UiKit.label("The light is burning. Ships can find the bay again.", 22, UiKit.INK, false))
		col.add_child(UiKit.label("With more buyers, every fish sells for a tenth more.", 20, UiKit.SEA.darkened(0.4), false))
		col.add_child(UiKit.label("Guests row over until late in the evening.", 20, UiKit.SEA.darkened(0.4), false))
	else:
		if g.count() == 0:
			var why := UiKit.label("Its lens broke in a storm, and four pieces rolled off into the sea. Bring them back and the light will shine again.", 20, UiKit.INK, false)
			why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(why)
		else:
			# What's found takes one line, so there's room for the steps below.
			var back := PackedStringArray()
			for i in 4:
				if g.have[i]:
					back.append(str(i + 1))
			var found := "Piece %s is back" % back[0] if back.size() == 1 else "Pieces %s and %s are back" % [", ".join(back.slice(0, -1)), back[-1]]
			col.add_child(UiKit.label(found, 21, UiKit.SEA.darkened(0.35), false))
		for i in 4:
			if g.have[i]:
				continue
			var at: Vector2 = SeaMap.LENS[i].at
			var text := "%s. About %d m down" % [SeaMap.LENS[i].hint, roundi(-world.terrain.height(at.x, at.y) / 10.0) * 10]
			col.add_child(UiKit.label("%d.  %s" % [i + 1, text], 21, UiKit.INK, false))
			if i == g.next_piece():
				col.add_child(UiKit.label("      " + DepthWords.way_there(world, i), 18, UiKit.SEA.darkened(0.4), false))
		var near := world.me.global_position.distance_to(world.scenery.light_door) < Goal.LIGHT_REACH - 4.0
		var b := UiKit.button("Light the lamp" if near or g.count() < 4 else "Light it at the lighthouse", UiKit.CORAL)
		b.disabled = g.count() < 4 or not near
		b.pressed.connect(func() -> void:
			g.request_light.rpc_id(1)
			close())
		col.add_child(b)
	TabPage.fill(self, page)


## Flowers to paint with, or to put in a pot.
func _flower_grid(col: VBoxContainer, pick: Callable) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	for f: String in Items.FLOWERS:
		var b := UiKit.button("%s  %d" % [Items.name_of(f), Save.count(f)], Items.LIST[f].flower.darkened(0.12))
		b.custom_minimum_size = Vector2(270, 65)
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, UiKit.INK)
		b.disabled = Save.count(f) == 0
		b.pressed.connect(pick.bind(f))
		grid.add_child(b)


func _colors() -> void:
	var col := _window("Paint")
	RoomPicker.brush(self, col)
	_tell("Each coat uses one flower")
	_flower_grid(col, func(f: String) -> void:
		world.me.hands.paint = f
		close())
	var clean := UiKit.button("Wash paint off")
	clean.pressed.connect(func() -> void:
		world.me.hands.paint = ""
		close())
	col.add_child(clean)


func _vase() -> void:
	var col := _window("Flowers")
	_flower_grid(col, func(f: String) -> void:
		if Save.take({f: 1}):
			world.base.ask(id, "flower", {"flower": f, "paid": {f: 1}})
			Sfx.play("pickup", -6.0)
			close())
	var out := UiKit.button("Take the flowers out")
	out.pressed.connect(func() -> void:
		world.base.ask(id, "flower", {"flower": ""})
		close())
	col.add_child(out)


func _sign() -> void:
	var col := _window("Carved sign")
	var write := func(words: String) -> void:
		world.base.ask(id, "write", {"text": words})
		Sfx.play("build", -6.0)
		close()
	_write_field(col, world.base.pieces[id].data.get("text", ""), "Write something", 60, "Carve it", write).grab_focus.call_deferred()


func _name_animal() -> void:
	var key := world.pets.naming
	if key.y != id or key.x not in [PetTarget.HOME, PetTarget.GLASS, PetTarget.LITTLE]:
		var p: Base.Piece = world.base.pieces.get(id)
		var slot := world.base.animals.naming_slot
		if p == null or slot < 0 or slot >= p.data.get("pets", []).size():
			close()
			return
		key = Vector3i(PetTarget.HOME, id, p.data.pets[slot].seed)
	var pet := PetTarget.read(world, key)
	if pet.is_empty():
		close()
		return
	var col := _window("Name your %s" % pet.kind if key.x != PetTarget.LITTLE else "Its name")
	var write := func(words: String) -> void:
		world.me.hands._say(world.pets.request(key, "name", "", words))
		close()
	_write_field(col, pet.record.get("name", ""), "Give it a name", 24, "Keep name", write).grab_focus.call_deferred()


func _write_field(col: Control, words: String, hint: String, limit: int, button: String, submit: Callable) -> LineEdit:
	var row := UiKit.row(col, 9)
	var field := UiKit.field(words, hint)
	Talk.watch(field)
	field.max_length = limit
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)
	var done := UiKit.button(button)
	row.add_child(done)
	done.pressed.connect(func() -> void: submit.call(field.text))
	field.text_submitted.connect(submit)
	return field


func _ship_dock() -> void:
	var yard: Shipyard = world.shipyard
	var dock: Base.Piece = yard.dock_piece(id)
	if dock == null:
		close()
		return
	var ship: Ship = yard.moored(id)
	var held := ship != null and ship.berth == Ship.Berth.HELD
	var col := _window("Ship" if held else Pieces.LIST[dock.kind].name, "", ["Ship", "Looks"] if held else [])
	if ship == null:
		var home: Ship = yard.home_ship(id)
		if home == null:
			var plan: Dictionary = Ship.KINDS[ShipDock.ship_kind(dock.kind)]
			_ship_purchase(col, "Build the %s" % plan.name, plan.about, Shipyard.price(plan.cost), id, "build")
			# The little one fits in the big docks too.
			if ShipDock.takes(dock.kind, Ship.HAZELNUT) and dock.kind != ShipDock.HAZEL and Ideas.has("hazelnut"):
				var small: Dictionary = Ship.KINDS[Ship.HAZELNUT]
				_ship_purchase(col, "Build the %s" % small.name, small.about, Shipyard.price(small.cost), id, "build", {"kind": Ship.HAZELNUT})
			_info.text = "It stays with this dock. Ring the bell and it comes back on its own"
		else:
			col.add_child(UiKit.label("%s is away" % home.title, 25, UiKit.INK, false))
			var bell := UiKit.button("Ring the bell")
			bell.pressed.connect(func() -> void: yard.order(id, "bell"))
			col.add_child(bell)
		return
	if ship.berth == Ship.Berth.BUILDING:
		col.add_child(UiKit.label("Building the %s" % ship.spec.name, 25, UiKit.INK, false))
		_bar = ProgressBar.new()
		_bar.max_value = 1.0
		_bar.custom_minimum_size.y = 28.0
		_bar.show_percentage = false
		col.add_child(_bar)
		return
	if ship.berth != Ship.Berth.HELD:
		col.add_child(UiKit.label("%s is coming in" % ship.title if ship.berth == Ship.Berth.RISING else "%s is going down" % ship.title, 25, UiKit.INK, false))
		return
	var buttons := UiKit.row(col, 10)
	var board := UiKit.button("Board %s" % ship.title)
	board.disabled = not ship.crew.has(0) or yard.aboard(Net.my_id()) != null
	board.pressed.connect(func() -> void:
		yard.order(ship.id, "board")
		close())
	buttons.add_child(board)
	var basket := UiKit.button("Basket  %d/%d" % [Save.slots_used(ship.items), ship.slots()])
	basket.pressed.connect(open.bind("basket", ship.id))
	buttons.add_child(basket)
	_write_field(col, ship.title, "Ship name", 24, "Rename", func(words: String) -> void:
		yard.order(ship.id, "write", {"text": words}))
	var names: Array = ["Wash"]
	var colors: Array = [Color("ddc19a")]
	for flower: String in Items.FLOWERS:
		names.append(str(Save.count(flower)))
		colors.append(Items.LIST[flower].flower)
	_choices(col, names, ship.paint + 1, func(index: int) -> void:
		if index == 0:
			yard.order(ship.id, "paint", {"color": -1})
		else:
			_try(yard.buy(ship.id, "paint", {Items.FLOWERS[index - 1]: 1}, {"color": index - 1})), colors)
	var swatches: HFlowContainer = col.get_child(-1)
	for i in Items.FLOWERS.size():
		var swatch: Button = swatches.get_child(i + 1)
		var flower := Items.name_of(Items.FLOWERS[i])
		NameTip.give(self, swatch, flower)
		swatch.accessibility_name = "%s, %d in pack" % [flower, Save.count(Items.FLOWERS[i])]
	if ship.dives():
		_ship_state(col, ship)
		_info.text = "A dock mends scuffs while the ship is in it"
		return
	for upgrade: String in ship.spec.upgrades:
		var spec: Dictionary = Shipyard.UPGRADES[upgrade]
		if ship.get(upgrade):
			col.add_child(UiKit.label("%s fitted" % spec.name, 20, UiKit.good(), false))
		else:
			_ship_purchase(col, spec.name, spec.detail, Shipyard.price(spec.cost), ship.id, upgrade)
	_info.text = "Every height has its own wind. The dial on its rim says how high to go for each way" if ship is Balloon else "A dock mends scuffs while the ship is in it"


## What a submarine can do as it is, and what's in it. Fittings go in and out at the ship.
func _ship_state(col: Control, ship: Ship) -> void:
	var names := PackedStringArray(ship.fitted.map(func(f: String) -> String: return SubFittings.spec(f).name.to_lower()))
	var lines := PackedStringArray(["Safe to %d m" % roundi(ship.depth_limit())])
	if ship.has_room():
		lines.append("%d of 100 sparks" % roundi(ship.jar * 100.0))
	elif ship.has_fit("jar"):
		lines.append("%d of %d sparks" % [roundi(ship.sparks()), roundi(SubFittings.JAR)])
	col.add_child(UiKit.label(",  ".join(lines), 21, UiKit.INK, false))
	var inside := UiKit.label("Fittings %d of %d%s" % [ship.fitted.size(), SubFittings.sockets(ship), ": " + ", ".join(names) if names else ""], 20, UiKit.INK, false)
	inside.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inside.custom_minimum_size.x = 820
	col.add_child(inside)
	col.add_child(UiKit.label("Make fittings at a workbench. Take one in hand and look at the ship to put it in", 19, UiKit.INK.lightened(0.15), false))


func _ship_purchase(col: Control, title: String, detail: String, cost: Dictionary, target: int, action: String, more := {}) -> void:
	var row := UiKit.row(col, 10)
	var button := UiKit.button(title)
	button.custom_minimum_size.x = 175
	row.add_child(button)
	var note := UiKit.label(detail, 20, UiKit.INK, false)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART       # five materials beside a long sentence pushed the X off the screen
	row.add_child(note)
	button.disabled = not _costs(row, cost, 22.0)
	button.pressed.connect(func() -> void: _try(world.shipyard.buy(target, action, cost, more)))


func _choices(col: Control, names: Array, now: int, pick: Callable, colors: Array = []) -> void:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	col.add_child(row)
	for i in names.size():
		var b := UiKit.button(names[i], UiKit.SEA if i == now else Color("a08a78"))
		b.custom_minimum_size = Vector2(40 if colors else 0, 38)
		b.add_theme_font_size_override("font_size", 21)
		if colors:
			for state: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(state, UiKit.box(colors[i], UiKit.GOLD if i == now else UiKit.INK))
			for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(state, UiKit.INK)
		b.pressed.connect(pick.bind(i))
		row.add_child(b)


func _aquarium() -> void:
	var p: Base.Piece = world.base.pieces[id]
	var d := p.data
	var both := UiKit.row(_window("Aquarium", "%d of %d fish" % [d.fish.size(), Cute.room_for_fish(d)]), 24)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := _list(both)
	var keep := _scroll
	keep.custom_minimum_size.x = 430
	var change := func(with: Dictionary) -> void: world.base.ask(id, "shape", with)
	left.add_child(UiKit.label("Shape", 20, UiKit.INK, false))
	_choices(left, Cute.SHAPES, int(d.shape), func(i: int) -> void: change.call({"shape": i}))
	for side: Array in [["Width", "w", Cute.MIN_SIZE.x, Cute.MAX_SIZE.x], ["Height", "h", Cute.MIN_SIZE.y, Cute.MAX_SIZE.y], ["Depth", "d", Cute.MIN_SIZE.z, Cute.MAX_SIZE.z]]:
		var row := UiKit.row(left, 10)
		var l := UiKit.label("%s %.1f m" % [side[0], d[side[1]]], 20, UiKit.INK, false)
		l.custom_minimum_size.x = 130
		row.add_child(l)
		var s := UiKit.slider(0.0)
		s.min_value = side[2]
		s.max_value = side[3]
		s.step = 0.1
		s.value = d[side[1]]
		s.value_changed.connect(func(v: float) -> void: l.text = "%s %.1f m" % [side[0], v])
		s.drag_ended.connect(func(_c: bool) -> void: change.call({side[1]: s.value}))
		row.add_child(s)
	left.add_child(UiKit.label("Sand", 20, UiKit.INK, false))
	_choices(left, ["", "", "", "", ""], int(d.sand), func(i: int) -> void: change.call({"sand": i}), Cute.SAND)
	for list: Array in [["Plants", "plants", Cute.PLANTS], ["Decorations", "decor", Cute.DECOR]]:
		var head := UiKit.row(left, 8)
		var l := UiKit.label("%s  %d" % [list[0], d[list[1]].size()], 20, UiKit.INK, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(l)
		var less := UiKit.button("Take one out", Color("a08a78"))
		less.custom_minimum_size.y = 34
		less.add_theme_font_size_override("font_size", 19)
		less.disabled = d[list[1]].is_empty()
		less.pressed.connect(func() -> void: change.call({list[1]: d[list[1]].slice(0, -1)}))
		head.add_child(less)
		_choices(left, list[2], -1, func(i: int) -> void: change.call({list[1]: d[list[1]] + [i]}))
	var right := _list(both)
	_scroll = keep
	right.add_child(UiKit.label("Swimming here", 20, UiKit.INK, false))
	for f: Dictionary in d.fish:
		var fish_id := int(f.id)
		_fish_row(right, f, "Take", func() -> void: world.base.ask(id, "fish_out", {"fish_id": fish_id}))
	if d.fish.is_empty():
		right.add_child(UiKit.label("Nobody yet", 18, UiKit.INK.lightened(0.2), false))
	right.add_child(UiKit.label("In your bag", 20, UiKit.INK, false))
	for f: Dictionary in Save.bag:
		_fish_row(right, f, "Add", func() -> void: world.base.display_fish(id, "fish_in", f))


func _fish_row(list: Control, f: Dictionary, verb: String, act: Callable) -> void:
	var row := UiKit.row(list, 8)
	row.add_child(icons.rect("fish:%d" % int(f.species), 42))
	var l := UiKit.label("%s, %s" % [FishDB.LIST[int(f.species)].name, Hud.kilos(f.weight)], 19, UiKit.INK, false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := UiKit.button(verb)
	b.custom_minimum_size = Vector2(80, 36)
	b.pressed.connect(act)
	row.add_child(b)


func _companion() -> void:
	if Save.companion.is_empty():
		open("pack")
		return
	var info := Save.companion
	var col := _window("Your %s" % info.kind)
	if info.has("span"):
		col.add_child(UiKit.label("%.1f m across" % info.span, 22, UiKit.INK, false))
	col.add_child(UiKit.label("Name", 24, UiKit.INK, false))
	var row := UiKit.row(col)
	var field := UiKit.field(info.name)
	Talk.watch(field)
	field.max_length = 16
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)
	var save_name := UiKit.button("Save name")
	row.add_child(save_name)
	var rename := func() -> void:
		_change_companion(field.text, "name")
		_tell("Name saved")
	save_name.pressed.connect(rename)
	field.text_submitted.connect(func(_line: String) -> void: rename.call())
	col.add_child(UiKit.label("Body colour", 24, UiKit.INK, false))
	var swatches := Companion.BODY.map(func(c: Color) -> Color: return c.lerp(Color.WHITE, 0.52))
	if info.kind == "turtle":
		swatches[0] = Color("7a8b3f").lerp(Color.WHITE, 0.52)
	elif info.has("look_seed"):
		var natural := info.duplicate()
		natural.body = 0
		swatches[0] = RayLook.saved(natural).back.lerp(Color.WHITE, 0.38)
	_choices(col, Companion.BODY_NAMES, info.body, _change_companion.bind("body", field), swatches)
	col.add_child(UiKit.label("Light colour", 24, UiKit.INK, false))
	_choices(col, Companion.LIGHT_NAMES, info.lights, _change_companion.bind("lights", field), Companion.LIGHTS)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(space)
	var foot := UiKit.row(col)
	var back := UiKit.button("Back to pack")
	foot.add_child(back)
	back.pressed.connect(open.bind("pack"))
	var release := UiKit.button("Let it go free", UiKit.CORAL)
	foot.add_child(release)
	release.pressed.connect(func() -> void:
		if release.text != "Really?":
			release.text = "Really?"
			return
		if not Save.pet_care.get("hat", "").is_empty() or world.me.companion != null and not world.me.companion.trip.is_empty():
			_tell("Take its hat or hunting find first")
			return
		Save.pet_care = {}
		Save.companion = {}
		world.share_companion()
		Save.store()
		open("pack"))


func _change_companion(value: Variant, key: String, field: LineEdit = null) -> void:
	Save.companion[key] = value
	if field != null:
		Save.companion.name = field.text
	Save.companion = Companion.tidy(Save.companion)
	world.share_companion()
	Save.store()
	_show()


## A page comes once there's something on it for you. On the first evening nobody has a charm, a
## flower to paint with or a way to make a lure.
func _rod_pages() -> Array:
	var out := ["Rods"]
	var dressed := Save.rods.values().any(func(style: Dictionary) -> bool: return style.charms != [] or style.paint != ["", ""])
	if Topics.everything() or dressed or Items.LIST.keys().any(func(item: String) -> bool: return (Items.LIST[item].has("charm") or item in Items.FLOWERS) and Save.count(item) > 0):
		out.append("Charms and paint")
	if not GearPage.lures(world).is_empty() or not Legends.treats(1).is_empty():
		out.append("Bait")
	return out


func _rod() -> void:
	var pages := _rod_pages()
	if not _rod_tab in pages:
		_rod_tab = "Rods"
	var col := _window(_rod_tab, "", pages if pages.size() > 1 else [])
	if _rod_tab == "Bait":
		GearPage.fill_baits(col, self)
		return
	if _rod_tab == "Charms and paint":
		_rod_style(_list(col))
		return
	_tell("The line across the bars is Old faithful")
	var grid := GridContainer.new()
	grid.name = "RodCards"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_list(col).add_child(grid)
	for rod: String in Rods.LIST:
		grid.add_child(_rod_card(rod))


func _rod_card(rod: String) -> Button:
	var spec: Dictionary = Rods.LIST[rod]
	var owned := Save.rods.has(rod)
	var selected := Save.rod == rod
	var card := Button.new()
	card.name = rod
	card.custom_minimum_size = Vector2(157, 222)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.clip_contents = true
	var fill := Color("e5f0dc") if selected else (Color("fff2d3") if owned else Color("555963"))
	var edge := Color("438985") if selected else (Color("bfa77c") if owned else Color("40434d"))
	card.add_theme_stylebox_override("normal", UiKit.box(fill, edge, 0))
	card.add_theme_stylebox_override("hover", UiKit.box(fill.lightened(0.07), edge, 0))
	card.add_theme_stylebox_override("pressed", UiKit.box(fill.darkened(0.08), edge, 0))
	card.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, UiKit.GOLD, 0))
	var words := VBoxContainer.new()
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.offset_left = 8
	words.offset_right = -8
	words.offset_top = 6
	words.offset_bottom = -6
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 2)
	card.add_child(words)
	var ink := UiKit.INK if owned else Color("fff0d2")
	var art := icons.rod_rect(rod, Vector2(0, 56))
	art.modulate.a = 1.0 if owned else 0.78
	words.add_child(art)
	var title := UiKit.label(spec.name, 20, ink, false)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(title)
	var about := UiKit.label(spec.about, 15, ink, false)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	about.custom_minimum_size.y = 41
	about.size_flags_vertical = Control.SIZE_EXPAND_FILL
	words.add_child(about)
	_rod_bars(words, spec, ink, owned)
	var status := UiKit.label(Rods.how(rod, owned) + ("\nIn hand" if selected else "\nUse this rod" if owned else ""), 14, ink, false)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.custom_minimum_size.y = 30
	words.add_child(status)
	var detail := _rod_cost(spec) if not owned and spec.has("cost") else Rods.how(rod, owned)
	card.mouse_entered.connect(func() -> void: _tell(detail + ". " + Rods.numbers(rod)))
	card.pressed.connect(func() -> void:
		if not owned:
			_tell(detail)
		elif world.me.angler.state != Angler.State.IDLE:
			_tell("Bring in your line before changing rods")
		elif Save.equip_rod(rod):
			world.me._dress_rod())
	return card


func _rod_bars(words: VBoxContainer, spec: Dictionary, ink: Color, owned: bool) -> void:
	var row := UiKit.row(words, 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for stat: String in Rods.TRAITS:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 1)
		row.add_child(col)
		var track := ColorRect.new()
		track.color = Color("d7c8a5") if owned else Color("373e48")
		track.custom_minimum_size.y = 17
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(track)
		var bar := ColorRect.new()
		var value: float = spec[stat]
		bar.color = Color("67b8b2") if value >= 1.0 else Color("dc9771")
		bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bar.anchor_top = 1.0 - (value - 0.55) / 0.85
		bar.offset_left = 4
		bar.offset_right = -4
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.add_child(bar)
		var mark := ColorRect.new()
		mark.color = ink
		mark.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		mark.offset_top = 8
		mark.offset_bottom = 9
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.add_child(mark)
		var label := UiKit.label(Rods.TRAITS[stat], 13, ink, false)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(label)


func _rod_cost(spec: Dictionary) -> String:
	var words := PackedStringArray()
	for item: String in spec.cost:
		words.append("%d %s" % [spec.cost[item], Items.name_of(item).to_lower()])
	return "Workbench: " + ", ".join(words)


func _rod_listing(list: VBoxContainer, rod: String) -> void:
	var spec: Dictionary = Rods.LIST[rod]
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(Color("ece0bd"), Color.TRANSPARENT, 6))
	list.add_child(panel)
	var row := UiKit.row(panel, 6)
	row.add_child(icons.rod_rect(rod, Vector2(104, 48)))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	words.add_child(UiKit.label(spec.name, 20, UiKit.INK, false))
	var owned := Save.rods.has(rod)
	if spec.has("price"):
		var about := UiKit.label(spec.about, 17, UiKit.INK, false)
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(about)
		var buy := UiKit.button("Owned" if owned else "$%d" % spec.price)
		buy.custom_minimum_size.x = 86
		buy.disabled = owned or Save.money < spec.price
		buy.pressed.connect(func() -> void:
			if world.at_shop(world.me) and Save.buy_rod(rod):
				Sfx.play("coin", -6.0))
		row.add_child(buy)
	else:
		var cost := HFlowContainer.new()
		cost.add_theme_constant_override("h_separation", 4)
		cost.add_theme_constant_override("v_separation", 0)
		words.add_child(cost)
		for item: String in spec.cost:
			var have := Save.count(item)
			var pair := UiKit.row(cost, 2)
			var pic := icons.rect(item, 25)
			pic.mouse_filter = Control.MOUSE_FILTER_PASS
			NameTip.give(self, pic, Items.name_of(item))
			pair.add_child(pic)
			pair.add_child(UiKit.label("%d/%d" % [have, spec.cost[item]], 16, UiKit.good() if have >= spec.cost[item] else UiKit.bad(), false))
		var make := UiKit.button("Make")
		make.disabled = owned or not Save.has_all(spec.cost)
		make.pressed.connect(func() -> void:
			var bench: Base.Piece = world.base.pieces.get(id)
			if bench != null and bench.kind == "workbench" and world.me.eye().distance_to(bench.pos) < Hands.ARM + 1.5:
				_try("" if Save.craft_rod(rod) else "You need the materials in your pack"))
		row.add_child(make)
		panel.mouse_entered.connect(func() -> void: _tell("%s. Made from what's in your pack" % spec.about.trim_suffix(".")))


func _rod_style(col: VBoxContainer) -> void:
	var spec: Dictionary = Rods.LIST[Save.rod]
	col.add_child(UiKit.label(spec.name, 25, UiKit.INK, false))
	if spec.get("special", "") == "grow":
		var catches: int = Save.rods[Save.rod].catches
		var progress := "Bloomwood is in flower" if catches >= Rods.FLOWER_AT else (
			"A leaf at %d catches, a flower at %d. You have %d." % [Rods.LEAF_AT, Rods.FLOWER_AT, catches])
		col.add_child(UiKit.label(progress, 19, UiKit.INK, false))
	col.add_child(UiKit.label("Charms, up to three", 22, UiKit.INK, false))
	var on := UiKit.row(col, 8)
	for i in 3:
		if i < Save.charms.size():
			on.add_child(_slot(Save.charms[i], 1, func() -> void:
				var item: String = Save.charms[i]
				if not Save.room_for({item: 1}):
					_tell("Your pack is full")
					return
				Save.charms.remove_at(i)
				Save.give({item: 1})
				_redress()))
		else:
			on.add_child(_slot("", 0, Callable()))
	var have := HFlowContainer.new()
	have.add_theme_constant_override("h_separation", 6)
	col.add_child(have)
	var any := false
	for item: String in Items.LIST:
		if Items.LIST[item].has("charm") and Save.count(item) > 0:
			any = true
			have.add_child(_slot(item, Save.count(item), func() -> void:
				if Save.charms.size() >= 3:
					_tell("Take one off first")
				elif Save.take({item: 1}):
					Save.charms.append(item)
					_redress()))
	if not any:
		var more := ". The 3D printer and the sewing table make more" if Topics.idea(world, "printing") else ""
		col.add_child(UiKit.label("Make a shell charm by hand from sand and fibre" + more, 19, UiKit.INK.lightened(0.15), false))
	for half in 2:
		col.add_child(UiKit.label(["First colour", "Second colour"][half] + ", one flower each", 22, UiKit.INK, false))
		var names := ["Plain"]
		var colors := [spec.look.shaft if half == 0 else spec.look.trim]
		for f: String in Items.FLOWERS:
			names.append("%d" % Save.count(f))
			colors.append(Items.LIST[f].flower)
		_choices(col, names, Items.FLOWERS.find(Save.rod_paint[half]) + 1, func(i: int) -> void:
			var f: String = "" if i == 0 else Items.FLOWERS[i - 1]
			if f == Save.rod_paint[half]:
				return
			if f and not Save.take({f: 1}):
				_tell("You have no %s" % Items.name_of(f).to_lower())
				return
			Save.rod_paint[half] = f
			_redress(), colors)
		for i in Items.FLOWERS.size():
			NameTip.give(self, col.get_child(-1).get_child(i + 1), Items.name_of(Items.FLOWERS[i]))


func _redress() -> void:
	Save.touch()
	Net.show_look()
	world.me._dress_rod()
	Sfx.play("pickup", -8.0)


func _sand_shapes() -> void:
	var col := _window("Sand shapes")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	col.add_child(grid)
	for i in Cute.BITS.size():
		var b := UiKit.button(Cute.BITS[i], UiKit.SEA if i == world.me.hands.sand else Color("c9a468"))
		b.custom_minimum_size = Vector2(202, 108)
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var pic := icons.rect("bit:%d" % i, 84)
		pic.position = Vector2(8, 12)
		b.add_child(pic)
		b.pressed.connect(func() -> void:
			world.me.hands.sand = i
			close())
		grid.add_child(b)
