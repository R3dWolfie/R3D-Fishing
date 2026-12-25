class_name WarmSprings
extends Node3D
## Small warm springs on the sea floor, from the shallows down to the Smoker Field. They
## stand on the frozen ground like any other thing, always in the same places. A column of
## bubbles and golden specks shows from afar, little fish and crabs keep warm there, the
## water lifts you gently, and a spring cap turns the warmth into sparks.
## Which ones a player has found is kept with the player and drawn on their map.

## Where, how warm (into WARMTH) and how big. Deeper is warmer.
const LIST := [
	["Teacup", Vector2(44, 74), 0, 0.8], ["Footbath", Vector2(-82, 44), 0, 0.85], ["Porridge Bowl", Vector2(104, 170), 0, 0.9],
	["Soup Pot", Vector2(188, -38), 1, 0.95], ["Old Slipper", Vector2(-286, 80), 1, 0.95], ["The Nest", Vector2(224, -58), 1, 1.0],
	["Sleepy Kettle", Vector2(-226, 170), 1, 1.0], ["Loaf Tin", Vector2(-124, -130), 2, 1.05], ["Grumbler", Vector2(374, 62), 2, 1.1],
	["Stockpot", Vector2(-256, 278), 2, 1.05], ["Big Bath", Vector2(144, -210), 2, 1.15], ["Copper Tub", Vector2(194, 309), 2, 1.05],
	["The Galley", Vector2(-118, -268), 2, 1.1], ["Night Lamp", Vector2(20, -256), 2, 1.1], ["Grandfather", Vector2(212, -316), 3, 1.3],
	["The Oven", Vector2(224, -269), 3, 1.2], ["The Cauldron", Vector2(302, -280), 3, 1.25], ["Hearthstone", Vector2(260, -280), 3, 1.2],
]
const WARMTH := ["lukewarm", "warm", "hot", "very hot"]
const TONES := [Color("ffd9a0"), Color("ffbf7a"), Color("ff9a5c"), Color("ff7d4a")]
const SPARKS := [5.0, 8.0, 12.0, 18.0]
const HIGH := 20.0                   # how far up its bubbles go
const WIDE := 2.0                    # where the water is warm enough to feel
const PUSH := 9.0
const FOUND := 11.0                  # this close and it's yours to remember
const NEAR := 95.0                   # drawn within this
const BARE := 0
const CAPPED := 1
const BUILT := 2
const COSY := 14.0                   # a room this close is warmed by it

var world: World
var spots := PackedVector3Array()
var _views: Array[Node3D] = []
var _lights: Array[OmniLight3D] = []
var _top: Array[int] = []            # BARE, CAPPED or BUILT
var _checked := {}                   # spring -> the base when we last looked at it
var _look_left := 0.0
var _sound_left := 2.0
var _felt := {}


func _ready() -> void:
	for spring: Array in LIST:
		var at: Vector2 = spring[1]
		spots.append(Vector3(at.x, world.terrain.height(at.x, at.y), at.y))
		_top.append(BARE)
	if DisplayServer.get_name() == "headless":
		return
	for i in spots.size():
		_views.append(SeaLooks.spring(self, i))
	for i in 2:
		var light := OmniLight3D.new()
		light.light_color = Color("ffb277")
		light.omni_range = 8.0
		light.light_energy = 0.0
		light.light_volumetric_fog_energy = 0.0      # it lit the haze in square blocks
		add_child(light)
		_lights.append(light)


func reset() -> void:
	_felt.clear()
	_checked.clear()


static func tidy(saved: Variant) -> Array:
	var known := LIST.map(func(spring: Array) -> String: return spring[0])
	return (saved as Array).filter(func(n: Variant) -> bool: return n is String and known.has(n)) if saved is Array else []


static func title(i: int) -> String:
	return LIST[i][0]


static func sparks(i: int) -> float:
	return SPARKS[LIST[i][2]] if i >= 0 else 0.0


## For the reef: nothing grows right on a spring. From the list, so it works before we're ready.
static func close(at: Vector3, reach: float) -> bool:
	for spring: Array in LIST:
		if Vector2(at.x, at.z).distance_squared_to(spring[1]) < reach * reach:
			return true
	return false


## The nearest spring within `reach` of a place, or -1.
func near(at: Vector3, reach: float) -> int:
	var best := -1
	var gap := reach * reach
	for i in spots.size():
		var off := spots[i].distance_squared_to(at)
		if off <= gap:
			gap = off
			best = i
	return best


## How high the bubbles of a spring go: never quite to the top.
func column(i: int) -> float:
	return minf(HIGH, SeaPower.STILL - spots[i].y - 0.4)


## Do bubbles rise here? Not from under a home, but round a cap they do.
func blows(i: int) -> bool:
	return top(i) != BUILT


## What a spring cap standing here makes.
func power_at(at: Vector3) -> float:
	return sparks(near(at, 0.6))


