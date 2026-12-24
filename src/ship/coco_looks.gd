class_name CocoLooks
extends RefCounted
## How the Coconut moves: leaves that paddle, a palm that folds like an umbrella before it
## dips under, eyes that blink, feet that reach for the ground, and warm light inside.

const TALL := 0.74                     # how far a foot stretches to find the ground
const LEAN := 0.12                     # and how far the hull leans with the slope it stands on

static var hush := 0.0                 # 1 while a night place wakes outside: we sit in the dark for it


static func animate(ship: Ship, model: Dictionary, body: Node3D, delta: float, near: bool, going: float, water: float) -> void:
	var shown := ship.berth != Ship.Berth.BUILDING
	var camera := ship.get_viewport().get_camera_3d()
	var close := camera == null or camera.global_position.distance_squared_to(ship.global_position) < 45.0 * 45.0
	for part: String in ["top", "rings", "hatch", "bulb"]:
		model[part].visible = shown
	for part: String in ["flesh", "boards", "inner", "cushions", "pool", "spark_fill", "spark_glass", "spark_hold"]:
		model[part].visible = shown and close          # from further off the windows only glow
	CocoCradle.show(ship, model, shown)
	for each: Array in [model.crown, model.feet]:
		for node: Node3D in each:
			node.visible = shown
	if not near or not shown:
		model.porch.visible = false
		model.glints.visible = false
		for lid: MeshInstance3D in model.lids:
			lid.visible = false
		return
	var inside := camera != null and CocoHull.out(ship.drawn().affine_inverse() * camera.global_position, -0.05) < 1.0
	if model.get("inside", null) != inside:
		model["inside"] = inside
		for pane: MeshInstance3D in [model.glass, model.pool]:
			pane.set_instance_shader_parameter("indoors", float(inside))
			pane.set_instance_shader_parameter("lit", 1.0)
	model.glints.visible = not inside
	var deep := water - ship.global_position.y
	var soft := 1.0 - exp(-3.0 * delta)
	var ahead := -(ship.basis.inverse() * ship.motion).z
	var afloat := float(ship.berth == Ship.Berth.FREE and deep < 0.8 or ship.berth == Ship.Berth.HELD)
	var climb := atan2(ship.motion.y, maxf(absf(ahead), 2.4)) * 0.16 * signf(ahead + 0.8)
	var slope := _slope(ship) if model.get("down", false) else ship._on_waves(delta, ship.berth == Ship.Berth.FREE and deep < 0.8, 2.6, 2.2, 1.7, 0.6) * 0.8
	body.rotation.x = lerpf(body.rotation.x, slope.x + climb + sin(Ocean.clock * 0.9 + ship.id) * 0.012 * afloat, soft)
	body.rotation.z = lerpf(body.rotation.z, slope.y + ship.spin * 0.09 + sin(Ocean.clock * 0.75 + ship.id * 2.0) * 0.016 * afloat, soft)
	_tail(ship, model, delta, going)
	_palm(ship, model, delta, deep)
	_eyes(ship, model, inside)
	_feet(ship, model, delta)
	_lid(ship, model)
	var bright := exp(-maxf(deep, 0.0) * 0.06) * clampf(Clock.sun() * 2.5 + 0.2, 0.0, 1.0)
	model.porch.light_energy = 0.0 if inside else 1.5 * (1.0 - bright)
	model.porch.visible = model.porch.light_energy > 0.02
	CocoSparks.show(ship, model, delta)
	if inside:
		var show := NightPlaces.phase() > 0.0 and not ship.lamp and ship.yard.world.nights.near(ship.global_position, NightPlaces.WATCH) >= 0
		hush = move_toward(hush, float(show), delta * 0.4)
	# With lamps of your own lit it steps back.
	model.bulb.light_energy = lerpf(1.25, 0.30, bright) * lerpf(0.68, 1.0, model.spark_warm) / (1.0 + 0.7 * (ship.cabin._lights.size() + ship.cabin.more_lights)) * (1.0 - 0.72 * hush * float(inside))


