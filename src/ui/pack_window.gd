class_name PackWindow
extends Control
## The pack, a chest and the hotbar inside a window. Things can be dragged anywhere they can
## go: around the pack, onto the hotbar and back, into a chest and out. Tidy (or the middle
## mouse button) puts them in order by kind. Shift+click moves all of a thing, ctrl+click
## everything of its kind. One of these lives in each window that shows the pack.

const SLOT := 54.0
const GAP := 5
const PACK_COLUMNS := 6
const CHEST_COLUMNS := 7
const SHIFT := 1
const CTRL := 2

var panels: Panels
var _mark: Panel                 # the gold frame where a dragged thing would land
var _marked: Control
var _faded: Control              # the place a drag started from, faint while it's away
var _mods := 0                   # shift and ctrl at the last press
var _bob := 0.0
var _mouse_at := Vector2.ZERO      # from the events, which also works for pushed ones

static var _pop: Dictionary = {}         # places to pop in on the next drawing: "pack:3" -> true
static var _pack_scroll := 0


func _init(window: Panels) -> void:
	panels = window
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_unmark()
		if is_instance_valid(_faded):
			_faded.modulate.a = 1.0
		_faded = null


func _process(delta: float) -> void:
	if not is_instance_valid(_marked):
		return
	_bob += delta
	_mark.modulate.a = 0.75 + 0.25 * sin(_bob * 9.0)
	# Off every place that takes it: the frame goes away.
	if not get_viewport().gui_is_dragging() or not _marked.get_global_rect().has_point(_mouse_at):
		_unmark()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_at = event.position


# The places

## The pack, as the player laid it out.
func pack_grid(list: VBoxContainer, across := PACK_COLUMNS) -> void:
	var ids := PackOrder.pack()
	var n := PackOrder.counts(Save.pack, ids)
	var grid := _new_grid(list, across)
	if across > PACK_COLUMNS:
		grid.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER      # right over the hotbar
	var shown := {}
	for i in ids.size():
		var item: String = ids[i]
		grid.add_child(_place("pack", i, item, n[i], not shown.has(item)))
		shown[item] = true
	_pop.erase("pack")
	var scroll := list.get_parent() as ScrollContainer
	if scroll != null:
		scroll.set_drag_forwarding(Callable(), _can_drop.bind("pack", -1, null), _drop.bind("pack", -1))
		scroll.gui_input.connect(_middle_tidies.bind("pack"))
		scroll.set_deferred("scroll_vertical", _pack_scroll)
		scroll.get_v_scroll_bar().value_changed.connect(func(v: float) -> void: _pack_scroll = int(v))
	panels._tell(_hint())


## What's in a chest, a boat chest or a ship's basket.
func chest_grid(list: VBoxContainer) -> void:
	var items := store_items()
	var ids := PackOrder.lay_out(items, _store_layout(), store_room())
	var n := PackOrder.counts(items, ids)
	var grid := _new_grid(list, CHEST_COLUMNS)
	for i in ids.size():
		grid.add_child(_place("chest", i, ids[i], n[i], false))
	_pop.erase("chest")
	var scroll := list.get_parent() as ScrollContainer
	if scroll != null:
		scroll.set_drag_forwarding(Callable(), _can_drop.bind("chest", -1, null), _drop.bind("chest", -1))
		scroll.gui_input.connect(_middle_tidies.bind("chest"))


