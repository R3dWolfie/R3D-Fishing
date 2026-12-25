class_name Legends
extends Node
## Six old ones, one of each in a world. Each has its place, its hour and the one thing it wants,
## and somebody on an island who has it nearly right. Whoever lands one shows it to everybody who
## is near, there's a picture of it, and it goes home again. After some days it's back, and it
## knows who it was. The host looks after them, src/fish/legend_tricks.gd is how they fight.

const ISLE := 90                 # an island nobody has: keeps traps, helpers, pets and boards away from them
const FIELDS := ["legends"]
const AWAY := 3                  # days until it's back
const NEAR := 62.0               # with somebody this close at its hour it's there
const SEES := 16.0               # and this far it sees a hook
const PARTY := 14.0              # who is this close is in the picture
const SNAP := 2.6                # seconds until the picture is taken
const TREATS := 100              # codes from here on are things to eat on a hook, see Baits

const ORDER := ["mother", "thief", "sunday", "mayor", "nobody", "kettle"]
## `when` and `where` are for the log, once you know. `ask` is there before. `turned` is said when
## it has had a look at the wrong thing.
const LIST := {
	"mother": {"where": "Off the end of the home pier", "when": "around sunrise", "wants": "bread", "ask": "Tuck on Bobbin Hill has measured something",
		"turned": "Something very big looked at your hook. It wants bread", "back": "Old Mother Sprat knows you now"},
	"thief": {"where": "Off Threadwind", "when": "in the afternoon", "wants": "the hat on your head", "ask": "Purl on Threadwind keeps losing hats",
		"turned": "Something looked at your head and went off again. You need a hat", "back": "The Hat Thief lifted a hat to you"},
	"sunday": {"where": "Off Wickwater", "when": "on the last day of the week", "wants": "a marshmallow", "ask": "Wicket on Wickwater rowed into something soft",
		"turned": "It sniffed at your hook and slept on. It wants a marshmallow", "back": "Sunday opened one eye and saw it was you"},
	"mayor": {"where": "Under the end of the home pier", "when": "around noon", "wants": "cake", "ask": "Marm on Kettle Bank is missing a cake",
		"turned": "Something under the pier smelled your hook. It wants cake", "back": "The Mayor remembers the cake"},
	"nobody": {"where": "Over the Ferry Flats", "when": "in the fog", "wants": "a moon moth", "ask": "Moth on Velvet Brim has seen nobody",
		"turned": "Your hook moved by itself. It wants a moon moth", "back": "Nobody waved at you"},
	"kettle": {"where": "At the Teacup, the warm spring south of home", "when": "before sunset", "wants": "kettle mint", "ask": "Marm on Kettle Bank wants her kettle back",
		"turned": "Something warm bumped your hook. It wants mint", "back": "The Kettle whistled when it saw you"},
}
## What the islanders know, by island. They've all seen something, and each has one thing wrong.
const SAID := {
	0: [["thief", "A fish has got my good hat. I was on the beach after lunch and it jumped."],
		["thief", "It only takes hats I made. Go out there in your own and you'll be fine."]],
	1: [["mayor", "I put a cake down on the end of your pier at noon and it was gone. It wasn't the gull. The gull comes at four."],
		["kettle", "My kettle's down in the Teacup. I can hear it whistle before supper."],
		["mayor", "There's something under your pier with a moustache. It's a walrus, I think. It's had two cakes."],
		["kettle", "It had mint in it when I lost it. If you get it on a line, don't pull hard. The handle's loose."]],
	2: [["sunday", "I rowed into a whale. It was asleep. I said sorry and it snored."],
		["sunday", "It was Sunday, I think. I had two marshmallows, and then I had one."]],
	3: [["nobody", "There was nobody out on the Ferry Flats in the fog. I saw him quite clearly."],
		["nobody", "Nobody took the moon moth off my hook. I've written down his shoes."]],
	4: [["mother", "There's a sprat off your pier as long as my boat. I measured it at sunrise. It's four inches."],
		["mother", "I threw it a crust and it brought two hundred little ones. I ran out of pencil."]],
}
## After every other fish, so older numbers stay. They're worth nothing at the shop.
const FISH := [
	{"id": "mother", "name": "Old Mother Sprat", "weight": Vector2(118, 164), "speed": 2.4, "strength": 1.55, "stamina": 1.70, "length": 4.2,
		"habits": ["left", "right", "run", "circle", "jump"], "top": Color("5d93b4"), "belly": Color("eef3ec"), "fin": Color("44708f")},
	{"id": "thief", "name": "The Hat Thief", "weight": Vector2(17, 26), "speed": 3.2, "strength": 1.5, "stamina": 2.00, "length": 1.75,
		"habits": ["run", "left", "right", "circle", "jump"], "top": Color("6a5a86"), "belly": Color("f0dcc2"), "fin": Color("c9705a")},
	{"id": "sunday", "name": "Sunday", "weight": Vector2(52, 78), "speed": 0.9, "strength": 1.2, "stamina": 1.0, "length": 3.1,
		"habits": ["rest"], "top": Color("8b9ccf"), "belly": Color("f4eadb"), "fin": Color("6f7db4")},
	{"id": "mayor", "name": "The Mayor", "weight": Vector2(44, 61), "speed": 1.8, "strength": 1.6, "stamina": 2.00, "length": 1.9,
		"habits": ["rest", "circle", "sulk", "right", "jump"], "top": Color("f0a52c"), "belly": Color("fff0b8"), "fin": Color("e0662c"), "sway": 0.05, "flap": 0.3},
	{"id": "nobody", "name": "Nobody", "weight": Vector2(20, 31), "speed": 2.8, "strength": 1.5, "stamina": 1.90, "length": 1.7,
		"habits": ["run", "left", "right", "circle", "dive"], "top": Color("cfe6ea"), "belly": Color("eef8f8"), "fin": Color("bcd8de")},
	{"id": "kettle", "name": "The Kettle", "weight": Vector2(33, 47), "speed": 2.1, "strength": 1.6, "stamina": 1.70, "length": 1.95,
		"habits": ["rest", "circle", "run", "shake", "left"], "top": Color("c4703a"), "belly": Color("efb27a"), "fin": Color("7a4a3c")},
]
## What a hook takes that isn't a lure. Several kinds of cake are all cake.
const SWEET := ["marshmallow", "toasted_marshmallow"]
const MINT := "kettle_mint"

