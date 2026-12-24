class_name ShopDay
## Today's fish. One kind for each day that everybody asks for: the shop pays half again for it, the
## contest board wants it, a dish with it has a star on your menu, and caught today it's the catch of
## the day. While the lighthouse burns, ships find the bay again and every fish sells for a tenth
## more. Nothing is stored: both come from the shared world day and the lighthouse, so everyone in a
## world sees the same.

const WANTED_EXTRA := 0.5
const LIGHT_EXTRA := 0.1
const PULL := 6.0                  # metres of head start on a hook, so it can always be found
const ISLE := "isle"               # one of the islands' own, a different one each time
## One kind for each day of each season. The first week needs no more than the line somebody has by
## then, 15 m and then 35, no boat and no glow bait. The islands' fish come once most people sail, and
## the ones that want glow bait or the third line in winter. Day six is the contest for Night glow, day
## four of winter the star festival.
const ROUNDS := [
	["sprat", "lampion", "butterbelly", "twain", "grumpfish", "nightbloom", "beadle"],
	["butterbelly", "twain", "prismit", "beadle", "sprat", "nightbloom", ISLE],
	["grumpfish", "beadle", "noodle_eel", "lampion", "twain", "nightbloom", ISLE],
	["prismit", "lantern_gob", "grumpfish", FestivalLooks.STAR_FISH_ID, "butterbelly", "nightbloom", "moonjaw"],
]
const ISLES := ["acorn_skate", "velvet_dace", "seam_fin", "wickflash", "brickback"]
const STAND_IN := ["butterbelly", "sprat"]       # when today's kind doesn't live in this world

static var _last := [0, 0, null, -1]             # the day, how many kinds there are, the world, and the answer


## The kind wanted on that day, or -1.
static func wanted(world: World, day := 0) -> int:
	if day <= 0:
		day = Clock.day()
	if day == _last[0] and FishDB.LIST.size() == _last[1] and is_same(world, _last[2]):
		return _last[3]
	var ids := FishDB.ids()
	var first: String = ROUNDS[Seasons.of(day)][Seasons.day_in(day) - 1]
	if first == ISLE:
		first = ISLES[posmod(day / Seasons.LENGTH, ISLES.size())]
	for id: String in [first] + STAND_IN:
		var at := ids.find(id)
		if at >= 0 and lives_here(world, at):
			if world != null and not world.isles.sites.is_empty():
				_last = [day, FishDB.LIST.size(), world, at]
			return at
	return -1


## Everybody looks for it, so it comes to the hook a little sooner.
static func pull(world: World, species: int) -> float:
	return PULL if species == wanted(world) else 0.0


## Island fish only live by an island this world has.
static func lives_here(world: World, species: int) -> bool:
	var s := FishDB.get_species(species)
	return not s.has("isle") or world == null or world.isles.sites.has(int(s.isle))


static func burning(world: World) -> bool:
	return world != null and world.goal != null and world.goal.burning


## What these fish fetch today on top of their own price.
static func extra(world: World, fish: Array) -> int:
	var want := wanted(world)
	var light := burning(world)
	var total := 0
	for f: Variant in fish:
		if f is not Dictionary:
			continue
		var value := int(f.get("value", 0))
		var rate := (WANTED_EXTRA if int(f.get("species", -1)) == want else 0.0) + (LIGHT_EXTRA if light else 0.0)
		if rate > 0.0 and value > 0:
			total += maxi(1, roundi(value * rate))
	return total


## What one fish of that kind and price fetches today on top.
static func extra_for(world: World, species: int, value: int) -> int:
	return extra(world, [{"species": species, "value": value}])


## The shop's wish under the sell button, and the light's buyers once it burns.
static func fill(col: Control, world: World) -> void:
	var want := wanted(world)
	if want < 0 and not burning(world):
		return
	var card := PanelContainer.new()
	var box := UiKit.box(Color("f6e3bd"), Color("d9a77a"), 8)
	box.set_corner_radius_all(12)
	box.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", box)
	col.add_child(card)
	var row := UiKit.row(card, 12)
	if want >= 0:
		row.add_child(Hud.portrait(want, Vector2(120, 62), true))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	if want >= 0:
		var s := FishDB.get_species(want)
		var low := FishDB.value_of(want, s.weight.x)
		var high := FishDB.value_of(want, s.weight.y)
		words.add_child(UiKit.label("Today's fish: %s" % s.name, 21, UiKit.INK, false))
		words.add_child(UiKit.label("Half again the price, $%d to $%d each" % [low + extra_for(world, want, low), high + extra_for(world, want, high)], 17, UiKit.CORAL.darkened(0.3), false))
		words.add_child(UiKit.label(FishNotes.where(world, want), 17, UiKit.INK.lightened(0.15), false))
	if burning(world):
		var light := UiKit.label("The light brings ships to the bay: every fish sells for a tenth more", 17, UiKit.SEA.darkened(0.4), false)
		light.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(light)
