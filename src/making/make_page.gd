class_name MakePage
extends VBoxContainer
## Everything you can make, as pictures: tools, and every piece of a house. What there's
## material for comes first, a click makes one, Shift makes ten. A search field and a few plain
## groups, instead of a window for the hammer and another for the hands.

const GROUPS := [
	["All", "", "Everything, what you can make now first"],
	["Tools", "axe", "Tools, bait and small things"],
	["House", "piece:wall", "Floors, walls, stairs and roofs"],
	["Home", "piece:bed", "Furniture, lamps and things for a deck"],
	["Garden", "piece:planter", "Beds, water and places to sit outside"],
	["Work", "piece:kiln", "Machines, chests and sparks"],
	["Sea", "piece:boat_dock", "Docks, and rooms under water"],
]
const TABS := {"Structure": "House", "Home": "Home", "Deck": "Home", "Garden": "Garden", "Work": "Work", "Power": "Work", "Docks": "Sea", "Under water": "Sea"}
const COLUMNS := 6
const WIDE := 11                 # with the window to itself
const SIDE := 69.0
const MANY := 10
const FROM := {"fibre": "from dry grass", "plank": "from wood, at a workbench", "rope": "from fibre", "glass": "from sand, in a kiln", "copper": "from copper ore, in a kiln",
	"copper_ore": "from the sea floor, with a pickaxe", "sand": "from the sea floor", "gear": "from copper, at a workbench", "crystal": "in caves and deep water"}
const AT_ONCE := 14              # pictures drawn in one frame, the rest follow

static var group := "All"
static var search := ""
static var _caret := -1          # typing goes on after the window is drawn again
static var _hint := ""           # what was pointed at, so its line stays while you click

var panels: Panels
var world: World
var station := "hand"
var _stock := {}
var _strip: HBoxContainer
var _waiting: Array = []         # [button, picture] still to be drawn


static func fill(p: Panels, col: VBoxContainer, at: String) -> void:
	var page := MakePage.new()
	page.panels = p
	page.world = p.world
	page.station = at
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 7)
	col.add_child(page)
	page._build()


func _build() -> void:
	_stock = world.base.stock_near(world.me.global_position)
	var all := entries()
	var shown := {"All": true}
	for one: Dictionary in all:
		shown[one.group] = true
	if not shown.has(group):
		group = "All"
	var top := UiKit.row(self, 5)
	var field := UiKit.field(search, "Search")
	field.custom_minimum_size = Vector2(118, 40)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size", 23)
	field.text_changed.connect(func(t: String) -> void:
		search = t
		_caret = field.caret_column
		panels._stale = true)
	field.text_submitted.connect(func(_t: String) -> void:
		_caret = -1
		field.release_focus())
	top.add_child(field)
	if _caret >= 0:
		field.grab_focus.call_deferred()
		field.set_deferred("caret_column", _caret)
	if shown.size() > 2:
		for row: Array in GROUPS:
			if shown.has(row[0]):
				top.add_child(_group_button(row))
	var list := panels._list(self)
	var grid := GridContainer.new()
	grid.columns = COLUMNS if panels.kind != "pack" else WIDE
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	list.add_child(grid)
	var words := search.strip_edges().to_lower()
	var some := all.filter(func(one: Dictionary) -> bool: return (words.is_empty() and (group == "All" or one.group == group)) or not words.is_empty() and MakeSearch.finds(words, one.id, one.name, _told(one.id)))
	if words:
		some = some + _elsewhere(words, some)
	for one: Dictionary in _in_order(some):
		grid.add_child(_button(one))
	if some.is_empty():
		list.add_child(UiKit.label("Nothing like that" if words else "Nothing here yet", 21, UiKit.INK.lightened(0.2), false))
	_strip = UiKit.row(self, 6)
	_strip.custom_minimum_size.y = 58
	var last := some.filter(func(one: Dictionary) -> bool: return one.id == _hint)
	if last.is_empty():
		_point({})
	else:
		_point(last[0])


