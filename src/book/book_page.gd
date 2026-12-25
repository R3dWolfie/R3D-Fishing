class_name BookPage
extends Control
## The little book: what's next, the map, the fish, the letters and your own plants, a double page each,
## and a ribbon for each at the top. On the first page three things to try and how far the lighthouse
## is, and beside them drawings of what you and your friends did, taped in.

const SIZE := Vector2(872, 572)
const TOP := 30.0                # above the pages, where the ribbons come out
const COVER := Color("785840")
const SHEET := Color("f8efdc")
const INK := Color("2c3448")
const SOFT := Color("686c78")
const TEAL := Color("2f8a88")
const RED := Color("df7a63")
const TAPE := Color(0.957, 0.839, 0.510, 0.74)
const SHOWN := 4
const BOOK := ["tree", "map", "log", "letters", OwnPlantPage.KIND]       # what one can turn to with a ribbon
const PAGES := BOOK + ["drawing", "read_letter", "write_letter"]
const SPOTS := [[Vector2(548, 142), 186.0, -4.0], [Vector2(751, 196), 176.0, 6.0], [Vector2(552, 342), 186.0, 4.0], [Vector2(748, 406), 182.0, -5.0]]
const TRUNK := ["fish", "sell", "idea", "tank", "lens", "lens2", "walnut", "lens4", "lamp"]
## What kind of thing each one is, so that three of a kind never stand beside each other. A kind
## with a small number comes earlier, and later the more of it is done.
const KINDS := {
	"home": [-2.0, ["wood", "tool", "bench", "roof", "bed", "neighbour", "ten_days"]],
	"fishing": [2.0, ["ten", "line", "kinds", "ribbon", "hundred", "big_one", "echo", "all_kinds", "twains", "grumpy", "gobs", "nightblooms", "seller", "rich"]],
	"old ones": [4.2, ["old_mayor", "old_mother", "old_thief", "old_sunday", "old_kettle", "old_nobody"]],
	"growing": [3.0, ["farm", "harvest", "own_plant", "cans", "gardener", "flower_cross", "giant"]],
	"cooking": [3.2, ["cook", "cafe", "shells"]],
	"boats": [4.0, ["boat", "islander", "crumpet", "balloon", "hazelnut", "deep", "coconut"]],
	"water": [5.0, ["reef", "night", "friend", "treasure", "tide_cap"]],
	"work": [4.6, ["helper", "lines", "snail", "mole", "sparks"]],
	"company": [6.0, ["animal", "bees", "present", "odd_day", "music"]],
	"trade": [4.4, ["company", "crate", "gate"]],
	"sand": [12.0, ["castles"]],
}

static var page := 0             # how many pages back in the drawings

var what := "tree"               # one of BOOK: the same book, opened at another page
var panels: Panels
var world: World


static func fill(p: Panels, what := "tree") -> void:
	var col := UiKit.card(p, 900)
	col.custom_minimum_size = SIZE
	var cover := UiKit.box(COVER, UiKit.INK, 14)
	(col.get_parent() as PanelContainer).add_theme_stylebox_override("panel", cover)
	p.world.deeds.look()
	var book := BookPage.new()
	book.panels = p
	book.what = what
	book.world = p.world
	book.custom_minimum_size = SIZE
	col.add_child(book)


# ------------------------------------------------------------------ three things to try

static func kind_of(id: String) -> String:
	for kind: String in KINDS:
		if id in KINDS[kind][1]:
			return kind
	return ""


## The next step to the lighthouse, and two more of different kinds.
static func three(world: World) -> Array:
	var out: Array = []
	for id: String in TRUNK:
		if not world.deeds.is_done(id):
			out.append(DeedList.row(id))
			break
	var ways: Array = []
	for kind: String in KINDS:
		var done: int = KINDS[kind][1].filter(func(id: String) -> bool: return world.deeds.is_done(id)).size()
		var open: Array = KINDS[kind][1].filter(func(id: String) -> bool: return not world.deeds.is_done(id))
		var now: Array = open.filter(func(id: String) -> bool: return world.deeds.in_sight(id))
		if not now.is_empty():
			ways.append([float(KINDS[kind][0]) + 1.6 * done, DeedList.row(now[0])])
		elif not open.is_empty() and kind != "fishing":
			# On the first morning not much is in sight yet. What comes a little later will do, only not more fish.
			ways.append([float(KINDS[kind][0]) + 1.6 * done + 4.0, DeedList.row(open[0])])
	ways.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for way: Array in ways:
		if out.size() < 3:
			out.append(way[1])
	return out