const CLOTHES := {
	"sprat_row": {"name": "Row of tin sprats", "slot": "back", "trophy": "old_mother", "dye": 13},
	"three_hats": {"name": "Three hats", "slot": "hat", "trophy": "old_thief", "dye": 1},
	"nightcap": {"name": "Nightcap", "slot": "hat", "trophy": "old_sunday", "dye": 13},
	"mayor_chain": {"name": "Mayor's chain", "slot": "neck", "trophy": "old_mayor", "dye": 10},
	"nobody_hat": {"name": "Nobody's hat", "slot": "hat", "trophy": "old_nobody", "dye": 1},
	"oven_gloves": {"name": "Oven gloves", "slot": "hands", "trophy": "old_kettle", "dye": 1},
}
const TROPHIES := {
	"old_mother": {"name": "The whole family", "about": "Land Old Mother Sprat", "count": "legend:mother", "goal": 1},
	"old_thief": {"name": "That one's mine", "about": "Land the Hat Thief", "count": "legend:thief", "goal": 1},
	"old_sunday": {"name": "Shh", "about": "Land Sunday without waking it", "count": "legend:sunday", "goal": 1},
	"old_mayor": {"name": "Room for cake", "about": "Land the Mayor", "count": "legend:mayor", "goal": 1},
	"old_nobody": {"name": "Nobody there", "about": "Land Nobody", "count": "legend:nobody", "goal": 1},
	"old_kettle": {"name": "Tea's ready", "about": "Land the Kettle", "count": "legend:kettle", "goal": 1},
}

