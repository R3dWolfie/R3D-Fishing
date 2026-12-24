extends "res://tests/trailer/shot.gd"
## The same with your own eyes. A real fish, played to the net by the keys and scooped with E.

const AT := Vector3(0.35, 0.42, -63.2)
var tapped := false


func _init() -> void:
	seconds = 4.5
	still = 0.75
	part = 0.50
	eyes = true
	warm = 20


func build() -> void:
	s.bay(1)
	world.shoal.clear()
	Save.tools = ["rod", "axe", "pick", "hammer", "can"]
	Save.hotbar = ["rod", "axe", "pick", "hammer", "can", "", "", "", ""]
	Save.hot = 0
	base._add(1, "landing", Vector3i(0, 0, -21), 1, Vector3.ZERO, 0.0, {}, false)
	await s.own_eyes(AT, Vector3(0, 0.4, -70.0))
	var me: Player = s.me()
	me.hold("rod")
	me.yaw = 0.1
	me.pitch = -0.1
	await s.cast_to(0.6, 3.0)
	await s._pass(0.8)
	var kind := FishDB.ids().find("butterbelly")
	var h := world.shoal
	var f := Shoal.Fish.new()
	f.id = h._next_id
	h._next_id += 1
	f.species = kind
	f.weight = 2.1
	f.pos = me.hook + Vector3(0.8, 0, -0.6)
	f.home = f.pos
	f.mode = Shoal.Mode.LURED
	f.timer = 14.0
	f.look = 0.8
	f.peer = me.id
	h.fish[f.id] = f
	h._spawn.rpc(f.id, f.species, f.weight, f.pos)
	await s.until(func() -> bool: return me.line == Player.Line.BITE, 9.0)
	await s.tap("reel")
	await s.play_fish(func() -> bool: return not me.angler.can_scoop(), false, 60.0)
	print("NOTE  at the net: ", me.angler.can_scoop(), ", the fish is at ", me.hook)


func play(t: float, _delta: float) -> void:
	var me: Player = s.me()
	if t < 0.5 and me.angler.fight != null:
		s.face(me.hook + Vector3(0, 0.9, 0))
	if t >= 0.3 and not tapped and me.angler.can_scoop():
		tapped = true
		s.tap("interact")
	if is_equal_approx(t, still):
		print("NOTE  held up: ", LandedFish.shown(), ", flying ", LandedFish._up._flying if LandedFish.shown() else -1.0)
