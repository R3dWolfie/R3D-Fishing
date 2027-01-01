class_name Dawn
extends Node3D
## How a new world begins: about two minutes in a small boat far out, and then the beach at home.
## Everything in it is the real game, the sea, the rod, the fish, and everybody's own hands.
## The host says which part it is and since when, by the world's clock, and everybody draws what
## belongs to it from that. It never happens in a world that's older than this, on a server, in
## tests, or with --quick on the command line. Whoever comes later, or stopped in the middle, only
## wakes up on the beach (DawnBeach).

## ROW: steering. FISH: the first fish. AFTER: it gets dark. HUSH: the wind goes, and the sea lies
## still. STILL: quiet. DARK: eyes shut.
enum Step { NONE, ROW, FISH, AFTER, HUSH, STILL, DARK }

const START := Vector3(-120.0, 0.0, -380.0)
const HOME := Vector3(0.0, 0.0, -61.0)          # where the light far off is
const DAY := 840.0                              # it's always the same evening, whatever the rules say about days
const HOUR := 0.637                             # of the day before the first one
const REACH := 4000.0                           # how far the sea lies still: further than one can see
const EASY := "sprat"
const ROW_LEAST := 15.0
const ROW_MOST := 32.0
const IDLE := 24.0                              # nobody has cast for so long: then a fish comes by itself
const FISH_MOST := 80.0
const HUSH_LONG := 17.0
const STILL_LONG := 18.5
const DARK_LONG := 7.0
const DART := 4.0                               # seconds into HUSH
const LIE_DOWN := 6.5
const LAMP_OUT := 13.5
const STARS := 15.0                             # and once we're used to the dark there are many more of them
const FLICK := 11.0                              # seconds into STILL
const HUM := 13.0
const HOLD := 1.1                               # so long the key is held to skip

static var once_more := false                   # somebody watches it again, in a world of its own
static var asked := -1                          # tests: 1 on, 0 off, -1 as usual

var world: World
var boat: DawnBoat
var beach: DawnBeach
var view: DawnView
var step := Step.NONE
var since := 0.0
var more := {}
var over := true                                # the world has its beginning behind it, or never had one
var whose := ""                                 # the name on the bow, "" for worlds without
var seen := {}                                  # host: who has been in this world
var _tokens := {}                               # host: peer -> how we know them again
var _fresh := false
var _begun := false                             # host: everybody who was ever here is in `seen`
var wants := Vector2i.ZERO                      # so many of so many hold the key to skip
var _votes := {}
var _got := {}                                  # host: who has caught one
var _first_got := 0.0
var _bring := {}                                # host: peer -> seconds their hook has hung there
var _cast_ever := false
var _laid := false
var _low := false
var _before := []                               # food, water and the hotbar, as they were
var _offer := {}                                # the fish in our paws just now
var caught := false                             # we've had one
var _held := 0.0
var _esc := -1.0
var _was_bare := false


func _ready() -> void:
	name = "Dawn"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	beach = DawnBeach.new()
	beach.name = "Beach"                       # what's sent finds it by its name
	beach.dawn = self
	add_child(beach)
	if not Net.dedicated:
		view = DawnView.new()
		view.name = "View"
		view.dawn = self
		add_child(view)
	world.shoal.caught.connect(_on_caught)
	Net.left.connect(func(peer: int, _who: String) -> void:
		_votes.erase(peer)
		if running() and _tokens.has(peer):
			seen.erase(_tokens[peer])            # gone in the middle: the beach comes the next time
		_tokens.erase(peer)
		if boat != null and multiplayer.is_server():
			boat.take_off(peer)
			if running() and not _votes.is_empty():
				_count_votes())


## Only in the game itself: tests start on the pier, and so does everybody who says --quick.
static func wanted() -> bool:
	if once_more:
		return true
	if asked >= 0:
		return asked == 1
	if "--quick" in OS.get_cmdline_user_args() or Net.dedicated:
		return false
	var tree := Engine.get_main_loop() as SceneTree
	return tree != null and tree.current_scene != null and tree.current_scene.scene_file_path == ProjectSettings.get_setting("application/run/main_scene")


## Are we in the small boat, or just waking up? Then the screen is ours.
var bare: bool:
	get: return world.me != null and (beach.waking or boat != null and boat.rider(world.me.id) >= 0)


func running() -> bool:
	return step != Step.NONE


func at() -> float:
	return Clock.now - since


func may_row() -> bool:
	return step in [Step.ROW, Step.FISH, Step.AFTER] or step == Step.HUSH and at() < LAMP_OUT


# ------------------------------------------------------------------ opening a world

