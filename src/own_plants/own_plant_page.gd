class_name OwnPlantPage
## The plant book: a double page in the book behind Tab. On the left a picture of every plant
## people here grew themselves, on the right one of them with its name, what it does and what it
## fetches. The sign beside a new one opens it here, ready for its name.

const KIND := "own_plants"
const SIDE := 4
const DOWN := 4
const SLOT := 92.0

static var _leaf := 0                # how many pages of pictures back


static func all(world: World) -> Array:
	var out := OwnGarden.kinds()
	var page: String = world.base.own_plants.page
	if OwnPlants.is_own(page) and not out.has(page):
		out.push_front(page)            # the one by the sign, it has no name yet
	return out


## The ribbon in the book, once there is one.
static func ribbon(panels: Panels) -> Array:
	return [["Plants", Color("7f9a45"), KIND]] if not OwnPlants.known.is_empty() or panels.kind == KIND else []


static func fill(panels: Panels) -> void:
	var garden := panels.world.base.own_plants
	if not garden.changed.is_connected(panels._own_plants_changed):
		garden.changed.connect(panels._own_plants_changed)
	BookPage.fill(panels, KIND)


static func left(book: BookPage) -> void:
	var garden := book.world.base.own_plants
	var kinds := all(book.world)
	book._write("Plants of your own", Vector2(32, BookPage.TOP + 18), 34, BookPage.INK)
	if kinds.is_empty():
		book._write("Let two different crops ripen side by side and leave them, with loose, free earth beside them. In the morning something new stands there.", Vector2(32, BookPage.TOP + 90), 23, BookPage.SOFT, 370.0, 8)
		return
	if garden.page.is_empty() or not kinds.has(garden.page):
		garden.page = kinds[0]
	var pages := ceili(kinds.size() / float(SIDE * DOWN))
	_leaf = clampi(_leaf, 0, pages - 1)
	for i in SIDE * DOWN:
		var at := _leaf * SIDE * DOWN + i
		if at >= kinds.size():
			break
		var id: String = kinds[at]
		var slot := UiKit.button("")
		slot.focus_mode = Control.FOCUS_NONE
		slot.position = Vector2(28 + (i % SIDE) * (SLOT + 4.0), BookPage.TOP + 74 + (i / SIDE) * (SLOT + 6.0))
		slot.custom_minimum_size = Vector2.ONE * SLOT
		slot.size = slot.custom_minimum_size
		for state: String in ["normal", "hover", "pressed"]:
			slot.add_theme_stylebox_override(state, UiKit.box(Color("fff6dc") if id == garden.page or state != "normal" else Color("f1e4c6"), UiKit.GOLD if id == garden.page else Color("d8cdb4"), 8))
		var pic := book.panels.icons.rect(id, int(SLOT) - 12)
		pic.position = Vector2(6, 6)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(pic)
		slot.pressed.connect(func() -> void:
			garden.page = id
			book.panels._show())
		NameTip.give(book.panels, slot, OwnPlants.title(id))
		book.add_child(slot)
	var many := OwnPlants.known.size()
	book._write("%d of %d kinds" % [many, OwnGarden.MOST] if many > 0 else "Your first one", Vector2(66 if _leaf > 0 else 32, BookPage.SIZE.y - 40), 20, BookPage.SOFT)
	if _leaf < pages - 1:
		_corner(book, true)
	if _leaf > 0:
		_corner(book, false)


static func _corner(book: BookPage, older: bool) -> void:
	var b := BookPage.Corner.new()
	b.older = older
	b.size = Vector2(42, 42)
	b.position = Vector2(BookPage.SIZE.x * 0.5 - 45, BookPage.SIZE.y - 42) if older else Vector2(3, BookPage.SIZE.y - 42)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_leaf += 1 if older else -1
			Sfx.play("brush", -10.0, 1.4)
			book.panels._show())
	NameTip.give(book.panels, b, "Older ones" if older else "Newer ones")
	book.add_child(b)