## Everything in its place for a picture of it, without a ship in the sea.
static func still(model: Dictionary) -> void:
	for i in 6:
		var a := TAU * i / 6.0 + PI / 6.0
		(model.fins[i] as MeshInstance3D).transform = _tail_at(a, 0.72)
	for i in 7:
		(model.crown[i] as MeshInstance3D).transform = _frond_at(i, 0.30 + 0.12 * (i % 2), 0.0)


static func _tail_at(a: float, splay: float) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, a - PI / 2) * Basis(Vector3.RIGHT, -splay), Vector3(cos(a) * 0.40, sin(a) * 0.40, 4.38))


static func _frond_at(i: int, lift: float, shut: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, TAU * i / 7.0 + 0.25 * sin(i * 2.0)) * Basis(Vector3.RIGHT, -lift) * Basis.from_scale(Vector3(1.0 - 0.45 * shut, 1.0, 1.0)), CocoModel.PALM_TOP + Vector3.UP * 0.03 * (i % 2))


## Six leaves push one after the other, so it swims like something alive.
static func _tail(ship: Ship, model: Dictionary, delta: float, going: float) -> void:
	ship._paddle += delta * (1.1 + 3.2 * going)
	# At its dock they stand open like a flower, clear of the boards behind.
	var open := move_toward(float(model.get("open", 0.0)), float(ship.berth == Ship.Berth.HELD), delta * 0.8)
	model["open"] = open
	for i in 6:
		var a := TAU * i / 6.0 + PI / 6.0
		var stroke := sin(ship._paddle + i * TAU / 6.0) * (0.07 + 0.30 * going)
		var pull := 1.0 + clampf(cos(a) * ship.spin * 1.4, -0.5, 0.5)
		var splay := lerpf(0.72, 1.28, smoothstep(0.0, 1.0, open)) + stroke * pull
		if ship.tows != null and i == 4:
			splay *= 0.42                    # the lowest one keeps clear of who hangs there
		(model.fins[i] as MeshInstance3D).transform = _tail_at(a, splay)


## Folded it lies along its trunk, like an umbrella that's been put away.
static func _palm(ship: Ship, model: Dictionary, delta: float, deep: float) -> void:
	var shut := move_toward(float(model.get("shut", 0.0)), 1.0 if deep > 0.45 else 0.0, delta * 0.9)
	if model.has("shut") and (shut > 0.0) != (float(model.shut) > 0.0) or not model.has("shut"):
		if model.has("shut"):
			Sfx.play_at("umbrella", ship.global_transform * CocoModel.PALM_TOP, -9.0, 0.8 if shut > 0.0 else 1.0, 26.0)
	model["shut"] = shut
	var eased := smoothstep(0.0, 1.0, shut)
	for i in 7:
		var beat := sin(Ocean.clock * 1.3 + i * 1.7) * 0.05 + sin(Ocean.clock * 0.6 + ship.id) * 0.04
		var lift := lerpf(0.30 + 0.12 * (i % 2) + beat, -1.02 - 0.05 * (i % 2), eased)
		(model.crown[i] as MeshInstance3D).transform = _frond_at(i, lift, eased)


static func _eyes(ship: Ship, model: Dictionary, inside: bool) -> void:
	var shut := 0.0
	var beat := fposmod(Ocean.clock + ship.id * 2.3, 6.7)
	if beat < 0.34:
		shut = sin(PI * beat / 0.34)
	# With nobody home it sleeps, until somebody comes close.
	var me := ship.yard.world.me
	if not ship.occupied() and ship.motion.length() < 0.2 and (me == null or me.eye().distance_squared_to(ship.global_position) > 64.0):
		shut = 1.0
	shut = move_toward(float(model.get("lids_at", shut)), shut, 0.14)
	model["lids_at"] = shut
	for lid: MeshInstance3D in model.lids:
		lid.visible = shut > 0.03 and not inside
		lid.scale.y = maxf(shut, 0.03) * 1.02


## How the ground lies between its feet: nose up or down, and to the side.
static func _slope(ship: Ship) -> Vector2:
	var high: Array[float] = []
	for at: Vector3 in CocoModel.FEET:
		high.append(ship.yard.world.ground_at(ship.global_transform * Vector3(at.x, CocoHull.FEET + 0.6, at.z)))
	var nose := atan2(high[0] - (high[1] + high[2]) * 0.5, CocoModel.FEET[1].z - CocoModel.FEET[0].z)
	var side := atan2(high[2] - high[1], CocoModel.FEET[2].x - CocoModel.FEET[1].x)
	return Vector2(clampf(nose, -LEAN, LEAN), clampf(side, -LEAN, LEAN))


