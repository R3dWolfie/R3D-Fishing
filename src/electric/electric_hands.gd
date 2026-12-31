class_name ElectricHands
extends RefCounted
## Paws at the electric kitchen: what the screen says and what a press does. The pan, the pot and
## the recipe card of the electric stove are any stove's, see KitchenHands.

const SEND_EVERY := 0.165
const PEN := 95.0                  # mouse steps from the middle of the cup to its rim
const STEP := Drinks.SECONDS / (Drinks.MOST - 1)

var bake: BakeHands
var drawing := 0                   # the machine whose cup we draw on
var line := PackedVector2Array()   # what is drawn so far
var draw_left := 0.0
var _pen := Vector2.ZERO
var _next := 0.0
var _pouring := 0
var _sent := -10.0
var _wait := 0.0                   # until the host has seen our picture


func pause() -> void:
	drawing = 0
	_pouring = 0


func mouse(motion: Vector2) -> bool:
	if drawing == 0:
		return false
	_pen = (_pen + motion / PEN).limit_length(Drinks.ROOM)
	return true


## Every frame, whatever we look at.
func look(p: Base.Piece, delta: float, kitchen: Kitchen) -> void:
	_wait -= delta
	if _pouring != 0 and (p == null or p.id != _pouring):
		_stop(kitchen)
	if drawing == 0:
		return
	var m := kitchen.base.piece_of(drawing)
	if m == null or not Electric.can_draw(Electric.cup(m)) or bake.cooking.hands.player.frozen:
		drawing = 0
		return
	draw_left -= delta
	_next -= delta
	if _next <= 0.0 and line.size() < Drinks.MOST:
		_next += STEP
		line.append(_pen)
	if draw_left > 0.0 and Controls.held("reel"):
		return
	drawing = 0
	# A dot in the middle is no picture: then you may try again.
	var far := 0.0
	for i in range(1, line.size()):
		far += line[i].distance_to(line[i - 1])
	if line.size() >= Drinks.LEAST and far > 0.35:
		kitchen.work(m, "art", "cup", 0.0, Drinks.write(line))
		_wait = 0.6
		Sfx.play("sip", -16.0, 1.5)


## True when this did it. False for the parts it shares with a clay stove.
func use(p: Base.Piece, lane: String, item: String, left: bool, take: bool, kitchen: Kitchen) -> bool:
	match p.kind:
		ElectricData.STOVE:
			return _stove(p, lane, item, left, take, kitchen)
		ElectricData.FRYER:
			_fryer(p, item, left, take, kitchen)
		ElectricData.IRON:
			_iron(p, item, left, take, kitchen)
		ElectricData.COFFEE:
			_coffee(p, item, left, take, kitchen)
	return true


static func cold(kitchen: Kitchen, p: Base.Piece, what: String) -> String:
	var no := Electric.why(kitchen.base.power, p)
	return "%s is cold. %s" % [what, no] if no else "%s is warming up" % what


# ------------------------------------------------------------------ the stove

func _stove(p: Base.Piece, lane: String, item: String, left: bool, take: bool, kitchen: Kitchen) -> bool:
	var hands := bake.cooking.hands
	if lane not in ["bake", "fire", ""]:
		return false
	var bakes := not String(Items.LIST.get(item, {}).get("tin", "")).is_empty()
	if lane != "bake" and not bakes:
		var no := Electric.why(kitchen.base.power, p)
		var off: bool = p.data.get("off", false)
		hands.prompt = "Electric stove, switched off" if off else ("Electric stove, hot" if KitchenRules.lit(p) else (cold(kitchen, p, "The stove") if no else "Electric stove, ready"))
		hands.keys = "LMB  Turn it %s    RMB  Recipe card" % ("on" if off else "off")
		if left:
			kitchen.work(p, "knob", "fire")
			Sfx.play("click", -10.0, 0.9)
		return true
	var tin: Dictionary = p.data.get("tin", {})
	if tin.is_empty():
		hands.prompt = "The oven is empty"
		var no := Electric.why(kitchen.base.power, p)
		if no:
			hands.prompt = "The oven is cold. " + no
		hands.keys = "LMB  Put in the %s" % Items.name_of(item).to_lower() if bakes else "Fill a tin at a mixing bowl"
		if left and bakes:
			kitchen.exchange(p, "load", "bake", item)
		return true
	var state := BakeRules.word(BakeRules.baked(p))
	var name_: String = Baking.spec(tin.bake).name
	var out := BakeRules.output(p)
	if out.is_empty():
		hands.prompt = "%s  ·  %s" % [name_, state] if KitchenRules.lit(p) else (cold(kitchen, p, "The oven") if not p.data.get("off", false) else "The stove is switched off")
		hands.keys = ""
		return true
	hands.prompt = "E  Take out the %s" % name_.to_lower()
	hands.keys = state
	if take:
		kitchen.exchange(p, "take", "bake", out)
	return true