func reset() -> void:
	_end_here()
	beach.reset()
	over = true
	whose = ""
	seen = {}
	_tokens.clear()
	_fresh = true
	_begun = false


func save_state() -> Dictionary:
	var known := seen.duplicate()
	if running():
		for peer: int in _tokens:
			known.erase(_tokens[peer])
	return {"over": not running() and over, "whose": whose, "seen": known.keys(), "begun": _begun}


func load_state(data: Variant) -> void:
	_fresh = false
	if data is not Dictionary:
		return                               # an older world: nothing of this ever happens there
	_begun = data.get("begun", false) == true
	over = data.get("over", true) == true
	whose = str(data.get("whose", "")).left(16)
	for id: Variant in data.get("seen", []):
		if id is String:
			seen[id] = true


## Host: the world is open and we're in it.
func begin() -> void:
	_begun = _begun or _fresh
	if Net.dedicated or world.me == null:
		return
	var mine: String = Save.token.sha256_text()
	if _fresh and wanted():
		whose = Save.player_name
		over = false
		_set_out()
	elif not over:
		# Stopped in the middle the last time: it goes on with the beach.
		over = true
		_morning()
		if wanted():
			beach.wash(world.me.id)
	seen[mine] = true
	beach.show_bow()


func _set_out() -> void:
	Clock.DAY = DAY
	world.clock._set_now((HOUR - 1.0) * DAY)
	_got.clear()
	_bring.clear()
	_votes.clear()
	_cast_ever = false
	_laid = false
	_low = false
	_make_boat()
	var to := HOME - START
	boat.position = Vector3(START.x, 0, START.z)
	boat.rotation.y = atan2(-to.x, -to.z) + 0.55     # not quite the right way
	boat.reset_physics_interpolation()
	boat.title = whose
	boat.new_helm()
	boat.take_on(world.me.id)
	_go(Step.ROW)
	if view != null:
		view.open_eyes(2.5)


func _make_boat() -> void:
	if boat == null:
		boat = DawnBoat.new(self)
		add_child(boat)


## Host: the next part, for everybody.
func _go(to: Step, with := {}) -> void:
	since = Clock.now
	_tell(to, with)


func _tell(to: Step, with: Dictionary) -> void:
	_is(to, since, with, whose)
	for peer: int in multiplayer.get_peers():
		if Net.roster.has(peer):
			_is.rpc_id(peer, to, since, with, whose)


@rpc("authority", "reliable")
func _is(to: Step, when: float, with: Dictionary, name_: String) -> void:
	var was := step
	step = to
	since = when
	more = with
	whose = name_
	if to == Step.NONE:
		if was != Step.NONE:
			_end_here()
			over = true
			beach.show_bow()
		return
	over = false
	Clock.DAY = DAY
	_make_boat()
	if was == Step.NONE and world.me != null:
		_before = [Save.food, Save.drink, Save.hotbar.duplicate(), Save.hot]
		if Save.tools.has("rod"):
			world.me.hold("rod")
	if view != null:
		view.part(was, to)


## Whatever it changed here is as always again.
func _end_here() -> void:
	step = Step.NONE
	more = {}
	_offer = {}
	caught = false
	_held = 0.0
	_esc = -1.0
	wants = Vector2i.ZERO
	_votes.clear()
	if boat != null:
		boat.empty()
		boat.queue_free()
		boat = null
	if not _before.is_empty():
		Save.food = maxf(Save.food, _before[0])
		Save.drink = maxf(Save.drink, _before[1])
		Save.hotbar = _before[2]                # the rod may have pushed something out of its place
		Save.hot = _before[3]
		_before = []
	if Clock.DAY == DAY:
		Clock.DAY = Rules.much("day_minutes") * 60.0
	Mood.night_held = 0.0
	CalmPatch.windless = 0.0
	if view != null:
		view.rest()


func _morning() -> void:
	Clock.DAY = Rules.much("day_minutes") * 60.0
	Clock.now = Clock.DAY * 0.08
	world.clock._set_now.rpc(Clock.now)


# ------------------------------------------------------------------ seeing it again

const KEEPS := ["tally", "trophies", "owned", "unseen_clothes"]
var _kept := {}


## From the menu: the same two minutes in a world of their own that's gone afterwards, with a new
## player's pack. Nothing of it touches a world or a pack that's there.
func see_again() -> void:
	if Net.active or once_more:
		return
	for field: String in KEEPS:
		_kept[field] = Save.get(field).duplicate(true)
	once_more = true
	Save.lend({})
	World.custom_path = Save.path.get_basename() + "_beginning.sav"
	_sweep()
	if not Net.ended.is_connected(_seen_again):
		Net.ended.connect(_seen_again)
	Net.play_solo()


