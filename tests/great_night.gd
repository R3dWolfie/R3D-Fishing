extends "res://tests/great_stage.gd"
## The whole night through one player's eyes, for a film. Seconds count from the first ring, as
## in the music. Any stretch of it can be recorded by itself: --film=night --from=31.2 --to=66.2

const T := preload("res://src/great/great_times.gd")
const STARTS := {T.Act.CALL: 0.0, T.Act.ANSWER: 27.0, T.Act.LEAP: 31.2, T.Act.FACE: 66.2, T.Act.RIDE: 85.4, T.Act.BYE: 152.0}
const CARRIES := 72.5                # Clover sets off on one of the three
const UP := {HAZEL: 78.6, MOSS: 79.3, 1: 80.2}
const DOWN := {HAZEL: 149.9, MOSS: 150.15, CLOVER: 150.4, 1: 150.9}
const PETS := [72.8, 74.0]
const ON_TOP := {1: Vector3(0.3, 0, -10.2), HAZEL: Vector3(-3.1, 0, -12.6), MOSS: Vector3(3.3, 0, -13.2), CLOVER: Vector3(-5.6, 0, -9.6)}
## Where we stand on the pier: [second, aside, metres from its end].
const WALK := [[-9.0, -0.35, 1.5], [2.6, -0.35, 1.5], [5.8, -0.15, 5.0], [27.8, -0.15, 5.0], [31.4, 0.0, 7.6], [70.4, 0.0, 7.6], [72.8, -1.15, 4.0], [81.0, -1.15, 4.0], [150.9, -0.8, 3.6], [999.0, -0.8, 3.6]]
const EYES_CALL := [[-3.0, 0.62, -0.10], [0.6, 0.62, -0.10], [2.0, 0.25, -0.04], [3.4, 0.0, -0.04], [5.8, -0.02, -0.04], [7.2, 0.24, -0.04], [9.6, 0.20, -0.04], [11.4, -0.02, -0.07], [13.0, -0.10, -0.06], [14.2, -0.26, -0.03], [16.4, -0.22, -0.02], [18.0, -0.46, -0.02], [18.9, -0.52, -0.02], [20.9, -0.46, -0.02], [22.6, -0.04, -0.03], [24.6, 0.05, -0.02], [28.0, 0.0, 0.0], [28.9, 0.02, 0.0], [31.2, 3.30, 0.04]]
const EYES_FACE := [[66.2, 0.13, 0.40], [68.0, 0.17, 0.37], [70.0, 0.28, 0.24], [71.6, 0.48, 0.16], [72.8, 0.52, 0.15], [74.5, 0.48, 0.17], [76.0, -1.32, 0.22], [77.4, -1.52, 0.24], [78.2, -1.42, 0.20], [79.6, 0.30, 0.30], [80.6, 0.35, 0.40], [81.4, 0.40, 0.12]]
## Where the friends stand: the same rows, and then where they look: [second, aside, metres from its end].
const THEIRS := {
	HAZEL: [[-9.0, 1.05, 4.6], [3.2, 1.05, 4.6], [5.6, 1.22, 1.3], [27.8, 1.22, 1.3], [31.0, 1.12, 2.5], [66.0, 1.12, 2.5], [999.0, 1.12, 2.5]],
	MOSS: [[-9.0, -1.05, 4.4], [2.4, -1.05, 4.4], [5.0, -1.24, 2.0], [27.8, -1.24, 2.0], [31.0, -1.10, 3.0], [67.5, -1.10, 3.0], [70.4, 0.55, 0.8], [999.0, 0.55, 0.8]],
	CLOVER: [[-9.0, 0.95, 6.6], [4.0, 0.95, 6.6], [7.0, 1.30, 2.9], [27.6, 1.30, 2.9], [30.6, 1.28, 9.4], [999.0, 1.28, 9.4]],
}
## On her head the way she looks is 0.
const EYES_RIDE := [[81.4, 0.10, -0.05], [82.6, 0.45, -0.08], [84.6, 0.40, -0.05], [86.4, 0.20, -0.06], [87.6, -0.30, -0.14], [90.4, -0.80, -0.30], [94.4, -1.25, -0.40], [97.9, -1.20, -0.36], [100.0, -0.10, -0.12], [101.4, 0.05, -0.10], [103.6, -1.50, -0.08], [106.4, -2.35, 0.0], [109.4, -2.20, 0.0], [111.9, -0.90, -0.25], [114.4, -0.50, -0.42], [116.4, -0.22, -0.54], [120.8, 0.0, -0.56], [122.4, 0.0, -0.30], [125.2, 0.0, -0.22],
	[127.2, 0.0, -0.04], [128.6, 0.45, -0.16], [130.0, 0.35, -0.12], [131.4, 0.0, 0.02], [133.0, 0.0, 0.16], [134.6, 0.0, 0.06], [136.6, 0.35, 0.02], [138.4, 0.75, 0.04], [140.2, 0.95, 0.04], [141.8, 0.20, -0.04], [144.0, 0.0, -0.04], [147.0, 0.0, -0.08], [149.6, 0.10, -0.10], [150.9, 0.10, -0.12]]