static func right(book: BookPage) -> void:
	var garden := book.world.base.own_plants
	var id := garden.page
	if not OwnPlants.is_own(id):
		return
	var x := BookPage.SIZE.x * 0.5 + 32.0
	var wide := 372.0
	var row: Dictionary = OwnPlants.known.get(id, {})
	var fresh := row.is_empty()
	var pic := Turning.new()
	pic.id = id
	pic.position = Vector2(x + (wide - 190.0) * 0.5, BookPage.TOP + 4)
	pic.size = Vector2(190, 180)
	book.add_child(pic)
	var y := BookPage.TOP + 184.0
	var lines: Array = [[OwnPlants.title(id) if not fresh else "What will you call it?", 30, BookPage.INK, 1],
		["%s grew the first one" % row.by if not fresh else "Nobody has seen one before", 20, BookPage.TEAL, 1],
		[OwnPlants.looks_words(id), 21, BookPage.INK, 2]]
	var quirk := OwnPlants.quirk(id)
	if quirk > 0:
		lines.append([String(OwnPlants.DOES[quirk][1]), 21, BookPage.INK, 2])
	lines.append([_worth(id), 20, BookPage.SOFT, 2])
	for line: Array in lines:
		var l := book._write(line[0], Vector2(x, y), line[1], line[2], wide, line[3])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		y += minf(l.size.y, l.get_line_height() * line[3]) + 5.0
	if garden.may(Net.my_id(), id):
		var foot := VBoxContainer.new()
		foot.position = Vector2(x, BookPage.SIZE.y - 104 if not fresh else BookPage.SIZE.y - 92)
		foot.custom_minimum_size.x = wide
		foot.add_theme_constant_override("separation", 6)
		book.add_child(foot)
		var write := func(words: String) -> void:
			garden.ask("name", id, words)
			Sfx.play("brush", -8.0, 1.5)
			book.panels.close()
		var field := book.panels._write_field(foot, row.get("name", "") if not fresh else Save.plant_names.get(id, ""), OwnPlants.auto_name(id), OwnPlants.NAME_MOST, "Name it", write)
		if fresh:
			field.grab_focus.call_deferred()
		if not fresh and OwnPlants.known.size() >= OwnGarden.MOST:
			foot.add_child(DrawingPage.throw_away(func() -> void:
				garden.ask("let_go", id)
				garden.page = ""))


## What a stall gets for it, and whether that will go up again.
static func _worth(id: String) -> String:
	var line := "The farm stand gets $%d for one" % OwnPlants.price(id)
	return line + ". Everybody has some just now" if OwnPlants.tired(id) >= 12.0 else line


## The plant itself, slowly turning. It hops, hums and purrs here too.
class Turning extends SubViewportContainer:
	var id := ""
	var _node := MeshInstance3D.new()

	func _ready() -> void:
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		add_child(vp)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0, 0, 0, 0)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color.WHITE
		env.environment.ambient_light_energy = 0.62
		vp.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-0.8, 0.55, 0)
		sun.light_energy = 0.75
		vp.add_child(sun)
		_node.mesh = Items.mesh_of(id)
		_node.material_override = OwnPlantLooks.material()
		_node.set_instance_shader_parameter("wind_shelter", true)
		_node.set_instance_shader_parameter("watered", Clock.now)
		vp.add_child(_node)
		var box := _node.mesh.get_aabb()
		var middle := box.get_center()
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = maxf(box.size.y * 1.12 + 0.10, Vector2(box.size.x, box.size.z).length() * 1.02)
		vp.add_child(cam)
		cam.look_at_from_position(middle + Vector3(0, 1.6, 4.0), middle)

	func _process(_delta: float) -> void:
		# To and fro, so its face is never away for long.
		_node.rotation.y = 0.75 * sin(Time.get_ticks_msec() * 0.0009)
