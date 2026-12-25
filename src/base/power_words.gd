class_name PowerWords
## What a spark piece or a station says when you look at it: its name and how it's doing, and when
## something is wrong, that instead. The sums of a grid are on the home dial, how a machine runs
## is in its window. Only reads what every player has.

const NO_GRID := "No sparks here yet. Put something that makes them close by"
const UNUSED := "nothing uses its sparks yet"


## For pieces known by name: the name and the one thing that matters about it now.
static func title(power: Power, p: Base.Piece) -> String:
	if SeaPower.PIECES.has(p.kind):
		return SeaWords.title(power, p)
	var words: String = Pieces.LIST[p.kind].name
	var grid: Power.Grid = power._grid_of.get(p.id)
	var state := ""
	match p.kind:
		"spark_jar", "spark_bank":
			state = _wrong(power, grid)
			if state.is_empty():
				var cap: float = Power.KINDS[p.kind].store
				var held := float(p.data.get("sparks", 0.0)) if power.multiplayer.is_server() else _row(power, p).z * cap * 0.01
				state = "%d of %d sparks" % [roundi(held), roundi(cap)]
				var left := _lasts(power, grid)
				state += ", %s left" % left if left else ""
		"wire_post":
			var cables := power.wire_count(p.id)
			state = "no cable on it yet" if cables == 0 else "%d of %d cables" % [cables, Power.WIRES_PER_POST]
			if cables > 0 and _why_dark(power, grid):
				state = _wrong(power, grid)
		_:
			if Power.KINDS.get(p.kind, {}).has("make"):
				state = _making(power, p)
				# Not turning is worse than having nothing to turn for. Filling a jar is something.
				var wrong := _wrong(power, grid)
				if _row(power, p).x > 0 and wrong and not (wrong == UNUSED and not grid.jars.is_empty()):
					state = wrong
	return words + (", " + state if state else "")


## What's wrong with a lamp, a pump or a tank, or "". It stands over the key then.
static func trouble(power: Power, p: Base.Piece) -> String:
	var grid: Power.Grid = power._grid_of.get(p.id)
	var spec: Dictionary = Power.KINDS.get(p.kind, {})
	if grid == null or spec.get("room", false):
		return ""                     # you look at walls all day
	if SeaPower.PIECES.has(p.kind):
		return SeaWords.trouble(power, p, grid)
	if p.kind == "hand_crank":
		var made := _row(power, p).x
		var wrong := _wrong(power, grid)
		return "%s sparks a second" % Power._number(made) if made > 0 else ("Nothing uses its sparks yet" if grid.sinks.is_empty() and grid.jars.is_empty() else ("Switched off" if wrong == "switched off" else ""))
	if p.kind in ["tank", "aquarium"]:
		return ""                     # only its lamp is off, and the fish don't mind
	if spec.has("draw") and not spec.has("speed") and not spec.get("external", false):
		return _appliance(power, p, grid)
	return ""


## What holds the whole grid up, in the words after a name: switched off, out of sparks, nothing
## connected yet, or more used than made. "" when all is well.
static func _wrong(power: Power, grid: Power.Grid) -> String:
	if grid == null:
		return ""
	if _switched_off(power, grid):
		return "switched off"
	var s: Vector4i = power._totals.get(grid.id, Vector4i.ZERO)
	if grid.sources.is_empty() and s.z <= 0:
		return "nothing makes sparks close by yet"
	if s.x <= 0 and s.z <= 0:
		return "out of sparks"
	if grid.sinks.is_empty():
		return UNUSED
	if s.y > s.x and s.z <= 0:
		return "more is used than made"
	return ""


## How long the jars last while more is used than made: "4 min", or "".
static func _lasts(power: Power, grid: Power.Grid) -> String:
	var s: Vector4i = power._totals.get(grid.id, Vector4i.ZERO) if grid != null else Vector4i.ZERO
	if s.y <= s.x or s.z <= 0:
		return ""
	var left := s.z * 10.0 / (s.y - s.x)
	return "%d min" % roundi(left / 60.0) if left >= 60.0 else "%d s" % roundi(left)


## The sprinkler says how far it reaches, and what it's waiting for.
static func sprinkler(base: Base, p: Base.Piece) -> String:
	var grid: Power.Grid = base.power._grid_of.get(p.id)
	var far := grid != null and supplied(grid) and _why_dark(base.power, grid).is_empty()
	var from := base.water.sprinkler_sources(p)
	if from.is_empty():
		return "Sprinkler, needs a barrel or a still within 9 m"
	if not from.any(func(b: Base.Piece) -> bool: return Waterworks.fills(b) > 0):
		return "Sprinkler, its barrel is empty"
	return "Sprinkler on sparks, reaches 9 m" if far else "Sprinkler, reaches 4.5 m, or 9 m with sparks"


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


## The same in a few words, for after a machine's name: "by hand", "on sparks, 2× as fast", or why
## it stands still. Its window has the whole sentence.
static func pace(power: Power, p: Base.Piece) -> String:
	var spec: Dictionary = Power.KINDS.get(p.kind, {})
	if not spec.has("speed"):
		return ""
	var grid: Power.Grid = power._grid_of.get(p.id)
	var supply := grid != null and supplied(grid)
	var alone: bool = Pieces.LIST[p.kind].get("power", false)
	var row := _row(power, p)
	var busy: bool = not p.data.get("queue", []).is_empty()
	var why := _why_dark(power, grid) if supply else ""
	if busy and row.y >= 95 or supply and not busy and why.is_empty():
		return "on sparks, %s as fast" % times(spec.speed)
	if busy and row.y > 0:
		return "short of sparks, %s as fast" % times(maxf(row.w * 0.01, 1.0))
	if supply and _switched_off(power, grid):
		return "switched off"
	if why:
		return "out of sparks"
	if busy and supply and row.y <= 0:
		return "resting so the lamps last"
	if busy and alone and row.w <= 0:
		return "paused till someone comes close"
	return "by hand, or on sparks by itself" if alone and not supply and Ideas.has("first_sparks") else "by hand"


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
		return ""                     # BedWords says it, with the plants
	if not supplied(grid):
		return NO_GRID
	var served := _row(power, p).y
	if served >= 95:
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
	if _switched_off(power, grid):
		return "The switch has this grid off"
	var s: Vector4i = power._totals.get(grid.id, Vector4i.ZERO)
	if s.x <= 0 and s.z <= 0:
		return "The grid is out of sparks"
	return ""


static func _switched_off(power: Power, grid: Power.Grid) -> bool:
	for id: int in grid.controls:
		var c: Base.Piece = power.devices.get(id)
		if c != null and c.kind == "power_switch" and not c.data.get("power_on", true):
			return true
	return false


static func _dusk(power: Power, grid: Power.Grid) -> bool:
	for id: int in grid.controls:
		var c: Base.Piece = power.devices.get(id)
		if c != null and c.kind == "dusk_sensor" and c.data.get("power_on", true):
			return true
	return false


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