# ------------------------------------------------------------------ the fryer

func _fryer(p: Base.Piece, item: String, left: bool, take: bool, kitchen: Kitchen) -> void:
	var hands := bake.cooking.hands
	var f := Electric.fry(p)
	var raw: String = Items.LIST.get(item, {}).get("ingredient", item)
	if f.down:
		hands.prompt = "It bubbles" if KitchenRules.lit(p) else cold(kitchen, p, "The oil")
		hands.keys = "LMB  Pull the basket up"
		if left:
			kitchen.work(p, "lift", "fry")
		return
	var out := Electric.fry_output(p)
	var back := Electric.fry_back(p)
	if not out.is_empty():
		hands.prompt = "E  Take the %s" % Cookbook.name_of(out).to_lower()
		hands.keys = "LMB  Lower it again" if Electric.fry_age(p) < ElectricData.FRY_GOLD else ""
		if take:
			kitchen.exchange(p, "take", "fry", out)
		elif left and not hands.keys.is_empty():
			kitchen.work(p, "dip", "fry")
		return
	var no := Electric.why(kitchen.base.power, p)
	var can_add: bool = ElectricFood.fries(raw) and f.food.size() < ElectricData.BASKET
	if f.food.is_empty():
		hands.prompt = "The oil is cold. " + no if no else "Fryer, the basket is empty"
		hands.keys = "LMB  Put in %s" % Cookbook.name_of(item).to_lower() if can_add else "Hold a potato, fish, shrimps, crab or vegetables"
	else:
		hands.prompt = "%s in the basket" % Items.name_of(Cookbook.meal(ElectricFood.pick(f.food.map(func(row: Dictionary) -> String: return row.id)), 3)) if no.is_empty() else "The oil is cold. " + no
		hands.keys = ("LMB  Put in %s" % Cookbook.name_of(item).to_lower() if can_add else "LMB  Lower the basket") + "    E  Take out %s" % Cookbook.name_of(back).to_lower()
		if can_add:
			hands.keys += "    RMB  Lower the basket"
	if left and can_add:
		kitchen.exchange(p, "load", "fry", item)
	elif not f.food.is_empty() and (left or can_add and Controls.tapped("pick_piece")):
		kitchen.work(p, "dip", "fry")
	elif take and not back.is_empty():
		kitchen.exchange(p, "take", "fry", back)


# ------------------------------------------------------------------ the waffle iron

