class_name AnimalHands
## The home and the animal are separate targets for the same hands.

static func aimed(hands: Hands) -> bool:
	var who := hands.player
	if who.building() or who.world.base.animals._sites.is_empty():
		return false
	var animals := who.world.base.animals
	var picked := animals.aimed(who.eye(), who.look_basis() * Vector3.FORWARD)
	if picked.x == 0:
		return false
	var p: Base.Piece = who.world.base.pieces[picked.x]
	var pet: Dictionary = p.data.pets[picked.y]
	var data := {"slot": picked.y, "seed": pet.seed}
	hands.prompt = "E  Pet %s    RMB  Name" % AnimalHome.label(p.kind, pet)
	if p.kind == "duck_house" and who.held_item in AnimalHome.FOOD:
		hands.keys = "LMB  Feed" if pet.fed < floori(AnimalHome.day()) else "Has eaten today"
		if Controls.tapped("reel"):
			data["item"] = who.held_item
			_say(hands, animals.order(p.id, "feed_duck", data, {who.held_item: 1}))
	elif not AnimalHome.fed(pet) and not Clock.is_night():
		hands.prompt += "\nLooks hungry"
	if Controls.tapped("interact"):
		_say(hands, animals.order(p.id, "pet", data))
	if Controls.tapped("pick_piece"):
		animals.naming_slot = picked.y
		hands.wants_panel.emit("animal_name", p.id)
	return true


