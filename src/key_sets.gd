class_name KeySets
extends RefCounted
## The two ready-made sets of keys, and how a press in the new one gets its meaning.
##
## The code has a word for everything a press can mean (interact, reel, take_down, turn ...)
## and writes its prompts with the old keys: "E  Open    LMB  Place". In the classic set each
## of those words has a key of its own. The block set has three keys for all of them: the
## right mouse button uses things, the left one hits and takes away, R turns and chooses.
## What a press means is read from the very lines on the screen, so it always does what
## they say, and hands written with the old words need nothing new.
##
## Who gets the right mouse button when a line offers two things:
## - what you hold goes into what you look at (feed, add, put in): that comes first
## - but a chest, a machine or anything else with a window opens first
## - "E  Take ..." beside something to put in goes to the left button: right puts in, left takes out
## - what only goes back where it came from is the left button's too, so filling a tray never empties it
## - the other one gets Shift and the right button, and the line says so

const SETS := [["Block game", "block"], ["Classic", "classic"]]

## action: [what it's called, the keys it starts with]. Order is the order in the menu.
const BLOCK := {
	"forward": ["Forward, twice to run", ["W"]], "back": ["Back", ["S"]], "left": ["Left", ["A"]], "right": ["Right", ["D"]],
	"up": ["Jump, up", ["Space"]], "down": ["Down", ["Shift"]], "sprint": ["Faster", ["Ctrl"]],
	"hit": ["Hit, dig, take away", ["Mouse1", "X"]], "use": ["Use, place", ["Mouse2", "C"]], "choose": ["Turn, choices", ["R"]],
	"log": ["Pack, crafting", ["E"]], "friends": ["What's next, friends", ["Tab"]],
	"line_up": ["Hotbar back, hook up", ["WheelUp", "Up"]], "line_down": ["Hotbar on, hook down", ["WheelDown", "Down"]],
	"slot1": ["Hotbar 1", ["1"]], "slot2": ["Hotbar 2", ["2"]], "slot3": ["Hotbar 3", ["3"]], "slot4": ["Hotbar 4", ["4"]], "slot5": ["Hotbar 5", ["5"]], "slot6": ["Hotbar 6", ["6"]], "slot7": ["Hotbar 7", ["7"]], "slot8": ["Hotbar 8", ["8"]], "slot9": ["Hotbar 9", ["9"]],
	"lamp": ["Lamp", ["F"]], "map": ["Map", ["M"]], "chat": ["Chat", ["T", "Enter"]],
	"pick": ["Take in hand what you look at", ["Mouse3"]], "drop": ["Put one down", ["Q"]],
	"put_away": ["Put things away", ["P"]], "call": ["Call your pet or submarine", ["H"]], "point": ["Wave, hold for more", ["Z"]], "bait": ["Glow bait", ["B"]],
	"voice": ["Talk", ["V"]], "photo": ["Take a picture", ["F12"]], "hide": ["Hide everything on screen", ["F10"]], "fullscreen": ["Fullscreen", ["F11"]],
}
## The part of the list nobody has to know: all of it is also in the pack, on the Tab page or in the settings.
const SHORTCUTS := ["pick", "drop", "put_away", "call", "point", "bait", "photo", "hide", "fullscreen"]
## The three keys that mean what the screen says.
const READ := ["use", "hit", "choose"]
## The key a word belongs to when nothing on the screen says otherwise.
const HOME := {"interact": "use", "reel": "use", "bait": "use", "pick_piece": "choose", "turn": "choose", "flip": "choose", "take_down": "hit", "hit": "hit", "lift": "hit"}
## In the classic set these are the same key.
const SAME := {"hit": "reel", "lift": "pick_piece"}
## Going from the classic set to the new one, a changed key for these moves along.
const SHARED := ["forward", "back", "left", "right", "up", "lamp", "map", "chat", "voice", "photo", "hide", "fullscreen", "slot1", "slot2", "slot3", "slot4", "slot5", "slot6", "slot7", "slot8", "slot9"]

