extends "res://tests/great_stage.gd"
## The whole night through one player's eyes, for a film. Seconds count from the first ring, as
## in the music. Any stretch of it can be recorded by itself: --film=night --from=31.2 --to=66.2

const T := preload("res://src/great/great_times.gd")
const STARTS := {T.Act.CALL: 0.0, T.Act.ANSWER: 27.0, T.Act.LEAP: 31.2, T.Act.FACE: 66.2, T.Act.RIDE: 85.4, T.Act.BYE: 152.0}
const CARRIES := 72.5                # Clover sets off on one of the three
const UP := {HAZEL: 78.6, MOSS: 79.3, 1: 80.2}
const DOWN := {HAZEL: 149.9, MOSS: 150.15, CLOVER: 150.4, 1: 150.9}
const PETS := [72.8, 74.0]
const ON_TOP := {1: Vector3(0.2, 0, -68.4), HAZEL: Vector3(-3.0, 0, -70.2), MOSS: Vector3(3.1, 0, -70.6), CLOVER: Vector3(-5.2, 0, -66.4)}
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
const EYES_RIDE := [[80.2, 0.30, 0.05], [82.6, 0.15, -0.08], [85.4, 0.40, -0.10], [87.0, 0.30, -0.12], [88.6, -0.75, -0.16], [90.4, -1.30, -0.24], [92.2, -0.80, -0.20], [93.4, -0.10, -0.12], [95.0, -0.50, -0.20], [96.4, -0.25, -0.12], [97.6, 0.35, -0.10], [99.2, 0.0, -0.05],
	[101.6, 0.0, 0.02], [102.9, 0.0, 0.42], [103.9, 0.05, 0.10], [104.5, 0.3, 0.05], [105.8, 2.75, 0.10], [107.6, 2.95, 0.08], [109.2, 1.2, 0.05], [111.2, 0.1, 0.04], [112.6, 0.25, -0.12], [114.4, 0.32, -0.34], [116.6, -0.22, -0.42], [119.0, -0.30, -0.44], [120.8, 0.05, -0.36],
	[121.8, 0.0, -0.16], [124.6, 0.0, -0.05], [126.4, 0.0, -0.16], [127.6, 0.22, -0.18], [129.6, -0.22, -0.16], [131.0, -0.30, -0.10], [132.2, -0.05, -0.04], [132.9, 0.0, 0.20], [133.35, 0.1, 0.46], [133.9, 0.05, -0.12], [134.9, 0.0, -0.08], [135.7, -0.05, 0.16], [136.6, 0.0, 0.02],
	[138.6, 0.55, -0.02], [140.8, 0.90, 0.0], [143.2, 0.75, -0.04], [144.8, 0.1, -0.06], [147.0, -0.2, -0.08], [149.4, 0.35, -0.10], [152.0, 0.4, -0.1]]