## Everything that shows here, with how many could be made right now.
func entries() -> Array:
	var out: Array = []
	for i in Items.RECIPES.size():
		var r: Dictionary = Items.RECIPES[i]
		if not (r.at == station or station == "workbench" and r.at == "hand") or Items.is_gear(r.gives) and Save.tools.has(r.gives) or SubFittings.hidden(world, r.gives) or not Topics.recipe(world, r.gives):
			continue
		var idea := Ideas.for_recipe(r.gives)
		out.append({"id": r.gives, "recipe": i, "name": Items.name_of(r.gives), "cost": r.cost, "n": int(r.get("count", 1)), "group": "Tools", "locked": "" if Ideas.has(idea) else Ideas.price_text(idea), "idea": idea if not Ideas.has(idea) else ""})
	for kind: String in Pieces.LIST:
		var info: Dictionary = Pieces.LIST[kind]
		if not info.has("tab") or ShipDock.is_dock(kind) and not Shipyard.supported() or not Topics.piece(world, kind) or not world.neighbours.knows(kind) or info.tab == "Power" and not Power.available():
			continue
		if not world.cafe.need_shells(kind).is_empty():
			continue                         # a restaurant brings its own, one by one
		var locked := PieceItems.locked(world, kind)
		var idea := Ideas.for_piece(kind)
		out.append({"id": PieceItems.id(kind), "recipe": -1, "name": info.name, "cost": PieceItems.worth(kind), "n": 1, "group": TABS.get(info.tab, "Home"), "locked": locked, "idea": idea if not Ideas.has(idea) else ""})
	for one: Dictionary in out:
		one["can"] = 0 if one.locked else _possible(one.cost)
	if station == "workbench":                   # the rods one makes oneself, out of the pack
		for rod: String in Rods.LIST:
			var spec: Dictionary = Rods.LIST[rod]
			if spec.has("cost") and not Save.rods.has(rod):
				out.append({"id": "rod:" + rod, "rod": rod, "recipe": -1, "name": spec.name, "cost": spec.cost, "n": 1, "group": "Tools", "locked": "", "idea": "", "can": 1 if Save.has_all(spec.cost) else 0})
	return out


## What somebody looks for and can't make here: where it is made.
func _elsewhere(words: String, here: Array) -> Array:
	var out: Array = []
	var seen := {}
	for one: Dictionary in here:
		seen[one.id] = true
	for r: Dictionary in Items.RECIPES:
		if r.at == station or seen.has(r.gives) or not MakeSearch.finds(words, r.gives, Items.name_of(r.gives), _told(r.gives)) or not Topics.recipe(world, r.gives):
			continue
		seen[r.gives] = true
		var idea := Ideas.for_recipe(r.gives)
		out.append({"id": r.gives, "recipe": -1, "name": Items.name_of(r.gives), "cost": r.cost, "n": int(r.get("count", 1)), "group": "Tools", "locked": "Made at: %s" % Pieces.LIST.get(r.at, {}).get("name", "your pack") if Ideas.has(idea) else Ideas.price_text(idea), "idea": idea if not Ideas.has(idea) else "", "can": 0})
	return out


func _possible(cost: Dictionary) -> int:
	if Rules.on("free_building"):
		return 99
	var most := 99
	for item: String in cost:
		var have := Honey.count(item, Save.count) + Honey.count(item, func(k: String) -> int: return int(_stock.get(k, 0)))
		most = mini(most, floori(have / float(cost[item])))
	return most


## A hoe before there's a bed was mistaken for an axe more than once.
func _too_early(id: String) -> bool:
	return id == "hoe" and not world.base.pieces.values().any(func(p: Base.Piece) -> bool: return Garden.bed(p.kind))


func _in_order(some: Array) -> Array:
	var fresh := func(one: Dictionary) -> bool: return not one.locked and (one.id in panels._fresh_made or PieceItems.kind_of(one.id) in panels._fresh)
	var out: Array = some.filter(fresh)
	if some.size() <= COLUMNS * 3:
		# All of it shows at once: then everything keeps its place, and nobody clicks what has just moved there.
		out = some.filter(func(one: Dictionary) -> bool: return not one.locked)
		return out + some.filter(func(one: Dictionary) -> bool: return not String(one.locked).is_empty())
	for pass_: Callable in [func(one: Dictionary) -> bool: return one.id == "plank" and (one.can > 0 or station == "workbench"), func(one: Dictionary) -> bool: return one.can > 0 and not _too_early(one.id), func(one: Dictionary) -> bool: return not one.locked, func(_one: Dictionary) -> bool: return true]:
		for one: Dictionary in some:
			if one not in out and pass_.call(one):
				out.append(one)
	return out


