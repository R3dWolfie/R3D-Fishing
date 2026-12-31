class_name Cosy
extends RefCounted
## Eight comforts make a room cosy. A night in a cosy room brings a dream about something in it, see
## Dreams, and you're cosy for a while: slower to get hungry and thirsty, and what a meal does for you
## lasts longer. Each computer works it out from the pieces it already has, so nothing new goes over the network.

const BUFF := "rested"
const FIRST := 0.25                # share of a day you stay cosy for the very first comfort: till noon, or a first house is worth a minute
const PER_COMFORT := 0.07          # and how much more for each of them
const SLOWER := 0.6                # hunger and thirst while cosy
const LONGER := 1.5                # what you eat, while cosy
const REFRESH := 900               # ms a bed's answer is kept while you look at it
const COMFORTS := ["light", "seat", "table", "fire", "soft", "walls", "green", "keepsake"]
const WANTS := {
	"light": "a lamp",
	"seat": "somewhere to sit",
	"table": "a table",
	"fire": "a fire or a stove",
	"soft": "a rug or a patterned floor",
	"walls": "something on the walls",
	"green": "a plant or flowers",
	"keepsake": "something you love on show",
}
## On the Willow nothing hangs on the walls, so a window does instead.
const WANTS_ABOARD := {"walls": "a window"}
const LIGHTS := NeighbourRoom.LIGHTS + [CafeData.LANTERN, WinterTree.KIND, CosyCorner.LIGHTS]
const TABLES := ["cove_table", "table", "dinner_table", CafeLoft.TABLE, "cushion_table", "shell_table", "kitchen"]
const FIRES := ["fireplace", "stove", KitchenRules.LONG, DeepData.KETTLE, SeaPower.BASKET, CosyCorner.TEA]
const SOFT := ["rug", GrandData.RUG, "cushion_table", "deck_rug", "floor_cushions", CosyCorner.NEST]
const WALL_THINGS := ["picture_small", "picture_medium", "picture_large", "round_mirror", "wall_plant",
	"long_curtains", "curtains", "coat_rack", "book_ledge", "wall_shelf", "tall_clock", "bunting", "sign", CosyCorner.CLOCK, CosyCorner.WREATH]
const GREEN := NeighbourRoom.PLANTS + ["wall_plant", "grow_shelf", WinterTree.KIND]
const KEEPSAKES := ["trophy", "tank", "aquarium", "figurine", "bookshelf", "book_ledge", "plush", "tugboat",
	"music_box", "sea_glass_chime", "keepsake_shelf", CafeData.TANK, CosyCorner.RECORDS, CosyCorner.BOTTLE, NightGlobe.KIND]
const WINDOWS := ["window", "round_window", "glass_wall"]
## What NeighbourRoom says when the space around a bed isn't a room yet.
const OPEN := ["The room needs a floor", "It needs a roof over the bed", "A wall is missing around the room", "The room needs a roof"]

static var _rooms: NeighbourRoom
static var _seen := {}             # bed id -> [ticks, answer]


## The comforts these pieces give. Some only count with something in them.
static func given(kind: String, data: Dictionary) -> Array:
	var out := []
	var info: Dictionary = Pieces.LIST.get(kind, {})
	if kind in LIGHTS:
		out.append("light")
	if info.has("seat"):
		out.append("seat")
	if kind in TABLES:
		out.append("table")
	if kind in FIRES:
		out.append("fire")
	if kind in SOFT:
		out.append("soft")
	if kind in WALL_THINGS or kind.begins_with(NeighbourPeople.PORTRAIT) or NightCards.hangs(kind):
		out.append("walls")
	if kind in GREEN:
		out.append("green")
	if CafeTokens.has(kind) or kind in KEEPSAKES and _shows(kind, data):
		out.append("keepsake")
	return out


static func _shows(kind: String, data: Dictionary) -> bool:
	match kind:
		"trophy", "tank":
			return int(data.get("species", -1)) >= 0
		"aquarium":
			return not data.get("fish", []).is_empty()
		"keepsake_shelf":
			return Keepsakes.count(data) > 0
	return true