## How prompts in the code write a key, and what it stands for. HIT is for chopping and
## digging, LIFT for raising the rod in a fight: the same keys as LMB and RMB in the classic set.
const WRITTEN := {"E": "interact", "B": "bait", "X": "take_down", "R": "turn", "G": "flip", "F": "lamp", "H": "call", "Z": "point", "Q": "last_tool", "P": "put_away", "W": "forward", "LMB": "reel", "RMB": "pick_piece", "HIT": "hit", "LIFT": "lift", "Space": "up", "Ctrl": "down", "Shift": "sprint", "Tab": "log", "Wheel": "line_up"}
## Words after E that take something out or up. The left button does those too.
const TAKES := ["Take ", "Pick", "Slide", "Scoop", "Clear ", "Harvest", "Cut", "Pull"]
## Words after X that want a moment's hold, so nothing goes by accident. The others let go or say no.
const HELD := ["Take ", "Pour", "Wipe", "Bring in"]
## Words after E that only want to be there when nothing better is: with a rod in the paw a click at the edge of a pier casts.
const LAST := ["Sit on the edge"]
## In a boat with a rod in the paw the right button fishes. It used to throw you overboard.
const LEAVES := ["Get out", "Step out"]
const FISHES := ["Cast", "Reel in", "Hold to reel"]
const SNACKS := ["Eat"]
## Words after LMB that undo what E does there.
const RETURNS := ["Put back"]
const APART := "Take away"       # the whole piece you look at, see TakeApart
const HOLD := 0.35

static var _find: RegEx


## What the three keys mean right now, and what to call them on the screen.
class Plan:
	var use := "reel"
	var use_too := ""            # with Shift
	var hit := "hit"
	var hit_hold := ""
	var piece := true            # nothing else for the left button: holding it takes apart what we look at
	var choose := ""
	var choose_hold := ""
	var says := {}               # written key -> [the key to press, "" or "hold" or "too"], [] for not now


## One thing a line offers: [where it starts, where its words end, written key, its words, "Hold " or ""]
static func offers(text: String) -> Array:
	var out: Array = []
	if text.is_empty():
		return out
	for m in _finder().search_all(text):
		var from := m.get_start(2) if m.get_string(2) else m.get_start(3)
		var end := text.length()
		for stop: String in ["    ", "\n"]:
			var at := text.find(stop, m.get_end(3))
			if at >= 0:
				end = mini(end, at)
		out.append([from, end, m.get_string(3), text.substr(m.get_end(0), end - m.get_end(0)), m.get_string(2)])
	return out


static func _finder() -> RegEx:
	if _find == null:
		# "LMB  Place", "Hold LMB  Skip it" and "Hold LMB and circle to mix".
		_find = RegEx.create_from_string("(^|    |\\n|\\. )(Hold )?((?:%s)(?=  \\S)|(?:LMB|RMB)(?= and \\S))\\s+" % "|".join(WRITTEN.keys()))
	return _find