var shoal: Shoal
var _state := {}                 # host: id -> {"times", "back", "who": {token: times}}
var _here := {}                  # host: id -> its fish
var _rest := {}                  # host: id -> no bites until then
var _seen := {}                  # host: id -> {peer: seconds it has looked at their hook}
var _told := {}                  # host: "id:peer" -> the day they were told what it wants
var _hats := {}                  # host: token -> [hat, dye, day] that the thief has
var _greeted := {}               # host: id -> who it has said hello to on this visit
var _left := 0.0
var _spots := {}                 # isle -> [its middle, the open water beside it]


static func index(id: String) -> int:
	return ORDER.find(id)


static func id_of(kind: int) -> String:
	return str(FishDB.get_species(kind).get("legend", "")) if kind >= 0 and kind < FishDB.LIST.size() else ""


static func species(id: String) -> int:
	return FishDB.ids().find("old_" + id)


static func install_fish() -> void:
	if species("mother") >= 0:
		return
	for i in FISH.size():
		var f: Dictionary = FISH[i].duplicate(true)
		f["legend"] = f.id
		f["trick"] = f.id
		f["id"] = "old_" + str(f.id)
		f.merge({"depth": Vector2(1, 60), "count": 0, "school": false, "glow": false, "value": Vector2.ZERO, "isle": ISLE + i})
		FishDB.LIST.append(f)


# ------------------------------------------------------------------ their hour, place and bait

## Is it out just now, going by the clock and the weather?
static func hour(id: String, now := Clock.now) -> bool:
	var part := fposmod(now / Clock.DAY, 1.0)
	match id:
		"mother": return part < 0.18
		"thief": return part > 0.36 and part < 0.62
		"sunday": return Seasons.day_in(floori(now / Clock.DAY) + 1) == Seasons.LENGTH and part < Clock.NIGHT_AT
		"mayor": return part > 0.24 and part < 0.48
		"nobody":
			# In a world without weather there is no fog, and it comes out early instead.
			return part < 0.14 if Rules.much("rain") < 0.5 else Seasons.fog_bank(now, Rules.much("rain")) > 0.25
		"kettle": return part > 0.46 and part < Clock.NIGHT_AT
	return false


## Where it's to be found, on the water.
func home(id: String) -> Vector3:
	if _spots.has(id):
		return _spots[id]            # a test has asked it over
	match id:
		"mother": return Vector3(-7.0, -2.2, -73.0)
		"mayor": return Vector3(3.6, -2.0, -59.0)
		"kettle": return Vector3(44.0, -2.4, 74.0)
		"nobody": return Vector3(-150.0, -2.5, -262.0)
	return _off_isle(0 if id == "thief" else 2, id == "sunday")


## Open water beside an island, on the side towards home. Where there's no such island, off the pier.
func _off_isle(isle: int, calm: bool) -> Vector3:
	var world := shoal.world
	var middle := world.isles.land.center(isle)
	if not middle.is_finite():
		return Vector3(-34.0 if calm else -26.0, -1.6, -56.0)
	if _spots.get(isle, [Vector2.INF])[0] == middle:
		return _spots[isle][1]
	var best := Vector3.INF
	var to_home := atan2(-middle.y, -middle.x)
	for step in 24:
		var turn := (step + 1) / 2 * 0.26 * (1.0 if step % 2 else -1.0)
		for far: float in [32.0, 36.0, 40.0, 45.0]:
			var at := middle + Vector2.from_angle(to_home + turn) * far
			if not best.is_finite() and -world.terrain.height(at.x, at.y) > 3.4:
				best = Vector3(at.x, -0.9 if calm else -1.6, at.y)
	if not best.is_finite():
		best = Vector3(middle.x, -1.6, middle.y) + Vector3(-middle.x, 0, -middle.y).normalized() * 48.0
	_spots[isle] = [middle, best]
	return best


static func is_treat(item: String) -> bool:
	return not treat_for(item).is_empty()