func _new_grid(list: VBoxContainer, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	for side: String in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(side, GAP)
	list.add_child(grid)
	return grid


## One place: a picture, how many, and which hotbar place has it.
func _place(where: String, i: int, item: String, n: int, first: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(SLOT, SLOT)
	b.pivot_offset = Vector2(SLOT, SLOT) * 0.5
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta(where, i)
	b.set_meta("item", item)
	var fill := Color("e6d8b4") if item else Color("ddd0ac")
	b.add_theme_stylebox_override("normal", UiKit.box(fill, Color("c9b78c") if item else Color("d3c49c")))
	b.add_theme_stylebox_override("hover", UiKit.box(Color("fff6dc"), UiKit.GOLD))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color("d8c89e"), UiKit.INK))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.set_drag_forwarding(_lift.bind(where, i, item, n, b), _can_drop.bind(where, i, b), _drop.bind(where, i))
	b.gui_input.connect(_pressed_on.bind(where, i, item, n))
	b.pressed.connect(_clicked.bind(where, i, item, n))
	if item.is_empty():
		b.mouse_entered.connect(func() -> void: panels._tell(_hint()))
		_pop_in(b, where, i)
		return b
	NameTip.give(panels, b, Items.name_of(item))
	var pic := panels.icons.rect(item, SLOT - 12.0)
	pic.position = Vector2(6, 4)
	b.add_child(pic)
	if n > 1:
		var l := UiKit.label(str(n), 17, UiKit.FOAM)
		l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		l.grow_vertical = Control.GROW_DIRECTION_BEGIN
		l.offset_right = -3
		l.offset_bottom = 1
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	var on_bar := Save.hotbar.find(item)
	if where == "pack" and first and on_bar >= 0:
		var tag := UiKit.label(str(on_bar + 1), 14, UiKit.GOLD)
		tag.position = Vector2(4, -1)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tag)
	var entry := _entry(item)
	b.mouse_entered.connect(func() -> void:
		panels._tell(_about(where, item))
		panels.world.base.tidy.finder.seek(item)         # chests with more of it light up when you close this
		if Hotbar.fits(entry):
			panels._hover = entry)
	b.mouse_exited.connect(func() -> void:
		if panels._hover == entry:
			panels._hover = "")
	_pop_in(b, where, i)
	return b


## Tools in a place stand for the kind of tool, the way the hotbar keeps them.
static func _entry(item: String) -> String:
	return Items.TOOLS[item].get("better", item) if Items.TOOLS.has(item) else item


## A place that was just tidied or dropped on pops into view.
func _pop_in(b: Control, where: String, i: int) -> void:
	var key := "%s:%d" % [where, i]
	if not _pop.has(key) and not _pop.has(where):
		return
	_pop.erase(key)
	b.scale = Vector2.ONE * 0.7
	var t := b.create_tween()
	t.tween_interval(0.012 * i if _pop.has(where) else 0.0)
	t.tween_property(b, "scale", Vector2.ONE * 1.08, 0.09).set_trans(Tween.TRANS_SINE)
	t.tween_property(b, "scale", Vector2.ONE, 0.08)


# Words

func _hint() -> String:
	if is_store():
		return "Click moves a stack. Shift+click all of it, ctrl+click its whole kind"
	return "Drag things to arrange them, or onto the hotbar. Middle click tidies"


func _about(where: String, item: String) -> String:
	if is_store():
		var have := Save.count(item) if where == "pack" else int(store_items().get(item, 0))
		var way := "in" if where == "pack" else "out"
		return "%s, %d. Click a stack %s, shift+click all of it, ctrl+click all %s" % [Items.name_of(item), have, way, PackOrder.kind_words(item)]
	var more := TidyFinder.words(panels.world.base, panels.world.me.global_position, item)
	var text := Panels.describe(item)
	if not Hotbar.fits(_entry(item)) and not Items.TOOLS.has(item):
		text += ". Click to hold it up"
	return text if more.is_empty() else text.insert(Items.name_of(item).length(), ", %s" % more)


# Clicks

func _pressed_on(event: InputEvent, where: String, i: int, item: String, _n: int) -> void:
	if event is not InputEventMouseButton or not event.pressed:
		return
	var press := event as InputEventMouseButton
	match press.button_index:
		MOUSE_BUTTON_LEFT:
			_mods = (SHIFT if press.shift_pressed else 0) | (CTRL if press.is_command_or_control_pressed() else 0)
		MOUSE_BUTTON_MIDDLE:
			tidy(where)
			get_viewport().set_input_as_handled()
		MOUSE_BUTTON_RIGHT:
			if where == "pack" and PieceItems.is_one(item) and Controls.block():
				MakePage.take_apart(panels, item, press.shift_pressed)
			elif where == "pack" and item and panels.kind == "pack" and Panels._holdable(item) and Items.LIST[item].has("food") and panels.world.me.hold_item(item):
				get_viewport().set_input_as_handled()
				panels.close()
				Controls.spent()
			elif where == "pack" and item and Save.hotbar.has(_entry(item)):
				Hotbar.put(Save.hotbar.find(_entry(item)), "")
				panels._tell("Off the hotbar, it stays in your pack")
				panels._stale = true