static func trunk_done(world: World) -> int:
	return TRUNK.filter(func(id: String) -> bool: return world.deeds.is_done(id)).size()


# ------------------------------------------------------------------ laying it out

func _ready() -> void:
	if what == "letters":
		LetterPage.envelopes(self)
		LetterPage.islands(self)
	elif what == "map":
		MapPage.fill(self)
	elif what == "log":
		FishPage.fill(self)
	elif what == OwnPlantPage.KIND:
		OwnPlantPage.left(self)
		OwnPlantPage.right(self)
	else:
		_left()
		_right()
	_ribbons()


func _write(text: String, at: Vector2, size_px: int, color: Color, wide := 0.0, most := 1) -> Label:
	var l := UiKit.label(text, size_px, color, false)
	l.position = at
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wide > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wide
		l.max_lines_visible = most
		l.add_theme_constant_override("line_spacing", -3)
	add_child(l)
	if wide > 0.0:
		l.size = Vector2(wide, 0)                 # twice: the first time it learns how many lines that makes
		l.size = Vector2(wide, l.get_combined_minimum_size().y)
	return l


func _left() -> void:
	_write("What's next", Vector2(32, TOP + 20), 40, INK)
	var list := three(world)
	for i in list.size():
		var one: Dictionary = list[i]
		var y := TOP + 92.0 + i * 98.0
		var pic := Doodle.new()
		pic.page = self
		pic.one = one
		pic.position = Vector2(26, y - 6.0)
		pic.size = Vector2(92, 86)
		add_child(pic)
		_write(DeedList.title(one), Vector2(128, y), 27, TEAL if one.id in TRUNK else INK)          # the one that paints a stripe
		_write(DeedList.words(one), Vector2(128, y + 32.0), 20, SOFT, 284.0, 2)
	if list.is_empty():
		_write("Everything on the list is done", Vector2(32, TOP + 96), 25, INK, 370.0, 2)
	var done := trunk_done(world)
	_write("Way to the lighthouse", Vector2(32, TOP + 402), 25, TEAL)
	var count := _write("%d of %d" % [done, TRUNK.size()], Vector2(280, TOP + 402), 25, TEAL)
	count.custom_minimum_size.x = 130
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _right() -> void:
	var all := Album.rows()
	var pages := maxi(1, ceili(all.size() / float(SHOWN)))
	page = clampi(page, 0, pages - 1)
	if all.is_empty():
		var l := _write("What happens to you for the first time gets drawn here, all by itself.\n\nSo do the pictures you take with %s." % Controls.key("photo"), Vector2(488, TOP + 196), 23, SOFT, 330.0, 8)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	for i in SHOWN:
		var at := all.size() - 1 - page * SHOWN - i
		if at >= 0:
			var spot: Array = SPOTS[i]
			var one := Taped.new()
			one.row = all[at]
			one.wide = spot[1]
			one.rotation_degrees = spot[2]
			one.position = Vector2(spot[0].x, spot[0].y + TOP * 0.6)
			if all[at].deed == MovingDrawing.DEED and MovingDrawing.there():
				one.clicked.connect(func() -> void: MovingDrawing.play(panels))
			else:
				one.clicked.connect(func() -> void: panels.open("drawing", int(all[at].id)))
			add_child(one)
	var words := "1 picture so far" if all.size() == 1 else "%d pictures so far" % all.size()
	_write(words, Vector2(470, SIZE.y - 40), 20, SOFT)
	if page < pages - 1:
		_corner(true)
	if page > 0:
		_corner(false)


