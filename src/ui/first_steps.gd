class_name FirstSteps
extends Node
## The first hour, one small step at a time: a tip when a step comes up, and the
## list in the Lighthouse window. Every step is read from what the save already
## shows, so nothing new is stored and people who played before see none of it.

const STEPS := [
	{"id": "catch", "name": "Catch a fish", "tip": "Hold {reel} to cast. Press it again when the float goes under"},
	{"id": "sell", "name": "Sell it at the shop", "tip": "The shop is the striped stall on the beach, the white mark at the top. Look at the shopkeeper and press {interact} to sell"},
	{"id": "hammer", "name": "Make a hammer", "tip": "Pick up driftwood and stones with {interact}, then press {log} to make a hammer"},
	{"id": "bench", "name": "Build a workbench", "tip": "Hold the hammer and press {pick_piece} to choose a piece. A workbench turns wood into planks"},
	{"id": "idea", "name": "Buy an idea", "tip": "Ideas at the shop open new pieces and recipes for everyone in the world"},
	{"id": "lens", "name": "Find a lens piece", "tip": "The lighthouse in the west is out. Follow the red mark at the top to find its lens"},
]
const FIRST_WAIT := 3.0          # after arriving, so the name of the place goes first
const NEXT_WAIT := 2.5           # after a step is done, so the card and the coins go first
const AGAIN := 240.0             # a gentle reminder when a step takes a while

var hud: Hud
var _step := -1                  # the one shown last, -1 before anything
var _wait := 0.0
var _again := 0.0
var _look := 0.0                 # the next check, steps are only read now and then
var _bench := false              # somebody built a workbench, looked for now and then
var _bench_look := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func begin() -> void:
	_step = -1
	_bench = false
	_bench_look = 0.0
	_look = 0.0
	_wait = FIRST_WAIT
	_again = AGAIN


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
		"idea": return not Ideas.bought.is_empty()
		"lens": return world.goal.count() > 0 or world.goal.burning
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
	_bench_look -= 1.0
	if not _bench and _bench_look <= 0.0 and STEPS[clampi(_step, 0, STEPS.size() - 1)].id == "bench":
		_bench_look = 3.0
		_bench = has_bench(hud.world)
	var now := current(hud.world, _bench)
	if now >= STEPS.size():
		return
	if now != _step:
		if _step >= 0:
			_wait = maxf(_wait, NEXT_WAIT)
			hud.drop_tip(tip(_step))
		_step = now
		_again = 0.0
	if _again > 0.0 or _wait > 0.0 or not hud.free_for_tip():
		return
	if STEPS[now].id == "catch" and hud.world.me.angler.state != Angler.State.IDLE:
		return
	hud.tip(tip(now), 9.0)
	_again = AGAIN


## While the next step is selling, the compass shows the way to the shop.
func wants_shop() -> bool:
	return Settings.now.tips and _step >= 0 and _step < STEPS.size() and STEPS[_step].id == "sell"


## A step's tip with the player's own keys in it.
static func tip(i: int) -> String:
	var keys := {}
	for action: String in ["reel", "interact", "log", "pick_piece"]:
		keys[action] = Controls.key(action)
	return String(STEPS[i].tip).format(keys)


## The list for the Lighthouse window, with a tick for each one done.
static func fill(col: Control, world: World) -> void:
	var now := current(world)
	if now >= STEPS.size():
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
		var mark := Control.new()
		mark.custom_minimum_size = Vector2(22, 22)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ticked := i < now
		mark.draw.connect(func() -> void:
			mark.draw_rect(Rect2(1, 1, 20, 20), Color("fffaf0") if not ticked else UiKit.good().lightened(0.25))
			mark.draw_rect(Rect2(1, 1, 20, 20), UiKit.INK, false, 2.0)
			if ticked:
				mark.draw_polyline(PackedVector2Array([Vector2(5, 11), Vector2(9, 16), Vector2(17, 6)]), UiKit.INK, 3.0, true))
		row.add_child(mark)
		var words := UiKit.label(STEPS[i].name, 21, UiKit.INK if i == now else Color(UiKit.INK, 0.55), false)
		row.add_child(words)
	if Settings.now.tips:
		var hint := UiKit.label(tip(now), 20, UiKit.SEA.darkened(0.4), false)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(hint)