func _seen_again(_reason: String) -> void:
	if not once_more:
		return
	# The world saves itself first, and our own pack comes back after that.
	await get_tree().process_frame
	once_more = false
	_sweep()
	World.custom_path = ""
	for field: String in _kept:
		Save.set(field, _kept[field])
	_kept.clear()
	Save.store()


static func _sweep() -> void:
	for end: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(World.custom_path + end):
			DirAccess.remove_absolute(World.custom_path + end)


# ------------------------------------------------------------------ who comes when

## We've come into somebody's world. Older hosts don't know the word, but then we can't be here.
func hello() -> void:
	if not multiplayer.is_server() and Net.active:
		var new := Save.log_book.is_empty() and Save.pack.is_empty() and Save.tools.size() <= 1
		_hello.rpc_id(1, new, wanted())


@rpc("any_peer", "reliable")
func _hello(new: bool, wants: bool) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not Net.people.has(peer) or not world.players.has(peer):
		return
	var token: String = Net.people[peer].token
	var known := seen.has(token)
	seen[token] = true
	_tokens[peer] = token
	if running():
		_is.rpc_id(peer, step, since, more, whose)
	if wants:
		if running() and boat.rider(peer) < 0 and boat.take_on(peer):
			_climbs(peer)
			for other: int in multiplayer.get_peers():
				_climbs.rpc_id(other, peer)
		elif not known and (_begun or new) and not _has_bed(peer):
			beach.wash(peer)
	beach.send_to(peer)


func _has_bed(peer: int) -> bool:
	return world._spawn_point(peer).distance_to(Scenery.SPAWN) > 40.0


@rpc("authority", "reliable")
func _climbs(peer: int) -> void:
	if view != null:
		view.climbs(peer)


# ------------------------------------------------------------------ the host leads through it

func _physics_process(delta: float) -> void:
	if not Net.active or not running():
		return
	_skip(delta)
	if not multiplayer.is_server():
		return
	var t := at()
	match step:
		Step.ROW:
			if t > ROW_MOST or t > ROW_LEAST and boat.rowed > 9.0:
				_go(Step.FISH)
		Step.FISH:
			_first_fish(delta, t)
		Step.AFTER:
			if t > 9.0 and not _fighting():
				_go(Step.HUSH, {"way": randf() * TAU})
		Step.HUSH:
			if not _laid and t > LIE_DOWN:
				_laid = true
				world.calm.lay(Vector2(boat.global_position.x, boat.global_position.z), REACH, 9.0, {"stars": since + STARS})
				_scatter()
			if t > HUSH_LONG:
				_go(Step.STILL)
		Step.STILL:
			if not _low:
				_low = true
				_darker()
			if t > STILL_LONG:
				_go(Step.DARK)
		Step.DARK:
			if t > (DARK_LONG if not more.get("skipped", false) else 1.3):
				finish()


## Everybody's hook gets a small one, soon. Who doesn't cast at all gets a visit.
func _first_fish(delta: float, t: float) -> void:
	var busy := false
	for peer: int in boat.crew:
		var p: Player = world.players.get(peer) if peer > 0 else null
		if p == null:
			continue
		if p.line != Player.Line.NONE:
			busy = true
			_cast_ever = true
		if p.line == Player.Line.OUT and p.hook.y < world.base.water_level(p.hook) - 0.8:
			_bring[peer] = float(_bring.get(peer, 0.0)) + delta
			if _bring[peer] > 1.4:
				_bring[peer] = -11.0             # it got away? Then there's another one
				world.shoal.bring(EASY, randf_range(0.18, 0.34), p)
		elif p.line == Player.Line.NONE:
			_bring[peer] = 0.0
	if more.has("hop"):
		var here := Clock.now - float(more.hop)
		if not more.has("off") and here > 11.0:
			_hop_off()
		elif more.has("off") and Clock.now - float(more.off) > 2.5:
			_go(Step.AFTER)
		return
	if _got.is_empty():
		if not busy and t > (IDLE if not _cast_ever else IDLE * 1.6):
			more["hop"] = Clock.now
			_tell(step, more)
		elif t > FISH_MOST and not _fighting():
			_go(Step.AFTER)
		return
	var all := true
	for peer: int in boat.crew:
		all = all and (peer <= 0 or _got.has(peer))
	var waited := Clock.now - _first_got
	if waited > 6.5 and (all or waited > 22.0) and not _fighting():
		_go(Step.AFTER)


func _hop_off() -> void:
	if step == Step.FISH and more.has("hop") and not more.has("off"):
		more["off"] = Clock.now
		_tell(step, more)


