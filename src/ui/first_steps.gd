class_name FirstSteps
extends Node
## The first hour, one small step at a time: a tip when a step comes up, and the
## list in the Lighthouse window. Every step is read from what the save already
## shows, so nothing new is stored and people who played before see none of it.

const STEPS := [
	{"id": "catch", "name": "Catch a fish", "tip": "Hold {reel} to cast. Press it again when the float goes under"},
	{"id": "sell", "name": "Sell it at the shop", "tip": "The shop is the striped stall on the beach, the white mark at the top. Look at the shopkeeper and press {interact} to sell"},
	{"id": "hammer", "name": "Make a hammer", "tip": "Pick up wood and stones with {interact}, then press {log} to make a hammer"},
	{"id": "bench", "name": "Build a workbench", "tip": "Hold the hammer and press {pick_piece} to choose a piece. A workbench turns wood into planks"},
	{"id": "idea", "name": "Buy an idea", "tip": "Ideas at the shop open new pieces and recipes for everyone in the world"},
]
## The first time a gauge runs low, once ever. The gauges only turned red, and nothing said what helps.
const NEEDS := {
	"food": ["hunger", "You're hungry. Grill a fish at a campfire, or have a coconut from a palm. Without food you can't run"],
	"drink": ["thirst", "You're thirsty. A coconut helps, and a rain barrel gives fresh water"],
}
const LOW := 20.0
const FIRST_WAIT := 3.0          # after arriving, so the name of the place goes first
const NEXT_WAIT := 2.5           # after a step is done, so the card and the coins go first
const AGAIN := 240.0             # a gentle reminder when a step takes a while, twice as long each time
const ASK_MOST := 5
const FAR_AGAIN := 600.0         # the further steps take days, so they remind less
const FAR_FIRST := 20.0          # after arriving, before the first further tip

var hud: Hud
var _step := -1                  # the one shown last, -1 before anything
var _wait := 0.0
var _again := 0.0
var _asked := 0                  # how often we've said this one
var _look := 0.0                 # the next check, steps are only read now and then
var _bench := false              # somebody built a workbench, looked for now and then
var _bench_look := 0.0
var _far_told: Array[int] = []   # the further steps there was a tip for, the latest last
var _far_marks: Array = []       # which further steps were done at the last look


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func begin() -> void:
	_step = -1
	_bench = false
	_bench_look = 0.0
	_look = 0.0
	_wait = FIRST_WAIT
	_again = AGAIN
	_asked = 0
	_far_told = []
	_far_marks = []


## Which step is next, or STEPS.size() when they are all done. A later step counts for
## the ones before it, so a friend's world or an older save never asks for things twice.
## `bench` is passed in where looking through every piece each time would cost too much.
static func current(world: World, bench: Variant = null) -> int:
	for i in range(STEPS.size() - 1, -1, -1):
		var id: String = STEPS[i].id
		if bench if id == "bench" and bench != null else done(world, id):
			return i + 1
	return 0


static func done(world: World, id: String) -> bool:
	match id:
		"catch": return not Save.log_book.is_empty()
		"sell": return float(Save.tally.get("sold", 0)) > 0.0
		"hammer": return Save.tools.has("hammer")
		"bench": return has_bench(world)
		"idea": return not Ideas.bought.is_empty() or world.goal.count() > 0 or world.goal.burning
	return false


static func has_bench(world: World) -> bool:
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == "workbench":
			return true
	return false


func _process(delta: float) -> void:
	if hud == null or not Net.active or hud.world.me == null or not Settings.now.tips:
		return
	_look -= delta
	_wait -= delta
	_again -= delta
	if _look > 0.0:
		return
	_look = 1.0
	if _wait <= 0.0 and hud.free_for_tip() and _needs():
		return
	_bench_look -= 1.0
	if not _bench and _bench_look <= 0.0 and STEPS[clampi(_step, 0, STEPS.size() - 1)].id == "bench":
		_bench_look = 3.0
		_bench = has_bench(hud.world)
	var now := current(hud.world, _bench)
	if now >= STEPS.size():
		if _step >= 0 and _step < STEPS.size():
			hud.drop_tip(tip(_step))
			_wait = maxf(_wait, NEXT_WAIT)
		_step = now
		_further()
		return
	if now != _step:
		if _step >= 0 and _step < STEPS.size():          # not when all was done in the world before this one
			_wait = maxf(_wait, NEXT_WAIT)
			hud.drop_tip(tip(_step))
		_step = now
		_again = 0.0
		_asked = 0
	if _again > 0.0 or _wait > 0.0 or not hud.free_for_tip():
		return
	if STEPS[now].id == "catch" and (hud.world.me.angler.state != Angler.State.IDLE or hud.world.me.swimming):
		return
	# Somebody who'd rather fish is asked a few times, further and further apart, and then left alone.
	_asked += 1
	_again = AGAIN * 2.0 ** _asked if _asked < ASK_MOST else INF
	if STEPS[now].id in ["hammer", "bench"] and _asked % 2 == 0 and not FurtherSteps.done(hud.world, "line"):
		hud.tip(FurtherSteps.tip_of("line"), 9.0)          # there's something in it for them, too
	else:
		hud.tip(tip(now), 9.0)