## {"room": false} when the bed isn't inside walls and a roof, else what it has and wants.
static func of_bed(base: Base, bed: Base.Piece) -> Dictionary:
	var seen: Array = _seen.get(bed.id, [])
	if not seen.is_empty() and Time.get_ticks_msec() - int(seen[0]) < REFRESH:
		return seen[1]
	if _rooms == null or _rooms.base != base:
		_rooms = NeighbourRoom.new()
		_rooms.base = base
	_rooms.dirty = true
	_rooms.index()
	var room := _rooms._inside(NeighbourRoom.cell_at(bed.pos))
	var answer := {"room": room.why not in OPEN, "have": {}}
	if answer.room:
		if bed.pos.y < 0.0 and base.world != null and base.world.springs.warms(bed.pos):
			answer.have["fire"] = true         # a warm spring by the wall does what a stove does
		for cell: Vector3i in room.cells:
			for p: Base.Piece in _rooms.free.get(cell, []):
				for comfort: String in given(p.kind, p.data):
					answer.have[comfort] = true
			for slot in 2:
				var deck := base.piece_in(Base.key(cell, slot))
				if deck != null and RoomFinishes.floor_face(deck, 0) and RoomFinishes.on_face(deck, 0).x > 0:
					answer.have["soft"] = true
			for d in 4:
				var wall := _rooms.edge(cell, d)
				if wall != null and (RoomFinishes.on_face(wall, 0).x > 0 or RoomFinishes.on_face(wall, 1).x > 0 or int(wall.data.get("paint", -1)) >= 0):
					answer.have["walls"] = true
			if base.is_pod(cell):
				answer.have["walls"] = true              # who needs pictures with fish going by
				answer["pod"] = true
	if ReefHome.tier(Pieces.cell_of(bed.pos + Vector3.UP * 0.2).y) == 2 or base.reef.on_sparks(base.slots.get(Base.key(Pieces.cell_of(bed.pos + Vector3.UP * 0.2), 1), 0)):
		answer.have["fire"] = true                   # warm stones in the walls, or sparks to heat them
	_seen[bed.id] = [Time.get_ticks_msec(), answer]
	return answer


## A bed on the Willow: everything on board within a few steps of it.
static func of_cabin(cabin: Cabin, bed: Cabin.Room) -> Dictionary:
	var answer := {"room": cabin.roofed(bed.pos + Vector3.UP * 0.4), "have": {}, "aboard": true}
	if not answer.room:
		return answer
	if cabin.plan.round:
		answer.have["walls"] = true              # the Coconut has windows all round
	for room: Cabin.Room in cabin.rooms.values():
		if Vector2(room.pos.x - bed.pos.x, room.pos.z - bed.pos.z).length() > 3.4:
			continue
		for comfort: String in given(room.kind, room.data):
			answer.have[comfort] = true
		if room.kind in WINDOWS:
			answer.have["walls"] = true
	return answer


static var morning := ""           # what the last night was good for, said under the new day


static func forget() -> void:
	_seen.clear()


static func count(answer: Dictionary) -> int:
	return answer.have.size() if answer.room else 0


## The second line under a bed: how cosy, and the one thing that would help most.
static func line(answer: Dictionary) -> String:
	if not answer.room:
		return "Walls and a roof around the bed make it cosy"
	var n := count(answer)
	if n >= COMFORTS.size():
		return "Cosy %d of %d. Good for the best dreams" % [n, n]
	for comfort: String in COMFORTS:
		if not answer.have.has(comfort):
			var want: String = WANTS_ABOARD.get(comfort, WANTS[comfort]) if answer.get("aboard", false) else WANTS[comfort]
			return "Cosy %d of %d. It wants %s" % [n, COMFORTS.size(), want]
	return ""


static func lasts(comforts: float) -> float:
	return Clock.DAY * (FIRST + PER_COMFORT * comforts)


## After a night in bed: a dream, and cosy for longer the cosier the room was.
static func woke(player: Player) -> void:
	morning = ""
	if player == null or not player.local or not player.asleep:
		return
	var answer := _slept_in(player)
	var n := count(answer)
	if n <= 0:
		return
	var seconds := lasts(n)
	Save.buffs[BUFF] = maxf(float(Save.buffs.get(BUFF, 0.0)), seconds)
	morning = "%s\nCosy %d of %d, what you eat lasts half again as long" % [Dreams.pick(answer), n, COMFORTS.size()]


static func _slept_in(player: Player) -> Dictionary:
	var ship := player.world.shipyard.aboard(player.id)
	if ship != null and ship.cabin != null and player.has_meta("willow_bed"):
		var bed: Cabin.Room = ship.cabin.rooms.get(player.get_meta("willow_bed", 0))
		if bed != null and bed.kind == "bed":
			return of_cabin(ship.cabin, bed)
	var p: Base.Piece = player.world.base.pieces.get(player.bed_id)
	if p == null or not Bedding.is_bed(p.kind) or player.global_position.distance_to(p.pos) > 3.0:
		return {"room": false, "have": {}}
	_seen.erase(p.id)
	return of_bed(player.world.base, p)


## Hunger and thirst while cosy.
static func pace() -> float:
	return SLOWER if Save.buffs.has(BUFF) else 1.0


## How long a meal's gift lasts for you right now.
static func meal_seconds(seconds: float) -> float:
	return seconds * (LONGER if Save.buffs.has(BUFF) else 1.0)


## What a meal says about itself, with the minutes it lasts for somebody cosy.
static func on_food(about: String, info: Dictionary) -> String:
	if not info.has("buff") or not Save.buffs.has(BUFF):
		return about
	var seconds := float(info.get("buff_seconds", Items.BUFF_SECONDS))
	var usual := "for %d min" % maxi(1, roundi(seconds / 60.0))
	if usual in about:
		return about.replace(usual, "for %d min (cosy)" % roundi(meal_seconds(seconds) / 60.0))
	return about + ". Longer while you're cosy"