## Each foot by itself stretches down to the ground when it's near, and is drawn up on the way.
static func _feet(ship: Ship, model: Dictionary, delta: float) -> void:
	var world := ship.yard.world
	var stands := 0
	var low := ship.global_position.y + CocoHull.FEET
	var space := ship.global_transform * ship._body.transform
	for i in 3:
		var foot: MeshInstance3D = model.feet[i]
		var at := space * Vector3(foot.position.x, CocoHull.FEET + 0.6, foot.position.z)
		var over := at.y - 0.6 - world.ground_at(at) if ship.berth == Ship.Berth.FREE else 9.0
		var want := 0.40                       # tucked up
		if over < 1.5:
			want = -clampf(over, -0.30, TALL)
		foot.position.y = lerpf(foot.position.y, CocoHull.FEET + want, 1.0 - exp(-5.0 * delta))
		stands += int(over < TALL)
	var down := stands >= 2 and low - world.ground_at(ship.global_position) < 0.5 and ship.motion.length() < 0.7
	if down and not model.get("down", true):
		_puff(ship, model)
	model["down"] = down


## A soft cloud of sand when it sits down.
static func _puff(ship: Ship, model: Dictionary) -> void:
	Sfx.play_at("crumble", ship.global_position + Vector3.DOWN * 2.0, -15.0, 0.62, 30.0)
	if not model.has("sand"):
		var cloud := GPUParticles3D.new()
		cloud.amount = 54
		cloud.lifetime = 2.6
		cloud.one_shot = true
		cloud.explosiveness = 0.9
		cloud.local_coords = false
		cloud.visibility_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 6, 12))
		var flow := ParticleProcessMaterial.new()
		flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		flow.emission_ring_axis = Vector3.UP
		flow.emission_ring_height = 0.1
		flow.emission_ring_radius = 2.4
		flow.emission_ring_inner_radius = 0.9
		flow.direction = Vector3.UP
		flow.spread = 70.0
		flow.initial_velocity_min = 0.25
		flow.initial_velocity_max = 0.9
		flow.gravity = Vector3.DOWN * 0.10
		flow.damping_min = 0.5
		flow.damping_max = 0.8
		flow.scale_min = 0.6
		flow.scale_max = 1.6
		var fade := Curve.new()
		fade.add_point(Vector2(0.0, 0.3))
		fade.add_point(Vector2(0.25, 1.0))
		fade.add_point(Vector2(1.0, 0.0))
		var fades := CurveTexture.new()
		fades.curve = fade
		flow.scale_curve = fades
		cloud.process_material = flow
		var ball := SphereMesh.new()
		ball.radius = 0.22
		ball.height = 0.36
		ball.radial_segments = 9
		ball.rings = 5
		var skin := StandardMaterial3D.new()
		skin.albedo_color = Color(0.90, 0.82, 0.62, 0.34)
		skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		skin.roughness = 1.0
		ball.material = skin
		cloud.draw_pass_1 = ball
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud.position = Vector3(0, CocoHull.FEET - 0.1, 0)
		ship.add_child(cloud)
		model["sand"] = cloud
	model.sand.restart()


## The lid of the hatch swings up for whoever climbs through.
static func _lid(ship: Ship, model: Dictionary) -> void:
	var tops := 0
	for n in ship.crew.size():
		var who: Player = ship.yard.world.players.get(ship.crew[n]) if ship.crew[n] > 0 else null
		if who != null and who.deck.up and CocoWalk.on_top(who.deck.at):
			tops |= 1 << n
	if tops != int(model.get("tops", tops)):
		var hatch: Node3D = model.hatch
		var swing := hatch.create_tween()
		swing.tween_property(hatch, "rotation:x", 1.75, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		swing.tween_interval(0.35)
		swing.tween_property(hatch, "rotation:x", 0.0, 0.40).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		Sfx.play_at("walnut_wood", hatch.global_position, -12.0, 1.25, 18.0)
	model["tops"] = tops