func _needs() -> bool:
	for gauge: String in NEEDS:
		var row: Array = NEEDS[gauge]
		if float(Save.get(gauge)) < LOW and Rules.much(row[0]) > 0.0 and float(Save.tally.get("told_" + gauge, 0)) <= 0.0:
			Save.tally_most("told_" + gauge, 1)
			hud.tip(row[1], 9.0)
			_wait = 12.0
			return true
	return false


## Once the first steps are done: a word when a further step is done, and now and then a tip
## for one of the three that are next, each in turn. What was done before is taken in quietly.
func _further() -> void:
	var marks := FurtherSteps.ticks(hud.world)
	if _far_marks.size() != marks.size():
		_far_marks = marks
		_again = minf(_again, FAR_FIRST)
		return
	for i in marks.size():
		if marks[i] and not _far_marks[i]:
			# In the list at the side, so the lens and lamp keep their own moment in the middle.
			hud.feed("%s: done" % FurtherSteps.STEPS[i].name, UiKit.GOLD)
			if FurtherSteps.STEPS[i].id not in ["lens", "lens2", "lamp"]:
				Sfx.play("jingle", -5.0, 1.25)
			hud.drop_tip(FurtherSteps.tip(i))
			_wait = maxf(_wait, 5.0)
			_again = 0.0
	_far_marks = marks
	if _again > 0.0 or _wait > 0.0 or not hud.free_for_tip():
		return
	var next := FurtherSteps.next(hud.world)
	if next.is_empty():
		return
	# One we haven't talked about yet comes first, then the one longest ago.
	var step := next[0]
	for i in next:
		if _far_told.find(i) < _far_told.find(step):
			step = i
	_far_told.erase(step)
	_far_told.append(step)
	hud.tip(FurtherSteps.tip(step), 9.0)
	_again = FAR_AGAIN


## While the next step is selling, the compass shows the way to the shop.
func wants_shop() -> bool:
	return Settings.now.tips and _step >= 0 and _step < STEPS.size() and STEPS[_step].id == "sell"


## A step's tip with the player's own keys in it.
static func tip(i: int) -> String:
	var keys := {}
	for action: String in ["reel", "interact", "log", "pick_piece"]:
		keys[action] = Controls.key(action)
	return String(STEPS[i].tip).format(keys)


## The list for the Lighthouse window, with a tick for each one done. Once they are
## all done the further steps take their place.
static func fill(col: Control, world: World, icons: Icons = null) -> void:
	var now := current(world)
	if now >= STEPS.size():
		FurtherSteps.fill(col, world, icons)
		return
	col.add_child(UiKit.label("First steps", 25, UiKit.INK, false))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 4)
	col.add_child(grid)
	for i in STEPS.size():
		var row := UiKit.row(grid, 8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(tick_mark(i < now))
		var words := UiKit.label(STEPS[i].name, 21, UiKit.INK if i == now else Color(UiKit.INK, 0.55), false)
		row.add_child(words)
	if Settings.now.tips:
		var hint := UiKit.label(tip(now), 20, UiKit.SEA.darkened(0.4), false)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(hint)


## A little paper box, ticked when the step is done.
static func tick_mark(ticked: bool) -> Control:
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(22, 22)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.draw.connect(func() -> void:
		mark.draw_rect(Rect2(1, 1, 20, 20), Color("fffaf0") if not ticked else UiKit.good().lightened(0.25))
		mark.draw_rect(Rect2(1, 1, 20, 20), UiKit.INK, false, 2.0)
		if ticked:
			mark.draw_polyline(PackedVector2Array([Vector2(5, 11), Vector2(9, 16), Vector2(17, 6)]), UiKit.INK, 3.0, true))
	return mark
