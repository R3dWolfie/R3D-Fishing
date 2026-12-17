extends "res://tests/base.gd"
## Manta rays and company: they keep off the ground, look the same to everyone, and
## carry you. Run with: tools/test.sh sealife


func _ready() -> void:
	await start()
	b = world.base
	Net.play_solo()
	await wait(0.4)
	var life := world.sealife
	var low := INF
	var worst := ""
	var above := 0
	var fastest := 0.0
	var same := true
	for beast in life.beasts:
		for i in 400:
			var t := i * 7.3
			var at := life.pose(beast, t).origin
			var gap := at.y - world.terrain.height(at.x, at.z)
			if gap < low:
				low = gap
				worst = "%s at %v" % [beast.kind, at]
			above += int(at.y > -0.8)
			var d := at.distance_to(life.pose(beast, t + 0.1).origin) / 0.1
			fastest = maxf(fastest, d)
			same = same and at.is_equal_approx(life.pose(beast, t).origin)
	check(life.beasts.size() == 16 and low > 1.0 and above == 0, "%d of them never touch the ground (closest %.1f m, %s) or leave the water" % [life.beasts.size(), low, worst])
	check(fastest < 9.0 and same, "they don't jump (fastest %.1f m a second)" % fastest)
	var manta := life.beasts[0]
	Save.food = 100.0
	me().oxygen = Save.tank_seconds()
	me().teleport(life.seat(manta) + Vector3(0, 1.4, 0))
	await wait(0.2)
	check(life.near(me().eye()) != null and me().hands.prompt == "E  Hold on to the manta ray", "close enough to hold on: %s" % me().hands.prompt)
	await tap("interact")
	var from := me().global_position
	var best := 0.0
	for i in 8:
		await wait(0.5)
		best = maxf(best, me().global_position.distance_to(life.seat(manta)))
	check(me().riding == manta and best < 1.6 and from.distance_to(me().global_position) > 8.0, "carried %.0f m in four seconds, never more than %.1f m off" % [from.distance_to(me().global_position), best])
	var air := me().oxygen
	await wait(1.0)
	check(me().oxygen < air, "air still counts")
	await tap("interact")
	await wait(0.6)
	check(me().riding == null and me().swimming and not world.is_rock(me().global_position), "and let go")
	me().hold_on(manta)
	me().black_out("test")
	await wait(0.3)
	check(me().riding == null, "passing out lets go too")
	await wait(3.0)
	check(not me().frozen, "and you wake up")
	Net.leave()
	await wait(0.2)
	finish()