func _fighting() -> bool:
	for peer: int in boat.crew:
		var p: Player = world.players.get(peer) if peer > 0 else null
		if p != null and p.line == Player.Line.FIGHT and at() < 130.0:
			return true
	return false


## All of them the same way, whatever they were doing.
func _scatter() -> void:
	var from := boat.global_position - Vector3(cos(float(more.way)), 0, sin(float(more.way))) * 30.0
	for f: Shoal.Fish in world.shoal.fish.values():
		if f.mode != Shoal.Mode.HOOKED and f.pos.distance_squared_to(boat.global_position) < 8100.0:
			world.shoal._flee(f, from)


## The rest of the still sea, in front of whoever steers.
func _darker() -> void:
	var who: Player = world.players.get(boat.crew[0])
	if who == null:
		who = world.me
	var yaw := who.yaw if who != null else boat.rotation.y
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(-ahead.y, ahead.x)
	var mid := Vector2(boat.global_position.x, boat.global_position.z) + ahead * 31.5 + side * 5.0
	world.calm.lay(world.calm.now.at, REACH, 9.0, {"from": world.calm.now.from, "stars": world.calm.now.stars, "low": Vector4(mid.x, mid.y, atan2(ahead.x, -ahead.y), 0), "low_from": Clock.now + 1.0, "glim": Clock.now + 6.0, "flick": Clock.now + FLICK})


## No bites from others, and none at all once it's quiet.
func keeps_fish_off(p: Player) -> bool:
	return boat != null and boat.rider(p.id) >= 0


## Host: morning, and everybody lies on the beach.
func finish() -> void:
	if not running() or not multiplayer.is_server():
		return
	var crew := Array(boat.crew).filter(func(peer: int) -> bool: return peer > 0)
	over = true
	world.calm._is.rpc(CalmPatch.NONE)
	_morning()
	since = Clock.now
	_tell(Step.NONE, {})
	for peer: int in crew:
		beach.wash(peer)
	world.save_world()


# ------------------------------------------------------------------ skipping

## Escape or the jump key held down. One vote of whoever's world it is counts at once.
func _skip(delta: float) -> void:
	if world.me == null or boat == null or boat.rider(world.me.id) < 0 or step == Step.DARK:
		_held = 0.0
		return
	var on := Controls.held("up") or _esc >= 0.0
	var was := _held
	_held = clampf(_held + (delta if on else -delta * 3.0), 0.0, HOLD)
	if _held >= HOLD and was < HOLD:
		_vote.rpc_id(1, true)
	elif _held < HOLD and was >= HOLD:
		_vote.rpc_id(1, false)


func ring() -> float:
	return _held / HOLD if _held > 0.12 else -1.0


@rpc("any_peer", "reliable", "call_local")
func _vote(on: bool) -> void:
	var peer := Net.sender()
	if not multiplayer.is_server() or not running() or boat.rider(peer) < 0 or step == Step.DARK:
		return
	if on:
		_votes[peer] = true
	else:
		_votes.erase(peer)
	if on and peer == 1:
		_go(Step.DARK, {"skipped": true})
	else:
		_count_votes()


## Host: all of them? Then it's over. And everybody reads how many there are.
func _count_votes() -> void:
	var aboard := Array(boat.crew).filter(func(other: int) -> bool: return other > 0)
	var yes := aboard.filter(func(other: int) -> bool: return _votes.has(other)).size()
	if yes == aboard.size() and yes > 0:
		_go(Step.DARK, {"skipped": true})
		return
	for other: int in aboard:
		_voted.rpc_id(other, yes, aboard.size())


@rpc("authority", "unreliable_ordered", "call_local")
func _voted(yes: int, of: int) -> void:
	wants = Vector2i(yes, of)


## Escape still opens the pause screen here when it's only tapped.
func _input(event: InputEvent) -> void:
	if not Net.active or not bare or beach.waking or not event.is_action("menu"):
		return
	if Controls.menu_open:
		_esc = -1.0
		return
	if event.is_pressed() and not event.is_echo():
		_esc = 0.0
		get_viewport().set_input_as_handled()
	elif event.is_released() and _esc >= 0.0:
		_esc = -1.0
		get_viewport().set_input_as_handled()
		var menu: Variant = world.get_parent().get("menu")
		if step != Step.DARK and _held < HOLD * 0.5 and menu is Menu:
			(menu as Menu).open_pause()


# ------------------------------------------------------------------ hands, eyes and paws

