extends Node
## Mods: folders with a mod.json, in user://mods or a server's own mods folder.
##
## Everything in mod.json is plain data, so a server can safely hand it to the
## people who join. Code is different: server.gd runs on the host only, and
## client.gd only if you said so for that mod on this computer.

signal changed

const FILE := "mod.json"
const MOST_BYTES := 2_000_000
const PARTS := ["items", "recipes", "pieces", "fish", "crops", "seeds", "rules", "quests"]

var found := {}                  # id -> mod, everything in the mods folder
var broken := {}                 # folder name -> what's wrong with it, for the Mods page
var active: Array = []           # mods in use right now, in order
var folder := "user://mods"
var _plain := {}                 # the game's own lists, to go back to


func _enter_tree() -> void:
	if Updates.relaunching:
		return
	IsleCraft.install()
	FestivalLooks.install()          # the winter festival fish, after the islanders' own
	DeepData.install_fish()
	CrumpetData.install_fish()
	Legends.install_fish()
	Wardrobe.CLOTHES.merge(IsleCraft.CLOTHES)
	_plain = {"items": Items.LIST.duplicate(true), "recipes": Items.RECIPES.duplicate(true), "pieces": Pieces.LIST.duplicate(true), "fish": FishDB.LIST.duplicate(true), "crops": Items.CROPS.duplicate(true), "seeds": Items.SEED_PRICES.duplicate(true)}
	PieceItems.install()
	StationJobs.index()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mods="):
			folder = arg.trim_prefix("--mods=")
	DirAccess.make_dir_recursive_absolute(folder)
	scan()


## Looks through the mods folder again.
func scan() -> void:
	if Updates.relaunching:
		return
	found.clear()
	broken.clear()
	for dir in DirAccess.get_directories_at(folder):
		if dir.begins_with("."):
			continue
		var mod := read(folder.path_join(dir))
		if not mod.is_empty():
			found[mod.id] = mod
	changed.emit()


## Reads one mod folder. {} if it isn't one.
func read(path: String) -> Dictionary:
	if Updates.relaunching:
		return {}
	var file := path.path_join(FILE)
	if not FileAccess.file_exists(file):
		return {}
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() > MOST_BYTES:
		broken[path.get_file()] = "mod.json is too big or can't be read"
		push_warning("%s is too big or can't be read" % file)
		return {}
	var json := JSON.new()
	var trouble := json.parse(f.get_as_text()) != OK
	var raw: Variant = json.data
	if trouble or raw is not Dictionary:
		# The mistake is often at the end of the line before: a missing comma.
		var why := "there's a mistake in mod.json around line %d" % maxi(1, json.get_error_line() + 1) if trouble else "mod.json has to start with { and end with }"
		broken[path.get_file()] = why
		push_warning("%s: %s" % [file, why])
		return {}
	var mod := clean(raw)
	if mod.is_empty():
		broken[path.get_file()] = "it needs an \"id\" made of a-z, 0-9 and _"
		push_warning("%s needs an id made of a-z, 0-9 and _" % file)
		return {}
	mod["path"] = path
	mod["server_code"] = FileAccess.file_exists(path.path_join("server.gd"))
	mod["client_code"] = FileAccess.file_exists(path.path_join("client.gd"))
	return mod


static func good_id(id: Variant) -> bool:
	return id is String and id.length() > 0 and id.length() < 41 and RegEx.create_from_string("^[a-z0-9_]+$").search(id) != null


static func text(v: Variant, other := "", most := 200) -> String:
	return str(v).strip_edges().left(most) if v is String or v is float or v is int else other