const EYES_BYE := [[150.9, 0.50, 0.12], [152.6, 0.46, 0.12], [156.0, 0.46, 0.12], [159.0, 0.42, 0.16], [161.0, 0.38, 0.06], [164.0, 0.34, -0.02], [165.0, 0.20, 0.0], [167.4, -2.50, 0.02], [168.8, -3.26, 0.02], [172.0, -3.32, 0.04]]
## Three looks from outside, each on a drum: [from, to, where, how wide]. What it looks at is her head, or a bit of her.
const OUTSIDE := [[121.4, 125.2, Vector3(260, 120, -300), 55.0], [127.4, 130.6, Vector3(236, 5.5, -190), 62.0], [139.4, 142.2, Vector3(-420, 20, -20), 60.0]]

var whole := 0.0
var _begins := 0.0
var _yaw := 0.0


func _film() -> void:
	Controls.clean = false
	main.hud._root.show()
	me().held = "hand"
	Save.hot = 8
	Settings.now.places = false
	Settings.now.chat = false
	Settings.now.names = false
	Settings.now.music = 1.0
	Settings.now.effects = 1.0
	Settings.now.volume = 1.0
	for key: String in ["music", "effects", "volume"]:
		Settings._apply(key)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), OS.get_cmdline_user_args().has("--no-music"))
	main.hud._note_left = 0.0
	# Only what one can do stands on the screen, or one would look at the numbers.
	for thing: Node in main.hud._root.get_children():
		if thing is CanvasItem and thing != main.hud._prompt:
			(thing as CanvasItem).modulate.a = 0.0
	me().camera.make_current()
	var act: int = T.Act.CALL
	for one: int in STARTS:
		if from >= STARTS[one]:
			act = one
	GreatMotion.made(T.Act.LEAP)
	GreatMotion.made(T.Act.FACE)
	GreatMotion.made(T.Act.RIDE)
	GreatMotion.made(T.Act.BYE, 1)
	GreatRide.survey()
	_begins = Clock.DAY * 3.70
	var warm := 1.2 if act != T.Act.CALL else 0.0
	Clock.now = _begins + from - warm
	whole = from - warm
	_people()
	if act == T.Act.BYE:
		great.act = T.Act.RIDE           # so that she knows she flew
	great._state(act, _begins + STARTS[act], false, true)
	while great.show_node == null or not great.show_node.big.made or _unsewn():
		great._state(act, _begins + STARTS[act], false, true)
		if great.show_node != null:
			great.show_node.big.ready_to_show()
		await get_tree().process_frame
	great.t = whole - STARTS[act]
	if act == T.Act.CALL:
		great._join(1, "bell")
	if act == T.Act.RIDE:
		for id: int in ON_TOP:
			great.ride.let_on(id)
		await get_tree().physics_frame
		await get_tree().physics_frame
		great.ride._lift = []
		me().deck.resting = false
	if from <= 0.0:
		# Night has to have fallen, and everything to be where it is, before the bell rings.
		great._stop()
		great.act = T.Act.NONE
		great.began = -1.0
		for i in int(4.0 / maxf(get_process_delta_time(), 0.01)):
			_people()
			await get_tree().process_frame
		great._state(act, _begins, false, true)
		great.t = 0.0
		great._join(1, "bell")
	while whole < from - 0.001:
		Clock.now += 0.05
		whole += 0.05
		_people()
		await get_tree().process_frame
	if great.showing():
		great.t = Clock.now - great.began        # it only follows slowly, and we've jumped ahead
	UiKit.clear(main.hud._feed)
	if OS.get_cmdline_user_args().has("--blind"):
		get_viewport().disable_3d = true   # only the sound of it
	var many := 0
	while whole < to - 0.001 and Time.get_ticks_msec() < budget * 1000.0:
		many += 1
		if many == 1:
			print("FILM FROM ", Engine.get_frames_drawn())
			var cam := get_viewport().get_camera_3d()
			print("PICTURE ", get_window().size, " ", get_viewport().get_visible_rect().size, " x", get_viewport().scaling_3d_scale, " lens ", cam.fov, " at ", cam.global_position, " pixels ", Settings.now.pixels)
		var delta := get_process_delta_time()
		Clock.now += delta
		whole += delta
		_people()
		_doing()
		await get_tree().process_frame
	print("FILM TO ", Engine.get_frames_drawn(), " frames ", many, " next ", snappedf(whole, 0.001), " act ", great.act, " at ", snappedf(great.t, 0.01))