func _iron(p: Base.Piece, item: String, left: bool, take: bool, kitchen: Kitchen) -> void:
	var hands := bake.cooking.hands
	var w := Electric.iron(p)
	var lit := KitchenRules.lit(p)
	if w.get("shut", false) and w.get("food", false):
		var turned: bool = w.has("flip")
		var side := Electric.side_age(p)
		hands.prompt = ("It steams" if side < ElectricData.STEAM else "The steam has stopped") if lit else cold(kitchen, p, "The iron")
		if turned:
			hands.keys = "LMB  Open it"
			if left:
				kitchen.work(p, "open", "iron")
			return
		hands.keys = ("LMB  Turn it over    " if side >= ElectricData.WAFFLE_SET else "") + "RMB  Open it"
		if left and side >= ElectricData.WAFFLE_SET:
			kitchen.work(p, "turn", "iron")
		elif Controls.tapped("pick_piece"):
			kitchen.work(p, "open", "iron")
		return
	var out := Electric.iron_output(p)
	if not out.is_empty():
		var top := ElectricFood.topping(item)
		var tops: Array = w.get("tops", [])
		var fits: bool = not top.is_empty() and tops.size() < ElectricData.TOP_MOST and not (top.begins_with(ElectricFood.ICE) and tops.any(func(id: String) -> bool: return id.begins_with(ElectricFood.ICE)))
		hands.prompt = "E  Take the %s" % Items.name_of(out).to_lower()
		if fits:
			hands.keys = "LMB  Put %s on it" % ElectricFood.top_word(top)
		elif tops.is_empty() and Electric.iron_stars(p) == 2:
			hands.keys = "LMB  Close it again"
		elif tops.size() < ElectricData.TOP_MOST:
			hands.keys = "Fruit, honey, chocolate or ice cream goes on top"
		if take:
			kitchen.exchange(p, "take", "iron", out)
		elif left and fits:
			kitchen.exchange(p, "load", "iron", item)
		elif left and hands.keys.begins_with("LMB"):
			kitchen.work(p, "shut", "iron")
		return
	if w.get("food", false):
		hands.prompt = "Batter in the iron"
		hands.keys = "LMB  Close it"
		if left:
			kitchen.work(p, "shut", "iron")
		return
	var batter := int(w.get("batter", 0))
	var no := Electric.why(kitchen.base.power, p)
	var needs := "flour and an egg"
	if w.get("flour", false):
		needs = "an egg"
	elif w.get("egg", false):
		needs = "flour"
	var can_add: bool = item in ["flour", "egg"] and not w.get(item, false) and batter + ElectricData.POURS <= ElectricData.JUG
	hands.prompt = "The iron is cold. " + no if no else ("Batter for %d waffle%s" % [batter, "" if batter == 1 else "s"] if batter > 0 else "The waffle iron needs %s" % needs)
	var keys := PackedStringArray()
	if can_add:
		keys.append("LMB  Add %s" % ("an egg" if item == "egg" else "flour"))
	if batter > 0:
		keys.append("%s  Pour batter" % ("RMB" if can_add else "LMB"))
	hands.keys = "    ".join(keys) if not keys.is_empty() else "Hold %s" % needs
	if left and can_add:
		kitchen.exchange(p, "load", "iron", item)
	elif batter > 0 and (left or can_add and Controls.tapped("pick_piece")):
		kitchen.work(p, "pour", "iron")
	elif keys.is_empty():
		var want: Array = ["flour", "egg"].filter(func(id: String) -> bool: return not w.get(id, false))
		TidyHands.fetch(hands, want, take, 2)


# ------------------------------------------------------------------ the coffee machine

func _coffee(p: Base.Piece, item: String, left: bool, take: bool, kitchen: Kitchen) -> void:
	var hands := bake.cooking.hands
	if drawing == p.id:
		hands.prompt = "Move the mouse to draw"
		hands.keys = ""
		return
	var m := Electric.coffee(p)
	var c := Electric.cup(p)
	var beans := int(m.get("beans", 0))
	var milk := int(m.get("milk", 0))
	if c.has("by"):
		hands.prompt = "That one is for a guest"
		hands.keys = ""
		return
	var no := Electric.why(kitchen.base.power, p)
	var can_beans := item == ElectricData.BEANS and beans < ElectricData.HOPPER
	var can_milk := item == ElectricData.MILK and milk + ElectricData.MILK_EACH <= ElectricData.MILK_MOST
	if c.is_empty():
		var inside := "%d beans in" % beans if beans != 1 else "one bean in"
		hands.prompt = "Coffee machine, " + (inside if beans > 0 else "no beans in")
		if no:
			hands.prompt = "The coffee machine is cold. " + no
		var keys := PackedStringArray()
		if can_beans or can_milk:
			keys.append("LMB  Put in %s" % ("beans" if can_beans else "coconut for foam"))
		if beans > 0:
			keys.append("%s  Put a cup under it" % ("E" if can_beans or can_milk else "LMB"))
		hands.keys = "    ".join(keys) if not keys.is_empty() else "Hold coffee beans"
		if left and (can_beans or can_milk):
			kitchen.exchange(p, "load", "cup", item)
		elif beans > 0 and (left or (can_beans or can_milk) and take):
			kitchen.work(p, "cup", "cup")
		elif keys.is_empty():
			TidyHands.fetch(hands, [ElectricData.BEANS], take, ElectricData.HOPPER)
		return
	_cup(p, m, c, item, left, take, kitchen, can_milk, no)


