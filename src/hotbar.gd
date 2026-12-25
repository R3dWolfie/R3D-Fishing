class_name Hotbar
extends RefCounted
## Nine places for whatever you want at hand: tools, things to eat, plant or put down, and
## building pieces. Save.hotbar holds "axe", "tomato", "piece:wall" or "", Save.hot which one is out.

const SIZE := 9
## Picked up by the armful and seldom used from the paw. It stays in the pack until you drag it here:
## after a morning on the beach it had filled every place, and the next tool threw out your dinner.
const STUFF := ["wood", "fibre", "weed", "kelp", "spoiled_fish", "sapling_palm", "sapling_pine", "egg"] + Items.FLOWERS

static var _lent := []             # planks and the like, held up for a moment: [place, what was there, item]


static func now() -> String:
	return Save.hotbar[Save.hot]


## Whether something can be held at all. Planks and ore only fill the pack.
static func fits(entry: String) -> bool:
	if entry.begins_with("catch:"):
		return Cookbook.fish_index(entry) >= 0
	if entry.begins_with("piece:"):
		var piece := entry.trim_prefix("piece:")
		return Pieces.LIST.get(piece, {}).has("tab") or piece in Pieces.OLD
	if entry in Items.HOTBAR or entry == "glow_bait":
		return true
	var info: Dictionary = Items.LIST.get(entry, {})
	return info.has("food") or info.has("place") or info.has("crop") or info.has("hold")


static func have(entry: String) -> bool:
	if entry.begins_with("catch:"):
		return Save.count(Cookbook.pack_id(entry)) > 0
	if entry.is_empty() or entry.begins_with("piece:"):
		return true
	return not Save.tool_for(entry).is_empty() if entry in Items.HOTBAR else Save.count(entry) > 0


## Throws out what's gone: eaten, planted, or from a mod that's off.
static func tidy() -> void:
	var bar: Array = []
	for i in SIZE:
		var entry: Variant = Save.hotbar[i] if i < Save.hotbar.size() else ""
		bar.append(entry if entry is String and (fits(entry) or lent(entry)) and have(entry) and not entry in bar else "")
	Save.hotbar = bar
	Save.hot = clampi(Save.hot, 0, SIZE - 1)


## For saves from before this: the tools in the order they always had.
static func first_fill() -> void:
	Save.hotbar = []
	tidy()
	for i in Items.HOTBAR.size():
		if i < SIZE and not Save.tool_for(Items.HOTBAR[i]).is_empty():
			Save.hotbar[i] = Items.HOTBAR[i]


## Puts something new in the first free place. Returns where it is, or -1.
static func add(entry: String) -> int:
	if not fits(entry):
		return -1
	var at := Save.hotbar.find(entry)
	if at < 0:
		at = Save.hotbar.find("")
		if at < 0 and Controls.block():
			# A piece there's none left of makes room before anything else has to.
			for i in SIZE:
				var there: String = Save.hotbar[i]
				if i != Save.hot and there.begins_with("piece:") and Save.count(there) <= 0:
					at = i
					break
		if at >= 0:
			Save.hotbar[at] = entry
	return at


## Where something goes that's wanted in the paw while every place is taken: instead of what's out
## now, but never instead of a tool as long as there's a seed or a flower to go.
static func gives_way() -> int:
	if not Save.hotbar[Save.hot] in Items.HOTBAR:
		return Save.hot
	for i in range(SIZE - 1, -1, -1):
		if not Save.hotbar[i] in Items.HOTBAR:
			return i
	return Save.hot


## A tool always gets a place, if need be instead of something that's still in the pack.
static func add_tool(gear: String) -> void:
	var tool: String = Items.TOOLS[gear].get("better", gear)
	if not tool in Items.HOTBAR or add(tool) >= 0 or DiveGear.TOOLS.has(tool):
		return
	var last := -1
	for i in range(SIZE - 1, -1, -1):
		var there: String = Save.hotbar[i]
		if not there in Items.HOTBAR or DiveGear.TOOLS.has(there):
			last = maxi(last, i)
			# Seeds and such give way before food, and before what's in the paw.
			if i != Save.hot and not Items.LIST.get(there, {}).has("food") and not there.begins_with("piece:"):
				Save.hotbar[i] = tool
				return
	if last >= 0:
		Save.hotbar[last] = tool


## Moves something into a place. What was there goes where it came from.
static func put(at: int, entry: String) -> bool:
	if at < 0 or at >= SIZE or entry and not (fits(entry) and have(entry)):
		return false
	var from := Save.hotbar.find(entry) if entry else -1
	if from >= 0:
		Save.hotbar[from] = Save.hotbar[at]
	Save.hotbar[at] = entry
	Save.touch()
	return true


## Planks, ore and the like have no place of their own here. Hold one up, to find the rest or
## to show a chest what belongs in it, and it borrows a place until you take out another.
static func lend(item: String) -> int:
	give_back()
	if fits(item) or not Items.LIST.has(item) or Save.count(item) <= 0:
		return -1
	var at := Save.hotbar.find("")
	if at < 0:
		at = Save.hot
	_lent = [at, Save.hotbar[at], item]
	Save.hotbar[at] = item
	return at


static func lent(entry: String) -> bool:
	return not _lent.is_empty() and not entry.is_empty() and _lent[2] == entry


## Back to what was there before. `out` is the place in hand now, which keeps what it has.
static func give_back(out := -1) -> void:
	if _lent.is_empty() or _lent[0] == out:
		return
	if Save.hotbar[_lent[0]] == _lent[2]:
		Save.hotbar[_lent[0]] = _lent[1] if not Save.hotbar.has(_lent[1]) else ""
	_lent = []


## The picture for a place: tools show the best one you own.
static func icon(entry: String) -> String:
	return Save.tool_for(entry) if entry in Items.HOTBAR else entry


static func title(entry: String) -> String:
	if entry.is_empty():
		return ""
	if entry.begins_with("piece:"):
		return Pieces.LIST[entry.trim_prefix("piece:")].name
	return Items.name_of(icon(entry))