## What we look at in the small boat and on the beach. True when nothing else has a say.
func hands(h: Hands) -> bool:
	if beach.waking:
		beach.wake_hands()
		return true
	if boat == null or boat.rider(h.player.id) < 0:
		return beach.hands(h)
	var me := h.player
	var scoop := world.shoal.net_target(me)
	if me.angler.state == Angler.State.FIGHT:
		return true
	if scoop >= 0:
		h.prompt = "E  Scoop the fish"
		if Controls.tapped("interact"):
			world.shoal.request_land.rpc_id(1, scoop, Save.gear_level("net"))
	elif not _offer.is_empty():
		_offer.left -= get_physics_process_delta_time()
		if LandedFish.shown():
			LandedFish._up._t = minf(LandedFish._up._t, 2.2)
		h.prompt = "E  Put it back"
		if Controls.tapped("interact"):
			_put_back()
		elif _offer.left <= 0.0 or me.angler.state != Angler.State.IDLE:
			_offer = {}
	elif more.has("hop") and not more.has("off") and Clock.now - float(more.hop) > 1.6:
		h.prompt = "E  Put it back"
		if Controls.tapped("interact"):
			_help_it.rpc_id(1)
	elif boat.rider(me.id) > 0 and may_row() and boat.stick_free() and me.angler.state == Angler.State.IDLE:
		var to := boat.grip() - me.eye()
		if to.length() < 3.4 and (me.look_basis() * Vector3.FORWARD).dot(to.normalized()) > 0.90:
			h.prompt = "E  Steer"
			if Controls.tapped("interact"):
				_steer.rpc_id(1)
	return true


@rpc("any_peer", "reliable", "call_local")
func _steer() -> void:
	if multiplayer.is_server() and running() and boat != null:
		boat.swap(Net.sender())


@rpc("any_peer", "reliable", "call_local")
func _help_it() -> void:
	if multiplayer.is_server() and boat != null and boat.rider(Net.sender()) >= 0:
		_hop_off()


func _on_caught(species: int, weight: float) -> void:
	if boat == null or world.me == null or boat.rider(world.me.id) < 0:
		return
	_offer = {"species": species, "weight": weight, "left": 6.0}
	caught = true
	_caught_one.rpc_id(1)


@rpc("any_peer", "reliable", "call_local")
func _caught_one() -> void:
	if multiplayer.is_server() and step == Step.FISH:
		if _got.is_empty():
			_first_got = Clock.now
		_got[Net.sender()] = true


func _put_back() -> void:
	for i in range(Save.bag.size() - 1, -1, -1):
		var f: Dictionary = Save.bag[i]
		if int(f.species) == int(_offer.species) and is_equal_approx(float(f.weight), float(_offer.weight)):
			Save.bag.remove_at(i)
			Save.touch()
			break
	if LandedFish.shown():
		LandedFish._up.queue_free()
	_tossed.rpc(int(_offer.species))
	_offer = {}


@rpc("any_peer", "reliable", "call_local")
func _tossed(species: int) -> void:
	if view != null and species >= 0 and species < FishDB.LIST.size():
		view.toss(Net.sender(), species)


func eyes(p: Player, delta: float) -> void:
	beach.eyes(p, delta)
	if view != null:
		view.eyes(p)


## One paw on the stick, for whoever steers and has it free.
func paws(paws_: Paws, who: Player, want: Array[Vector3], sure: Array) -> void:
	if boat == null or boat.crew[0] != who.id or who.line != Player.Line.NONE or LandedFish.shown():
		return
	var to := paws_.to_local(boat.grip())
	var arm := to - Paws.SHOULDERS[0]
	if arm.length() < 1.25 and to.z < 0.1:
		want[0] = Paws.SHOULDERS[0] + arm.limit_length(0.98)
		sure[0] = true


## Only the bar of the rod and our own line of words stay on the screen.
func tidy_screen(hud: Hud) -> void:
	var out := bare
	# What speaks to somebody new waits until they've had a look round on the beach.
	var steps: Variant = hud.get("steps")
	if _was_bare and not out and steps != null:
		steps.begin()
		steps._wait = 8.0
	_was_bare = out
	for part: String in ["first_line", "deeds"]:
		var node := hud.get(part) as Control
		if node != null and node.is_processing() == out:
			node.set_process(not out)
			node.visible = not out
	hud._corner.visible = not out and world.fair.arcade.at(world.me.id) == 0      # the score of an arcade game is up there
	hud._feed.visible = not out
	hud._pickup_box.visible = not out
	hud.hook_glass.modulate.a = 0.0 if out else 1.0
	if out:
		hud._hotbar.visible = false
		hud._note.visible = false
		hud._build_hint.text = ""
		hud._hot_name.modulate.a = 0.0
