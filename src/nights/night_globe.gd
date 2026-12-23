class_name NightGlobe
## For whoever has seen all six: a round glass lamp in which they turn, small, one after
## another. Nothing runs for it but its shader.

const KIND := "night_globe"
const ITEM := {"name": "Night globe", "place": KIND, "about": "All six nights in one glass. For a table or a shelf"}
const PIECE := {"name": "Night globe", "slot": "free", "cost": {KIND: 1}, "size": Vector3(0.44, 0.52, 0.44), "small": true, "about": "All six nights in one glass"}
const MIDDLE := 0.315
const R := 0.185
const WALNUT := Color("8a5340")
const BRASS := Color("e0ab62")

static var _inside: ArrayMesh
static var _ball: ArrayMesh
static var _night: ShaderMaterial
static var _paint: ShaderMaterial


## The foot, and for a picture of it a ball of night with a few lights.
static func build(k: MeshKit) -> void:
	var s := Soft.new()
	_foot(s)
	s.ball(Vector3(0, MIDDLE, 0), Vector3.ONE * R, Color("2c4a86"), Basis.IDENTITY, 14)
	for i in 34:
		var y := 1.0 - 1.9 * (i + 0.5) / 34.0
		var a := i * 2.39996
		var way := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		s.ball(Vector3(0, MIDDLE, 0) + way * R, Vector3.ONE * (0.010 if i % 4 else 0.017), MeshKit.glow([Color("ffcf7a"), Color("ff9aa6"), Color("9ae8d8"), Color("d6c0ff")][i % 4], 0.9), Basis.IDENTITY, 5)
	k.verts.append_array(s.verts)
	k.norms.append_array(s.norms)
	k.cols.append_array(s.cols)


static func _foot(s: Soft) -> void:
	s.ball(Vector3(0, 0.035, 0), Vector3(0.165, 0.040, 0.165), WALNUT, Basis.IDENTITY, 11)
	s.ball(Vector3(0, 0.075, 0), Vector3(0.120, 0.045, 0.120), WALNUT.lightened(0.08), Basis.IDENTITY, 10)
	s.ring(Vector3(0, 0.135, 0), Vector2.ONE * 0.098, 0.019, BRASS)
	for i in 6:
		var a := TAU * i / 6.0
		s.ball(Vector3(cos(a) * 0.158, 0.046, sin(a) * 0.158), Vector3(0.014, 0.014, 0.014), BRASS, Basis.IDENTITY, 5)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		s.ball(Vector3(cos(a) * 0.115, 0.008, sin(a) * 0.115), Vector3(0.036, 0.022, 0.036), WALNUT.darkened(0.15), Basis.IDENTITY, 6)


