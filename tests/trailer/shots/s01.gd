extends "res://tests/trailer/shot.gd"
## Through your own eyes: a big one is on, it jumps between you and the boat, and your friends over there
## throw up their paws. The fish and the fight are the game's own, played by the keys.

const AT := Vector3(0.35, 0.42, -63.2)
const JUMP := 0.8
var fish: Shoal.Fish
var ship: Ship


func _init() -> void:
	seconds = 7.5
	still = 1.9
	part = 0.50
	eyes = true
	warm = 6


func build() -> void:
	s.bay(1)
	world.shoal.clear()
	Save.tools = ["rod", "axe", "pick", "hammer", "can"]
	Save.pack = {"plank": 24, "coconut": 3, "grilled_fish": 2}
	Save.hotbar = ["rod", "axe", "pick", "hammer", "can", "grilled_fish", "coconut", "", ""]
	Save.money = 64
	Save.hot = 0
	Settings.put("fov", 64.0)
	Settings.put("bubbles", false)
	Settings.put("chat", false)           # or it says who came by, from when the stage was set
	# A low landing at the end of the pier, close to the water.
	var why := base.why_not("landing", Vector3i(0, 0, -21), 1, Vector3.ZERO, 0.0)
	if why:
		print("REFUSED  landing: ", why)
	base._add(1, "landing", Vector3i(0, 0, -21), 1, Vector3.ZERO, 0.0, {}, false)
	var gauges: Control = s.main.hud._gauges
	gauges.set_script(load("res://tests/trailer/quiet_gauges.gd"))
	gauges.hud = s.main.hud
	await s.own_eyes(AT, Vector3(-1.2, 0.4, -70.0))
	ship = world.shipyard._new_ship(40, Vector3(4.1, 0, -70.0), 1.2, Ship.ACORN)
	ship.title = "Peanut"
	ship.looks = {"hull": 2, "trim": 5, "pattern": 1, "leaf": 3, "figure": 1, "flag": 4, "flag_main": 5, "flag_trim": 1, "flowers": 1, "bunting": 1, "cushions": 5, "lantern": 1}
	ship.look_finished()
	s.crew(ship, {"fox": 0, "sheep": 1, "dragon": 3})
	s.me().hold("rod")
	s.me().yaw = -1.3
	s.me().pitch = -0.1
	if not await s.cast_to(0.8, 3.0):
		print("NOTE  the cast failed")
	await s._pass(1.0)
	fish = _come("grumpfish", 7.0, Vector3(1.4, 0.2, -1.0))
	await s.until(func() -> bool: return s.me().line == Player.Line.BITE, 9.0)
	await s.tap("reel")
	s.press("reel")
	await s._pass(0.6)
	# The long part of the fight, left out.
	UiKit.clear(s.main.hud._feed)
	s.me().hook = Vector3(1.85, -1.3, -65.7)


func _come(kind: String, weight: float, far: Vector3) -> Shoal.Fish:
	var h := world.shoal
	var f := Shoal.Fish.new()
	f.id = h._next_id
	h._next_id += 1
	f.species = FishDB.ids().find(kind)
	f.weight = weight
	f.pos = s.me().hook + far
	f.home = f.pos
	f.mode = Shoal.Mode.LURED
	f.timer = 14.0
	f.look = 0.8
	f.peer = s.me().id
	h.fish[f.id] = f
	h._spawn.rpc(f.id, f.species, weight, f.pos)
	return f


func play(t: float, _delta: float) -> void:
	var me: Player = s.me()
	var a := me.angler
	if a.fight == null:
		return
	if is_equal_approx(t, roundf(JUMP * 60.0) / 60.0):
		a.fight._side = -1.0             # across the picture, see s00.gd
		a.fight._set_move(FishFight.Move.JUMP, 2.4)
	s.face(me.hook + Vector3(0.75, 0.35, 0))
	s.press("reel", a.fight.move != FishFight.Move.JUMP and me.tension < 0.8)
	if is_equal_approx(t, 1.0):
		s.gesture(world.players[3], Gestures.WAVE)
		s.gesture(world.players[4], Gestures.WAVE)
		s.gesture(world.players[5], Gestures.WAVE)
	for id in [3, 4, 5]:
		world.players[id].yaw = s.toward(world.players[id].global_position, me.global_position)
	if is_equal_approx(t, still):
		print("NOTE  the fish is at ", me.hook, ", I am at ", me.global_position, ", ", FishFight.Move.keys()[a.fight.move])
