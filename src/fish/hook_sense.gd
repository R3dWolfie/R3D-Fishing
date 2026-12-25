class_name HookSense
extends RefCounted
## What the fish around our own hook are up to, and at most one short line about it: only
## what the picture can't show. Reads only what this computer already sees, so a guest is
## told the same as the host.

enum Feel { QUIET, ABOUT, SHY, CURIOUS, NIBBLE, BITE, FIGHT }

const SIGHT := 9.0               # near enough to look at
const ABOUT := 15.0              # near enough to notice the hook before long
const AROUND := 26.0             # sideways, for what lives above or below
const LOOK_EVERY := 0.2
const LURE_TURN := 7.0           # seconds for two things to say in turns

var pal: FishView                # the one worth looking at
var feel := Feel.QUIET
var words := ""
var way := 0                     # 1 when more fish live further down, -1 further up
var aside := 0.0                 # 1 when there's something to look at on the right, -1 on the left
var _was := {}                   # fish -> how far from the hook at the last look
var _closing := {}               # fish -> how fast it comes nearer, evened out
var _left := 0.0
var _nibbled := -10.0
var _hook_was := 0.0
var _bottom_until := 0.0
var _set_was := -1.0             # how deep it was set when it last touched the floor


func nibbled() -> void:
	_nibbled = Clock.now


## Looks around now and then. True when it did.
func step(delta: float, p: Player) -> bool:
	_left -= delta
	if _left > 0.0:
		return false
	var since := LOOK_EVERY - maxf(_left, -LOOK_EVERY)
	_left = LOOK_EVERY
	if p.angler.state == Angler.State.FIGHT:
		_fight(p)
	else:
		_wait(p, since)
	return true


func _fight(p: Player) -> void:
	var a := p.angler
	feel = Feel.FIGHT
	way = 0
	pal = p.world.shoal.views.get(a.fish)
	aside = pal.trick.glass_way() if pal != null and pal.trick != null else 0.0
	words = "Close to the rocks" if a._rock > 0.62 and a.fight != null and not a.fight.easy() else ""


func _wait(p: Player, since: float) -> void:
	aside = 0.0
	var a := p.angler
	var shoal := p.world.shoal
	var deep := -p.hook.y
	var caved := p.world.caves.is_inside(p.hook)
	var glow := p.glow_bait or Baits.item(p.fishing_bait) == DeepData.LURE
	var others: Array[Vector3] = []
	for o: Player in p.world.players.values():
		if o != p and o.line != Player.Line.NONE:
			others.append(o.hook)
	var was := _was
	var closing := _closing
	_was = {}
	_closing = {}
	var best := INF
	var next: FishView = null
	var near_shy := 0            # close by, and only for glow bait
	var shy: FishView = null
	var about := 0
	var deeper := 0
	var higher := 0
	var too_deep := 0            # past the end of this line
	var level := minf(p.bobber.y, 0.0)                  # a cave's or a moon pool's own water, or the sea
	var ground := -a._bottom
	var reach := a.max_depth() - level
	var pulled: FishView = null
	var touching := false
	for id: int in shoal.views:
		var v: FishView = shoal.views[id]
		var to := v.target - p.hook
		var far := to.length()
		if far > ABOUT and Vector2(to.x, to.z).length_squared() > AROUND * AROUND:
			continue
		var s := FishDB.get_species(v.species)
		if s.get("cave", false) != caved:
			continue
		if s.has("isle") and int(s.isle) < Legends.ISLE and not p.world.isles.quests.allows_hook(p.id, int(s.isle)):
			continue
		var eats: bool = glow or not s.glow
		var band: Vector2 = s.depth
		var here := shoal.wants(v.species, deep, glow, caved)
		if not here:
			if eats and not caved:
				if deep <= band.x - 1.0:
					if band.x > reach:
						too_deep += 1
					elif band.x < ground:
						deeper += 1
				elif deep >= band.y + 1.5:
					higher += 1
			elif not eats and far < ABOUT:
				near_shy += 1
				shy = v if shy == null or far < SIGHT else shy
		elif far < ABOUT:
			about += 1
		if far > SIGHT:
			continue
		var theirs := others.any(func(h: Vector3) -> bool: return h.distance_squared_to(v.target) < far * far)
		var pull := 0.0
		if was.has(id):
			pull = lerpf(float(closing.get(id, 0.0)), (float(was[id]) - far) / since, 0.65)
		_was[id] = far
		_closing[id] = pull
		# Fish on their way to a hook swim more than twice as fast as fish with nothing to do.
		var lured: bool = here and not theirs and (pull > float(s.speed) * 0.62 or far < 1.1 or v == pal and feel in [Feel.CURIOUS, Feel.NIBBLE] and pull > -0.8 and far < 1.9 + float(s.length) * 0.6)
		if lured:
			if pulled == null or far < p.hook.distance_to(pulled.target):
				pulled = v
				touching = far < 0.9
		var score := far - (4.0 if here else 0.0) - (1.5 if v == pal else 0.0)
		if score < best:
			best = score
			next = v
	if p.line == Player.Line.BITE and shoal.views.has(a.fish):
		pal = shoal.views[a.fish]
		feel = Feel.BITE
	elif pulled != null:
		pal = pulled
		feel = Feel.NIBBLE if touching or Clock.now - _nibbled < 0.9 else Feel.CURIOUS
	else:
		pal = next
		feel = Feel.ABOUT if about > 0 else (Feel.SHY if near_shy > 0 else Feel.QUIET)
	way = 0
	if feel in [Feel.QUIET, Feel.SHY] and deeper + higher > 0:
		way = 1 if deeper >= higher else -1
	words = _say(p, about, shy, too_deep)