const EYES_BYE := [[150.9, 0.50, 0.12], [152.6, 0.46, 0.12], [156.0, 0.46, 0.12], [159.0, 0.42, 0.16], [161.0, 0.38, 0.06], [164.0, 0.34, -0.02], [165.0, 0.20, 0.0], [167.4, -2.50, 0.02], [168.8, -3.26, 0.02], [172.0, -3.32, 0.04]]
## Where the friends look up there, 0 straight ahead: at each other, back at us, up at what's over them.
const LOOK_UP := [
	[[80.0, -0.9, 0.0], [84.0, -1.7, 0.05], [86.4, 0.2, -0.1], [89.0, 0.5, -0.2], [92.0, -1.8, 0.05], [94.0, -1.8, 0.05], [95.2, -0.3, -0.1], [99.6, 0.0, 0.1], [101.2, 0.0, 0.45], [101.9, -1.75, 0.15], [103.6, -1.75, 0.15], [105.0, 0.0, 0.1], [109.0, -2.1, 0.1], [112.4, -2.1, 0.12], [114.0, -0.2, -0.2], [116.4, -0.1, -0.3], [117.4, -1.9, 0.0], [119.4, -1.9, 0.0], [120.4, 0.0, -0.3], [121.3, -1.95, 0.12], [124.6, -1.95, 0.12], [126.0, 0.3, -0.2], [131.0, 0.3, -0.1], [132.4, 0.0, 0.5], [133.6, -1.7, 0.2], [134.8, -1.7, 0.15], [135.6, 0.0, 0.5], [137.2, 0.6, 0.0], [142.0, 0.8, -0.1], [144.6, -1.7, 0.05], [147.4, -1.7, 0.05], [149.0, -0.3, -0.2]],
	[[80.0, 1.4, 0.0], [84.0, 1.5, 0.05], [86.6, 0.3, -0.1], [92.6, 0.0, -0.1], [93.4, 1.7, 0.05], [94.6, 1.7, 0.05], [96.0, 0.4, -0.2], [100.2, 0.0, 0.1], [101.4, 0.1, 0.45], [102.2, 1.7, 0.12], [103.8, 1.7, 0.12], [105.0, 0.0, 0.1], [110.4, 2.15, 0.1], [113.4, 2.15, 0.12], [114.6, 0.1, -0.25], [117.6, 0.2, -0.3], [118.4, 1.8, 0.0], [120.0, 1.8, 0.0], [120.9, 0.0, -0.3], [121.7, 2.05, 0.12], [124.9, 2.05, 0.12], [126.2, -0.4, -0.2], [131.4, -0.5, -0.1], [132.6, 0.0, 0.5], [133.9, 1.7, 0.2], [135.0, 1.7, 0.15], [135.8, 0.0, 0.5], [137.4, 0.3, 0.0], [142.4, 0.6, -0.1], [145.2, 1.7, 0.05], [147.6, 1.7, 0.05], [149.2, 0.3, -0.2]],
	[[80.0, -0.6, 0.0], [120.0, -0.5, -0.2], [121.4, -0.9, 0.1], [125.0, -0.4, -0.1], [152.0, -0.4, -0.1]],
]
## Four looks from outside: [from, to, where, how wide, how high on her head it looks, how it moves].
const OUTSIDE := [[102.7, 104.4, Vector3(-296, 13, 522), 66.0, 8.0, Vector3.ZERO], [116.9, 119.3, Vector3(-30, 330, 262), 52.0, 26.0, Vector3(11, 3, 5)], [127.9, 129.2, Vector3(-49.3, 2.3, -350.2), 64.0, -7.0, Vector3.ZERO], [138.7, 140.9, Vector3(-322, 23.0, 10), 70.0, 8.0, Vector3.ZERO]]

var whole := 0.0
var _begins := 0.0
var _drifts := Vector3.INF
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
	for row: Array in [[HAZEL, 102.0, Gestures.CHEER], [MOSS, 111.2, Gestures.WAVE], [HAZEL, 121.35, Gestures.CHEER], [MOSS, 121.75, Gestures.CHEER], [CLOVER, 121.6, Gestures.CHEER], [HAZEL, 133.7, Gestures.CHEER], [MOSS, 134.0, Gestures.CLAP], [MOSS, 145.6, Gestures.CHEER]]:
		if _once("up there %d %.1f" % [row[0], row[1]], row[1]):
			gestures._show.rpc(row[0], row[2], 0, Vector3.ZERO, Clock.now)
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
		if OS.get_cmdline_user_args().has("--ahead"):
			look = Vector2(0.0, -0.10)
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
			there = _turn(LOOK_UP[row], late)
			there = Vector2(great.head_now().basis.get_euler().y + there.x + 0.10 * sin(whole * 0.7 + row * 2.1), there.y + 0.05 * sin(whole * 0.9 + row))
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
	if OS.get_cmdline_user_args().has("--pier") and whole > 84.0:
		now = [0.0, 999.0, PIER + Vector3(0.6, 2.2, 7.0), 78.0, 8.0, Vector3.ZERO]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--afloat="):       # what somebody sees who sits in a boat of their own: --afloat=x,z
			var at := arg.trim_prefix("--afloat=").split_floats(",")
			if not _drifts.is_finite():
				_drifts = Vector3(at[0], 1.7, at[1])
			_drifts += Great.aside(_drifts) * get_process_delta_time()
			now = [0.0, 999.0, _drifts, 78.0, 0.0, Vector3.ZERO]
	for one: Array in OUTSIDE:
		if whole >= one[0] and whole < one[1] and not OS.get_cmdline_user_args().has("--ahead") and now.is_empty():
			now = one
	if now.is_empty():
		if cam.current:
			me().camera.make_current()
		return
	var h := great.head_now()
	cam.fov = now[3]
	var on_water := Vector3.UP * (Ocean.height(now[2].x, now[2].z) if now[2].y < 3.0 else 0.0)
	cam.look_at_from_position(now[2] + on_water + now[5] * (whole - now[0]), h * Vector3(0, now[4], -30))
	if not cam.current:
		cam.make_current()