## Keeps only what we understand, in the shapes we expect. Whatever a stranger's
## server sends goes through here.
static func clean(raw: Dictionary) -> Dictionary:
	if not good_id(raw.get("id")):
		return {}
	var out := {"id": raw.id, "name": text(raw.get("name"), raw.id, 40), "version": text(raw.get("version"), "1", 20), "author": text(raw.get("author"), "", 40), "about": text(raw.get("about"), "", 300), "needs": []}
	for part: String in PARTS:
		out[part] = [] if part in ["recipes", "fish"] else {}
	if raw.get("needs") is Array:
		out.needs = raw.needs.filter(good_id)
	if raw.get("rules") is Dictionary:
		for key: Variant in raw.rules:
			if Rules.DEFAULTS.has(key):
				out.rules[key] = raw.rules[key]
	for part: String in ["items", "pieces", "crops"]:
		if raw.get(part) is Dictionary:
			for id: Variant in raw[part]:
				if good_id(id) and raw[part][id] is Dictionary:
					out[part][id] = {"items": _item, "pieces": _piece, "crops": _crop}[part].call(id, raw[part][id])
	if raw.get("seeds") is Dictionary:
		for id: Variant in raw.seeds:
			if good_id(id):
				out.seeds[id] = int(ModModel.num(raw.seeds[id], 10, 0, 1_000_000))
	if raw.get("recipes") is Array:
		for rec: Variant in raw.recipes:
			if rec is Dictionary and good_id(rec.get("at")) and good_id(rec.get("gives")):
				var one := {"at": rec.at, "gives": rec.gives, "cost": _cost(rec.get("cost")), "count": int(ModModel.num(rec.get("count"), 1, 1, 100))}
				if good_id(rec.get("id")):
					one["id"] = rec.id
				if rec.has("seconds"):
					one["seconds"] = ModModel.num(rec.seconds, 8.0, 0.5, 3600.0)
				out.recipes.append(one)
	if raw.get("fish") is Array:
		for f: Variant in raw.fish:
			if f is Dictionary and good_id(f.get("id")):
				out.fish.append(_fish(f))
	out.quests = IsleBook.clean_mod(raw.get("quests"), out.id)
	return out