## What we do ourselves, once each.
var _did := {}

func _once(what: String, at: float) -> bool:
	if whole < at or whole > at + 0.6 or _did.has(what):
		return false
	_did[what] = true
	return true


func _doing() -> void:
	var gestures := world.together.gestures
	if _once("ring", 0.0):
		great._rung.rpc(true)
	if _once("music", 6.6):
		world.play.band._plays.rpc(MOSS, PlayThings.GUITAR, 0, Clock.now, Band.NONE)
	if _once("lamp", 13.4):
		world.players[HAZEL].lamp = true
	if _once("wave", 18.6):
		gestures._show.rpc(CLOVER, Gestures.WAVE, 0, Vector3.ZERO, Clock.now)
	if _once("still", 28.4):
		world.play.band._stops.rpc(MOSS)
	if _once("dark", 31.4):
		world.players[HAZEL].lamp = false
	if _once("sits", 69.0) and world.shipyard.aboard(CLOVER) == null:
		world.little.rides[0].take_on(CLOVER)
	if _once("carries", CARRIES):
		great._carry.rpc(great.t)
	for i in PETS.size():
		if _once("pets%d" % i, PETS[i]):
			me().swing()
			great._pet.rpc_id(1)
	if _once("blinks", 76.0):
		gestures._show.rpc(HAZEL, Gestures.WAVE, 0, Vector3.ZERO, Clock.now)
	for id: int in UP:
		if _once("up%d" % id, UP[id]):
			great.ride.let_on(id)
	for id: int in DOWN:
		if _once("down%d" % id, DOWN[id]):
			great.ride.put_down(id)
	if _once("waves us off", 158.0):
		gestures._show.rpc(CLOVER, Gestures.WAVE, 0, Vector3.ZERO, Clock.now)


func _spot_on_pier(row: Array) -> Vector3:
	var i := 0
	while i < row.size() - 2 and whole >= row[i + 1][0]:
		i += 1
	var k := smoothstep(0.0, 1.0, clampf((whole - row[i][0]) / (row[i + 1][0] - row[i][0]), 0.0, 1.0))
	return PIER + Vector3(lerpf(row[i][1], row[i + 1][1], k), 0.05, lerpf(row[i][2], row[i + 1][2], k))


static func _turned(row: Array, t: float) -> float:
	for i in row.size() - 1:
		if t < row[i + 1][0]:
			return lerpf(row[i][1], row[i + 1][1], smoothstep(row[i][0], row[i + 1][0], t))
	return row[-1][1]


