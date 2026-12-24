class_name PowerWords
## What a spark piece or a station says when you look at it: running by hand or on
## sparks, why it isn't, and its grid at a glance. Only reads what every player has.

const NO_GRID := "No sparks here yet. Put something that makes them close by"
const HUB := ["hand_crank", "sunflower_panel", "sail_wheel", "tide_wheel", "turbine", "spark_jar", "spark_bank", "wire_post", "power_switch", "dusk_sensor", DeepData.KETTLE]


## For pieces known by name: the name and how it's doing.
static func title(power: Power, p: Base.Piece) -> String:
	if SeaPower.PIECES.has(p.kind):
		return SeaWords.title(power, p)
	var words: String = Pieces.LIST[p.kind].name
	var state := ""
	match p.kind:
		"spark_jar", "spark_bank":
			var cap: float = Power.KINDS[p.kind].store
			var held := float(p.data.get("sparks", 0.0)) if power.multiplayer.is_server() else _row(power, p).z * cap * 0.01
			state = "%d of %d sparks" % [roundi(held), roundi(cap)]
		"wire_post":
			state = "%d of %d cables" % [power.wire_count(p.id), Power.WIRES_PER_POST]
		_:
			if Power.KINDS.get(p.kind, {}).has("make"):
				state = _making(power, p)
	return words + (", " + state if state else "")


static func hint(power: Power, p: Base.Piece) -> String:
	var grid: Power.Grid = power._grid_of.get(p.id)
	if grid == null:
		return ""
	var spec: Dictionary = Power.KINDS.get(p.kind, {})
	var lines := PackedStringArray()
	var own := ""
	if spec.get("room", false):
		return ""                     # you look at walls all day
	if SeaPower.PIECES.has(p.kind):
		return SeaWords.own(power, p, grid)
	if spec.has("speed"):
		own = station(power, p)
	elif p.kind == "hand_crank":
		var made := _row(power, p).x
		own = "Making %s sparks a second" % Power._number(made) if made > 0 else "6 sparks a second while you hold it, 12 with a friend"
	elif p.kind in ["tank", "aquarium"]:
		if _row(power, p).y < 5:
			return "No sparks for the lamp. The fish don't mind"
	elif spec.has("draw") and not spec.get("external", false):
		own = _appliance(power, p, grid)
	if own:
		lines.append(own)
	if supplied(grid):
		var sums := _sums(power, grid)
		if sums:
			lines.append(sums)
		if p.kind in HUB:
			lines.append(_feeds(power, grid))
	return "\n".join(lines)


## The sprinkler says how far it reaches, and what it's waiting for.
static func sprinkler(base: Base, p: Base.Piece) -> String:
	var grid: Power.Grid = base.power._grid_of.get(p.id)
	var far := grid != null and supplied(grid) and _why_dark(base.power, grid).is_empty()
	var words := "Sprinkler on sparks, reaches 9 m" if far else "Sprinkler, reaches 4.5 m. With sparks beside it, 9 m"
	var from := base.water.sprinkler_sources(p)
	if from.is_empty():
		return words + "\nIt needs a barrel or a still within 9 m"
	return words + ("" if from.any(func(b: Base.Piece) -> bool: return Waterworks.fills(b) > 0) else "\nThe water it takes from has run out")


