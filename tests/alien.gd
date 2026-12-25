extends "res://tests/base.gd"
## The creatures that split, open and answer light. Run with: tools/test.sh alien


func kind(id: String) -> int:
	return FishDB.ids().find(id)


## Puts one fish of this kind somewhere and gives back what we see of it.
func settle(id: String, at: Vector3) -> FishView:
	for f: Shoal.Fish in world.shoal.fish.values():
		if f.species == kind(id):
			f.pos = at
			f.home = at
			f.goal = at
			f.mode = Shoal.Mode.SWIM
			var v: FishView = world.shoal.views[f.id]
			v.position = at
			v.target = at
			return v
	return null


func _ready() -> void:
	await start()
	b = world.base
	Net.play_solo()
	await wait(0.4)
	world.lurker.set_physics_process(false)
	var wrong := PackedStringArray()
	for i in FishDB.LIST.size():
		var s := FishDB.get_species(i)
		var mesh := FishMesh.get_mesh(i)
		var moves := mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0 != 0
		if moves != (s.has("act") or s.get("legend", "") == "kettle") or mesh.get_aabb().size.z > 1.6 or maxi(mesh.get_faces().size(), FishMesh.get_rough(i).get_faces().size()) > (39000 if s.has("legend") else 27000):   # the old ones come one at a time
			wrong.append("%s %s %d" % [s.name, mesh.get_aabb().size, mesh.get_faces().size() / 3])
	check(wrong.is_empty(), "%d kinds of fish, and those that come apart know how %s" % [FishDB.LIST.size(), wrong])
	check(FishDB.renumber(["sprat", "butterbelly", "grumpfish", "noodle_eel", "lantern_gob", "moonjaw", "blind_loach"], 5) == 5, "fish from older worlds are still the same fish")
	var deep := Vector3(0, -9, -84)
	me().teleport(deep + Vector3(30, 0, 0))
	me().set_physics_process(false)
	world.shoal.set_physics_process(false)
	Clock.now = Clock.DAY * 0.3
	var twain := settle("twain", deep)
	var bloom := settle("nightbloom", deep + Vector3(0, 0, 6))
	await wait(1.6)                  # one born below 22 m is open and needs a second and a quarter to close
	check(twain.split < 0.05 and bloom.split < 0.05, "left alone by day they're closed")
	me().swimming = true
	me().teleport(deep + Vector3(2.5, 0, 0))
	await wait(0.8)
	check(twain.split > 0.9, "a Twain splits when you come close (%.2f)" % twain.split)
	me().teleport(deep + Vector3(30, 0, 0))
	await wait(0.4)
	var halfway := twain.split
	await wait(1.6)
	check(halfway > 0.3 and twain.split < 0.05, "and finds itself again")
	# A lamp under water.
	me().lamp = true
	await wait(0.1)
	check(world.sealife.since_call() < 0.5 and world.sealife.call_at.distance_to(me().eye()) < 0.5, "flicking the lamp calls")
	var first := -1.0
	for i in 60:
		await wait(0.1)
		if twain.split > 0.2 and first < 0.0:
			first = world.sealife.since_call()
	check(first > 1.0 and first < 3.5, "the light gets to something 30 m away after %.1f s, and it answers" % first)
	me().teleport(Vector3(0, 1.4, -44))
	var before := world.sealife.call_at
	me().swimming = false
	me().lamp = false
	await wait(0.2)
	check(world.sealife.call_at == before, "on land a lamp is just a lamp")
	me().teleport(deep + Vector3(60, 0, 0))
	Clock.now = Clock.DAY * 0.85
	await wait(1.2)
	check(bloom.split > 0.9, "a Nightbloom opens at night")
	# Landing a Twain in two halves.
	Clock.now = Clock.DAY * 0.3
	var bag := Save.bag.size()
	me().angler.fish = 77
	me().angler.in_two = true
	world.shoal._caught(77, kind("twain"), 1.5)
	await wait(0.1)
	check(Save.bag.size() == bag + 2, "landed in two halves gives two")
	me().angler.fish = 78
	me().angler.in_two = false
	world.shoal._caught(78, kind("twain"), 1.5)
	me().angler.fish = 79
	me().angler.in_two = true
	world.shoal._caught(79, kind("beadle"), 1.5)
	await wait(0.1)
	check(Save.bag.size() == bag + 4, "in one piece gives one, and only Twains do that")
	Net.leave()
	await wait(0.2)
	finish()