## Which of them would come for this. Lures count too.
static func treat_for(item: String) -> String:
	if item == "bread_bead" or item.begins_with("slice_bread_loaf_") or item.begins_with("slice_potato_bread_"):
		return "mother"
	if item in SWEET:
		return "sunday"
	if item == MINT:
		return "kettle"
	if item == "moon_moth":
		return "nobody"
	if item.begins_with("slice_") and item.length() > 8 and Baking.BAKES.get(item.trim_prefix("slice_").left(-2), {}).get("tin", "") == "cake":
		return "mayor"
	return ""


## Everything to eat there is for them, in a fixed order, so a number says which one is on a hook.
static var _edible: Array = []

static func edible() -> Array:
	if _edible.is_empty():
		_edible = [MINT] + SWEET
		for bake: String in Baking.BAKES:
			for stars in range(1, 4):
				var id := Baking.slice_item(bake, stars)
				if is_treat(id):
					_edible.append(id)
	return _edible


func _hat_of(p: Player) -> Array:
	var look: Dictionary = Save.look_of_me if p.local else Net.character_of(Net.roster.get(p.id, {}))
	return look.get("wear", {}).get("hat", [])


static func _token(peer: int) -> String:
	return str(Net.people.get(peer, {}).get("token", "me"))


func _fits(id: String, p: Player) -> bool:
	if id == "thief":
		return _hats.has(_token(p.id)) or not _hat_of(p).is_empty()
	return treat_for(Baits.item(p.fishing_bait)) == id


# ------------------------------------------------------------------ on the host

func reset() -> void:
	for all: Dictionary in [_state, _here, _rest, _seen, _told, _hats, _greeted, _spots]:
		all.clear()


func save_state() -> Dictionary:
	return {"old": _state.duplicate(true), "hats": _hats.duplicate(true)}


func load_state(raw: Variant) -> void:
	reset()
	if raw is not Dictionary:
		return
	var old: Variant = raw.get("old")
	for id: String in ORDER if old is Dictionary else []:
		var row: Variant = old.get(id)
		if row is not Dictionary:
			continue
		var who := {}
		if row.get("who") is Dictionary:
			for token: Variant in row.who:
				if token is String and token.length() <= 80 and row.who[token] is int:
					who[token] = clampi(row.who[token], 0, 9999)
		_state[id] = {"times": clampi(int(row.get("times", 0)), 0, 99999), "back": clampi(int(row.get("back", 0)), 0, 10_000_000), "who": who}
	if raw.get("hats") is Dictionary:
		for token: Variant in raw.hats:
			var hat: Variant = raw.hats[token]
			if token is String and hat is Array and hat.size() == 3 and hat[0] is String and Wardrobe.CLOTHES.has(hat[0]):
				_hats[token] = [hat[0], int(hat[1]), int(hat[2])]


func _of(id: String) -> Dictionary:
	return _state.get_or_add(id, {"times": 0, "back": 0, "who": {}})


## Out, and not still on its way back from last time.
func about(id: String) -> bool:
	return hour(id) and Clock.day() >= int(_of(id).back)


func fish_of(id: String) -> Shoal.Fish:
	return shoal.fish.get(int(_here.get(id, -1)))


func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	_left -= delta
	if _left > 0.0:
		return
	_left = 0.5
	for id: String in ORDER:
		_mind(id)
	for token: String in _hats.keys():
		if Clock.day() > int(_hats[token][2]):
			_hats.erase(token)           # it lay on the beach this morning


func _somebody(at: Vector3, reach: float) -> bool:
	for p: Player in shoal.world.players.values():
		if Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < reach:
			return true
	return false


func _mind(id: String) -> void:
	var f := fish_of(id)
	if f == null:
		if about(id) and _somebody(home(id), NEAR):
			_come(id)
		return
	match f.mode:
		Shoal.Mode.SWIM:
			if not about(id) or not _somebody(home(id), NEAR + 24.0):
				shoal._gone(f)
				_here.erase(id)
				return
			_look_about(id, f)
		Shoal.Mode.FLEE:
			_rest[id] = Clock.now + 9.0