## How warm the water is here, 0 to 1: strongest over the mouth, gone a room's height above it.
func warmth(at: Vector3) -> float:
	if at.y > -3.0:
		return 0.0
	var best := 0.0
	for i in spots.size():
		var up := at.y - spots[i].y
		if up < -0.5 or up > HIGH * 0.6:
			continue
		var off := Vector2(at.x - spots[i].x, at.z - spots[i].z).length_squared()
		var wide := WIDE + up * 0.08
		if off < wide * wide:
			best = maxf(best, (1.0 - off / (wide * wide)) * (1.0 - smoothstep(HIGH * 0.25, HIGH * 0.6, up)))
	return best


## Speed to add to somebody swimming here, each second.
func lift(p: Player) -> float:
	var warm := warmth(p.eye())
	return warm * PUSH if warm > 0.1 else 0.0


## Looking at a spring: what it is and what it's good for. True when it has the prompt.
func hands(h: Hands) -> bool:
	var eye := h.player.eye()
	var i := near(eye, 7.0)
	if i < 0 or top(i) != BARE:
		return false
	var to := spots[i] + Vector3.UP * 0.25 - eye
	if to.length() > 6.0 or to.normalized().dot(h.player.look_basis() * Vector3.FORWARD) < 0.86:
		return false
	h.prompt = "%s, a %s spring" % [title(i), WARMTH[LIST[i][2]]]
	# A cap means nothing before there's a home below to light: until then a spring is only a warm, pretty place.
	h.power_hint = SeaWords.WARM[LIST[i][2]] if Power.available() and Topics.idea(world, "spring_sparks") else ""
	return true


func draw_on(chart: MapPage.Chart) -> void:
	for found: String in Save.springs_found:
		for i in LIST.size():
			if LIST[i][0] != found:
				continue
			var at: Vector2 = (LIST[i][1] + Vector2(500, 500)) / 1000.0 * chart.size
			chart.draw_circle(at, 5.5, UiKit.INK)
			chart.draw_circle(at, 3.8, TONES[LIST[i][2]])
			chart.mark(at, 5.5, LIST[i][0])


func _process(delta: float) -> void:
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = 0.4
		_look()
	_sound_left -= delta


## Slow: who found what, what's in sight, and which two get a real light.
func _look() -> void:
	var me := world.me
	if me == null or not Net.active:
		return
	var eye := me.eye()
	var i := near(eye, FOUND)
	if i >= 0 and me.under and not Save.springs_found.has(title(i)):
		Save.springs_found.append(title(i))
		Save.touch()
		me.angler.message.emit("You found %s. It's on your map now" % title(i))
	elif i >= 0 and warmth(eye) > 0.25 and not _felt.has(i):
		_felt[i] = true
		me.angler.message.emit("The water is warm here, and it lifts you a little")
	if _views.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	eye = cam.global_position
	var close: Array[int] = []
	for n in spots.size():
		var seen := eye.distance_squared_to(spots[n]) < NEAR * NEAR and eye.y < 3.0
		if seen:
			close.append(n)
			SeaLooks.spring_capped(_views[n], top(n) == CAPPED, SeaPower.clear_above(world.base, spots[n], column(n)) / column(n))
		_views[n].visible = seen and _top[n] != BUILT
	close.sort_custom(func(a: int, b: int) -> bool: return spots[a].distance_squared_to(eye) < spots[b].distance_squared_to(eye))
	for n in _lights.size():
		var on := n < close.size() and _views[close[n]].visible
		_lights[n].visible = on
		if on:
			_lights[n].position = spots[close[n]] + Vector3.UP * 0.9
			_lights[n].light_energy = 0.7 + 0.25 * float(LIST[close[n]][2])
	if _sound_left <= 0.0 and i >= 0:
		_sound_left = randf_range(3.0, 5.5)
		Sfx.play_at("spring_murmur", spots[i], -12.0, randf_range(0.9, 1.15), 16.0)


## What stands on a spring: nothing, its cap, or a home somebody built there before springs
## were found, which stays as it is.
## Asking every piece of a big base takes a while, so only after something was built.
func top(i: int) -> int:
	var stamp := Vector2i(world.base.pieces.size(), world.base._next_id)
	if _checked.get(i) != stamp:
		_checked[i] = stamp
		_top[i] = _look_on(i)
	return _top[i]


func _look_on(i: int) -> int:
	var at := spots[i]
	var c := Pieces.cell_of(at + Vector3.UP * 0.3)
	for l in range(0, 2):
		if world.base.slots.has(Base.key(c + Vector3i(0, l, 0), 1)):
			return BUILT
	for p: Base.Piece in world.base.pieces.values():
		if Pieces.LIST[p.kind].slot == "free" and p.pos.distance_squared_to(at) < 1.4:
			return CAPPED if p.kind == SeaPower.CAP else BUILT
	return BARE


## Is a room here warmed by a spring? For Cosy.
func warms(at: Vector3) -> bool:
	return near(at, COSY) >= 0