## A folded corner turns the page: at the far edge to older ones, at the inner edge back again.
func _corner(older: bool) -> void:
	var b := Corner.new()
	b.older = older
	b.size = Vector2(46, 46)
	b.position = Vector2(SIZE.x - 46, SIZE.y - 46) if older else Vector2(SIZE.x * 0.5 + 3, SIZE.y - 46)
	b.tooltip_text = ""
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			page += 1 if older else -1
			Sfx.play("brush", -10.0, 1.4)
			panels._show())
	NameTip.give(panels, b, "Older ones" if older else "Newer ones")
	add_child(b)


# ------------------------------------------------------------------ the ribbons

## The same ones in the same places on every page, whichever key the book was opened with.
func _ribbons() -> void:
	var x := 28.0
	var rows: Array = [["What's next", Color("b98a4a"), "tree"], ["Map", Color("5a9f6e"), "map"], ["Fish", Color("4a8fb0"), "log"], [_letters_word(), Color("cf6f5a"), "letters"]] + OwnPlantPage.ribbon(panels)
	for row: Array in rows:
		x += _ribbon(row[0], x, row[1], panels.open.bind(row[2]), row[2] == what) + 6.0
	if what == "tree":
		_company(x + 14.0)
	var close := UiKit.button("X", Color("8a6a5c"))
	close.custom_minimum_size = Vector2(38, 30)
	close.add_theme_font_size_override("font_size", 22)
	for state: String in ["normal", "hover", "pressed"]:
		close.add_theme_stylebox_override(state, UiKit.box(Color("8a6a5c") if state == "normal" else Color("a5806f"), UiKit.INK, 1))
	close.position = Vector2(SIZE.x - 38, -6)
	close.pressed.connect(panels.close)
	add_child(close)


## What can be done from here with friends and whoever comes when you call: on the first page only.
func _company(from: float) -> void:
	var rows: Array = []
	var me := world.me
	var calls := TabPage.who_comes(world)
	if calls:
		rows.append(["Call %s" % calls, func() -> void:
			panels.close()
			me.call_all()])
	if world.players.size() > 1:
		rows.append(["Wave", func() -> void:
			panels.close()
			world.together.gestures.ask(Gestures.WAVE)])
		if Net.rule("voice") == true and Settings.now.voice_mode > 0:
			var on: bool = Settings.now.voice_mode == 2
			rows.append(["Mic: %s" % ("on" if on else "with %s" % Controls.key("voice")), func() -> void:
				Settings.put("voice_mode", 1 if on else 2)
				panels._stale = true])
	var wide := func() -> float: return rows.reduce(func(sum: float, row: Array) -> float: return sum + UiKit.FONT.get_string_size(row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 26.0, 0.0)
	var room := SIZE.x - 50.0 - from
	if calls and wide.call() > room:
		rows[0][0] = "Call"                      # a ship can have a very long name
	var x: float = SIZE.x - 50.0 - wide.call()
	for row: Array in rows:
		var b := UiKit.button(row[0], Color("5f4633"))
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 20)
		for state: String in ["normal", "hover", "pressed"]:
			var box := UiKit.box(Color("5f4633") if state == "normal" else Color("8a6a5c"), Color.TRANSPARENT, 0)
			box.set_corner_radius_all(8)
			box.content_margin_left = 9
			box.content_margin_right = 9
			b.add_theme_stylebox_override(state, box)
		b.custom_minimum_size.y = 24
		b.position = Vector2(x, 0)
		b.pressed.connect(row[1])
		add_child(b)
		x += b.get_combined_minimum_size().x + 8.0


func _letters_word() -> String:
	var new_ones := Post.unread()
	return "Letters, %d new" % new_ones if new_ones > 0 else "Letters"


## A coloured one leads to its page. The one of this page is made of the page's own paper.
func _ribbon(text: String, x: float, color: Color, act: Callable, here := false) -> float:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 23)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, INK if here else UiKit.FOAM)
	for state: String in ["normal", "hover", "pressed"]:
		var box := UiKit.box(SHEET if here else (color if state == "normal" else color.lightened(0.15)), UiKit.INK, 0)
		box.set_border_width_all(3)
		box.border_width_bottom = 0
		box.corner_radius_top_left = 9
		box.corner_radius_top_right = 9
		box.content_margin_left = 13
		box.content_margin_right = 13
		box.content_margin_top = 1
		box.content_margin_bottom = 4
		box.anti_aliasing = true
		b.add_theme_stylebox_override(state, box)
	b.position = Vector2(x, 0)
	b.size.y = TOP + 3.0
	if here:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.set_meta("here", true)
	else:
		b.pressed.connect(act)
	add_child(b)
	move_child(b, 0)
	b.show_behind_parent = not here          # the page's own has no line under it
	b.reset_size()
	b.size.y = TOP + 3.0
	return b.get_combined_minimum_size().x


