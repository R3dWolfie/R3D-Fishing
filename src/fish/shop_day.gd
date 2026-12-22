class_name ShopDay
## The shop asks for one kind of fish each day and pays half again for it, so a
## day has a reason to try somewhere new. While the lighthouse burns, ships find the
## bay again and every fish sells for a tenth more. Nothing is stored: both come from
## the shared world day and the lighthouse, so everyone in a world sees the same.

const WANTED_EXTRA := 0.5
const LIGHT_EXTRA := 0.1
## One kind for each day of each season: the season's own fish first, then fish from
## the islands and from anywhere. Winter's fourth day is the star festival.
const ROUNDS := [
	["sprat", "lampion", "nightbloom", "seam_fin", "butterbelly", "wickflash", "twain"],
	["butterbelly", "twain", "prismit", "brickback", "sprat", "acorn_skate", "grumpfish"],
	["grumpfish", "beadle", "noodle_eel", "velvet_dace", "lampion", "seam_fin", "twain"],
	["blind_loach", "moonjaw", "lantern_gob", FestivalLooks.STAR_FISH_ID, "butterbelly", "brickback", "grumpfish"],
]
const STAND_IN := ["butterbelly", "sprat"]       # when today's kind doesn't live in this world


## The kind wanted on that day, or -1.
static func wanted(world: World, day := 0) -> int:
	if day <= 0:
		day = Clock.day()
	var ids := FishDB.ids()
	for id: String in [ROUNDS[Seasons.of(day)][Seasons.day_in(day) - 1]] + STAND_IN:
		var at := ids.find(id)
		if at >= 0 and lives_here(world, at):
			return at
	return -1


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
		words.add_child(UiKit.label("Wanted at the shop today: %s" % s.name, 21, UiKit.INK, false))
		words.add_child(UiKit.label("Half again the price, $%d to $%d each" % [low + extra_for(world, want, low), high + extra_for(world, want, high)], 17, UiKit.CORAL.darkened(0.3), false))
		words.add_child(UiKit.label(FishNotes.where(world, want), 17, UiKit.INK.lightened(0.15), false))
	if burning(world):
		var light := UiKit.label("The light brings ships to the bay: every fish sells for a tenth more", 17, UiKit.SEA.darkened(0.4), false)
		light.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(light)
