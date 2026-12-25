class_name WaterHands
## Fill, empty and tend water pieces without opening a panel.

static func on_piece(h: Hands, p: Base.Piece, use: bool) -> bool:
	var player := h.player
	var works := player.world.base.water
	var holding := player.held == "can"
	var owns := holding or not Save.tool_for("can").is_empty()
	var click := holding and Controls.tapped("reel")
	var salty := player.can_water > 0 and player.can_salt
	var fresh := Waterworks.fills(p)
	var label: String = Pieces.LIST[p.kind].name
	var d := p.data
	var about := "%s, %d/%d fresh" % [label, fresh, Waterworks.CAPACITY[p.kind]]
	var care := ""
	var material := {}
	var note := ""
	match p.kind:
		"sun_still", "kettle_still":
			about += ", %d/%d salt water" % [ceili(d.get("brine", 0.0)), Waterworks.BRINE]
			if d.get("salt", 0) > 0:
				care = "salt"
				note = "E  Take sea salt"
			elif p.kind == "kettle_still":
				if d.get("wood", 0) < Waterworks.WOOD:
					care = "fuel"
					material = {"wood": 1}
					note = "Add wood" if Save.count("wood") > 0 else "Needs wood for the fire"
				else:
					note = "Wood box full"
			elif d.get("working", false):
				note = "Making water in the sun"
			elif d.get("catching", false):
				note = "Catching rain"
			elif not player.world.weather.exposed(p.pos + Vector3.UP * 0.68):
				note = "Needs open sky"
			elif Clock.sun() <= 0.0:
				note = "Waiting for the sun"
		"water_filter":
			var left := ceili(d.get("media", 0.0) / Waterworks.CARTRIDGE * 100.0)
			if left == 0:
				care = "refill"
				material = Waterworks.REFILL
				note = "Add sand, charcoal and fibre"
			else:
				note = "%d%% filling left" % left
				if not d.get("working", false) and fresh < Waterworks.CAPACITY[p.kind]:
					note += ", needs sparks"
	if not note.is_empty() and care.is_empty():
		about += ", " + note.to_lower()                   # nothing to do about it here
		note = ""
	h.prompt = about
	var thirsty := not holding and fresh > 0 and Save.drink < 92.0 and Rules.much("thirst") > 0.0
	var draw := not thirsty and owns and not salty and fresh > 0 and player.can_water < player.can_room()
	var tend := not care.is_empty() and not thirsty and (not holding or not draw)
	var pour := holding and salty and p.kind in ["sun_still", "kettle_still"] and Waterworks.BRINE - float(d.get("brine", 0.0)) >= 1.0
	var action := ""
	if holding and salty:
		h.prompt += "\nLMB  Pour salt water" if pour else ("\nThe basin is full" if p.kind in ["sun_still", "kettle_still"] else "\nEmpty the salt water first")
		if click and pour:
			action = "brine"
	if thirsty:
		h.prompt += "\nE  Drink"
		if use:
			action = "sip"
	if draw and not tend:
		h.prompt += "\nE  Fill can"
		if click or use:
			action = "draw"
	if note and tend and (not holding or not salty):
		h.prompt += "\n" + (h.put_line(note) if note.begins_with("Add") else note)
	elif holding and not salty and not draw and care.is_empty():
		h.prompt += "\nYour can is full" if player.can_water >= player.can_room() else "\nNo fresh water yet"
	if tend and action.is_empty() and h.puts_in(use):
		action = care
		if action == "salt" and not Save.room_for({"sea_salt": int(d.salt)}):
			h._say("Your pack is full")
			return true
	elif use and not draw and not thirsty and care.is_empty() and not owns:
		h._say("Make a watering can at the workbench")
	if not action.is_empty() and works.can_use():
		var cost := material if action == care else {}
		if Save.has_all(cost):
			works.ask(p.id, action, Vector3.ZERO, cost)
		else:
			h._say("Needs wood" if action == "fuel" else "Needs 2 sand, 1 charcoal and 2 fibre")
	return not player.building() or use


static func in_world(h: Hands) -> void:
	var p := h.player
	var aim := Waterworks.aim(p)
	var at := Vector3(aim.x, aim.y, aim.z)
	var n := p.can_water
	var salty := p.can_salt and n > 0
	var keys := PackedStringArray()
	var action := ""
	if aim.w > 0.0 and (salty or n == 0) and n < p.can_room():
		h.prompt = "LMB  Scoop salt water"
		action = "scoop"
	elif n > 0 and not salty:
		keys.append("LMB  Drink")
		action = "sip"
	if n > 0:
		keys.append("X  Pour out %s" % ("salt water" if salty else "fresh water"))
	elif action.is_empty():
		h.prompt = "The can is empty. Fill it at the sea or a barrel"
	h.keys = "    ".join(keys)
	if Controls.tapped("take_down") and n > 0:
		action = "spill"
	elif not Controls.tapped("reel"):
		return
	if action.is_empty() or not p.world.base.water.can_use():
		return
	if action == "sip" and Save.drink > 97.0:
		h._say("You're not thirsty")
		return
	p.world.base.water.ask(0, action, at)
