class_name Play
extends Node3D
## Things to do together for no reason at all: music, kites, skipping stones. And the ones who
## live here do them too, when nobody asked.

var world: World
var band := Band.new()
var kites := Kites.new()
var stones := Stones.new()
var listeners := Listeners.new()       # who hears the music, and what they do then
var pastimes := Pastimes.new()         # neighbours and islanders on a fine afternoon


func _init() -> void:
	name = "Play"
	process_priority = 62                  # after the critters have moved, and after two who dance
	process_physics_priority = 5           # after Hands: what we hold has a line of its own


func _ready() -> void:
	for part: Node in [band, kites, stones, listeners, pastimes]:
		part.set("play", self)
		add_child(part)
	Net.started.connect(func() -> void: band.song = int(Save.play_book.get("song", 0)))


func reset() -> void:
	kites.reset()
	stones.reset()
	listeners.reset()
	pastimes.reset()


func save_state() -> Dictionary:
	return {"kites": kites.save_state(), "stones": stones.save_state(), "thanks": listeners.save_state()}


func load_state(data: Variant) -> void:
	var state: Dictionary = data if data is Dictionary else {}
	kites.load_state(state.get("kites"))
	stones.load_state(state.get("stones"))
	listeners.load_state(state.get("thanks"))


func send_to(peer: int) -> void:
	band.send_to(peer)
	kites.send_to(peer)
	stones.send_to(peer)
	listeners.send_to(peer)


## Both paws belong to somebody else right now: a dance, a hug, something held out.
func busy(p: Player) -> bool:
	var t := world.together
	return t.sweet.full(p) or t.hand_over.arm(p.id) or t.gestures.full(p.id)


## Hands asks early. True when the click or the key was ours.
func hands(h: Hands, delta: float) -> bool:
	return band.hands(h, delta) or kites.hands(h, delta) or stones.hands(h, delta)


## The line above the hotbar for what we hold of ours.
func keys(p: Player) -> String:
	for line: String in [band.keys(p), kites.keys(p), stones.keys(p)]:
		if line:
			return line
	return ""


## The hotbar stays where it is while the wheel does something else.
func holds_wheel(_p: Player) -> bool:
	return kites.flying()


func paws(who: Player, want: Array[Vector3], sure: Array) -> void:
	band.paws(who, want, sure)
	kites.paws(who, want, sure)
	stones.paws(who, want, sure)


## True when the thing in the paw is drawn by us.
func draw(p: Player) -> bool:
	return Band.holds(p) or kites.draws(p) or stones.draws(p)


func _physics_process(_delta: float) -> void:
	var me := world.me
	if me == null or not Net.active or Controls.menu_open:
		return
	# Sitting down or aboard the line above the hotbar is for the seat and the ship. With one of
	# ours in the paw it says what that does.
	if (me.sitting or me.boat() != null) and not me.frozen and not me.asleep:
		var line := keys(me)
		if line and band.why_not(me).is_empty():
			me.hands.keys = line


func _process(delta: float) -> void:
	if not Net.active or Net.dedicated:
		return
	band.pose(delta)
	kites.pose(delta)
	stones.pose(delta)
	listeners.pose(delta)
	pastimes.pose(delta)
