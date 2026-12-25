class_name LandingHelp
extends Node
## Holding on to a friend with a fish on the line. Stand by them and hold E: the line bears more
## and the fish tires sooner. Left mouse heaves together, best while the line isn't running hot,
## so whoever helps watches the rod as well. It's a hand, never needed: every fish can be landed alone.

const REACH := 2.9                 # between the two of you, on the host
const BEAT := 0.25                 # how often we say we're still holding on
const LEASE := 0.9                 # and how long the host believes it
const HEAVE := 1.0                 # seconds between two heaves
const MOST := 3                    # more than this only cheer
const HOT := 0.80                  # tension a heave makes worse
const EASY := 0.58
const SAME := 0.45                 # heaves this close together are one

var together: Together
var mine := 0                      # who we hold on to
var helpers := {}                  # angler -> [peers], the same for everyone
var _beat := 0.0
var _heave_wait := 0.0
var _since := 0.0
var _tugs := {}                    # peer -> Clock.now of their last heave
var _held := {}                    # host: peer -> [angler, until]
var _heaved := {}                  # host: peer -> when
var _scooped := {}                 # angler -> [who scooped, when], for the words after it
var _clock := 0.0


func _ready() -> void:
	Net.ended.connect(func(_why: String) -> void:
		mine = 0
		for list: Dictionary in [helpers, _tugs, _held, _heaved, _scooped]:
			list.clear())
	Net.left.connect(func(peer: int, _who: String) -> void: _held.erase(peer))


func can_hold(p: Player, friend: Player) -> bool:
	# Whoever is third in the row stands further off than one can reach.
	var far := REACH + (1.4 if mine == friend.id else 0.0) if friend != null else 0.0
	return friend != null and friend.line == Player.Line.FIGHT and not p.swimming and p.riding == null and p.eye().distance_to(friend.eye()) < far


func start(angler: int) -> void:
	if mine != angler:
		mine = angler
		_beat = 0.0
		_heave_wait = 0.35
		_since = 0.0


## Our keys while we hold on.
func hold(h: Hands, delta: float) -> bool:
	if mine == 0:
		return false
	var p := h.player
	var friend: Player = together.world.players.get(mine)
	_since += delta
	# With tap to reel, a second press lets go instead.
	var off := Controls.tapped("interact") and _since > 0.2 if Settings.now.reel_tap else not Controls.held("interact")
	if off or not can_hold(p, friend):
		mine = 0
		_let_go.rpc_id(1)
		return false
	_beat -= delta
	_heave_wait -= delta
	if _beat <= 0.0:
		_beat = BEAT
		_hold.rpc_id(1, mine)
	var hot := friend.tension
	var how := "Now heave" if hot < EASY else ("Easy" if hot < HOT else "Wait, the line is hot")
	h.prompt = "Holding on to %s\n%s" % [Net.name_of(mine), how]
	# The other button, for the one that holds on is down all the while.
	h.keys = "HIT  Heave" + ("    E  Let go" if Settings.now.reel_tap else "")
	if Controls.tapped("hit") and _heave_wait <= 0.0:
		_heave_wait = HEAVE
		_heave.rpc_id(1)
	# Look along the line with them.
	p.shake = maxf(p.shake, maxf(0.0, hot - 0.6) * 0.35)
	return true


# ------------------------------------------------------------------ on the host

@rpc("any_peer", "unreliable", "call_local")
func _hold(angler: int) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Player = together.world.players.get(peer)
	var friend: Player = together.world.players.get(angler)
	if p == null or friend == null or friend.line != Player.Line.FIGHT or p.swimming or not together.close(p, friend, REACH + (1.6 if _held.has(peer) else 0.6)):
		return
	var others := 0
	for other: int in _held:
		if other != peer and _held[other][0] == angler:
			others += 1
	if others >= MOST:
		return
	_held[peer] = [angler, _clock + LEASE]


@rpc("any_peer", "reliable", "call_local")
func _let_go() -> void:
	if multiplayer.is_server():
		_held.erase(Net.sender())


@rpc("any_peer", "reliable", "call_local")
func _heave() -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	if not _held.has(peer) or _clock < float(_heaved.get(peer, -9.0)) + HEAVE * 0.8:
		return
	_heaved[peer] = _clock
	# Two or three at the same moment move it a good deal further.
	var many := 0
	for other: int in _held:
		if _held[other][0] == _held[peer][0] and _clock - float(_heaved.get(other, -9.0)) < SAME:
			many += 1
	_tug.rpc(_held[peer][0], peer, many)