## A station: by hand or on sparks, how much faster sparks make it, and why not.
static func station(power: Power, p: Base.Piece) -> String:
	var spec: Dictionary = Power.KINDS.get(p.kind, {})
	if not spec.has("speed"):
		return ""
	var fast := times(spec.speed)
	var alone: bool = Pieces.LIST[p.kind].get("power", false)
	var grid: Power.Grid = power._grid_of.get(p.id)
	var supply := grid != null and supplied(grid)
	var row := _row(power, p)
	var busy: bool = not p.data.get("queue", []).is_empty()
	if busy and row.y >= 95:
		return "On sparks, %s as fast%s" % [fast, ", even with nobody here" if alone else ""]
	if busy and row.y > 0:
		return "Short of sparks, %s as fast" % times(maxf(row.w * 0.01, 1.0))
	var hand := "Runs while you're close" if alone else "By hand"
	if busy and alone and row.w <= 0:
		hand = "Paused till someone comes close"
	if supply:
		var why := _why_dark(power, grid)
		if busy and why:
			return "%s. %s" % [hand, why]
		if busy and row.y <= 0:
			return "%s. It rests so the lamps last" % hand
		return "On a grid: %s%s as fast while it has sparks" % ["runs by itself, " if alone else "", fast]
	if not Ideas.has("first_sparks"):
		return "%s. The First sparks idea %s%s as fast" % [hand, "lets it run alone, " if alone else "makes it ", fast]
	return "%s. Sparks would %s%s as fast" % [hand, "run it by itself, " if alone else "make it ", fast]


## Seconds for one job at the speed it runs at now.
static func seconds(power: Power, p: Base.Piece, recipe: Dictionary) -> int:
	var speed := 1.0
	if Power.available() and Power.KINDS.get(p.kind, {}).has("speed"):
		speed = maxf(power.speed(p), 1.0)
	return ceili(float(recipe.get("seconds", 0.0)) / (speed * Rules.much("growth")))


## Said when the cable is pointed at something that can't take one.
static func not_an_end(p: Base.Piece) -> String:
	if p != null and Power.KINDS.has(p.kind):
		return "This takes sparks from anything within 7.5 m. Cables go between the glowing ends"
	return "Cables go between the glowing ends"


static func supplied(grid: Power.Grid) -> bool:
	return not grid.sources.is_empty() or not grid.jars.is_empty()


static func times(speed: float) -> String:
	var whole := roundi(speed)
	return ("%d" % whole if is_equal_approx(speed, whole) else String.num(speed, 2)) + "×"


static func _row(power: Power, p: Base.Piece) -> Vector4i:
	return power._meters.get(p.id, Vector4i.ZERO)


static func _making(power: Power, p: Base.Piece) -> String:
	var made := _row(power, p).x
	if made > 0:
		var tail := ""
		if p.kind in ["sail_wheel", "turbine"]:
			var wind := made * 0.1 / float(Power.KINDS[p.kind].make)
			tail = " in a light breeze" if wind < 0.4 else (" in a good breeze" if wind < 0.75 else " in a strong wind")
		return "%s sparks a second%s" % [Power._number(made), tail]
	match p.kind:
		"sunflower_panel":
			if not power.base.under_sky(p.pos):
				return "needs open sky over it"
			return "folded up for the night" if Clock.sun() <= 0.02 else "waiting for more sun"
		"tide_wheel":
			return "needs deeper water to turn"
		"sail_wheel", "turbine":
			return "waiting for wind"
	return ""


static func _appliance(power: Power, p: Base.Piece, grid: Power.Grid) -> String:
	if not p.data.get("power_on", p.kind != "music_box"):
		return ""
	if p.kind == GrowShelf.KIND:
		return GrowShelf.lamp_words(p, supplied(grid), _row(power, p).y, _why_dark(power, grid))
	if not supplied(grid):
		return NO_GRID
	var served := _row(power, p).y
	if served >= 95:
		match p.kind:
			"garden_pump": return "Watering dry crops"
			"music_box": return "Playing"
		return ""
	if served > 0:
		return "Dim, the grid is short of sparks"
	if Power.KINDS[p.kind].get("light", false) and Clock.sun() > 0.02 and _dusk(power, grid):
		return "Comes on at dusk"
	var why := _why_dark(power, grid)
	if why:
		return why
	if p.kind == "garden_pump":
		return "Waits for a dry crop and fresh water within 9 m"
	return ""