## Reads the prompt and the line of keys. `own` is what the line said before anything was
## looked at. `opens`: we look at something with a window. `firm`: our feet are on the ground
## or we're building, so Shift is free to mean the other thing. `gives_way`: what we look at lies
## where a rod is cast, a moored boat or the lanterns at the end of the pier, so the line goes first.
static func plan(prompt: String, keys := "", own := "", opens := false, firm := true, gives_way := false) -> Plan:
	var out := Plan.new()
	var said := {}               # written key -> [words, is it about what we look at]
	for row: Array in offers(prompt):
		if not said.has(row[2]):
			said[row[2]] = [row[3], true]
	var before := {}
	for row: Array in offers(own):
		before[row[2]] = row[3]
	for row: Array in offers(keys):
		if not said.has(row[2]):
			said[row[2]] = [row[3], before.get(row[2], "") != row[3]]
	# The right button.
	var line: Array[String] = []
	var out_left := false
	if said.has("E"):
		line.append("E")
	var returns: bool = said.has("LMB") and _starts(said.LMB[0], RETURNS)
	if said.has("LMB") and not returns:
		if said.has("E") and said.LMB[1] and not opens:
			if _starts(said.E[0], TAKES):
				line = ["LMB"]
				out_left = true
			else:
				line = ["LMB", "E"]
		elif not said.has("E") or firm or said.LMB[1]:
			line.append("LMB")
	if line == ["E", "LMB"] and (_starts(said.E[0], LAST) or gives_way and _starts(said.LMB[0], ["Cast"]) or _starts(said.LMB[0], FISHES.slice(1)) or _starts(said.E[0], LEAVES) and _starts(said.LMB[0], FISHES + SNACKS)):
		line = ["LMB", "E"]
	if said.has("B"):
		line.append("B")
	for written: String in ["E", "LMB", "B"]:
		if said.has(written):
			out.says[written] = []
	if not line.is_empty():
		out.use = WRITTEN[line[0]]
		out.says[line[0]] = ["use", ""]
	if line.size() > 1 and line[1] == "B" and not firm:
		out.says["B"] = ["bait", ""]         # in the water Shift takes you down, away from whoever you're feeding
	elif line.size() > 1:
		out.use_too = WRITTEN[line[1]]
		out.says[line[1]] = ["use", "too"]
		if line[1] == "LMB" and not said.LMB[1] and not said.LMB[0].begins_with("Place"):
			out.says.LMB = []                # casting or eating at the shop's counter works, but nobody needs to read it
	# The left one.
	if said.has("HIT"):
		out.says["HIT"] = ["hit", ""]
		out.piece = false
	elif said.has("LIFT"):
		out.hit = "lift"
		out.says["LIFT"] = ["hit", ""]
		out.piece = false
	if returns:
		if line.is_empty():
			out.use = ""                     # nothing left to take: one click too many does nothing
		out.hit = "reel"
		out.piece = false
		out.says["LMB"] = ["hit", ""]
	if out_left:
		out.hit = "interact"
		out.piece = false
		out.says["E"] = ["hit", ""]
	if said.has("X"):
		out.says["X"] = ["hit", "hold"]
		if said.X[0].begins_with(APART) and not said.X[1]:
			pass                             # that's the piece itself, which is taken apart by holding anyway
		elif out_left or said.has("HIT") or _starts(said.X[0], HELD):
			out.hit_hold = "take_down"
			out.piece = false
		else:
			out.hit = "take_down"
			out.piece = false
			out.says["X"] = ["hit", ""]
	if out.hit == "hit" and out.hit_hold.is_empty() and out.piece and said.has("E") and out.use == "interact" and _starts(said.E[0], TAKES):
		out.hit = "interact"                 # nothing else to do for it, so it picks things up as well
		out.piece = false
	if said.has("RMB") and said.RMB[0] == "Pieces":
		said.erase("RMB")                    # the hammer's window: here every piece is in the pack
		out.says["RMB"] = []
	# R: turning, or choosing. With both on the line a tap turns and holding it chooses.
	var ways: Array[String] = []
	for written: String in ["R", "RMB", "G"]:
		if said.has(written):
			out.says[written] = []
			if ways.size() < 2:
				ways.append(written)
	if ways.size() > 0:
		out.choose = WRITTEN[ways[0]]
		out.says[ways[0]] = ["choose", ""]
	if ways.size() > 1:
		out.choose_hold = WRITTEN[ways[1]]
		out.says[ways[1]] = ["choose", "hold"]
	return out


static func _starts(words: String, with: Array) -> bool:
	return with.any(func(w: String) -> bool: return words.begins_with(w))


## A line with the player's own keys in it. `name_of` gives a word's key, `now` what the three
## keys mean at the moment, or null for the classic set.
static func paint(text: String, name_of: Callable, now: Plan) -> String:
	var out := ""
	var at := 0
	for row: Array in offers(text):
		var written: String = row[2]
		out += text.substr(at, row[0] - at)
		at = row[1]
		var hold: String = row[4]
		var shown: String
		if now != null and now.says.has(written):
			var says: Array = now.says[written]
			if says.is_empty():
				# Not something these keys do here. Its gap goes with it.
				if out.ends_with("    "):
					out = out.trim_suffix("    ")
				elif text.substr(at).begins_with("    "):
					at += 4
				continue
			shown = name_of.call(says[0])
			if says[1] == "too":
				shown = "%s+%s" % [name_of.call("down"), shown]
			elif says[1] == "hold":
				hold = "Hold "
		elif now != null:
			shown = name_of.call(HOME.get(WRITTEN[written], WRITTEN[written]))
		else:
			shown = name_of.call(SAME.get(WRITTEN[written], WRITTEN[written]))
		if written == "Wheel":
			var down: String = name_of.call("line_down")
			shown = "Wheel" if shown.begins_with("Wheel") else "%s or %s" % [shown, down]
		var words: String = row[3]
		out += hold + shown + (" " if words.begins_with("and ") else "  ") + words
	return out + text.substr(at)