# ------------------------------------------------------------------ paper and ink

func _draw() -> void:
	var half := SIZE.x * 0.5
	for side: int in 2:
		var sheet := UiKit.box(SHEET if side == 0 else SHEET.lerp(Color.WHITE, 0.15))
		sheet.set_corner_radius_all(10)
		sheet.anti_aliasing = true
		draw_style_box(sheet, Rect2(side * (half + 1.0), TOP, half - 1.0, SIZE.y - TOP))
	for i in 18:
		var dark := Color(0.32, 0.24, 0.13, 0.17 * pow(1.0 - i / 18.0, 1.6))
		for s: float in [-1.0, 1.0]:
			draw_line(Vector2(half + s * i, TOP + 5.0), Vector2(half + s * i, SIZE.y - 5.0), dark, 1.0)
	if what == "tree":
		_bar(Vector2(36, SIZE.y - 46.0))


## The lighthouse lying on its side: as many stripes painted as there are steps done.
func _bar(at: Vector2) -> void:
	var done := trunk_done(world)
	var step := 38.6
	var tall := 46.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var shake := func() -> float: return rng.randf_range(-0.8, 0.8)
	for i in TRUNK.size():
		var a := at + Vector2(i * step, 0)
		var on := i < done
		var color := (RED if i % 2 == 0 else Color("fffaf0")) if on else Color("ebe0c6")
		draw_colored_polygon(PackedVector2Array([a, a + Vector2(step, 0), a + Vector2(step, -tall), a + Vector2(0, -tall)]), color)
	for i in TRUNK.size() + 1:
		var a := at + Vector2(i * step, 0)
		var edge := i == 0 or i <= done
		draw_line(a + Vector2(shake.call(), 1), a + Vector2(shake.call(), -tall - 1), INK if edge else Color("aaa69c"), 2.6 if edge else 1.8, true)
	for y: float in [0.0, -tall]:
		var line := PackedVector2Array()
		for i in TRUNK.size() + 1:
			line.append(at + Vector2(i * step, y + shake.call()))
		draw_polyline(line, INK, 2.8, true)
	var tip := at + Vector2(TRUNK.size() * step, 0)
	var lamp := PackedVector2Array([tip + Vector2(0, 9), tip + Vector2(20, -8), tip + Vector2(28, -tall * 0.5), tip + Vector2(20, -tall + 8), tip + Vector2(0, -tall - 9)])
	draw_colored_polygon(lamp, Color("ffd977") if done >= TRUNK.size() else Color("efdfae"))
	lamp.append(lamp[0])
	draw_polyline(lamp, INK, 2.8, true)


