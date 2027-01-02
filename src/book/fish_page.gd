class_name FishPage
## The fish log, a page of the book: on the left every kind there is and how deep it lives, on the
## right the one you clicked, with all there is to say about it.

const ACROSS := 5
const DOWN := 6
const CELL := Vector2(75, 72)
const UNKNOWN := Color("28303f")

static var one := -1                 # the kind on the right
static var _leaf := 0                # pages on, when mods bring more kinds than fit


static func fill(book: BookPage) -> void:
	var world := book.world
	var wanted := ShopDay.wanted(world)
	if one < 0 or one >= FishDB.LIST.size():
		one = wanted if Save.log_book.has(str(wanted)) else maxi(0, int(Save.log_book.keys()[0]) if not Save.log_book.is_empty() else 0)
	_left(book, wanted)
	_right(book, wanted)


static func _left(book: BookPage, wanted: int) -> void:
	book._write("Fish", Vector2(32, BookPage.TOP + 20), 40, BookPage.INK)
	var count := book._write(FishNotes.kinds_text(), Vector2(200, BookPage.TOP + 32), 23, BookPage.TEAL)
	count.custom_minimum_size.x = 206
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var each := ACROSS * DOWN
	var pages := ceili(FishDB.LIST.size() / float(each))
	_leaf = clampi(_leaf, 0, pages - 1)
	for n in mini(each, FishDB.LIST.size() - _leaf * each):
		var i := _leaf * each + n
		var seen := Save.log_book.has(str(i))
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(23 + (n % ACROSS) * (CELL.x + 3.0), BookPage.TOP + 80 + (n / ACROSS) * (CELL.y + 3.0))
		b.size = CELL
		b.set_meta("fish", i)
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, UiKit.box(Color("fff6dc") if i == one or state != "normal" else Color("f1e4c6"), UiKit.GOLD if i == one else Color("e0d3b4"), 0))
		var pic := book.panels.icons.rect("fish:%d" % i, 50)
		pic.position = Vector2((CELL.x - 50) * 0.5, 1)
		pic.modulate = Color.WHITE if seen else UNKNOWN
		b.add_child(pic)
		var deep := UiKit.label(FishNotes.depth(i), 14, BookPage.INK if seen else BookPage.SOFT, false)
		deep.position = Vector2(0, CELL.y - 24)
		deep.size = Vector2(CELL.x, 18)
		deep.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		deep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(deep)
		if i == wanted:
			var today := Panel.new()
			var dot := UiKit.box(UiKit.CORAL, UiKit.INK, 0)
			dot.set_border_width_all(2)
			dot.set_corner_radius_all(7)
			dot.anti_aliasing = true
			today.add_theme_stylebox_override("panel", dot)
			today.position = Vector2(CELL.x - 19, 6)
			today.size = Vector2(13, 13)
			today.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(today)
		NameTip.give(book.panels, b, ("%s" % FishDB.get_species(i).name if seen else "Not caught yet") + (", today's fish" if i == wanted else ""))
		b.pressed.connect(func() -> void:
			one = i
			Sfx.play("click", -10.0)
			book.panels._show())
		book.add_child(b)
	for on: bool in [true, false]:
		if on and _leaf < pages - 1 or not on and _leaf > 0:
			var turn := UiKit.button("More" if on else "Back", Color("a08a78"))
			turn.add_theme_font_size_override("font_size", 18)
			turn.position = Vector2(340 if on else 28, BookPage.SIZE.y - 40)
			turn.pressed.connect(func() -> void:
				_leaf += 1 if on else -1
				book.panels._show())
			book.add_child(turn)


static func _right(book: BookPage, wanted: int) -> void:
	var x := BookPage.SIZE.x * 0.5 + 32.0
	var wide := 372.0
	var seen: Dictionary = Save.log_book.get(str(one), {})
	var frame := Vector2(320, 170)
	var pic := Hud.portrait(one, frame, false, not seen.is_empty())
	pic.position = Vector2(x + (wide - frame.x) * 0.5, BookPage.TOP + 20)
	pic.size = frame
	# As large as there's room for, whatever its shape.
	var box := FishMesh.get_mesh(one).get_aabb().size
	for cam: Camera3D in pic.find_children("*", "Camera3D", true, false):
		cam.size = maxf(maxf(box.y, box.x * 0.9) * 1.25, maxf(box.x, box.z) * 1.12 * frame.y / frame.x)
	book.add_child(pic)
	var y := BookPage.TOP + 200.0
	for line: Array in [[FishDB.get_species(one).name if not seen.is_empty() else "Not caught yet", BookPage.INK, 32]] + FishNotes.log_words(book.world, one, seen, one == wanted):
		var l := book._write(line[0], Vector2(x, y), line[2] if line.size() > 2 else 21, line[1], wide, 3)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		y += l.size.y + 5.0
		var under := ColorRect.new()                 # a thin line between one thing and the next
		under.color = Color(BookPage.INK, 0.13)
		under.position = Vector2(x + 40.0, y)
		under.size = Vector2(wide - 80.0, 2.0)
		under.mouse_filter = Control.MOUSE_FILTER_IGNORE
		book.add_child(under)
		y += 6.0
	if Save.count("fish:%d" % one) > 0:
		var hold := UiKit.button("Hold one")
		hold.custom_minimum_size.x = 170
		hold.position = Vector2(x + (wide - 170.0) * 0.5, BookPage.SIZE.y - 66)
		hold.pressed.connect(func() -> void:
			if book.world.me.hold_item("catch:" + str(FishDB.get_species(one).id)):
				book.panels.close())
		book.add_child(hold)