func _say(p: Player, about: int, shy: FishView, too_deep: int) -> String:
	var a := p.angler
	var deep := -p.hook.y
	if feel == Feel.BITE:
		return ""                    # the screen says which key, the glass shows the rest
	if feel in [Feel.CURIOUS, Feel.NIBBLE]:
		return "%s is curious" % (FishDB.get_species(pal.species).name if knows(pal.species) else "Something new")
	# Nothing new to say while the hook is still going up or down.
	var moved := absf(p.hook.y - _hook_was)
	_hook_was = p.hook.y
	if moved > 0.3:
		return words if feel != Feel.QUIET else ""
	if p.hook.y < a._bottom + 0.7 and a.set_depth > minf(p.bobber.y, 0.0) - p.hook.y + 0.9:
		if a.set_depth > _set_was:
			_bottom_until = Clock.now + 2.6
		_set_was = a.set_depth
		if Clock.now < _bottom_until:
			return "That's the bottom"
	else:
		_set_was = -1.0
	if fposmod(Clock.now, LURE_TURN * 2.0) > LURE_TURN:
		var why := lure_words(p.fishing_bait, deep)
		if why:
			return why
	if feel == Feel.ABOUT:
		return "One fish about" if about == 1 else "%d fish about" % about
	if feel == Feel.SHY:
		return "%s wants glow bait" % (FishDB.get_species(shy.species).name if knows(shy.species) else "This one")
	if way != 0:
		return "More fish further down" if way > 0 else "More fish higher up"
	if too_deep > 0:
		return "They live deeper than this line"
	return "Nobody about just now"


## Why the lure on the hook isn't helping, or "".
static func lure_words(code: int, deep: float) -> String:
	var id := Baits.item(code)
	if not Baits.LIST.has(id) or id == DeepData.LURE or not Baits.targets(code, deep).is_empty():
		return ""
	var bait: Array = Baits.LIST[id]
	var band: Vector2 = bait[6]
	if deep < band.x:
		return "%s works from %d m" % [bait[0], roundi(band.x)]
	if deep > band.y:
		return "%s works down to %d m" % [bait[0], roundi(band.y)]
	return "%s works %s" % [bait[0], "around sunrise" if bait[7] == "dawn" else "after dark"]


## Fish we've caught before go by their name.
static func knows(species: int) -> bool:
	return Save.log_book.has(str(species))