func _middle_tidies(event: InputEvent, where: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
		tidy(where)


func _clicked(where: String, i: int, item: String, n: int) -> void:
	var mods := _mods
	_mods = 0
	if item.is_empty():
		return
	if where == "chest":
		var items := store_items()
		if mods & CTRL:
			take(PackOrder.same_kind(items, item))
		elif mods & SHIFT:
			take({item: int(items.get(item, 0))})
		else:
			take({item: n}, -1, i)
	elif is_store():
		if mods & CTRL:
			put(PackOrder.same_kind(Save.pack, item))
		elif mods & SHIFT:
			put({item: Save.count(item)})
		else:
			put({item: n}, -1, i)
	elif mods & SHIFT:
		# Shift+click outside a chest puts a thing on the hotbar.
		var at := Hotbar.add(_entry(item))
		if at >= 0:
			Save.touch()
			Sfx.play("click", -8.0)
			panels._tell("%s is on the hotbar, place %d" % [Items.name_of(item), at + 1])
		else:
			panels._tell("That stays in the pack" if not Hotbar.fits(_entry(item)) else "The hotbar is full")
	else:
		panels._on_pack_click(item, n)


# Moving things

func is_store() -> bool:
	return panels.kind in ["chest", "basket", "boat_chest"]


func _ship() -> Ship:
	return panels.world.shipyard.ships.get(panels.id) if panels.kind == "basket" else null


func store_items() -> Dictionary:
	var ship := _ship()
	if ship != null:
		return ship.items
	if panels.kind == "boat_chest":
		return Houseboat.chest_items(panels.world, panels.id)
	var p: Base.Piece = panels.world.base.pieces.get(panels.id)
	return p.data.get("items", {}) if p != null and panels.kind == "chest" else {}


func store_room() -> int:
	var ship := _ship()
	return ship.slots() - ship.cargo_reserved if ship != null else Base.room_in(panels.world.base.pieces.get(panels.id) if panels.kind == "chest" else null)


## Only chests in the base remember an order; boats keep theirs tidied.
func _arranges() -> bool:
	return panels.kind == "chest" and panels.world.base.pieces.has(panels.id)


func _store_layout() -> Array:
	if not _arranges():
		return []
	var slots: Variant = panels.world.base.pieces[panels.id].data.get("slots", [])
	return slots if slots is Array else []


## Into the open chest, as much as fits. `at` is the chest place it was dropped on, `from`
## the pack place it came from, which empties if the whole stack went.
func put(items: Dictionary, at := -1, from := -1) -> void:
	var crate: Base.Piece = panels.world.base.pieces.get(panels.id) if panels.kind == "chest" else null
	if crate != null and crate.kind == DeliveryData.CRATE and not DeliveryData.refuses(items).is_empty():
		var why_not := DeliveryData.refuses(items)
		items = PackOrder.only(items, DeliveryData.takes)
		if items.is_empty():
			panels._try(why_not)
			return
	var fits := PackOrder.fit(store_items(), items, store_room())
	if fits.is_empty():
		panels._try("The chest is full" if not items.is_empty() else "Nothing to put in")
		return
	var whole := _total(fits) == _total(items)
	var was := Save.pack_slots.duplicate()
	if from >= 0 and whole and fits.size() == 1:
		PackOrder.vacate(from, fits.keys()[0])       # before it goes, while both places are there
	var why := ""
	if panels.kind == "basket":
		why = panels.world.shipyard.basket_put(panels.id, fits)
	elif panels.kind == "boat_chest":
		why = Houseboat.chest_put(panels.world, panels.id, fits)
	elif Save.take(fits):
		var ask := {"paid": fits}
		if at >= 0:
			ask["at"] = at
		panels.world.base.ask(panels.id, "put", ask)
		Sfx.play("pickup", -10.0, 0.8)
	else:
		why = "Check your pack"
	if why:
		Save.pack_slots = was
		panels._try(why)
	elif not whole:
		panels.note("It's full. The rest stays in your pack")


static func _total(items: Dictionary) -> int:
	var n := 0
	for item: String in items:
		n += int(items[item])
	return n


## Out of the open chest, as much as the pack holds. `at` is the pack place it was dropped
## on, `from` the chest place it came from.
func take(items: Dictionary, at := -1, from := -1) -> void:
	var fits := PackOrder.fit(Save.pack, items, Save.slots())
	if fits.is_empty():
		panels._try("Your pack is full" if not items.is_empty() else "")
		return
	if at >= 0 and fits.size() == 1:
		PackOrder.expect(fits.keys()[0], at)
	if _total(fits) < _total(items):
		panels.note("Your pack is full. The rest stays here")
	var ship := _ship()
	if ship != null:
		panels.world.shipyard.order(panels.id, "get", {"items": fits})
	elif panels.kind == "boat_chest":
		Houseboat.chest_get(panels.world, panels.id, fits)
	else:
		var ask := {"items": fits}
		if from >= 0:
			ask["from"] = from
		panels.world.base.ask(panels.id, "get", ask)


## Puts the pack or the open chest in order: tools, bait, seeds, crops, food, materials, home things, finds.
func tidy(where: String) -> void:
	if where == "pack":
		PackOrder.tidy_pack()
		panels._tell("Tidied by kind")
	elif _arranges():
		_arrange_chest(PackOrder.tidied(store_items(), store_room()))
		panels._tell("Tidied by kind")
	else:
		panels._tell("This one keeps itself tidy")
		return
	_pop[where] = true
	Sfx.play("pickup", -9.0, 1.15)
	panels._stale = true


func _arrange_chest(ids: Array) -> void:
	var order := PackOrder.trimmed(ids)
	var p: Base.Piece = panels.world.base.pieces.get(panels.id)
	if p != null:
		p.data["slots"] = order          # shown at once; the host's answer follows
	panels.world.base.ask(panels.id, "arrange", {"slots": order})
	panels._stale = true


# Dragging

## Picks a thing up: what it is, how many and where from, with its picture under the cursor.
func _lift(_at: Vector2, where: String, i: int, item: String, n: int, from: Control) -> Variant:
	if item.is_empty():
		return null
	from.set_drag_preview(Lifted.new(panels.icons, item, n))
	from.modulate.a = 0.4
	_faded = from
	var entry := _entry(item)
	return {"hotbar": entry if Hotbar.fits(entry) and where == "pack" else "", "item": item, "n": n, "from": where, "at": i}


func _lift_hot(_at: Vector2, place: int, from: Control) -> Variant:
	var entry: String = Save.hotbar[place]
	if entry.is_empty():
		return null
	from.set_drag_preview(Lifted.new(panels.icons, Hotbar.icon(entry), 1))
	from.modulate.a = 0.4
	_faded = from
	return {"hotbar": entry, "item": "", "n": 0, "from": "hot", "at": place}


## Whether something dragged can land here; marks the place with a gold frame if so.
func _can_drop(_at: Vector2, data: Variant, where: String, i: int, target: Control) -> bool:
	if data is not Dictionary:
		return false
	var from: String = data.get("from", "build")
	var ok := false
	match where:
		"pack":
			ok = from == "pack" and i >= 0 and i != data.get("at") or from == "chest" or from == "hot"
		"chest":
			ok = from == "pack" or from == "chest" and _arranges() and i >= 0 and i != data.get("at")
		"hot":
			var entry: String = data.get("hotbar", "")
			ok = entry != "" and Hotbar.fits(entry) and Hotbar.have(entry) and not (from == "hot" and data.get("at") == i)
	if ok and target != null:
		_mark_on(target)
	return ok


func _drop(_at: Vector2, data: Variant, where: String, i: int) -> void:
	_unmark()
	var from: String = data.get("from", "build")
	match where:
		"pack":
			if from == "pack":
				PackOrder.arrange_pack(PackOrder.swapped(PackOrder.pack(), int(data.at), i))
				Sfx.play("click", -8.0, 1.1)
			elif from == "chest":
				take({data.item: int(data.n)}, i, int(data.at))
			elif from == "hot":
				Hotbar.put(int(data.at), "")
				Sfx.play("click", -8.0, 0.9)
				panels._tell("Off the hotbar, it stays in your pack")
		"chest":
			if from == "pack":
				put({data.item: int(data.n)}, i, int(data.at))
			elif from == "chest":
				_arrange_chest(PackOrder.swapped(PackOrder.lay_out(store_items(), _store_layout(), store_room()), int(data.at), i))
				Sfx.play("click", -8.0, 1.1)
		"hot":
			if Hotbar.put(i, data.hotbar):
				Sfx.play("click", -8.0)
	if i >= 0:
		_pop["%s:%d" % [where, i]] = true
	panels._stale = true


func _mark_on(target: Control) -> void:
	if _marked == target:
		return
	_unmark()
	if not is_instance_valid(_mark):
		_mark = Panel.new()
		_mark.mouse_filter = MOUSE_FILTER_IGNORE
		var frame := UiKit.box(Color(UiKit.GOLD, 0.22), UiKit.GOLD, 0)
		_mark.add_theme_stylebox_override("panel", frame)
	if _mark.get_parent() != null:
		_mark.get_parent().remove_child(_mark)
	target.add_child(_mark)
	_mark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_mark.visible = true
	_marked = target


func _unmark() -> void:
	_marked = null
	if is_instance_valid(_mark):
		_mark.visible = false


# The hotbar row

## The hotbar in a window: drag things onto it, between its places and back into the pack.
func hot_row(col: Control) -> void:
	var row := UiKit.row(col, 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in Hotbar.SIZE:
		var entry: String = Save.hotbar[i]
		var slot: PanelContainer = panels.hud.hot_slot(i, 54.0)
		var on := i == Save.hot
		slot.add_theme_stylebox_override("panel", UiKit.box(Color("2c4458") if on else Color("3b5566"), UiKit.GOLD if on else Color("1d3346"), 4))
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.set_meta("hot", i)
		slot.set_drag_forwarding(_lift_hot.bind(i, slot), _can_drop.bind("hot", i, slot), _drop.bind("hot", i))
		if entry:
			NameTip.give(panels, slot, Hotbar.title(entry))
		slot.mouse_entered.connect(func() -> void:
			panels._tell("%s. Drag it, or right click to put it away" % Hotbar.title(entry) if entry else "Drag something here to have it at hand"))
		slot.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and entry and (event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_LEFT and event.shift_pressed):
				panels._keep(i, ""))
		_pop_in(slot, "hot", i)
		row.add_child(slot)


## The line over the pack or the chest: what it is, how full, and a button that tidies it.
func caption(parent: Control, where: String) -> void:
	var row := UiKit.row(parent, 8)
	row.custom_minimum_size.y = 36
	var title := "Pack %d/%d" % [Save.slots_used(Save.pack), Save.slots()]
	if where == "chest":
		var holder := "Basket" if panels.kind == "basket" else "Inside"
		title = "%s %d/%d" % [holder, Save.slots_used(store_items()), store_room()]
	var l := UiKit.label(title, 24, UiKit.SEA.darkened(0.3), false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	if where == "pack" and not panels.world.base.chests_near(panels.world.me.global_position).is_empty():
		row.add_child(_small("Put away", 104, func() -> void:
			var why := panels.world.base.tidy.put_away()
			panels._try(why)
			if why.is_empty():
				panels._tell("Everything with a home is on its way there")
			panels._stale = true, "Sends all that has a home to the chests around. Not what's on your hotbar"))
	if where == "pack" or _arranges():
		var b := UiKit.button("Tidy", Color("8a6a5c"))
		b.custom_minimum_size = Vector2(76, 34)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 22)
		b.add_theme_stylebox_override("normal", UiKit.box(Color("8a6a5c"), UiKit.INK, 4))
		b.add_theme_stylebox_override("hover", UiKit.box(Color("a5806f"), UiKit.INK, 4))
		b.add_theme_stylebox_override("pressed", UiKit.box(Color("6e5348"), UiKit.INK, 4))
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("tidy", where)
		b.pressed.connect(tidy.bind(where))
		b.mouse_entered.connect(func() -> void: panels._tell("Sorts by kind: tools, bait, seeds, crops, food, materials, home, finds"))
		row.add_child(b)


func _small(text: String, wide: float, act: Callable, about: String) -> Button:
	var b := UiKit.button(text, Color("4d8f86"))
	b.custom_minimum_size = Vector2(wide, 34)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_stylebox_override("normal", UiKit.box(Color("4d8f86"), UiKit.INK, 4))
	b.add_theme_stylebox_override("hover", UiKit.box(Color("5fa69c"), UiKit.INK, 4))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color("3d746d"), UiKit.INK, 4))
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("small", text)
	b.pressed.connect(act)
	b.mouse_entered.connect(func() -> void: panels._tell(about))
	return b


## The picture that follows the cursor while something is dragged: it sways a little.
class Lifted extends Control:
	var _t := 0.0

	func _init(icons: Icons, item: String, n: int) -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		var pic := icons.rect(item, 52.0)
		pic.position = Vector2(-26, -30)
		add_child(pic)
		if n > 1:
			var l := UiKit.label(str(n), 18, UiKit.FOAM)
			l.position = Vector2(4, 2)
			l.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(l)

	func _process(delta: float) -> void:
		_t += delta
		rotation = sin(_t * 7.0) * 0.08
		scale = Vector2.ONE * (1.12 + 0.03 * sin(_t * 5.0))
		queue_redraw()

	func _draw() -> void:
		# A soft shadow on the paper below, as if it's held up.
		draw_set_transform(Vector2(0, 28), -rotation, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, 22.0, Color(UiKit.INK, 0.22))