func _group_button(row: Array) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(43, 40)
	b.focus_mode = Control.FOCUS_NONE
	var on: bool = group == row[0] and search.strip_edges().is_empty()
	b.add_theme_stylebox_override("normal", UiKit.box(Color("fff6dc") if on else Color("dccda5"), UiKit.INK if on else Color("c9b78c"), 3))
	b.add_theme_stylebox_override("hover", UiKit.box(Color("fff6dc"), UiKit.GOLD, 3))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color("d8c89e"), UiKit.INK, 3))
	if row[1]:
		var pic := panels.icons.rect(row[1], 34.0)
		pic.position = Vector2(4.5, 3)
		pic.size = Vector2(34, 34)
		b.add_child(pic)
	else:
		b.text = "All"
		b.add_theme_font_size_override("font_size", 20)
		for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(state, UiKit.INK)
	b.set_meta("group", row[0])
	b.mouse_entered.connect(func() -> void: panels._tell(row[2]))
	b.pressed.connect(func() -> void:
		group = row[0]
		search = ""
		_caret = -1
		panels._scroll = null
		Sfx.play("click", -10.0)
		panels._show())
	return b


func _button(one: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(SIDE, SIDE)
	b.focus_mode = Control.FOCUS_NONE
	var new_one: bool = one.id in panels._fresh_made or PieceItems.kind_of(one.id) in panels._fresh
	b.add_theme_stylebox_override("normal", UiKit.box(Color("fff6dc") if new_one else (Color("fbf1d6") if one.can > 0 else Color("dccfaa")), UiKit.GOLD if new_one else (Color("b9a672") if one.can > 0 else Color("cbbb90")), 3))
	b.add_theme_stylebox_override("hover", UiKit.box(Color("fff6dc"), UiKit.GOLD, 3))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color("d8c89e"), UiKit.INK, 3))
	b.set_meta("makes", one.id)
	b.set_meta("locked", one.locked)
	_waiting.append([b, one])
	var have := Save.count(one.id)
	if have > 0:
		_corner(b, str(have), Control.PRESET_BOTTOM_RIGHT, UiKit.FOAM)
	if one.n > 1:
		_corner(b, "x%d" % one.n, Control.PRESET_TOP_LEFT, UiKit.FOAM)
	NameTip.give(panels, b, one.name)
	b.mouse_entered.connect(_point.bind(one))
	b.pressed.connect(func() -> void: _make(one, MANY if Input.is_key_pressed(KEY_SHIFT) else 1))
	b.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and PieceItems.is_one(one.id) and Save.count(one.id) > 0:
			take_apart(panels, one.id, event.shift_pressed))
	if not one.has("rod"):
		panels._draggable(b, one.id)
	return b


func _corner(b: Button, text: String, where: Control.LayoutPreset, color: Color) -> void:
	var l := UiKit.label(text, 17, color)
	l.set_anchors_preset(where)
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN if where == Control.PRESET_BOTTOM_RIGHT else Control.GROW_DIRECTION_END
	l.grow_vertical = Control.GROW_DIRECTION_BEGIN if where == Control.PRESET_BOTTOM_RIGHT else Control.GROW_DIRECTION_END
	l.offset_right = -4
	l.offset_left = 4
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 1
	b.add_child(l)


## Pictures are little scenes, each drawn once. A hundred of them in one frame would be felt.
func _process(_delta: float) -> void:
	for i in mini(AT_ONCE, _waiting.size()):
		var row: Array = _waiting.pop_front()
		var one: Dictionary = row[1]
		var pic: Control = panels.icons.rod_rect(one.rod, Vector2.ONE * (SIDE - 13.0)) if one.has("rod") else panels.icons.rect(one.id, SIDE - 13.0)
		pic.position = Vector2(6.5, 5)
		pic.size = Vector2.ONE * (SIDE - 13.0)
		pic.modulate.a = 1.0 if one.can > 0 else (0.45 if one.locked.is_empty() else 0.28)
		row[0].add_child(pic)
		row[0].move_child(pic, 0)


