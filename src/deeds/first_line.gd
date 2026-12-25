class_name FirstLine
extends Label
## The one line on the screen of somebody who has never caught a fish, until they have. After
## that the book says what's next. And once ever, what helps when food or water runs low:
## the gauges only turned red, and nothing said why.

const NEEDS := {
	"food": ["hunger", "You're hungry. Grill a fish at a campfire, or have a coconut from a palm. Without food you can't run"],
	"drink": ["thirst", "You're thirsty. A coconut helps, and a rain barrel gives fresh water"],
}
const LOW := 20.0

var hud: Hud
var _rod_left := 25.0              # whoever builds or walks about has read it by then
var _look := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	anchor_top = 0.225             # under the corner with the money and the day
	anchor_bottom = 0.225
	offset_left = 60
	offset_right = -60
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## What it says right now, "" for nothing.
func words() -> String:
	var me := hud.world.me
	if me == null or not Save.log_book.is_empty() or not Settings.now.tips:
		return ""
	match me.angler.state:
		Angler.State.CHARGE:
			return "Let go to throw"
		Angler.State.FLY:
			return ""
		Angler.State.WAIT:
			return "Now, press %s" % Controls.key("reel") if me.line == Player.Line.BITE else "Wait for a fish. Press %s when the float goes under" % Controls.key("reel")
		Angler.State.FIGHT:
			return ""                        # the line's own bar says what to do
	if me.swimming:
		return "Climb out and fish from the pier"
	if me.held != "rod" or not me.held_item.is_empty():
		return "Take your fishing rod with 1" if _rod_left > 0.0 else ""
	return "Look at the water and hold %s to cast" % Controls.key("reel")


func _process(delta: float) -> void:
	var show_it := Net.active and hud.panels.kind.is_empty() and not Controls.menu_open and not Controls.clean and hud.world.me != null and not hud.world.me.frozen
	var line := words() if show_it else ""
	visible = not line.is_empty() and hud._note_left <= 0.0
	if visible and line.begins_with("Take your"):
		_rod_left -= delta
	if text != line:
		text = line
	_look -= delta
	if _look <= 0.0 and show_it and Settings.now.tips:
		_look = 1.0
		_needs()


func _needs() -> void:
	if not hud.free_for_tip():
		return
	for gauge: String in NEEDS:
		var row: Array = NEEDS[gauge]
		if float(Save.get(gauge)) < LOW and Rules.much(row[0]) > 0.0 and float(Save.tally.get("told_" + gauge, 0)) <= 0.0:
			Save.tally_most("told_" + gauge, 1)
			hud.tip(row[1], 9.0)
			return
