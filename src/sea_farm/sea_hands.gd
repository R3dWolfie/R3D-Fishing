class_name SeaHands
## Your side of the sea farm's animals: left mouse feeds with what you hold or lets a fish in,
## E takes what's there, right mouse looks at another fish and X takes one out.

static var _pick := 0             # which fish from the tackle box goes in next


static func use(hands: Hands, p: Base.Piece, go: bool) -> bool:
	var building := hands.player.building()
	if building and Controls.tapped("take_down"):
		return false
	match p.kind:
		SeaAnimals.ROPE:
			var goods: Dictionary = p.data.get("out", {})
			hands.prompt = "Mussel rope, only tiny ones so far" if goods.is_empty() else "E  Take %s" % list(goods)
			if go and not goods.is_empty():
				_take(hands, p, goods)
		SeaAnimals.PEN:
			_pen(hands, p, go, building)
		SeaAnimals.SNAIL:
			hands.prompt = "E  Say hello\nClean glass lets more light in for the beds here"
			if go:
				_do(hands, p, "hello")
				Sfx.play("squeak", -12.0, 1.8)
		SeaAnimals.CLAM:
			hands.prompt = "E  Close" if p.data.get("on", true) else "E  Open"
			if go:
				_do(hands, p, "light")
				Sfx.play("clink", -10.0)
	return not building or go


static func _do(hands: Hands, p: Base.Piece, action: String, pay := {}, data := {}) -> void:
	var why := hands.player.world.base.farm.order(p.id, action, pay, data)
	if why:
		hands._say(why)
	else:
		hands.player.swing()


static func _take(hands: Hands, p: Base.Piece, goods: Dictionary) -> void:
	if not Save.room_for(goods):
		hands._say("Your pack is full")
		return
	_do(hands, p, "collect")
	Sfx.play("jingle" if goods.has("sea_pearl") else "plop", -7.0, 1.05)


## "4 mussels and a pearl"
static func list(goods: Dictionary) -> String:
	var parts := PackedStringArray()
	for id: String in goods:
		var n := int(goods[id])
		var word := Items.name_of(id).to_lower()
		parts.append("%s %s%s" % ["a" if n == 1 and id == "sea_pearl" else str(n), word, "s" if id == "sea_pearl" and n > 1 else ""])
	return " and ".join(parts)


## Every kind of fish in the tackle box that would fit in here, the cheapest first.
static func _guests() -> Array:
	var kinds := {}
	for fish: Dictionary in Save.bag:
		var species := int(fish.species)
		if not kinds.has(species) or fish.value < kinds[species].value:
			kinds[species] = fish
	var out: Array = kinds.values().filter(func(f: Dictionary) -> bool: return not SeaAnimals.too_big(int(f.species), float(f.weight)))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.value < b.value)
	return out


## "Miso, Dumpling and 2 more"
static func _names(p: Base.Piece) -> String:
	var names := PackedStringArray()
	for fish: Dictionary in p.data.fish:
		names.append(SeaAnimals.fish_name(p, fish))
	if names.size() == 1:
		return names[0]
	if names.size() <= 3:
		return ", ".join(names.slice(0, -1)) + " and " + names[-1]
	return "%s, %s and %d more" % [names[0], names[1], names.size() - 2]


## One line for how they are, one for the keys.
static func _pen(hands: Hands, p: Base.Piece, go: bool, building: bool) -> void:
	var d := p.data
	var n: int = d.fish.size()
	var fed: bool = int(d.fed) >= SeaAnimals.today()
	var goods: Dictionary = d.get("out", {})
	var guests := _guests() if n < SeaAnimals.FISH_ROOM and not building else []
	var how := ""
	if n > 0:
		how = _names(p) + (", fed today" if fed else ", hungry for greens")
		var friend := hands.player.world.base.farm.company(p, hands.player)
		if not fed and friend != null:
			how += ". Fed with %s here, they leave one more" % Net.name_of(friend.id)
	var keys := PackedStringArray()
	var greens := hands.player.held_item
	var feeding := n > 0 and not fed and not building and greens in SeaAnimals.FEED and Save.count(greens) > 0
	if not goods.is_empty():
		hands.prompt = "E  Take %s" % list(goods)
		if go:
			_take(hands, p, goods)
	elif not guests.is_empty():
		_pick = posmod(_pick, guests.size())
		var fish: Dictionary = guests[_pick]
		var line := "Let in your %s" % FishDB.LIST[int(fish.species)].name
		hands.prompt = "E  " + line if feeding else hands.put_line(line)        # with greens in your paws the click feeds
		if guests.size() > 1:
			keys.append("RMB  Another fish")
			if Controls.tapped("pick_piece"):
				_pick += 1
		if hands.puts_in(go):
			_do(hands, p, "let_in", {"fish:%d" % int(fish.species): 1})
			Sfx.play("plop", -4.0, 0.8)
	else:
		hands.prompt = "" if n > 0 else "Round pen. Bring a fish you caught"
	if n > 0 and not building:
		if feeding:
			keys.insert(0, "LMB  Feed the fish")
			if Controls.tapped("reel"):
				_do(hands, p, "feed", {greens: 1})
				Sfx.play("plop", -7.0, 1.2)
		keys.append("X  Take %s out" % SeaAnimals.fish_name(p, d.fish[-1]))
		if Controls.tapped("take_down"):
			_do(hands, p, "let_out", {}, {"fish_id": int(d.fish[-1].id)})
	if n > 0:
		keys = PackedStringArray([hands.prompt] if hands.prompt else []) + keys
		hands.prompt = how + ("\n" + "    ".join(keys) if not keys.is_empty() else "")
		hands.keys = ""
	elif not keys.is_empty():
		hands.keys = "    ".join(keys)
