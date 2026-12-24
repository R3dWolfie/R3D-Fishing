class_name CocoSparks
extends RefCounted
## The Coconut's own store of sparks: a glass drop over the big window. A warm spring under
## the hull fills it in about a minute, its dock fills it slowly, and lamps, the music box,
## a warm basket and a shelf garden aboard sip from it. Empty, it sails just the same.

const FULL := 400.0
const THRIFT := 0.1                    # things aboard use a tenth of what they take at home
const LANTERN := 0.05                  # and the ship's own lantern, a second
const AT_DOCK := 1.5
const WELCOME := 0.9                   # below this we say that a spring helps
const GLASS := Vector3(0, 1.03, -3.00)
const SIZE := Vector3(0.25, 0.31, 0.25)
## What runs on it, for ShipRoom and the build list.
const WORKS := ["shell_lamp", "petal_lamp", SeaPower.JELLY, SeaPower.BASKET, "music_box", GrowShelf.KIND]
## Under the hull, where a spring may be.
const UNDER := [Vector3(0, -2.5, 0), Vector3(0, -2.5, 2.3), Vector3(0, -2.5, -2.3), Vector3(1.5, -2.2, 0.6), Vector3(-1.5, -2.2, 0.6)]


static func on(p: Base.Piece) -> bool:
	return p.data.get("power_on", p.kind != "music_box") and (p.kind != GrowShelf.KIND or GrowShelf.growing(p))


## Sparks a second from the spring we're parked on, 0 without one.
static func spring(ship: Ship) -> float:
	if ship.berth != Ship.Berth.FREE or ship.motion.length() > 0.8:
		return 0.0
	var springs := ship.yard.world.springs
	var best := 0.0
	var warm := 0.0
	for spot: Vector3 in UNDER:
		var at := ship.global_transform * spot
		var here := springs.warmth(at)
		if here > warm:
			warm = here
			best = WarmSprings.sparks(springs.near(at, WarmSprings.HIGH))
	if warm < 0.05:
		warm = SubFittings.warm_at(ship.yard.world, ship.global_position + Vector3.DOWN * 2.5)
		best = WarmSprings.SPARKS[2]                 # beside a smoker is just as good
	return best * (0.35 + 0.65 * smoothstep(0.05, 0.5, warm)) if warm > 0.05 else 0.0


## On the host, now and then: what comes in and what everything uses.
static func run(ship: Ship, seconds: float, things: Array) -> void:
	var before := ship.jar
	var warm := spring(ship)
	var use := LANTERN * float(ship.lamp and ship.berth == Ship.Berth.FREE)
	for p: Base.Piece in things:
		if p.kind in WORKS and on(p):
			use += float(Power.KINDS[p.kind].draw) * THRIFT
	var comes := warm
	if ship.berth == Ship.Berth.HELD:
		comes += AT_DOCK
	ship.jar = clampf(ship.jar + (comes - use) * seconds / FULL, 0.0, 1.0)
	if before > 0.0 and ship.jar <= 0.0:
		_say(ship, "The sparks are used up. A warm spring fills them")
	if warm > 0.0 and before < WELCOME and not ship.has_meta("warm"):
		_say(ship, "Warm water under us. It fills the sparks")
		ship.set_meta("warm", true)
	elif ship.motion.length() > 1.0:
		ship.remove_meta("warm")


static func _say(ship: Ship, words: String) -> void:
	for peer: int in ship.crew:
		if ship.yard.world.players.has(peer):
			ship.yard._result(peer, 0, words)


## What the glass says when we look at it.
static func words(ship: Ship) -> String:
	var now := roundi(ship.jar * 100.0)
	var out := "Sparks, %d of 100" % now
	if now >= 100:
		return out
	if ship.berth == Ship.Berth.HELD:
		return out + "\nThe dock fills it slowly"
	return out + ("\nThe warm water fills it" if spring(ship) > 0.0 else "\nPark on a warm spring to fill it")


