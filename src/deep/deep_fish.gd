class_name DeepFish
## The two fish of the deep places, each shaped after where it lives. Like all fish they
## are 1 long with the nose toward -Z, and the fish shader moves their loose parts.


static func shape(k: MeshKit, s: Dictionary) -> void:
	k.parts = true
	if s.zone == "The Well":
		_wishpenny(k, s.top, s.belly, s.fin)
	else:
		_kettlefin(k, s.top, s.belly, s.fin)
	if k is FishKit:
		(k as FishKit).gloss(0)


## Round as a teapot, with a spout for a mouth and its tail curled into a handle.
## Startled, its lid hops and it lets off steam.
static func _kettlefin(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var s := Soft.new()
	s.ball(Vector3(0, 0, 0), Vector3(0.235, 0.255, 0.275), top, Basis.IDENTITY, 12)
	s.ball(Vector3(0, -0.055, -0.012), Vector3(0.225, 0.215, 0.268), belly, Basis.IDENTITY, 11)
	s.ring(Vector3(0, 0.03, 0), Vector2(0.236, 0.274), 0.016, fin.lightened(0.18))
	# The stove door on each side: a warm round window.
	for x: float in [-1.0, 1.0]:
		s.ball(Vector3(0.216 * x, -0.075, 0.045), Vector3(0.026, 0.066, 0.075), fin, Basis.IDENTITY, 6)
		s.ball(Vector3(0.231 * x, -0.075, 0.045), Vector3(0.022, 0.044, 0.051), MeshKit.glow(Color("ffb45e"), 0.8), Basis.IDENTITY, 5)
		# Round paddles.
		s.drop(Vector3(0.2 * x, -0.06, -0.06), Vector3(0.4 * x, -0.14, 0.05), 0.085, 0.022, fin.lightened(0.1), true, Vector3(0, 1, 0.3))
		s.ball(Vector3(0.18 * x, 0.02, -0.215), Vector3(0.032, 0.022, 0.02), Color("f6a08c"), Basis.IDENTITY, 5)
	s.chain([Vector3(0, -0.02, -0.24), Vector3(0, 0.0, -0.345), Vector3(0, 0.06, -0.42), Vector3(0, 0.135, -0.46)], [0.085, 0.062, 0.05, 0.047], func(_i: int) -> Color: return top.lightened(0.07))
	s.ring(Vector3(0, 0.142, -0.463), Vector2(0.049, 0.049), 0.018, belly, Basis(Vector3.RIGHT, 0.4))
	s.ring(Vector3(0, 0.225, 0), Vector2(0.115, 0.125), 0.018, fin)
	# The handle, and a small fan behind it.
	var last := Vector3(0, 0.155, 0.225)
	for i in range(1, 11):
		var a := PI * i / 10.0
		var next := Vector3(0, 0.02 + cos(a) * 0.145, 0.235 + sin(a) * 0.17)
		s.limb(last, next, 0.031, 0.031, fin, true, 8)
		last = next
	for i in 3:
		var a := -0.62 + i * 0.62
		s.drop(Vector3(0, 0.02, 0.39), Vector3(0, 0.02 + sin(a) * 0.17, 0.39 + cos(a) * 0.13), 0.052, 0.016, fin.lightened(0.16), true, Vector3.RIGHT)
	DeepLooks.join(k, s)
	var lid := Soft.new()
	lid.ball(Vector3(0, 0.235, 0), Vector3(0.108, 0.042, 0.118), top.lightened(0.12), Basis.IDENTITY, 7)
	lid.ball(Vector3(0, 0.285, 0), Vector3.ONE * 0.026, MeshKit.glow(Color("ffe0a0"), 0.6), Basis.IDENTITY, 5)
	DeepLooks.join(k, lid, Vector4(0, 0.1, 0.02, 0.12))
	for i in 4:
		var puff := Soft.new()
		puff.ball(Vector3(0, 0.11, -0.455), Vector3.ONE * 0.036, MeshKit.glow(Color("fff2e0"), 0.35), Basis.IDENTITY, 6)
		DeepLooks.join(k, puff, Vector4(0.05 * sin(i * 2.4), 0.12 + 0.1 * i, -0.05 - 0.02 * i, 0.3 + 0.17 * i))
	FishMesh.eye(k, Vector3(0.142, 0.075, -0.19), Vector3(0.75, 0.2, -0.75), 0.058, Color("6fc7c0"))


## Flat and round as a coin, with a star pressed into both sides and long lilac ribbons.
## Now and then the sparks round its edge come loose and find their way back.
static func _wishpenny(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var s := Soft.new()
	var flat := Basis(Vector3.BACK, PI / 2)
	s.ball(Vector3(0, 0, -0.1), Vector3(0.098, 0.31, 0.31), top, Basis.IDENTITY, 13)
	s.ring(Vector3(0, 0, -0.1), Vector2(0.315, 0.315), 0.04, top.darkened(0.12), flat)
	for x: float in [-1.0, 1.0]:
		s.ball(Vector3(0.056 * x, 0, -0.095), Vector3(0.05, 0.215, 0.215), belly, Basis.IDENTITY, 10)
		s.ring(Vector3(0.07 * x, 0, -0.095), Vector2(0.212, 0.212), 0.014, top.lightened(0.12), flat)
		s.star(Vector3(0.094 * x, -0.02, -0.06), 0.115, MeshKit.glow(Color("ffd66b"), 0.4), Basis(Vector3.UP, PI / 2))
		s.ball(Vector3(0.09 * x, -0.055, -0.275), Vector3(0.016, 0.022, 0.03), Color("f3a3b0"), Basis.IDENTITY, 5)
		# Little hands, always a bit in the air.
		s.drop(Vector3(0.09 * x, -0.09, -0.12), Vector3(0.27 * x, -0.2, 0.02), 0.06, 0.016, fin, true, Vector3(0, 1, 0.4))
	# Ribbons: two above, two below, and the long one behind.
	for ribbon: Array in [[Vector3(0, 0.28, 0.02), Vector3(0, 0.1, 0.3), 1.0], [Vector3(0, -0.28, 0.02), Vector3(0, -0.1, 0.3), -1.0], [Vector3(0, 0.02, 0.2), Vector3(0, 0.0, 0.36), 0.35]]:
		var from: Vector3 = ribbon[0]
		var by: Vector3 = ribbon[1]
		var curl := Vector3(0, 0.07 * float(ribbon[2]), 0)
		s.drop(from, from + by, 0.1, 0.013, fin, true, Vector3.RIGHT)
		s.drop(from + by * 0.35 - curl * 0.4, from + by * 1.25 + curl, 0.066, 0.011, fin.lightened(0.16), true, Vector3.RIGHT)
		s.drop(from + by * 0.8 + curl * 0.3, from + by * 1.6 - curl * 0.5, 0.042, 0.009, fin.lightened(0.34), true, Vector3.RIGHT)
	DeepLooks.join(k, s)
	for i in 9:
		var a := TAU * i / 9.0 + 0.3
		var way := Vector3(0, cos(a), sin(a))
		var spark := Soft.new()
		spark.ball(Vector3(0, 0, -0.1) + way * 0.335, Vector3(0.026, 0.026, 0.026), MeshKit.glow(Color("fff0a8"), 0.9), Basis.IDENTITY, 5)
		DeepLooks.join(k, spark, Vector4(0.1 * sin(i * 2.1), way.y * 0.2, way.z * 0.2, 0.08 + 0.1 * i))
	# A round mouth, as if it's just about to say what it wished for.
	FishMesh.eye(k, Vector3(0.078, 0.095, -0.26), Vector3(1, 0.12, -0.45), 0.062, Color("8a6fd8"))
	k.blob(Vector3(0, -0.04, -0.405), Vector3(0.026, 0.024, 0.016), Color("9a5a4a"), 5, 8)