func _come(id: String) -> void:
	var f := Shoal.Fish.new()
	var kind := species(id)
	var range_: Vector2 = FishDB.get_species(kind).weight
	f.id = shoal._next_id
	shoal._next_id = shoal._next_id % 65000 + 1
	f.species = kind
	f.weight = snappedf(lerpf(range_.x, range_.y, shoal.rng.randf()), 0.1)
	f.home = home(id)
	f.pos = f.home
	f.goal = f.home
	f.isle = ISLE + index(id)
	shoal.fish[f.id] = f
	_here[id] = f.id
	_seen[id] = {}
	_greeted[id] = []
	_rest[id] = Clock.now + 1.5
	shoal._spawn.rpc(f.id, kind, f.weight, f.pos)


## Whose hook is near, and is the right thing on it?
func _look_about(id: String, f: Shoal.Fish) -> void:
	for p: Player in shoal.world.players.values():
		var token := _token(p.id)
		if Vector2(p.global_position.x - f.pos.x, p.global_position.z - f.pos.z).length() < 24.0 and int(_of(id).who.get(token, 0)) > 0 and p.id not in _greeted[id]:
			_greeted[id].append(p.id)
			_hello.rpc(f.id, p.id, index(id))
		if p.line != Player.Line.OUT or Vector2(p.hook.x - f.pos.x, p.hook.z - f.pos.z).length() > SEES:
			_seen[id].erase(p.id)
			continue
		if Clock.now < float(_rest.get(id, 0.0)) or not shoal._valid_hook(p):
			continue
		var waited := float(_seen[id].get(p.id, 0.0)) + 0.5
		_seen[id][p.id] = waited
		if not _fits(id, p):
			var key := "%s:%d" % [id, p.id]
			if waited > 5.0 and _told.get(key, 0) != Clock.day():
				_told[key] = Clock.day()
				_turned.rpc_id(p.id, index(id))
		elif id == "thief" and not _hats.has(token):
			if waited > 2.5:
				# First the hat.
				var hat := _hat_of(p)
				_hats[token] = [str(hat[0]), int(hat[1]), Clock.day()]
				_rest[id] = Clock.now + 5.0
				_seen[id][p.id] = 0.0
				_snatch.rpc(f.id, p.id, str(hat[0]), int(hat[1]))
		elif waited > 3.0:
			_bite(f, p)
			return


## The others make room, and it comes for the hook.
func _bite(f: Shoal.Fish, p: Player) -> void:
	for other: Shoal.Fish in shoal.fish.values():
		if other.peer == p.id and other != f:
			if other.mode == Shoal.Mode.HOOKED:
				return
			if other.mode == Shoal.Mode.BITE:
				shoal._lost.rpc_id(p.id, other.id)
			shoal._flee(other, p.hook)
	f.mode = Shoal.Mode.LURED
	f.peer = p.id
	f.timer = 16.0
	f.look = 1.1
	f.side = 1.0
	f.bite_rate = 1.0
	f.contest_bait = 0


## Landed. Everybody near gets a look at it and a picture, and it goes home.
func landed(f: Shoal.Fish, peer: int) -> void:
	var id := id_of(f.species)
	var row := _of(id)
	var token := _token(peer)
	row.times = int(row.times) + 1
	row.who[token] = int(row.who.get(token, 0)) + 1
	row.back = Clock.day() + AWAY
	var angler: Player = shoal.world.players.get(peer)
	var near: Array[int] = [peer]
	for p: Player in shoal.world.players.values():
		if p.id != peer and angler != null and Together.where(p).distance_to(Together.where(angler)) < PARTY and not p.frozen:
			near.append(p.id)
	var hat: Array = _hats.get(token, []) if id == "thief" else []
	if id == "thief":
		_hats.erase(token)
	_here.erase(id)
	shoal.tricks.ended(f)
	if f.landing_pass > 0:
		shoal._net_pass.rpc(f.peer, f.id, 0.0)
	_shown.rpc(f.id, index(id), peer, f.weight, f.pos, _photo(id, near), near, hat.slice(0, 2))
	shoal._gone(f)
	shoal.world.bay.fish += 1