# ------------------------------------------------------------------ how it looks

## The glass, what's in it and its brass ring. Same sparks as in the jars at home.
static func dress(parent: Node3D) -> Dictionary:
	var fill := WalnutModel.mesh(parent, CocoModel._mesh("spark_fill", func(s: Soft) -> void:
		s.ball(Vector3.ZERO, SIZE * 0.90, Color.WHITE, Basis.IDENTITY, 11)), SeaLooks.fill())
	var glass := WalnutModel.mesh(parent, CocoModel._mesh("spark_glass", func(s: Soft) -> void:
		s.ball(Vector3.ZERO, SIZE, Color.WHITE, Basis.IDENTITY, 11)), _glass())
	for m: MeshInstance3D in [fill, glass]:
		m.position = GLASS
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hold := WalnutModel.mesh(parent, CocoModel._mesh("spark_hold", _hold))
	return {"spark_fill": fill, "spark_glass": glass, "spark_hold": hold}


static var _shell: ShaderMaterial


static func _glass() -> ShaderMaterial:
	if _shell == null:
		_shell = ShaderMaterial.new()
		_shell.shader = preload("res://shaders/sea_glass.gdshader")
	return _shell


## A leaf cup under it, a cap with a loop on top, and an arm into the wall.
static func _hold(s: Soft) -> void:
	var brass := CocoModel.BRASS
	# Half a brown shell on the white wall, so the glow shows by day as well.
	var back := Basis(Vector3.RIGHT, 0.99)
	s.ball(Vector3(0, 1.20, -3.45), Vector3(0.46, 0.50, 0.10), CocoModel.SKIN, back, 9)
	s.ball(Vector3(0, 1.17, -3.40), Vector3(0.385, 0.425, 0.09), CocoModel.DARK, back, 9)
	s.ring(GLASS + Vector3.UP * SIZE.y * 0.80, Vector2.ONE * SIZE.x * 0.62, 0.022, brass)
	s.ball(GLASS + Vector3.UP * (SIZE.y + 0.01), Vector3(0.085, 0.045, 0.085), brass, Basis.IDENTITY, 8)
	s.ball(GLASS + Vector3.DOWN * (SIZE.y + 0.0), Vector3(0.07, 0.04, 0.07), brass, Basis.IDENTITY, 8)
	CocoModel._tube(s, [GLASS + Vector3.UP * (SIZE.y + 0.03), GLASS + Vector3(0, SIZE.y + 0.12, 0.02), GLASS + Vector3(0, SIZE.y + 0.24, 0.05)], 0.020, brass, 7)
	for side: float in [-1.0, 1.0]:
		for i in 2:
			var a := side * (0.55 + 0.75 * i)
			var out := Vector3(sin(a), 0, cos(a) * 0.9)
			s.ball(GLASS + Vector3.DOWN * SIZE.y * 0.80 + out * SIZE.x * 0.62, Vector3(0.075, 0.030, 0.052), CocoModel.LEAF.lightened(0.10 * i), Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.7), 6)


## Every frame: how high it stands, and how warm the light in here is.
static func show(ship: Ship, model: Dictionary, delta: float) -> void:
	var full := move_toward(float(model.get("spark_at", ship.jar)), ship.jar, delta * 0.25)
	model["spark_at"] = full
	model.spark_fill.visible = full > 0.004
	model.spark_fill.set_instance_shader_parameter("fill_state", Vector4(full, -SIZE.y * 0.86, SIZE.y * 0.86, ship.id * 1.7))
	# It steps back with the lamp when a night place wakes outside.
	model.spark_fill.set_instance_shader_parameter("asleep", CocoLooks.hush * float(model.get("inside", false)))
	var warm := smoothstep(0.0, 0.12, full)
	model["spark_warm"] = warm
	model.bulb.light_color = Color("e8d6bd").lerp(Color("ffca8c"), warm)
	ship._spot.light_color = Color("e6ecdf").lerp(Color("ffe0a8"), warm)