## One drawing on its card, with a strip of tape. Placed by its middle.
class Taped extends Control:
	signal clicked
	var row := {}
	var wide := 180.0
	var texture: Texture2D
	var tape := true
	var words := true
	var _over := false

	func _ready() -> void:
		texture = Album.texture(int(row.get("id", 0))) if texture == null else texture
		var card := Vector2(wide + 12.0, wide * 2.0 / 3.0 + (32.0 if words else 12.0))
		size = card
		pivot_offset = card * 0.5
		position -= card * 0.5
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void: _hover(true))
		mouse_exited.connect(func() -> void: _hover(false))

	func _hover(on: bool) -> void:
		_over = on
		scale = Vector2.ONE * (1.04 if on else 1.0)
		z_index = 2 if on else 0

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			clicked.emit()

	func _draw() -> void:
		for i in 6:
			var soft := StyleBoxFlat.new()
			soft.bg_color = Color(0.24, 0.16, 0.09, 0.055)
			soft.set_corner_radius_all(6)
			draw_style_box(soft, Rect2(Vector2(3, 5), size).grow(6.0 - i * 2.0))
		draw_rect(Rect2(Vector2.ZERO, size), Color("faf4e6"))
		draw_rect(Rect2(Vector2.ZERO, size), Color("d8cdb4"), false, 1.0)
		var place := Rect2(6, 6, wide, wide * 2.0 / 3.0)
		if texture != null:
			draw_texture_rect(texture, place, false)
		if words:
			var text := String(row.get("words", ""))
			var px := 20
			while px > 13 and UiKit.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
				px -= 1
			draw_string(UiKit.FONT, Vector2(6, size.y - 8.0), text, HORIZONTAL_ALIGNMENT_CENTER, wide, px, BookPage.INK)
		if tape:
			draw_set_transform(Vector2(size.x * 0.5, 0), 0.06 * (1.0 if int(row.get("id", 0)) % 2 == 0 else -1.0))
			draw_rect(Rect2(-33, -10, 66, 20), BookPage.TAPE)
			draw_set_transform(Vector2.ZERO)


class Corner extends Control:
	var older := true

	func _draw() -> void:
		var w := size.x
		var fold := PackedVector2Array([Vector2(3, w - 1), Vector2(w - 1, 3), Vector2(8, 8)]) if older else PackedVector2Array([Vector2(w - 3, w - 1), Vector2(1, 3), Vector2(w - 8, 8)])
		var under := PackedVector2Array([Vector2(-1, w + 1), Vector2(w + 1, -1), Vector2(w + 1, w + 1)]) if older else PackedVector2Array([Vector2(w + 1, w + 1), Vector2(-1, -1), Vector2(-1, w + 1)])
		draw_colored_polygon(under, BookPage.COVER)
		draw_colored_polygon(fold, Color("e6d8b8"))
		fold.append(fold[0])
		draw_polyline(fold, Color(BookPage.INK, 0.45), 1.5, true)


## The little drawn picture of something to try.
class Doodle extends Control:
	var page: BookPage
	var one := {}
	static var _done := {}

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _done.has(one.id):
			return
		var moments: Moments = page.panels.hud.moments
		var drawn: Texture2D = await moments.doodle(one)
		if drawn != null:
			_done[one.id] = drawn
		if is_inside_tree():
			queue_redraw()

	func _draw() -> void:
		if _done.has(one.id):
			var t: Texture2D = _done[one.id]
			var side := minf(size.x, size.y)
			draw_texture_rect(t, Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side)), false)
		else:
			var pic := one.pic as String
			if pic.begins_with("@"):
				pic = "fish:%d" % maxi(0, FishDB.ids().find(pic.trim_prefix("@")))
			if pic != "$":
				draw_texture_rect(page.panels.icons.texture(pic), Rect2((size - Vector2(64, 64)) * 0.5, Vector2(64, 64)), false)


## Who wrote it, drawn small, beside an islander's letters.
class Face extends Control:
	var index := 0
	static var _done := {}

	static func of(i: int) -> Face:
		var f := Face.new()
		f.index = i
		f.custom_minimum_size = Vector2(84, 78)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.visible = DisplayServer.get_name() != "headless"
		return f

	func _ready() -> void:
		if not _done.has(index) and visible:
			var moments := get_tree().get_first_node_in_group("moments") as Moments
			if moments == null:
				return
			var drawn: Texture2D = await moments.face(index)
			if drawn != null:
				_done[index] = drawn
			if is_inside_tree():
				queue_redraw()

	func _draw() -> void:
		if not _done.has(index):
			return
		draw_set_transform(Vector2(42, 40), -0.05 if index % 2 == 0 else 0.05)
		draw_rect(Rect2(-32, -32, 68, 70), Color(0.24, 0.16, 0.09, 0.14))
		draw_rect(Rect2(-35, -35, 70, 70), Color("faf4e6"))
		draw_texture_rect(_done[index], Rect2(-32, -32, 64, 64), false)
		draw_rect(Rect2(-14, -41, 28, 11), BookPage.TAPE)
		draw_set_transform(Vector2.ZERO)