## Under the pictures: what it's called and what it takes.
func _point(one: Dictionary) -> void:
	UiKit.clear(_strip)
	if one.is_empty():
		var l := UiKit.label("Point at something to see what it takes. A click makes one, Shift and a click %d" % MANY, 19, UiKit.INK.lightened(0.2), false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_strip.add_child(l)
		return
	_hint = one.id
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", -1)
	_strip.add_child(words)
	words.add_child(UiKit.label(one.name + (" x%d" % one.n if one.n > 1 else ""), 23, UiKit.INK, false))
	if one.locked:
		words.add_child(UiKit.label(one.locked, 18, UiKit.CORAL.darkened(0.3), false))
	elif Rules.on("free_building") and PieceItems.is_one(one.id):
		words.add_child(UiKit.label("Free in this world", 18, UiKit.INK.lightened(0.15), false))
	else:
		var costs := HFlowContainer.new()
		costs.add_theme_constant_override("h_separation", 6)
		costs.add_theme_constant_override("v_separation", 0)
		words.add_child(costs)
		panels._costs(costs, one.cost, 24.0)
	panels._tell("Still missing: " + missing(one.cost) if not one.locked and one.can <= 0 and not missing(one.cost).is_empty() else _about(one))


## What a thing says about itself.
static func _told(id: String) -> String:
	return Pieces.LIST.get(PieceItems.kind_of(id), {}).get("about", "") if PieceItems.is_one(id) else Items.LIST.get(id, Items.TOOLS.get(id, {})).get("about", "")


func _about(one: Dictionary) -> String:
	if one.has("rod"):
		return Rods.LIST[one.rod].about
	var about: String = Items.LIST.get(one.id, Items.TOOLS.get(one.id, {})).get("about", "")
	if PieceItems.is_one(one.id) and Save.count(one.id) > 0:
		return (about + ". " if about else "") + "Right click takes one apart again"
	return about if about else "A click makes one, Shift and a click %d" % MANY


## The window closes: next time it starts from the top.
static func left() -> void:
	search = ""
	group = "All"
	_caret = -1


func _make(one: Dictionary, times: int) -> void:
	_caret = -1
	if one.locked:
		if one.idea:
			panels.open_idea(one.idea)
		else:
			panels._try(one.locked)
		return
	if one.has("rod"):
		var bench: Base.Piece = world.base.pieces.get(panels.id)
		if bench != null and bench.kind == "workbench" and world.me.eye().distance_to(bench.pos) < Hands.ARM + 1.5:
			panels._try("" if Save.craft_rod(one.rod) else "You need the materials in your pack")
		return
	var piece := PieceItems.is_one(one.id)
	if piece and Rules.on("free_building"):
		if world.me.hold_item(one.id):              # nothing to make: it's in the hand
			panels.close()
		return
	if one.can <= 0:
		panels._try("Still missing: %s" % missing(one.cost))
		return
	times = clampi(times, 1, maxi(1, one.can))
	if Items.is_gear(one.id):
		times = 1
	panels._try(PieceItems.make(world, PieceItems.kind_of(one.id), times) if piece else world.base.craft(one.recipe, times, panels.id))


## What there isn't enough of, in words.
func missing(cost: Dictionary) -> String:
	var out := PackedStringArray()
	for item: String in cost:
		var have := Honey.count(item, Save.count) + Honey.count(item, func(k: String) -> int: return int(_stock.get(k, 0)))
		if have < int(cost[item]):
			var from: String = FROM.get(item, "") if out.size() < 2 else ""      # three of these would be a letter
			out.append("%d %s%s" % [int(cost[item]) - have, Items.name_of(item).to_lower(), " (%s)" % from if from else ""])
	return ", ".join(out)


static func take_apart(p: Panels, item: String, all: bool) -> void:
	var kind := PieceItems.kind_of(item)
	var n := PieceItems.count(kind) if all else 1
	var why := PieceItems.apart(kind, n)
	p._try(why)
	if why.is_empty():
		p._tell("Taken apart: %s" % Items.list_text(PieceItems.worth(kind, n)))
	p._stale = true