## Everybody where they are at this moment, and us looking where we look.
func _people() -> void:
	var up := world.shipyard.aboard(1) == great.ride
	var look := Vector2.ZERO
	if whole < 31.2:
		look = _turn(EYES_CALL, whole)
	elif whole < 66.2:
		look = _turn(LOOKS, whole - 31.2) + Vector2(TAU, 0)
	elif not up and whole < 90.0:
		look = _turn(EYES_FACE, whole)
	elif up:
		look = _turn(EYES_RIDE, whole)
		look.x += great.head_now().basis.get_euler().y
		if not great.ride._lift.is_empty():
			look = _turn(EYES_FACE, whole).lerp(look, smoothstep(0.2, 1.0, float(great.ride._lift[2])))
	else:
		look = _turn(EYES_BYE, whole)
	me().yaw = look.x + 0.012 * sin(whole * 0.9)
	me().pitch = look.y + 0.008 * sin(whole * 1.3)
	if not up:
		var at := _spot_on_pier(WALK)
		me().global_position = Vector3(at.x, me().global_position.y if absf(me().global_position.y - at.y) < 2.5 and me().global_position.y > at.y - 0.06 else at.y, at.z)
		me().velocity.x = 0.0
		me().velocity.z = 0.0
	elif great.ride._lift.is_empty() and me().deck.up:
		var to: Vector3 = ON_TOP[1]
		me().deck.at = Vector3(to.x, GreatRide.height(to.x, to.z), to.z)
	var row := 0
	for who: int in [HAZEL, MOSS, CLOVER]:
		var p: Player = world.players[who]
		var ship := world.shipyard.aboard(p.id)
		p.held = "item" if p.id == MOSS and whole > 6.0 and whole < 28.8 else "hand"
		p.held_item = PlayThings.GUITAR if p.held == "item" else ""
		p.swimming = false
		var late := whole - 0.25 - 0.18 * row
		var there := look
		if whole < 31.2:
			# They stand together and look at each other, until the lights far out are all there is to see.
			var turned: Array = [[[5.0, 0.0], [6.4, 2.0], [21.6, 2.0], [23.2, 0.1]], [[4.6, 0.0], [6.0, -2.15], [20.8, -2.15], [22.4, -0.1]], [[6.6, 0.3], [7.6, 1.2], [17.4, 1.2], [18.2, 2.3], [21.2, 2.3], [22.6, 0.2]]][row]
			there = Vector2(_turned(turned, whole) + 0.12 * sin(whole * 0.8 + row * 2.0), 0.03 + 0.04 * sin(whole * 1.1 + row))
		elif whole < 66.2:
			there = _turn(LOOKS, late - 31.2) + Vector2(TAU, 0)
		elif ship == great.ride:
			there = Vector2(great.head_now().basis.get_euler().y + [0.25, -0.35, 0.55][row] + 0.35 * sin(whole * 0.31 + row * 2.1), -0.10 + 0.12 * sin(whole * 0.4 + row))
		elif whole < 90.0:
			there = Vector2([0.50, 0.42, 0.40][row], 0.18)
		else:
			there = _turn(EYES_BYE, late)
		p.yaw = there.x
		p.pitch = clampf(there.y, -0.4, 0.75)
		if ship == great.ride:
			var d := DeckWalk.new()
			d.up = true
			d.boat = great.ride
			var on: Vector3 = ON_TOP[p.id]
			d.at = Vector3(on.x, GreatRide.height(on.x, on.z), on.z)
			p.deck.boat = great.ride
			p.deck.read(GreatRide.pack(d))
		elif ship == null:
			p.net_position = _spot_on_pier(THEIRS[who]) - Vector3(0, 0.05, 0)
			p.global_position = p.net_position
		row += 1
	main.hud._prompt.modulate.a = 0.0
	for one: Array in [[-9.0, 2.6], [71.6, 73.0], [79.2, 80.2], [149.8, 150.9]]:
		if whole >= one[0] and whole < one[1]:
			main.hud._prompt.modulate.a = 1.0
	_from_outside()


## A few looks at all of it from outside.
func _from_outside() -> void:
	var now: Array = []
	for one: Array in OUTSIDE:
		if whole >= one[0] and whole < one[1]:
			now = one
	if now.is_empty():
		if cam.current:
			me().camera.make_current()
		return
	var h := great.head_now()
	cam.fov = now[3]
	cam.look_at_from_position(now[2], h.origin.lerp(great.show_node.big.bone(8), 0.35) if now == OUTSIDE[0] else h.origin + Vector3.UP * 6.0)
	if not cam.current:
		cam.make_current()