## Words for what the tall clock's hands say: its hour hand stands at six at sunrise.
static func clock_words(part: float) -> String:
	var minutes := roundi(fposmod(6.0 + part * 24.0, 24.0) * 12.0) * 5
	var hour := (minutes / 60) % 24
	var past := minutes % 60
	var shown := hour if past <= 30 else (hour + 1) % 24
	if past == 0 and hour == 12:
		return "Noon"
	if past == 0 and hour == 0:
		return "Midnight"
	var names := ["twelve", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven"]
	var words: String = names[shown % 12]
	match past:
		0: words += " o'clock"
		15: words = "quarter past " + words
		30: words = "half past " + words
		45: words = "quarter to " + words
		_:
			var steps := ["five", "ten", "", "twenty", "twenty-five"]
			words = ("%s past %s" if past < 30 else "%s to %s") % [steps[(past if past < 30 else 60 - past) / 5 - 1], words]
	var when := "at night"
	if hour >= 5 and hour < 12:
		when = "in the morning"
	elif hour >= 12 and hour < 17:
		when = "in the afternoon"
	elif hour >= 17 and hour < 21:
		when = "in the evening"
	return words[0].to_upper() + words.substr(1) + " " + when


# ------------------------------------------------------------------ build menu words

## What each home piece is for, where the build menu had nothing to say.
const ABOUT := {
	"floor": "Boards to stand on, on legs over the water. Hold the button to lay a row",
	"rail": "Keeps you from falling in. Hold the button to do a whole side",
	"roof": "Finds its own slope and joins the next one. Paint it any flower colour",
	"round_window": "A window in a brass ring",
	"glass_wall": "A whole wall of glass",
	"half_wall": "Waist high. Small things stand on top",
	"gate": "E opens and closes it",
	"glass_floor": "Look down through your floor",
	"skylight": "A roof that lets the sky in",
	"ramp": "Like stairs, but smooth",
	"lamp": "A warm light. E puts it out",
	"table": "Small things stand on it: pots, vases, candles",
	"stool": "A little seat. E to sit",
	"fireplace": "E lights it. Warms the whole room",
	"sofa": "A soft seat. E to sit",
	"tall_clock": "Look at it to hear the time",
	"kitchen": "A counter with a sink. Small things stand on top",
	"wall_lantern": "Stands against a wall. E lights it",
	"wall_shelf": "Stands against a wall. Small things go on it",
	"curtains": "Stand them against a wall. They move in the breeze",
	"picture_small": "Hang it on a wall. E changes the picture",
	"picture_medium": "Hang it on a wall. E changes the picture",
	"picture_large": "Hang it on a wall. E changes the picture",
	"round_mirror": "Hang it on a wall",
	"wall_plant": "A plant to hang on a wall",
	"long_curtains": "Hang them over a window or a glass wall",
	"paper_lamp": "Aim up at a ceiling. E puts it out",
	"room_screen": "Makes a corner of its own",
	"cushion_table": "A low table with cushions. E to sit",
	"window_seat": "Goes under a window. E to sit",
	"coat_rack": "Hang it on a wall. E shows the clothes you wear",
	"book_ledge": "A metre of books for a wall",
	Keepsakes.KIND: "Six turning plates for things you found or grew. E on a plate shows one",
	"sea_glass_chime": "Rings softly in the breeze",
	"tide_stool": "A driftwood seat. E to sit",
	"shell_table": "Small things stand on it",
	"hammock": "E to lie down and sway",
	"porch_swing": "E to sit and swing",
	"wind_chime": "Rings in the wind",
	"parasol": "Shade over a deck chair. E opens and closes it",
	"deck_chair": "E to sit in the sun",
	"hot_tub": "E to sit in the warm water",
	"bird_house": "Birds come and go",
	"rose_trellis": "Roses on a frame",
	"garden_light": "A little mushroom light for a path",
	"stepping_stones": "A path across the grass",
	"frog_pond": "A frog lives here",
}
## Added to what the bed already says.
const MORE := {"bed": "In a cosy room you have good dreams, and food lasts longer", Bedding.TWO: "In a cosy room you have good dreams"}


## Pieces merged in from a const list are read-only, so each gets its own copy.
static func add_about(list: Dictionary) -> void:
	for kind: String in ABOUT:
		if list.has(kind) and not list[kind].has("about"):
			list[kind] = list[kind].duplicate()
			list[kind]["about"] = ABOUT[kind]
	for kind: String in MORE:
		if list.has(kind):
			var said: String = list[kind].get("about", "")
			list[kind] = list[kind].duplicate()
			list[kind]["about"] = (said + ". " if said else "") + MORE[kind]