static func furnish(base: Base, _p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._block(body, Vector3(0, 0.26, 0), Vector3(0.34, 0.5, 0.34))
	if Net.dedicated:
		return
	if _inside == null:
		_make()
	var foot := base._mesh(root, NightLooks.mesh("globe_foot", func(k: MeshKit) -> void:
		var s := Soft.new()
		_foot(s)
		NightLooks._put(k, s), false))
	foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var inside := base._mesh(root, _inside, _paint)
	inside.position.y = MIDDLE
	inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inside.custom_aabb = AABB(Vector3.ONE * -0.2, Vector3.ONE * 0.4)
	Settings.draw_until(inside, 28.0)
	# The night they turn in is painted on the far side of the glass, wherever you stand.
	var night := base._mesh(root, _ball, _night)
	night.position.y = MIDDLE
	night.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass := base._mesh(root, _ball, CoupleLooks.glass())
	glass.position.y = MIDDLE
	glass.scale = Vector3.ONE * 1.03
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base._glow(root, Vector3(0, MIDDLE + 0.28, 0), Color("cfd4ff"), 4.0, 0.35)


static func _make() -> void:
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/night_globe.gdshader")
	_night = ShaderMaterial.new()
	_night.shader = preload("res://shaders/night_globe_back.gdshader")
	var shell := Soft.new()
	shell.ball(Vector3.ZERO, Vector3.ONE * R, Color.WHITE, Basis.IDENTITY, 16)
	_ball = shell.commit()
	var k := MeshKit.new()
	k.parts = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	# A little sand under each of them.
	for i in 6:
		var s := Soft.new()
		s.ball(Vector3(0, -0.145, 0), Vector3(0.128, 0.040, 0.128), Color("7d8cae") if i != NightPlaces.SKY else Color("46507c"), Basis.IDENTITY, 9)
		_small(s, i)
		NightLooks._put(k, s, NightLooks._is(Vector4(i, 0, 0, 0)))
		var tones: Array = [["ff9aa6", "ffc874", "fff0d8"], ["ffd07a", "8fe6c4", "cfa8ff"], ["ffb84f", "ff9a8d", "ffe2a0", "8fe0c8"], ["ff8fb0", "ffcb66", "8fe8d2", "bb98ff"], ["48e0dc", "7f9cff", "ff7fd0"], ["bcd4ff", "ffe6b4", "ffffff"]][i]
		for n in [90, 96, 54, 110, 100, 80][i]:
			var dot := Soft.new()
			dot.ball(Vector3.ZERO, Vector3.ONE * (0.0062 if i == NightPlaces.TREE else 0.0036), Color(tones[n % tones.size()]), Basis.IDENTITY, 4)
			NightLooks._put(k, dot, NightLooks._is(Vector4(i, (n * 0.61803 if i != NightPlaces.CHOIR and i != NightPlaces.SCHOOL else n / 24.0) - floorf(n * 0.61803 if i != NightPlaces.CHOIR and i != NightPlaces.SCHOOL else n / 24.0), (rng.randf() if i != NightPlaces.CHOIR else (floorf(n / 24.0) + 0.5) / 4.0), 1)))
	_inside = k.commit()


## What stands on that sand.
static func _small(s: Soft, i: int) -> void:
	match i:
		NightPlaces.SNOW:
			for c: Array in [[0.0, 0.0, 0.042, "e58c98"], [0.060, 0.024, 0.028, "f0ad8e"], [-0.050, 0.034, 0.030, "c98bb0"], [-0.024, -0.056, 0.026, "f0ad8e"], [0.040, -0.050, 0.020, "c98bb0"]]:
				s.ball(Vector3(c[0], -0.112, c[1]), Vector3(c[2], float(c[2]) * 0.85, c[2]), Color(c[3]), Basis.IDENTITY, 8)
		NightPlaces.CHOIR:
			for n in 6:
				var a := TAU * n / 6.0
				var at := Vector3(cos(a) * 0.052, -0.115, sin(a) * 0.052) if n else Vector3(0, -0.115, 0)
				var high := 0.075 + 0.018 * float(n % 3)
				var tone: Color = [Color("ffd27a"), Color("f2b99a"), Color("a9d8c4"), Color("cdb0e2"), Color("a8bfe6"), Color("f2b99a")][n]
				s.limb(at, at + Vector3(0.006, high, 0), 0.0085, 0.0095, tone, true, 7)
				s.ball(at + Vector3(0.006, high + 0.010, 0), Vector3.ONE * 0.0145, tone, Basis.IDENTITY, 6)
				var out := Vector3(cos(a), 0, sin(a)) if n else Vector3.BACK
				for x: float in [-1.0, 1.0]:
					s.ball(at + Vector3(0.006, high + 0.014, 0) + out * 0.0115 + out.cross(Vector3.UP) * x * 0.006, Vector3.ONE * 0.0040, NightLooks.INK, Basis.IDENTITY, 4)
		NightPlaces.TREE:
			s.limb(Vector3(0, -0.12, 0), Vector3(0, 0.105, 0), 0.010, 0.003, Color("3f7f74"), true, 7)
			var last := Vector3.INF
			for n in 91:
				var u := n / 90.0
				var a := u * 5.0 * TAU
				var r := lerpf(0.082, 0.006, pow(u, 0.88))
				var at := Vector3(cos(a) * r, -0.103 + 0.20 * u, sin(a) * r)
				if last.is_finite():
					s.limb(last, at, 0.0062, 0.0062, Color("4f9a86"), false, 5)
				last = at
		NightPlaces.BURST:
			s.ball(Vector3(0, 0.03, 0), Vector3.ONE * 0.017, Color("ffd9c0"), Basis.IDENTITY, 7)
			for n in 7:
				var a := TAU * n / 7.0
				var at := Vector3(cos(a) * 0.066, -0.108, sin(a) * 0.066)
				for m in 5:
					var b := TAU * m / 5.0
					s.ball(at + Vector3(cos(b) * 0.011, 0.002, sin(b) * 0.011), Vector3(0.0085, 0.005, 0.0085), Color(["ff9f7f", "9f8fe8", "5fc4c0"][n % 3]), Basis.IDENTITY, 4)
		NightPlaces.SCHOOL:
			for n in 4:
				var a := TAU * n / 4.0 + 0.4
				var at := Vector3(cos(a) * 0.066, 0.022 + 0.02 * sin(a * 5.0), sin(a) * 0.066) if n else Vector3(0, -0.02, 0)
				var big := 1.35 if n == 0 else 0.85
				s.drop(at + Vector3(0, -0.010, 0) * big, at + Vector3(0, 0.036, 0) * big, 0.0145 * big, 0.0145 * big, Color("ffdca8") if n == 0 else Color("f3d3dc"))
				var out := Vector3(cos(a), 0, sin(a)) if n else Vector3.BACK
				for x: float in [-1.0, 1.0]:
					s.ball(at + out * 0.0125 * big + out.cross(Vector3.UP) * x * 0.0065 * big, Vector3.ONE * 0.0045 * big, NightLooks.INK, Basis.IDENTITY, 4)
				for m in 5:
					var b := TAU * m / 5.0
					s.limb(at + Vector3(cos(b) * 0.006, -0.008, sin(b) * 0.006) * big, at + Vector3(cos(b) * 0.009, -0.026, sin(b) * 0.009) * big, 0.0032 * big, 0.002 * big, Color("e6bcc8"), true, 4)
		NightPlaces.SKY:
			for n in 9:
				var a := n * 2.4
				s.ball(Vector3(cos(a) * 0.022 * sqrt(n), -0.106, sin(a) * 0.022 * sqrt(n)), Vector3.ONE * 0.010, MeshKit.glow(Color("dfe8ff"), 0.4), Basis.IDENTITY, 5)