## Who stands there, side by side, with it behind them.
func _photo(id: String, near: Array[int]) -> String:
	var people: Array = []
	var many := mini(near.size(), PictureBox.PEOPLE)
	for i in many:
		var p: Player = shoal.world.players.get(near[i])
		if p == null:
			continue
		var look: Dictionary = Save.look_of_me if p.local else Net.character_of(Net.roster.get(p.id, {}))
		var aside := i - (many - 1) * 0.5
		people.append({"name": Net.name_of(p.id), "look": look, "x": aside * 0.95, "y": 0.0, "z": 3.1 + 0.35 * (i % 2), "turn": 0.16 * aside,
			"act": Gestures.CHEER if i == 0 else Gestures.WAVE, "nod": 0.05})
	return PictureBox.pack({"who": people, "day": Clock.day(), "part": Clock.part(), "season": Seasons.of(Clock.day()), "back": PhotoBooth.DECK, "old": index(id) + 1})


# ------------------------------------------------------------------ everyone

@rpc("authority", "reliable", "call_local")
func _hello(fish: int, peer: int, which: int) -> void:
	var v: FishView = shoal.views.get(fish)
	if v != null and v.old != null:
		v.old.greet(shoal.world.players.get(peer))
	if peer == Net.my_id() and which >= 0 and which < ORDER.size():
		shoal.world.together.noted.emit(LIST[ORDER[which]].back)


@rpc("authority", "reliable", "call_local")
func _turned(which: int) -> void:
	if which >= 0 and which < ORDER.size():
		shoal.world.together.noted.emit(LIST[ORDER[which]].turned)


## Out of the water, over somebody's head, and the hat is gone.
@rpc("authority", "reliable", "call_local")
func _snatch(fish: int, peer: int, hat: String, dye: int) -> void:
	var v: FishView = shoal.views.get(fish)
	var p: Player = shoal.world.players.get(peer)
	if v != null and v.old != null and p != null:
		v.old.snatch(p)
	if peer != Net.my_id() or not Wardrobe.CLOTHES.has(hat):
		return
	Save.legends.hat = [hat, dye, Clock.day()]
	Save.touch()
	await get_tree().create_timer(LegendBody.STEAL * 0.5).timeout
	if not Net.active or not has_hat(hat):
		return
	var look := Save.look_of_me.duplicate(true)
	look.wear.erase("hat")
	Save.set_look(look)
	Save.touch()
	if shoal.world.me != null:
		shoal.world.me.kick.x += 0.12
	shoal.world.together.noted.emit("It took your %s. Fish for it" % str(Wardrobe.CLOTHES[hat].name).to_lower())


## While the thief has it nobody can put it on.
static func has_hat(id: String) -> bool:
	var hat: Array = Save.legends.get("hat", [])
	return hat.size() == 3 and hat[0] == id


static func _hat_home() -> void:
	var hat: Array = Save.legends.get("hat", [])
	if hat.size() != 3:
		return
	Save.legends.hat = []
	var look := Save.look_of_me.duplicate(true)
	if not look.wear.has("hat") and Wardrobe.CLOTHES.has(hat[0]):
		look.wear["hat"] = [hat[0], hat[1]]
		Save.set_look(look)
	Save.touch()


## Never gone for good: a hat it kept is on the beach the next morning.
func _process(_delta: float) -> void:
	if Net.active and shoal.world.me != null and Save.legends.get("hat", []).size() == 3 and Clock.day() != int(Save.legends.hat[2]):
		_hat_home()
		shoal.world.together.noted.emit("Your hat was on the beach this morning. It's wet")


