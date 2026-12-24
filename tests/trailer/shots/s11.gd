extends "res://tests/trailer/shot.gd"
## The restaurant in the evening: plates float round in nutshells, the fox plays, everybody claps.

const Y := 1.3
const BELT := Vector3(8.6, Y, -43.4)
var stage: Base.Piece
var sign_id := 0
var belt_id := 0
var since := 0.0


func _init() -> void:
	seconds = 7.0
	still = 2.6
	part = 0.66
	path = [[0.0, Vector3(4.1, 3.3, -41.3), Vector3(12.0, 1.55, -43.9), 50.0], [7.0, Vector3(5.2, 3.15, -41.6), Vector3(12.4, 1.65, -43.8), 49.0]]


func build() -> void:
	var f := preload("res://tests/neighbour_fixture.gd").new()
	for x in range(1, 6):
		for z in range(-16, -12):
			f.put("floor", Vector3i(x, 0, z))
			f.put("roof", Vector3i(x, 1, z), 0, Vector3.ZERO, 0.0, {"color": 1})
			if z == -16:
				f.put("window" if x in [2, 4] else "wall", Vector3i(x, 0, z), 3)
			if z == -13:
				f.put("round_window" if x != 2 else "door", Vector3i(x, 0, z), 1)
			if x == 5:
				f.put("wall" if z in [-15, -14] else "round_window", Vector3i(x, 0, z), 0)
			if x == 1:
				f.put("door" if z == -14 else "wall", Vector3i(x, 0, z), 2)
		f.put("floor", Vector3i(x, 0, -12))
	sign_id = f.prop("cafe_sign", Vector3(2.55, Y, -36.75))
	var stage_id: int = f.prop(CafeShow.KIND, Vector3(14.9, Y, -43.5), -PI * 0.5)
	belt_id = f.prop(CafeBelt.KIND, BELT, 0.0, {})
	for i in 6:
		var place := CafeBelt.place_at(CafeBelt.KIND, (i + 0.5) / 6.0, 0.0)
		f.prop("stool", BELT + place.origin * Vector3(1, 0, 1) + place.basis.z * (CafeBeltLooks.OUT + 0.36 - CafeBeltLooks.REACH))
	for at: Vector3 in [Vector3(11.4, Y, -47.0), Vector3(11.6, Y, -39.6)]:
		f.prop("dinner_table", at)
		for i in 4:
			var a := i * PI / 2.0 + PI / 4.0
			f.prop("chair", at + Vector3(sin(a) * 1.38, 0, cos(a) * 1.38), a)
	for lamp: Vector3 in [Vector3(5.0, Y, -49.2), Vector3(8.1, Y, -49.2), Vector3(14.0, Y, -49.2)]:
		f.prop("wall_lantern", lamp, 0.0, {"on": true})
	f.prop("cafe_lantern", Vector3(16.6, Y, -48.0), 0.4)
	f.prop("cafe_lantern", Vector3(16.6, Y, -39.2), 0.4)
	f.prop("cafe_lantern", Vector3(8.3, Y, -38.3), 0.4)
	f.prop("bunting", Vector3(6.4, Y, -48.9))
	f.prop("bookshelf", Vector3(2.0, Y, -46.8), PI / 2)
	f.prop("pot", Vector3(16.8, Y, -46.6), 0.0, {"flower": "sunflower"})
	base.load_state(f.rows)
	base.kitchen.send_to(1)
	stage = base.pieces[stage_id]
	await s._pass(0.3)
	var cafe := world.cafe
	cafe._mind_signs()
	var rec: Dictionary = cafe.places[sign_id]
	rec.name = "The Salty Paw"
	rec.hearts = 130.0
	rec.open = true
	rec.wait = 9999.0
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "honey_custard", "name": "", "price": 1}]
	cafe.tell(sign_id)
	await s._pass(0.3)
	var belt: Base.Piece = base.pieces[belt_id]
	var ride := CafeBelt.ride(belt)
	var plates := ["honey_custard", "crab_cakes", "", "tide_skewers", "moon_chowder", "berry_shell", "crab_cakes"]
	for i in mini(ride.size(), plates.size()):
		if plates[i]:
			ride[i] = {"item": Cookbook.meal(plates[i], 3), "by": "", "name": "Hazel", "trim": "", "at": Clock.now - 8.0}
	belt.data["ride"] = ride
	base._tell(belt)
	# The music first, or whoever came to listen gets up and goes.
	since = Clock.now - 7.0
	var at := stage.node.to_global(Vector3(0, ShowLooks.HIGH, 0.1))
	s.friend("fox", at, stage.yaw + PI, PlayThings.GUITAR)
	world.play.band._plays(3, PlayThings.GUITAR, 3, since, Band.NONE)
	s.friend("sheep", Vector3(9.95, Y, -40.95), s.toward(Vector3(9.95, 0, -40.95), Vector3(6.0, 0, -40.9)), Cookbook.meal("shore_platter", 3))
	var places: Array = cafe.site(sign_id).places
	var who := ["gus", "juno", "tilly", "oskar", "ida", "minnow", "rolo", "cosmo", "birdie", "barnaby", "pip", "vesper", "nell", "reed"]
	for n in mini(who.size(), places.size()):
		if n not in [4, 5, 12]:            # two stools and a chair free, so the plates can be seen
			_guest(who[n], n)


func _guest(who: String, n: int) -> void:
	var cafe := world.cafe
	var row: Dictionary = cafe.site(sign_id).places[n]
	var v: Dictionary = cafe.guests._new_visit(sign_id, who, row)
	v.way = {"kind": "foot", "land": row.rest, "dock": row.rest, "sea": row.rest}
	var plan := NeighbourPose.still(row.rest, NeighbourPose.SIT, row.seat, row.face)
	plan.start = float(plan.start) - 3.0 / Clock.DAY
	plan["rest"] = row.rest
	v.dish = "crab_cakes"
	v.asked = Clock.now
	v.plate = CafeMenu.sample("crab_cakes", 3)
	v.plate_at = Clock.now - 6.0
	v.bill = {"place": sign_id, "pay": 30, "tip": 0, "by": "", "server": "", "gift": ""}
	v.server = ""
	cafe.guests._go(v, "eating", plan)


func play(t: float, _delta: float) -> void:
	if is_equal_approx(t, still):
		for v: Dictionary in world.cafe.visits.values():
			print("NOTE  guest ", v.who, " ", v.phase, " at ", (v.plan as Dictionary).get("rest"), " key ", v.key)