static func home(hands: Hands, p: Base.Piece, use: bool) -> bool:
	var who := hands.player
	var animals := who.world.base.animals
	var d := p.data
	var item := who.held_item
	var goods := AnimalHome.produce(p)
	if who.building() and Controls.tapped("take_down"):
		return false
	if p.kind in AnimalHome.HOMES and item == AnimalHome.BASKET:
		hands.keys = "LMB  Open the basket" if animals.has_basket(p.kind) else "No basket for this home"
		if Controls.tapped("reel"):
			_say(hands, animals.order(p.id, "unpack"))
	match p.kind:
		"duck_house":
			var n: int = d.pets.size() + d.hatching.size()
			hands.prompt = "Duck house, %d of %d" % [n, AnimalHome.DUCKS]
			if n == 0:
				hands.prompt = "Duck house\nHold an egg to start a nest"
			elif d.eggs > 0:
				hands.prompt = "E  Take %d %s" % [d.eggs, "egg" if d.eggs == 1 else "eggs"]
			elif not d.hatching.is_empty():
				hands.prompt += "\nEggs are keeping warm"
			if item == "egg":
				hands.keys = "LMB  Set an egg in the nest" if n < AnimalHome.DUCKS else "The duck house is full"
				if n < AnimalHome.DUCKS and Controls.tapped("reel"):
					_say(hands, animals.order(p.id, "set_egg", {"item": item}, {item: 1}))
			elif item in AnimalHome.FOOD and Animals._hungry(p) >= 0:
				hands.keys = "LMB  Feed a duck"
				if Controls.tapped("reel"):
					_say(hands, animals.order(p.id, "feed_duck", {"item": item}, {item: 1}))
		"otter_den":
			var fed_today: bool = d.last_fish == floori(AnimalHome.day())
			if d.gift:
				hands.prompt = "E  Take %s" % Items.name_of(d.gift).to_lower()
			elif d.has("offering"):
				hands.prompt = "A fish is waiting on the tray"
			elif d.pets.is_empty() and d.visits >= 2:
				hands.prompt = "An otter is on its way"
			elif fed_today:
				hands.prompt = "Come back tomorrow" if d.pets.is_empty() else "The otter ate today"
			elif Save.bag.is_empty():
				hands.prompt = "Otter den\nBring a fish"
			else:
				hands.prompt = hands.put_line("Leave your least valuable fish")
				if hands.puts_in(use):
					_say(hands, animals.order(p.id, "leave_fish", {}, {"fish:any": 1}))
		"bee_hive", "bee_house":
			var room := BeeHouse.room(p)
			hands.prompt = Pieces.LIST[p.kind].name
			if d.combs.size() > 0:
				hands.prompt = "E  Take honey and wax    %d of %d combs" % [d.combs.size(), room]
				var taste: String = d.get("tastes", [Honey.PLAIN]).back() if not d.get("tastes", []).is_empty() else Honey.PLAIN
				if taste != Honey.PLAIN:
					hands.prompt += "\n" + Honey.name_of(taste)
				elif d.combs.max() > 0:
					hands.prompt += "\nDark honey"
			elif d.get("flower_count", 0) == 0:
				hands.prompt += "\nGrow flowers within 14 m"
			elif d.get("taste", Honey.PLAIN) != Honey.PLAIN:
				hands.prompt += "\nThe bees are making %s" % Honey.name_of(d.taste).to_lower()
			else:
				hands.prompt += "\nWildflower honey. Plant mostly one flower for its own kind"
			var suited := BeeWear.dressed(Save.look_of_me)
			if p.kind == BeeHouse.KIND:
				if who.building() and hands.builder.kind.is_empty():
					hands.keys = "LMB  Add a box, %d planks" % BeeHouse.BOX_COST.plank if BeeHouse.boxes(p) < BeeHouse.MAX_BOXES else "The house is as tall as it goes"
					if Controls.tapped("reel") and BeeHouse.boxes(p) < BeeHouse.MAX_BOXES:
						if Save.has_all(BeeHouse.BOX_COST):
							_say(hands, animals.order(p.id, "add_box", {}, BeeHouse.BOX_COST))
						else:
							_say(hands, "Bring %d planks" % BeeHouse.BOX_COST.plank)
						return true
				elif not who.building():
					hands.prompt += "    RMB  " + BeeHouse.PAINT_NAMES[(BeeHouse.paint(p) + 1) % BeeHouse.PAINT_NAMES.size()]
					if Controls.tapped("pick_piece"):
						_say(hands, animals.order(p.id, "paint"))
						return true
			if suited and d.combs.size() > 0:
				pass                               # they're calm, and you see what you wear
			elif Clock.now < float(d.get("grumpy", -1.0)) and AnimalHome.can_fly(Clock.now):
				hands.prompt = "The bees need a moment"
			elif Clock.is_night():
				hands.prompt = hands.prompt.replace("\n", ", the bees are asleep\n") if d.combs.is_empty() else hands.prompt
			elif Weather.intensity(Clock.now) > 0.12:
				hands.prompt = hands.prompt.replace("\n", ", they're in from the rain\n") if d.combs.is_empty() else hands.prompt
			if item == "smoke_pot":
				hands.keys = "LMB  Calm the bees"
				if Controls.tapped("reel"):
					_say(hands, animals.order(p.id, "smoke", {"item": item}))
		_:
			hands.prompt = "E  Put out" if d.get("on", true) else "E  Light"
			if use:
				_say(hands, animals.order(p.id, "light"))
	if hands.keys != hands.held_line and hands.prompt.contains("\n"):
		# What a click does with this is the second line. The rest is said to empty paws.
		var paint := hands.prompt.find("RMB  ")
		hands.keys += "    " + hands.prompt.substr(paint) if paint >= 0 else ""
		hands.prompt = hands.prompt.get_slice("\n", 0)
	if use and not goods.is_empty():
		_say(hands, animals.collect(p))
	return not who.building() or use


static func keys(item: String) -> String:
	if item == BeeWear.FOLDED:
		return BeeWear.keys(item)
	if item == AnimalHome.BASKET:
		return "LMB  Open at an animal home"
	if item == "smoke_pot":
		return "LMB  Calm a hive"
	return ""


static func _say(hands: Hands, why: String) -> void:
	if why:
		hands._say(why)
