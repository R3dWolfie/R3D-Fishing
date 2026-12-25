class_name FishNotes
## Where and when each kind bites and what it's good for, in words, for the fish log
## and the shop. The depth numbers alone sent people looking for cave fish in open
## water and for island fish in the bay.

const POT_BAIT := ["sprat", "lampion"]        # FindData.is_small_fish


## Where to look, and anything that matters on the hook.
static func where(world: World, i: int) -> String:
	var s := FishDB.get_species(i)
	if s.has("legend"):
		return Legends.log_line(i)
	var text := "%d to %d m" % [s.depth.x, s.depth.y]
	if s.get("cave", false):
		text = "Only in the caves under the sea"
	elif s.get("festival", false):
		text = "Only in the bay on the star festival night"
	elif s.has("zone"):
		text = "%d to %d m, only in %s" % [s.depth.x, s.depth.y, str(s.zone).replace("The ", "the ") if str(s.zone).begins_with("The") else "the " + str(s.zone)]
	elif s.has("shade"):
		text = "%d to %d m, only in Crumpet's shade" % [s.depth.x, s.depth.y]
	elif s.has("isle"):
		text = "In the shallows by %s" % island(world, int(s.isle))
	if s.get("glow", false):
		text += ", on glow bait"
	var season := _season(str(s.id))
	if not season.is_empty():
		text += ", more in %s" % season
	return text


## What else it's good for besides selling, a line each, or none.
static func uses(i: int) -> PackedStringArray:
	var id := "catch:" + str(FishDB.get_species(i).id)
	var dishes := PackedStringArray()
	for dish: String in Cookbook.DISHES:
		var spec: Array = Cookbook.DISHES[dish]
		if id in spec[2]:
			dishes.append(spec[0])
	var out := PackedStringArray()
	if dishes.size() > 2:
		out.append("Cooks into %s and more" % dishes[0])
	elif not dishes.is_empty():
		out.append("Cooks into " + " and ".join(dishes))
	if str(FishDB.get_species(i).id) in POT_BAIT:
		out.append("Small ones bait crab pots and feed pets")
	return out


## The island's name once you've been there, before that just which way to look.
static func island(world: World, isle: int) -> String:
	if isle < 0 or isle >= IsleStories.PEOPLE.size():
		return "an island"
	var person: Dictionary = IsleStories.PEOPLE[isle]
	if world != null and world.isles != null and world.isles.quests.local_book().seen.has(person.id):
		return person.isle
	return "one of the little islands"


## The kinds caught out of all there are, for the log's corner.
static func kinds_text() -> String:
	var seen := 0
	for i in FishDB.LIST.size():
		if Save.log_book.has(str(i)):
			seen += 1
	return "%d of %d kinds" % [seen, FishDB.LIST.size()]


## The words beside a fish in the log: today's wish, where, how many and what for.
static func log_words(world: World, i: int, seen: Dictionary, wanted: bool) -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", -2)
	if wanted:
		col.add_child(UiKit.label("Today's fish. The shop pays half again", 17, UiKit.CORAL.darkened(0.3), false))
	if world != null and world.cafe.stock.on_a_note(i):
		col.add_child(UiKit.label("Your kitchen needs this", 17, UiKit.SEA.darkened(0.45), false))
	var asked := IsleWishes.log_line(world.isles.quests.local_book(), i) if world != null else ""
	if asked:
		col.add_child(UiKit.label(asked, 17, Color("8f5063"), false))
	var lines := PackedStringArray([where(world, i)])
	if not seen.is_empty():
		lines.append("%d caught, best %s" % [seen.count, Hud.kilos(seen.best)])
		lines.append_array(uses(i))
	col.add_child(UiKit.label("\n".join(lines), 17, UiKit.INK.lightened(0.15), false))
	var held := record_words(world, i)
	if not held.is_empty():
		col.add_child(UiKit.label(held, 17, UiKit.SEA.darkened(0.4), false))
	return col


## The heaviest of this kind landed in the world, when there are others to share it with.
static func record_words(world: World, i: int) -> String:
	if world == null or world.contest == null or world.me == null:
		return ""
	var best := world.contest.record_for(str(FishDB.get_species(i).id))
	if best.is_empty():
		return ""
	var mine := str(best.name) == Net.name_of(world.me.id).left(16)
	if mine and Net.roster.size() < 2:
		return ""               # alone, the record is just your best
	return "Bay record %s, %s" % [Hud.kilos(float(best.kg)), "yours" if mine else str(best.name)]


static func _season(id: String) -> String:
	for s in Seasons.FISH.size():
		if id in Seasons.FISH[s]:
			return Seasons.NAMES[s]
	return ""
