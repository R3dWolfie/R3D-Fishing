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


## How deep, in the room there is under a small picture.
static func depth(i: int) -> String:
	var s := FishDB.get_species(i)
	if s.has("legend"):
		return ""
	if s.get("cave", false):
		return "caves"
	if s.get("festival", false):
		return "festival"
	return "islands" if s.has("isle") else "%d to %d m" % [s.depth.x, s.depth.y]


## The words for a fish in the log: today's wish, where, how many and what for. [words, colour] each.
static func log_words(world: World, i: int, seen: Dictionary, wanted: bool) -> Array:
	var out: Array = []
	if wanted:
		out.append(["Today's fish. The shop pays half again", UiKit.CORAL.darkened(0.3)])
	if world != null and world.cafe.stock.on_a_note(i):
		out.append(["Your kitchen needs this", UiKit.SEA.darkened(0.45)])
	var asked := IsleWishes.log_line(world.isles.quests.local_book(), i) if world != null else ""
	if asked:
		out.append([asked, Color("8f5063")])
	var lines := PackedStringArray([where(world, i)])
	if not seen.is_empty():
		lines.append("%d caught, best %s" % [seen.count, Hud.kilos(seen.best)])
		lines.append_array(uses(i))
	for line: String in lines:
		out.append([line, UiKit.INK.lightened(0.15)])
	var held := record_words(world, i)
	if not held.is_empty():
		out.append([held, UiKit.SEA.darkened(0.4)])
	return out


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