static func _cost(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for id: Variant in raw:
			if good_id(id) or (id is String and id.begins_with("fish:")):
				out[id] = int(ModModel.num(raw[id], 1, 1, 999))
	return out


static func _item(id: String, raw: Dictionary) -> Dictionary:
	var out := {"name": text(raw.get("name"), id.capitalize(), 30)}
	if raw.has("about"):
		out["about"] = text(raw.about)
	if raw.has("food"):
		out["food"] = ModModel.num(raw.food, 10, 0, 100)
	if raw.get("buff") in Items.BUFFS:
		out["buff"] = raw.buff
	for key: String in ["crop", "place"]:
		if good_id(raw.get(key)):
			out[key] = raw[key]
	out["model"] = raw.model if raw.get("model") is Array else [{"box": [0, 0, 0], "size": [0.5, 0.5, 0.5], "color": "#f58fb0"}]
	return out


static func _piece(id: String, raw: Dictionary) -> Dictionary:
	var out := {"name": text(raw.get("name"), id.capitalize(), 30), "slot": raw.slot if raw.get("slot") in ["free", "edge"] else "free", "cost": _cost(raw.get("cost"))}
	var tab: Variant = "Work" if str(raw.get("tab", "")) == "Workshop" else raw.get("tab", "Home")      # that was a tab of its own once
	if tab in Pieces.TABS:
		out["tab"] = tab
	out["size"] = ModModel.vec(raw.get("size"), Vector3(0.8, 0.8, 0.8)).clamp(Vector3.ONE * 0.1, Vector3.ONE * 12.0)
	if raw.has("about"):
		out["about"] = text(raw.about)
	for flag: String in ["dry", "wet", "small", "flat", "station", "power", "store", "sun"]:
		if raw.get(flag) == true:
			out[flag] = true
	if raw.has("seat"):
		out["seat"] = ModModel.num(raw.seat, 0.46, 0.1, 2.0)
	if raw.get("light") is Dictionary:
		out["light"] = {"color": text(raw.light.get("color"), "#ffcf87", 20), "reach": ModModel.num(raw.light.get("reach"), 8.0, 0.5, 40.0), "energy": ModModel.num(raw.light.get("energy"), 1.5, 0.0, 8.0), "height": ModModel.num(raw.light.get("height"), 1.0, 0.0, 10.0)}
	out["model"] = raw.model if raw.get("model") is Array else []
	return out


static func _crop(id: String, raw: Dictionary) -> Dictionary:
	var out := {"name": text(raw.get("name"), id.capitalize(), 30), "seconds": ModModel.num(raw.get("seconds"), 200.0, 5.0, 100000.0), "gives": _cost(raw.get("gives")), "looks": raw.looks if raw.get("looks") is String else "potato", "wet": raw.get("wet") == true, "dark": raw.get("dark") == true}
	if raw.get("liking") in ["dry", "middle", "thirsty"]:
		out["liking"] = raw.liking
	if raw.has("days"):
		out["days"] = ModModel.num(raw.days, 0.40, 0.02, 30.0)
	return out



static func _fish(raw: Dictionary) -> Dictionary:
	var pair := func(key: String, a: float, b: float, high: float) -> Vector2:
		var v: Variant = raw.get(key)
		if v is Array and v.size() == 2:
			return Vector2(ModModel.num(v[0], a, 0.0, high), maxf(ModModel.num(v[1], b, 0.0, high), ModModel.num(v[0], a, 0.0, high) + 0.01))
		return Vector2(a, b)
	var colors: Array = raw.get("colors") if raw.get("colors") is Array else []
	var color := func(i: int, other: String) -> Color: return Color.from_string(str(colors[i]), Color(other)) if colors.size() > i else Color(other)
	var out := {
		"id": raw.id, "name": text(raw.get("name"), raw.id.capitalize(), 30),
		"depth": pair.call("depth", 2.0, 14.0, 250.0), "weight": pair.call("weight", 0.5, 3.0, 5000.0), "value": pair.call("value", 10.0, 30.0, 1_000_000.0),
		"count": int(ModModel.num(raw.get("count"), 8, 1, 40)), "school": raw.get("school") == true, "glow": raw.get("glow") == true, "cave": raw.get("cave") == true,
		"speed": ModModel.num(raw.get("speed"), 2.2, 0.3, 8.0), "strength": ModModel.num(raw.get("strength"), 0.8, 0.0, 3.0), "length": ModModel.num(raw.get("length"), 1.0, 0.1, 12.0),
		"top": color.call(0, "5fa8c9"), "belly": color.call(1, "e6f5f2"), "fin": color.call(2, "3f7fa8"), "body": int(ModModel.num(raw.get("body"), 1, 0, 6)),
	}
	out["stamina"] = ModModel.num(raw.get("stamina"), 1.0, 0.40, 1.60)
	var trick := str(raw.get("trick", ""))         # what it does on the line, borrowed from one of ours
	if BayTricks.has(trick) and trick not in LegendTricks.KINDS:
		out["trick"] = trick
	if raw.get("habits") is Array:
		var habits: Array = raw.habits.slice(0, 24).filter(func(habit: Variant) -> bool:
			return habit is String and habit in ["rest", "run", "left", "right", "dive", "sulk", "circle", "shake", "jump"])
		if not habits.is_empty():
			out["habits"] = habits
	if raw.get("model") is Array:
		out["model"] = raw.model
	return out


## Puts the game's own lists back and adds these mods on top.
func use(list: Array) -> void:
	var fish_were := FishDB.ids()
	Items.LIST = _plain.items.duplicate(true)
	Items.RECIPES = _plain.recipes.duplicate(true)
	Items.CROPS = _plain.crops.duplicate(true)
	Items.SEED_PRICES = _plain.seeds.duplicate(true)
	Pieces.LIST = _plain.pieces.duplicate(true)
	FishDB.LIST = _plain.fish.duplicate(true)
	active = list
	for mod: Dictionary in list:
		Items.LIST.merge(mod.items, true)
		Items.CROPS.merge(mod.crops, true)
		Items.SEED_PRICES.merge(mod.seeds, true)
		Pieces.LIST.merge(mod.pieces, true)
		for f: Dictionary in mod.fish:
			var at := FishDB.ids().find(f.id)
			if at >= 0:
				FishDB.LIST[at] = f
			else:
				FishDB.LIST.append(f)
	for mod: Dictionary in list:
		for rec: Dictionary in mod.recipes:
			if _makes_sense(rec):
				Items.RECIPES.append(StationJobs.from_mod(mod.id, rec))
	Items.add_bait_recipes()
	# Old numeric jobs still use the original order.
	Items.RECIPES.append_array(AnimalHome.RECIPES)
	# Append after the existing order so old mod queues keep their recipe numbers.
	Items.RECIPES.append(Cookbook.PAN_RECIPE)
	Items.RECIPES.append_array(FindData.RECIPES)
	Items.RECIPES.append_array(PetCatalogue.recipes())
	Items.RECIPES.append_array(Smores.RECIPES)
	Items.RECIPES.append_array(BeeWear.RECIPES)
	Items.RECIPES.append_array(SubFittings.recipes())
	Items.RECIPES.append_array(CafeData.RECIPES)
	Items.RECIPES.append_array(CoupleThings.RECIPES)
	Items.RECIPES.append_array(Present.RECIPES)
	Items.RECIPES.append_array(StockData.RECIPES)
	Items.RECIPES.append_array(PlayThings.RECIPES)
	Items.RECIPES.append_array(SnowThings.RECIPES)
	Items.RECIPES.append_array(ElectricData.RECIPES)
	StationJobs.index()
	# Drop anything that points at things that aren't there.
	for id: String in Items.LIST.keys():
		if Items.LIST[id].has("place") and not Pieces.LIST.has(Items.LIST[id].place):
			Items.LIST[id].erase("place")
	for id: String in Pieces.LIST.keys():
		for item: String in Pieces.LIST[id].cost.keys():
			if not Items.LIST.has(item):
				Pieces.LIST[id].cost.erase(item)
	for id: String in Items.SEED_PRICES.keys():
		if not Items.LIST.has(id):
			Items.SEED_PRICES.erase(id)
	for id: String in Items.CROPS.keys():
		for item: String in Items.CROPS[id].gives.keys():
			if not Items.LIST.has(item) and item != "glow_bait":
				Items.CROPS[id].gives.erase(item)
	PieceItems.install()                 # every piece is a thing in the pack, those from mods too
	Items._icons.clear()
	OwnDish.forget()
	Pieces._cache.clear()
	FishMesh._cache.clear()
	if fish_were != FishDB.ids():
		Save.remap_fish(fish_were)
	Save.remap_items()
	changed.emit()


func _makes_sense(rec: Dictionary) -> bool:
	if not Items.LIST.has(rec.gives) and not Items.TOOLS.has(rec.gives):
		return false
	for id: String in rec.cost:
		if not id.begins_with("fish:") and not Items.LIST.has(id):
			return false
	return rec.at in ["hand", "workbench"] or Pieces.LIST.has(rec.at)


## The mods we play with when we host: switched on, with what they need first.
func chosen(ids: Array) -> Array:
	var out: Array = []
	var add := func(id: String, again: Callable, depth: int) -> void:
		if found.has(id) and not out.has(found[id]) and depth < 20:
			for need: String in found[id].needs:
				again.call(need, again, depth + 1)
			if not out.has(found[id]):
				out.append(found[id])
	for id: String in (found.keys() if ids == ["*"] else ids):
		add.call(id, add, 0)
	return out


## What guests need to know: data only, never code or paths.
func for_guests() -> Array:
	return active.map(func(mod: Dictionary) -> Dictionary:
		var out := {}
		for key: String in ["id", "name", "version", "author", "about", "needs"] + PARTS:
			out[key] = mod[key]
		return _plainly(out))


## Colours and vectors back to what mod.json would say, so `clean` can check it.
static func _plainly(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		for key: Variant in v:
			out[key] = _plainly(v[key])
		if v.has("top") and v.has("belly"):
			out["colors"] = [v.top.to_html(false), v.belly.to_html(false), v.fin.to_html(false)]
		return out
	if v is Array:
		return v.map(_plainly)
	if v is Vector3:
		return [v.x, v.y, v.z]
	if v is Vector2:
		return [v.x, v.y]
	if v is Color:
		return "#" + v.to_html(false)
	return v


func from_host(list: Array) -> Array:
	var out: Array = []
	for raw: Variant in list.slice(0, 200):
		if raw is Dictionary:
			var mod := clean(raw)
			if not mod.is_empty():
				out.append(mod)
	return out


## Starts the scripts that belong on this side. Returns the running ones.
func start_code(which: String, parent: Node, world: World) -> Array:
	var out: Array = []
	if Updates.relaunching:
		return out
	for mod: Dictionary in active:
		if not mod.get("%s_code" % which, false):
			continue
		if which == "client" and not Save.mod_scripts.has(mod.id):
			continue
		var code := GDScript.new()
		code.source_code = FileAccess.get_file_as_string(mod.path.path_join("%s.gd" % which))
		code.resource_name = "%s/%s.gd" % [mod.id, which]
		if code.reload() != OK or not code.can_instantiate():
			push_error("%s/%s.gd doesn't compile" % [mod.id, which])
			continue
		var node: Variant = code.new()
		if node is not ModScript:
			push_error("%s/%s.gd has to start with: extends ModScript" % [mod.id, which])
			if node is Node:
				node.free()
			continue
		node.world = world
		node.mod = mod
		node.name = "Mod_" + mod.id
		parent.add_child(node)
		out.append(node)
	return out