func _cup(p: Base.Piece, m: Dictionary, c: Dictionary, item: String, left: bool, take: bool, kitchen: Kitchen, can_milk: bool, no: String) -> void:
	var hands := bake.cooking.hands
	var fill := Electric.fill(c)
	var runs := float(c.from) > 0.0
	var iced: bool = c.kind == "iced"
	if _pouring == p.id:
		if Controls.held("reel") and fill < ElectricData.BRIM:
			hands.prompt = "Let go when the cup is full"
			hands.keys = ""
			if Clock.now - _sent > SEND_EVERY or Clock.now < _sent:
				_sent = Clock.now
				kitchen.work(p, "pour", "cup")
			return
		_stop(kitchen)
	if runs:
		# The host still hears the lever. Tell it again until it doesn't.
		hands.prompt = "It runs"
		hands.keys = ""
		if Clock.now - _sent > SEND_EVERY:
			_sent = Clock.now
			kitchen.work(p, "stop", "cup")
		return
	var out := Drinks.out_of(c)
	var foam := Electric.can_foam(m, c)
	var draws := Electric.can_draw(c) and _wait <= 0.0
	var more: bool = fill < ElectricData.FULL and not c.get("done", false)
	if out.is_empty():
		hands.prompt = "An empty cup%s" % (" with ice" if iced else "")
		hands.keys = "Hold LMB  Pour"
		if not KitchenRules.lit(p):
			hands.prompt = cold(kitchen, p, "The coffee machine") if no else "It's warming up"
		if iced or Electric.ice_near(kitchen.base, p):
			hands.keys += "    RMB  %s" % ("No ice" if iced else "Ice in it")
			if Controls.tapped("pick_piece"):
				kitchen.work(p, "ice", "cup")
				Sfx.play("clink", -14.0, 1.6)
				return
	else:
		hands.prompt = "E  Take the %s" % Items.name_of(out).to_lower()
		var keys := PackedStringArray()
		if can_milk and c.kind == "coffee":
			keys.append("LMB  Put in coconut for foam")
		elif more:
			keys.append("Hold LMB  Pour more")
		elif draws:
			keys.append("Hold LMB  Draw in the foam")
		if foam:
			keys.append("RMB  Coconut foam on top")
			if Controls.tapped("pick_piece"):
				kitchen.work(p, "foam", "cup")
				Sfx.play("pour", -14.0, 1.7)
				return
		hands.keys = "    ".join(keys)
		if take:
			kitchen.exchange(p, "take", "cup", out)
			return
		if can_milk and c.kind == "coffee":
			if left:
				kitchen.exchange(p, "load", "cup", item)
			return
		if draws and not more:
			if left:
				drawing = p.id
				line = PackedVector2Array()
				_pen = Vector2.ZERO
				_next = 0.0
				draw_left = Drinks.SECONDS
			return
	if left and more:
		_pouring = p.id
		_sent = Clock.now
		kitchen.work(p, "pour", "cup")


func _stop(kitchen: Kitchen) -> void:
	var p := kitchen.base.piece_of(_pouring)
	_pouring = 0
	if p != null and float(Electric.cup(p).get("from", 0.0)) > 0.0:
		_sent = Clock.now
		kitchen.work(p, "stop", "cup")
