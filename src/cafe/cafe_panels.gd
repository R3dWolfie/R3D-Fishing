class_name CafePanels
## The two times you write something: the restaurant's name and what a dish is called here.

static func fill(panels: Panels) -> void:
	var cafe := panels.world.cafe
	if panels.kind == "cafe_name":
		var rec: Dictionary = cafe.places.get(panels.id, {})
		var col := panels._window("Name your restaurant")
		var write := func(words: String) -> void:
			cafe.ask(panels.id, "name", {"text": words})
			panels.close()
		panels._write_field(col, rec.get("name", ""), "The name on the sign", CafeData.NAME_MOST, "Paint it", write).grab_focus.call_deferred()
		return
	var rec: Dictionary = cafe.places.get(panels.id, {})
	var at := cafe.view.naming
	if rec.is_empty() or at < 0 or at >= rec.menu.size():
		panels.close()
		return
	var line: Dictionary = rec.menu[at]
	var col := panels._window("What is %s called here?" % CafeMenu.title(line.dish).to_lower())
	var write := func(words: String) -> void:
		cafe.ask(panels.id, "title", {"at": at, "text": words})
		panels.close()
	panels._write_field(col, line.name, CafeMenu.title(line.dish), CafeData.DISH_MOST, "Chalk it", write).grab_focus.call_deferred()