func _physics_process(delta: float) -> void:
	_clock += delta
	if not Net.active or not multiplayer.is_server() or _held.is_empty() and helpers.is_empty():
		return
	var now := {}
	var over: Array[int] = []        # whose fish is landed, or gone
	for peer: int in _held.keys():
		var angler: Player = together.world.players.get(_held[peer][0])
		if _clock > float(_held[peer][1]) or angler == null or angler.line != Player.Line.FIGHT or not together.world.players.has(peer):
			if angler != null and angler.line != Player.Line.FIGHT and angler.id not in over:
				over.append(angler.id)
			_held.erase(peer)
		else:
			now.get_or_add(angler.id, []).append(peer)
	if now != helpers:
		_helpers.rpc(now, over)


func send_to(peer: int) -> void:
	if not helpers.is_empty():
		_helpers.rpc_id(peer, helpers, [])


# ------------------------------------------------------------------ everyone

@rpc("authority", "reliable", "call_local")
func _helpers(all: Dictionary, over: Array) -> void:
	var me := together.world.me
	if me != null:
		for peer: int in all.get(me.id, []):
			if not helpers.get(me.id, []).has(peer):
				together.noted.emit("%s is holding on to you" % Net.name_of(peer))
				Sfx.play("creak", -14.0, 1.25)
	var before := helpers
	helpers = all
	for angler: int in over:
		together.heavy.over(angler, before.get(angler, []))
	if me != null and me.angler.fight != null:
		me.angler.fight.help = helpers.get(me.id, []).size()


@rpc("authority", "reliable", "call_local")
func _tug(angler: int, peer: int, many: int) -> void:
	_tugs[peer] = Clock.now
	var me := together.world.me
	if me == null:
		return
	if angler == me.id and me.angler.fight != null:
		me.angler.fight.heave(many)
		together.heavy.heaved()
		me.kick.x -= 0.03
		_tugs[me.id] = Clock.now
	if peer == me.id:
		me.kick.x -= 0.03
	var p: Player = together.world.players.get(peer)
	if p != null:
		Sfx.play_at("creak", p.global_position + Vector3.UP, -9.0, 1.15, 16.0)
		if many > 1:
			Sfx.play_at("old_heave", p.global_position + Vector3.UP, -8.0, 1.7, 20.0)


## The angler asks at the start of a fight: they may be holding on already.
func strong(angler: int) -> int:
	return helpers.get(angler, []).size()


func pulling(peer: int) -> bool:
	for angler: int in helpers:
		if peer in helpers[angler]:
			return true
	return false


## 1 right after a heave, then back to 0.
func tug(peer: int) -> float:
	var t := Clock.now - float(_tugs.get(peer, -9.0))
	return sin(clampf(t / 0.55, 0.0, 1.0) * PI) if t >= 0.0 and t < 0.55 else 0.0


## Our own two, on the waist of whoever is in front of us.
func paws(view: Paws, want: Array[Vector3], sure: Array) -> void:
	if mine == 0:
		return
	var me := together.world.me
	var front := together.heavy._front_of(me)
	var back := 0.12 * tug(Net.my_id())
	for i in 2:
		want[i] = Vector3(-0.17 if i == 0 else 0.17, -0.24, -0.72 + back)
		if front != null and not front.local and front.global_position.distance_to(me.global_position) < 2.2 and me.boat() == null:
			var from: Vector3 = Paws.SHOULDERS[i]
			want[i] = from + (view.to_local(HeavyPull.waist(front, i)) - from).limit_length(1.05)
			sure[i] = true


func scooped(owner_: int, peer: int) -> void:
	if owner_ != peer:
		_scooped[owner_] = [peer, Clock.now]


## The words after a catch, for whoever had a paw in it.
func landed(angler: int, species: int, _weight: float) -> void:
	var with: Array = helpers.get(angler, []).duplicate()
	var net: Array = _scooped.get(angler, [])
	_scooped.erase(angler)
	if not net.is_empty() and Clock.now - float(net[1]) < 2.0 and net[0] not in with:
		with.append(net[0])
	if with.is_empty():
		return
	var me := Net.my_id()
	var fish: String = FishDB.get_species(species).name
	if angler == me:
		together.told.emit("Landed with %s" % names(with))
		Save.tally_up("landed_together")
	elif me in with:
		together.noted.emit("You and %s landed a %s" % [Net.name_of(angler), fish])
		Sfx.play("jingle", -8.0, 1.06)
		Save.tally_up("landed_together")


static func names(who: Array) -> String:
	var all := who.map(func(id: int) -> String: return Net.name_of(id))
	if all.size() < 2:
		return all[0] if not all.is_empty() else ""
	return ", ".join(all.slice(0, -1)) + " and " + str(all[-1])