@rpc("authority", "reliable", "call_local")
func _shown(fish: int, which: int, peer: int, weight: float, at: Vector3, photo: String, near: Array, hat: Array) -> void:
	if which < 0 or which >= ORDER.size() or not is_finite(weight) or not at.is_finite():
		return
	var id: String = ORDER[which]
	var world := shoal.world
	var who: Player = world.players.get(peer)
	if who != null and not Net.dedicated:
		var show := LegendShow.new()
		show.id = id
		show.who = who
		show.weight = weight
		show.from = at
		show.hat = hat
		show.snaps = near.has(Net.my_id())
		shoal.add_child(show)
	if world.me == null:
		return
	if peer == Net.my_id():
		var a := world.me.angler
		if a.fish == fish or a.state == Angler.State.FIGHT:
			a.landed()
		_mine(id, weight)
	else:
		var helped: bool = world.together.landing.helpers.get(peer, []).has(Net.my_id())
		world.together.told.emit("%s landed %s, %s" % ["You and " + Net.name_of(peer) if helped else Net.name_of(peer), title_of(id), Hud.kilos(weight)])
	if near.has(Net.my_id()) and not PictureBox.unpack(photo).is_empty():
		get_tree().create_timer(SNAP + 0.6, true, true).timeout.connect(func() -> void:
			if Net.active and world.me != null:
				world.together.pictures.give(photo))


static func title_of(id: String) -> String:
	var name_: String = FishDB.get_species(species(id)).name
	return "the " + name_.trim_prefix("The ") if name_.begins_with("The ") else name_


## In the log, with what it gives the first time.
func _mine(id: String, weight: float) -> void:
	var key := str(species(id))
	var row: Dictionary = Save.log_book.get_or_add(key, {"count": 0, "best": 0.0})
	row.count += 1
	row.best = maxf(row.best, weight)
	Save.tally_up("legend:" + id)
	if id == "thief":
		_hat_home()
	Save.store()
	shoal.world.together.noted.emit("%s, %s. It has to go home in a moment" % [FishDB.get_species(species(id)).name, Hud.kilos(weight)])


static func tidy(raw: Variant) -> Dictionary:
	var out := {"hat": []}
	if raw is Dictionary and raw.get("hat") is Array and raw.hat.size() == 3:
		var hat: Array = raw.hat
		if hat[0] is String and (hat[1] is int or hat[1] is float) and (hat[2] is int or hat[2] is float) and is_finite(float(hat[1])) and is_finite(float(hat[2])):
			out.hat = [hat[0], int(hat[1]), int(hat[2])]
	return out


# ------------------------------------------------------------------ words for the log and the bait page

## One of those a day, for whoever hasn't had that fish yet. `seen` is what they've been told.
func rumour(peer: int, isle: int, seen: Dictionary) -> String:
	var key := "old_%d" % isle
	if not SAID.has(isle) or seen.get(key, [0, 0])[0] == Clock.day():
		return ""
	var token := _token(peer)
	var next: int = seen.get(key, [0, 0])[1]
	for i in SAID[isle].size():
		var row: Array = SAID[isle][(next + i) % SAID[isle].size()]
		if int(_of(row[0]).who.get(token, 0)) == 0:
			seen[key] = [Clock.day(), next + i + 1]
			return row[1]
	return ""


## Before you've landed it: who to ask. After: all of it.
static func log_line(kind: int) -> String:
	var row: Dictionary = LIST[id_of(kind)]
	if not Save.log_book.has(str(kind)):
		return row.ask
	return "%s\n%s, and it wants %s" % [row.where, str(row.when)[0].to_upper() + str(row.when).substr(1), row.wants]


## What's in the pack that one of them would come for, at most this many, the likeliest first.
static func treats(most: int) -> Array:
	var out: Array = []
	for item: String in edible():
		if Save.count(item) > 0 and not out.any(func(other: String) -> bool: return treat_for(other) == treat_for(item)):
			out.append(item)
	out.sort_custom(func(a: String, b: String) -> bool: return hour(treat_for(a)) and not hour(treat_for(b)))
	return out.slice(0, most)
