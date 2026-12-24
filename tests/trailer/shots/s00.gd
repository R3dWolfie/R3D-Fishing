extends "res://tests/trailer/shot.gd"
## Not a shot: where a fish has to start its jump so that it flies across the picture, by trying
## with the game's own fight. Prints the best ones, all counted from the angler: x right, z back.


func _init() -> void:
	still = 0.0
	path = [[0.0, Vector3(0, 5, -70), Vector3(0, 2, -50), 50.0]]


func build() -> void:
	var found: Array = []
	for cast: float in [-1.6, -1.3, -1.0, -0.7, -0.4, 0.0, 0.4, 0.7, 1.0, 1.3, 1.6]:
		var goal := Basis(Vector3.UP, cast) * Vector3(0, 0, -2.75) + Vector3(0, -0.65, 0)
		for side: float in [-1.0, 1.0]:
			for x: float in range(-6, 7):
				for z: float in range(-10, 3):
					var at := Vector3(x * 0.5, -1.6, z * 0.5)
					var f := FishFight.new()
					f.begin(FishDB.ids().find("grumpfish"), 7.0, 3, Rods.LIST[Rods.FIRST], 1)
					f._side = side
					f._set_move(FishFight.Move.JUMP, 2.4)
					var before := at
					for i in 66:
						before = at
						at = f.step(1.0 / 60.0, at, goal, Vector3.FORWARD, -7.0, -0.65, 0.0, false, false, false, false, 41.0, true)
					var way := (at - before).normalized()
					var line := Vector3(at.x, 0, at.z)
					var far := line.length()
					if at.z > -1.5 or absf(at.x) > 0.9 or far < 2.2 or far > 3.6 or at.y < 0.35:
						continue
					var across := absf(Vector3(way.x, 0, way.z).normalized().dot(line.normalized()))
					found.append([across, cast, side, Vector3(x * 0.5, 0, z * 0.5), at.snapped(Vector3.ONE * 0.01), way.snapped(Vector3.ONE * 0.01)])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for row: Array in found.slice(0, 14):
		print("JUMP  across %.2f cast %.1f side %.0f from %s to %s going %s" % row)