## Why a grid with pieces on it has nothing to give, or "".
static func _why_dark(power: Power, grid: Power.Grid) -> String:
	for id: int in grid.controls:
		var c: Base.Piece = power.devices.get(id)
		if c != null and c.kind == "power_switch" and not c.data.get("power_on", true):
			return "The switch has this grid off"
	var s: Vector4i = power._totals.get(grid.id, Vector4i.ZERO)
	if s.x <= 0 and s.z <= 0:
		return "The grid is out of sparks"
	return ""


static func _dusk(power: Power, grid: Power.Grid) -> bool:
	for id: int in grid.controls:
		var c: Base.Piece = power.devices.get(id)
		if c != null and c.kind == "dusk_sensor" and c.data.get("power_on", true):
			return true
	return false


static func _sums(power: Power, grid: Power.Grid) -> String:
	if not power._totals.has(grid.id):
		return ""
	var s: Vector4i = power._totals[grid.id]
	var text := "Grid: makes %s, uses %s sparks a second" % [Power._number(s.x), Power._number(s.y)]
	if s.w > 0:
		text += ", jars %d%% full" % roundi(s.z * 100.0 / s.w)
		if s.y > s.x and s.z > 0:
			var left := s.z * 10.0 / (s.y - s.x)
			text += ", %s left" % ("%d min" % roundi(left / 60.0) if left >= 60.0 else "%d s" % roundi(left))
	elif s.x > s.y:
		text += ", a jar would keep the rest"
	return text


## What the grid's sparks go to: "Feeds a kiln, 2 shell lamps and a pump".
static func _feeds(power: Power, grid: Power.Grid) -> String:
	var counts := {}
	for id: int in grid.sinks:
		var p: Base.Piece = power.devices.get(id)
		if p != null:
			counts[p.kind] = counts.get(p.kind, 0) + 1
	if counts.is_empty():
		return "Nothing on this grid uses sparks yet"
	var kinds := counts.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return counts[a] > counts[b] or counts[a] == counts[b] and a < b)
	var bits := PackedStringArray()
	var room := 4 if kinds.size() == 4 else 3
	for kind: String in kinds.slice(0, room):
		bits.append(_some(counts[kind], _lower(Pieces.LIST.get(kind, {}).get("name", kind))))
	if kinds.size() > room:
		bits.append("%d more" % (kinds.size() - room))
	if bits.size() == 1:
		return "Feeds " + bits[0]
	return "Feeds %s and %s" % [", ".join(bits.slice(0, -1)), bits[-1]]


static func _some(n: int, thing: String) -> String:
	if n == 1 and thing.ends_with("s"):
		return thing
	if n == 1:
		return ("an " if thing.left(1) in ["a", "e", "i", "o", "u"] else "a ") + thing
	if thing.ends_with("s"):
		return "%d %s" % [n, thing]
	if thing.ends_with("leaf"):
		return "%d %sves" % [n, thing.trim_suffix("f")]
	return "%d %s%s" % [n, thing, "es" if thing.ends_with("ch") or thing.ends_with("sh") or thing.ends_with("x") else "s"]


## "Shell lamp" to "shell lamp", but "CNC router" and "3D printer" stay.
static func _lower(words: String) -> String:
	if words.length() > 1 and words[1] == words[1].to_lower():
		return words.left(1).to_lower() + words.substr(1)
	return words


## The station window's line about sparks, kept up to date while it's open.
class Line extends Label:
	var power: Power
	var piece: Base.Piece
	var _left := 0.0

	func _init(grid: Power, p: Base.Piece) -> void:
		power = grid
		piece = p
		add_theme_font_size_override("font_size", 21)
		autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text = PowerWords.station(power, piece)
		_tone()

	func _process(delta: float) -> void:
		_left -= delta
		if _left > 0.0 or not is_instance_valid(power):
			return
		_left = 0.4
		text = PowerWords.station(power, piece)
		_tone()

	func _tone() -> void:
		var on := text.begins_with("On sparks")
		add_theme_color_override("font_color", Color("2f7a63") if on else UiKit.INK.lightened(0.12))
