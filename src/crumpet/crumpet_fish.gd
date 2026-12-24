class_name CrumpetFish
## The two fish that live in Crumpet's shade. Like all fish they are 1 long with the nose toward
## -Z, and the fish shader moves their loose parts.


static func shape(k: MeshKit, s: Dictionary) -> void:
	k.parts = s.id == "parasole"
	if k.parts:
		_parasole(k, s.top, s.belly, s.fin)
	else:
		_dozeling(k, s.top, s.belly, s.fin)
	if k is FishKit:
		(k as FishKit).gloss(0)


## Round and heavy-eyed, with a nightcap of a fin that hangs over to one side.
static func _dozeling(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var s := Soft.new()
	s.ball(Vector3(0, 0, -0.06), Vector3(0.235, 0.245, 0.33), top, Basis.IDENTITY, 13)
	s.ball(Vector3(0, -0.045, -0.075), Vector3(0.222, 0.215, 0.32), belly, Basis.IDENTITY, 12)
	s.ball(Vector3(0, 0.0, 0.22), Vector3(0.12, 0.13, 0.16), top, Basis.IDENTITY, 9)
	# The nightcap, with a soft bobble at its end.
	s.chain([Vector3(0, 0.20, -0.07), Vector3(0.02, 0.33, 0.0), Vector3(0.09, 0.40, 0.08), Vector3(0.17, 0.36, 0.15)], [0.125, 0.088, 0.055, 0.032], func(i: int) -> Color: return fin.lightened(0.12 * (i % 2)))
	s.ring(Vector3(0, 0.185, -0.075), Vector2(0.135, 0.15), 0.030, belly.lightened(0.1), Basis(Vector3.RIGHT, 0.10))
	s.ball(Vector3(0.19, 0.335, 0.165), Vector3.ONE * 0.045, belly.lightened(0.1), Basis.IDENTITY, 7)
	for x: float in [-1.0, 1.0]:
		# Shut eyes: a lid with a dark curve of lashes, and rosy cheeks.
		s.ball(Vector3(0.150 * x, 0.045, -0.265), Vector3(0.062, 0.062, 0.050), top.lightened(0.10), Basis(Vector3.UP, -0.6 * x), 8)
		s.arc(Transform3D(Basis(Vector3.UP, -0.62 * x), Vector3(0.176 * x, 0.050, -0.298)), Vector2(0.046, 0.030), PI * 1.08, PI * 1.92, 0.0085, Color("3d3550"), 7)
		s.ball(Vector3(0.165 * x, -0.045, -0.262), Vector3(0.036, 0.024, 0.022), Color("f3a3b0"), Basis(Vector3.UP, -0.7 * x), 6)
		s.drop(Vector3(0.20 * x, -0.06, -0.06), Vector3(0.38 * x, -0.15, 0.06), 0.085, 0.020, fin, true, Vector3(0, 1, 0.3))
		s.drop(Vector3(0, 0.0, 0.33), Vector3(0.02 * x, 0.16 * x, 0.50), 0.090, 0.018, fin, true, Vector3.RIGHT)
	s.arc(Transform3D(Basis.IDENTITY, Vector3(0, -0.035, -0.392)), Vector2(0.034, 0.018), PI * 1.1, PI * 1.9, 0.007, Color("7a5a6a"), 6)
	DeepLooks.join(k, s)


## Flat as a sole, with a frill on its back it opens like a parasol when something startles it.
static func _parasole(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var s := Soft.new()
	s.ball(Vector3(0, -0.02, -0.03), Vector3(0.27, 0.115, 0.37), top, Basis.IDENTITY, 13)
	s.ball(Vector3(0, -0.045, -0.035), Vector3(0.262, 0.100, 0.36), belly, Basis.IDENTITY, 12)
	for x: float in [-1.0, 1.0]:
		for i in 5:
			var z := -0.24 + i * 0.12
			s.drop(Vector3(0.20 * x, -0.03, z), Vector3((0.36 - absf(i - 2) * 0.025) * x, -0.045, z + 0.05), 0.062, 0.016, fin.lightened(0.10 * (i % 2)), true, Vector3.UP)
		s.ball(Vector3(0.105 * x, 0.075, -0.255), Vector3(0.056, 0.060, 0.056), top.lightened(0.10), Basis.IDENTITY, 8)
		s.ball(Vector3(0.150 * x, 0.000, -0.300), Vector3(0.034, 0.022, 0.022), Color("f3a3a0"), Basis.IDENTITY, 6)
	for i in 3:
		s.drop(Vector3(0, -0.02, 0.30), Vector3(-0.14 + 0.14 * i, -0.02, 0.50 - 0.02 * absf(i - 1)), 0.070, 0.018, fin, true, Vector3.UP)
	s.arc(Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, -0.015, -0.402)), Vector2(0.045, 0.024), PI * 1.1, PI * 1.9, 0.0075, Color("8a4a44"), 6)
	DeepLooks.join(k, s)
	# The parasol: a stem, and a round of petals that lie folded along its back.
	var stem := Soft.new()
	stem.limb(Vector3(0, 0.06, 0.02), Vector3(0, 0.17, 0.05), 0.022, 0.018, belly, true, 8)
	DeepLooks.join(k, stem, Vector4(0, 0.05, 0, 0.1))
	for i in 8:
		var a := TAU * i / 8.0
		var petal := Soft.new()
		var way := Vector3(sin(a), 0, cos(a))
		petal.drop(Vector3(way.x * 0.01, 0.205, 0.06 + way.z * 0.01), Vector3(way.x * 0.20, 0.150, 0.06 + way.z * 0.21), 0.092, 0.022, fin if i % 2 else belly.lightened(0.05), true, Vector3.UP)
		DeepLooks.join(k, petal, Vector4(way.x * 0.11, 0.07, way.z * 0.11, 0.2))
	FishMesh.eye(k, Vector3(0.112, 0.092, -0.285), Vector3(0.45, 0.42, -0.8), 0.044, Color("6fc7a8"))
