class_name IsleLetters

const TITLES := ["A small parcel", "A building plan", "Something to wear", "A place to fish", "A visit"]


static func fill(col: VBoxContainer, isles: Isles, mailbox: int) -> void:
	var q := isles.quests
	var book := q.local_book()
	var objectives := q.objectives(book)
	if not objectives.is_empty():
		col.add_child(UiKit.label("Open quests", 27, UiKit.INK, false))
	for ob: Dictionary in objectives:
		var row := UiKit.row(col, 12)
		var l := UiKit.label("%s\n%s" % [ob.name, ob.label], 20, UiKit.INK, false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := UiKit.button("Following" if q.focus == ob.id else "Follow")
		b.toggle_mode = true
		b.set_pressed_no_signal(q.focus == ob.id)
		b.custom_minimum_size.x = 128
		b.pressed.connect(func() -> void:
			q.track(ob.id)
			isles.changed.emit())
		row.add_child(b)
	var any := false
	for i in IsleStories.PEOPLE.size():
		var person: Dictionary = IsleStories.PEOPLE[i]
		if not book.hearts.has(person.id):
			continue
		any = true
		var row: BoxContainer = UiKit.row(col, 12)
		row.add_child(BookPage.Face.of(i))
		row = _names(row)
		row.add_child(UiKit.label("%s, %s" % [person.name, person.isle], 25, UiKit.INK, false))
		row.add_child(UiKit.label("%d / 10 hearts" % int(book.hearts[person.id]), 20, Color("8f5063"), false))
		for j in TITLES.size():
			if not IsleBook.has_hearts(book, i, (j + 1) * 2):
				continue
			var seen := IsleBook.has_letter(book, i, j)
			var paper := PanelContainer.new()
			var style := UiKit.box(Color("ecdfbc"), Color("ceb991"), 10)
			style.set_corner_radius_all(8)
			paper.add_theme_stylebox_override("panel", style)
			col.add_child(paper)
			var letter := UiKit.row(paper, 13)
			var words: String = "%s\n%s" % [TITLES[j], IsleStories.LETTERS[i][j]] if seen else TITLES[j]
			var info := UiKit.label(words, 20, UiKit.INK, false)
			info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			letter.add_child(info)
			if not seen or (j == 0 and not Save.islander_parcels.has(person.id)):
				var read := UiKit.button("Collect parcel" if seen else ("Open" if mailbox > 0 else "Send for it"))
				read.custom_minimum_size.x = 143
				read.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				read.pressed.connect(q.claim.bind(i, j, mailbox))
				letter.add_child(read)
	if not any:
		col.add_child(UiKit.label("Letters from people you meet at sea will be here.", 25, UiKit.INK, false))
	elif mailbox == 0:
		col.add_child(UiKit.label("The post gull can bring letters while you're above water.", 19, UiKit.INK, false))


## The name over the hearts, so both fit on half a page.
static func _names(row: BoxContainer) -> VBoxContainer:
	var out := VBoxContainer.new()
	out.alignment = BoxContainer.ALIGNMENT_CENTER
	out.add_theme_constant_override("separation", 0)
	row.add_child(out)
	return out


static func chart(isles: Isles, chart_node: TextureRect) -> void:
	var book := isles.quests.local_book()
	for site: IsleSite in isles.sites.values():
		var person: Dictionary = IsleStories.PEOPLE[site.index]
		if not book.seen.has(person.id):
			continue
		var at := (site.center + Vector2.ONE * 500.0) / 1000.0 * chart_node.size
		chart_node.draw_circle(at, 6.0, UiKit.INK)
		chart_node.draw_circle(at, 4.0, person.color)
		var width := UiKit.FONT.get_string_size(person.isle, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var end := at + Vector2(9 if at.x + width + 12.0 < chart_node.size.x else -width - 9.0, 5)
		chart_node.draw_string_outline(UiKit.FONT, end, person.isle, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, UiKit.INK)
		chart_node.draw_string(UiKit.FONT, end, person.isle, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("ffe9b0"))
		if IsleBook.has_letter(book, site.index, 3):
			var secret := (Vector2(site.secret.x, site.secret.z) + Vector2.ONE * 500.0) / 1000.0 * chart_node.size
			chart_node.draw_circle(secret, 4.4, UiKit.INK)
			chart_node.draw_circle(secret, 2.8, Color("9ce9da"))
	var target := isles.quests.tracked_at
	if target.is_finite():
		var mark := (Vector2(target.x, target.z) + Vector2.ONE * 500.0) / 1000.0 * chart_node.size
		chart_node.draw_arc(mark, 9.0, 0.0, TAU, 20, Color("fff0bb"), 2.0)
