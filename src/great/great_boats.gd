class_name GreatBoats
extends Node3D
## The islanders come out that night in their little sailing boats and lie where she skims over the
## water, a string of lanterns from the bow over the mast to the stern, and wave as she goes by.
## Seen from her nose they're as big as they have to be to be seen at all. Whoever comes near in a
## boat of their own finds them as small as theirs: they shrink so slowly on the way that it doesn't show.

## x, z, which way it lies, how big. Worked out beforehand: on both sides of her way as she skims along, and
## nowhere that any part of her, or of the arch she makes, ever comes.
const SPOTS := [[68, -162, 0.6, 1.55], [89, -313, 1.8, 1.55], [-45, -348, 2.5, 1.25], [-32, -391, 3.8, 1.25], [93, -347, 1.8, 1.55], [-5, -435, 3.8, 1.25],
	[118, -327, 1.7, 1.55], [34, -478, 3.7, 2.10], [96, -487, 3.5, 1.25], [153, -479, 3.4, 1.25], [201, -453, 3.3, 1.25], [236, -412, 3.2, 1.25],
	[265, -360, 3.1, 2.10], [254, -300, 2.9, 1.25], [229, -249, 2.8, 1.25], [188, -211, 2.7, 1.25], [143, -194, 2.7, 1.25], [100, -180, 2.8, 2.10],
	[-55, -316, 1.8, 1.55], [-88, -320, 2.0, 1.55], [-123, -319, 2.3, 1.55], [-158, -325, 2.6, 2.10], [-195, -323, 2.9, 1.55], [-232, -321, 3.3, 1.55]]
const TOP := Vector3(0, 3.62, -0.80)       # over the mast
const STANDS := Vector3(0.0, 0.13, 0.52)
const BIG := 3.6                           # times as big, seen from up there
const LAMPS := 13
const CREW := ["briar", "kip", "nell", "fig", "dune", "wisp", "mica", "tansy", "pike", "stamp", "sol", "dew"]

var coarse := false
var world: World
var built := false
var _boats: Array[Node3D] = []
var _parts: Array[Dictionary] = []
var _crew := {}                            # boat -> who stands in it
var _lights: MultiMesh
var _lamps: MultiMesh
var _mats: Array[ShaderMaterial] = []
var _warm := ShaderMaterial.new()          # the light of the lanterns on wood and leaf
var _turn := 0
var _eye := Vector3.INF
var _near := OmniLight3D.new()             # the lamp of whoever waves closest really shines


func _ready() -> void:
	name = "Boats"
	_near.light_color = Color("ffb566")
	_near.light_specular = 0.1
	add_child(_near)
	hide()


## Where the lanterns hang, seen from the boat: the string, one over the mast, one at the bow. The last is in a paw.
static func hung() -> PackedVector3Array:
	var out := PackedVector3Array()
	for row: Array in [[Vector3(0, 1.42, -1.95), TOP + Vector3(0, -0.10, -0.05), 4, 0.10], [TOP + Vector3(0, -0.10, 0.05), Vector3(0, 1.02, 1.78), 6, 0.34]]:
		for i in int(row[2]):
			var u := (i + 0.5) / float(row[2])
			out.append((row[0] as Vector3).lerp(row[1], u) + Vector3.DOWN * float(row[3]) * 4.0 * u * (1.0 - u))
	out.append(TOP)
	out.append(AcornModel.LAMP)
	return out


func build(of: World) -> void:
	built = true
	world = of
	_warm.shader = preload("res://shaders/great_boat.gdshader")
	for n in SPOTS.size():
		var node := Node3D.new()
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(node)
		var parts := AcornModel.dress(node)
		(parts.label as Node).queue_free()
		(parts.scuffs as Node).queue_free()
		(parts.wick as Node3D).hide()
		(parts.sail as MeshInstance3D).mesh = AcornModel.sail_mesh(n % 6, (n * 5) % AcornModel.TINTS.size())
		for part: Node in node.get_children():
			if part is MeshInstance3D and part != parts.wick:
				(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for key: String in ["fixed", "shell", "sail"]:
			(parts[key] as MeshInstance3D).material_overlay = _warm
		var s: Array = SPOTS[n]
		node.transform = Transform3D(Basis(Vector3.UP, s[2]).scaled(Vector3.ONE * float(s[3]) * BIG), Vector3(s[0], 0, s[1]))
		_boats.append(node)
		_parts.append(parts)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for k in 2:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = GreatLanterns._light() if k == 0 else _lantern()
		many.instance_count = LAMPS * SPOTS.size()
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/great_lantern_light.gdshader") if k == 0 else preload("res://shaders/great_lantern.gdshader")
		m.set_shader_parameter("in_the_air", 1.0)
		m.render_priority = 4 * (1 - k)
		_mats.append(m)
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 80, 1400))
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(node)
		if k == 0:
			_lights = many
		else:
			_lamps = many
	for i in _lights.instance_count:
		var own := Color(rng.randf(), (4.2 + 0.12 * (i % LAMPS) + (i / LAMPS) * 0.22) / 20.0, 0.0, 1.35 if i % LAMPS == 10 else 1.15 if i % LAMPS > 10 else 0.85)
		_lights.set_instance_custom_data(i, own)
		_lamps.set_instance_custom_data(i, own)
	for i in SPOTS.size():
		_rock(i, float(SPOTS[i][3]) * BIG, 0.0)


## A paper lantern in a frame, its middle at zero.
static func _lantern() -> ArrayMesh:
	var k := MeshKit.new()
	const PAPER := Color(1.0, 0.74, 0.38)
	const FRAME := Color(0.20, 0.13, 0.09)
	k.rod(Vector3(0, -0.085, 0), Vector3(0, 0.0, 0), 0.052, 0.074, 8, PAPER)
	k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.085, 0), 0.074, 0.050, 8, PAPER.lightened(0.12))
	for y: float in [-0.092, 0.092]:
		k.rod(Vector3(0, y - 0.010, 0), Vector3(0, y + 0.010, 0), 0.062, 0.062, 8, FRAME)
	for i in 4:
		var a := i * TAU / 4.0
		var out := Vector3(cos(a), 0, sin(a))
		k.rod(out * 0.060 + Vector3.DOWN * 0.09, out * 0.082, 0.006, 0.006, 4, FRAME)
		k.rod(out * 0.082, out * 0.060 + Vector3.UP * 0.09, 0.006, 0.006, 4, FRAME)
	k.rod(Vector3(0, 0.10, 0), Vector3(0, 0.20, 0), 0.006, 0.006, 4, FRAME)
	return k.commit()


## One more of them gets in, a frame each, or it would be felt. Whoever lives with us tonight isn't out there.
func _embark() -> void:
	if coarse or _crew.size() >= CREW.size():
		return
	var n := _crew.size() * 2 + (_crew.size() / 9)
	if n >= _boats.size():
		return
	var who: String = CREW[_crew.size()]
	var c := Critter.new()
	c.look = NeighbourPeople.outfit(who)
	c.process_priority = -10                # it moves first, then we lift its paw
	_boats[n].add_child(c)
	c.position = STANDS
	c.visible = not world.neighbours.homes.values().any(func(home: Variant) -> bool: return home is Dictionary and home.get("who", "") == who)
	_crew[n] = c


func _rock(i: int, size: float, gust: float, soft := 0.25) -> void:
	var s: Array = SPOTS[i]
	var turn := float(s[2])
	var ahead := Vector2(sin(turn), cos(turn)) * 1.5 * size
	var here := Ocean.height(s[0], s[1])
	var along := Ocean.height(s[0] + ahead.x, s[1] + ahead.y)
	var side := Ocean.height(s[0] + ahead.y * 0.6, s[1] - ahead.x * 0.6)
	var lean := Vector3(-atan2(along - here, 1.5 * size) * 0.8, 0, atan2(side - here, 0.9 * size) * 0.6 + 0.05 * sin(Ocean.clock * 0.9 + i * 2.0) + 0.10 * gust * sin(Ocean.clock * 3.1 + i))
	var to := Transform3D((Basis(Vector3.UP, turn) * Basis.from_euler(lean)).scaled(Vector3.ONE * size), Vector3(s[0], lerpf(here, (along + side) * 0.5, 0.35) + 0.04 * size, s[1]))
	var node := _boats[i]
	var was := node.transform
	node.transform = Transform3D(Basis(was.basis.x.lerp(to.basis.x, soft), was.basis.y.lerp(to.basis.y, soft), was.basis.z.lerp(to.basis.z, soft)), was.origin.lerp(to.origin, soft))
	# The wind of her passing by shakes the leaf.
	var sail: Node3D = _parts[i].sail
	sail.rotation = Vector3(gust * (0.30 + 0.16 * sin(Ocean.clock * 17.0 + i)), 0.12 * gust * sin(Ocean.clock * 13.0 + i), 0.0)
	var now := node.transform
	var small := Basis.IDENTITY.scaled(Vector3.ONE * size)
	var at := hung()
	for k in at.size():
		_hang(i * LAMPS + k, Transform3D(small, now * at[k]))
	var c: Critter = _crew.get(i)
	if c != null and c.visible and c.is_inside_tree():
		# The same wave as everybody's, over and over, and a lantern in that paw.
		Gestures.apply(c, Gestures.shape(Gestures.WAVE, 0.25 + fposmod(Ocean.clock + i * 0.37, TAU / 11.0 * 2.0)))
		var paw := now * (c.transform * (c.sway.transform * c._body.transform * (c._arms[0].transform * (c.fig.hands[0] as Vector3))))
		_hang(i * LAMPS + LAMPS - 1, Transform3D(small, paw + Vector3.DOWN * 0.17 * size))
	else:
		_hang(i * LAMPS + LAMPS - 1, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), now.origin))


func _hang(n: int, to: Transform3D) -> void:
	_lights.set_instance_transform(n, to)
	_lamps.set_instance_transform(n, to)


## How many times as big as it is: from up there or far off a good deal, close by not at all.
static func grown(eye: Vector3, far: float) -> float:
	return maxf(smoothstep(24.0, 115.0, far), smoothstep(9.0, 18.0, eye.y))


func show_state(t: float, gone: float, eye: Vector3, head: Vector3) -> void:
	if built:
		_embark()
	visible = built and t > 3.8 and gone < 15.5
	if not visible:
		return
	_mats[0].set_shader_parameter("now", t)
	_mats[1].set_shader_parameter("now", t)
	_warm.set_shader_parameter("now", t)
	for m: ShaderMaterial in [_mats[0], _mats[1], _warm]:
		m.set_shader_parameter("gone", gone)
	# Those close by in every frame, the others in turn.
	_turn = (_turn + 1) % SPOTS.size()
	var least := 150.0
	_near.hide()
	# When the view jumps, as when somebody is set down on the pier, nothing may grow or shrink before our eyes.
	var jumped := not _eye.is_finite() or _eye.distance_to(eye) > 12.0
	_eye = eye
	for i in SPOTS.size():
		var spot := Vector2(SPOTS[i][0], SPOTS[i][1])
		var far := spot.distance_to(Vector2(eye.x, eye.z))
		var size := lerpf(1.0, float(SPOTS[i][3]) * BIG, grown(eye, far))
		if far < 160.0 or i == _turn or jumped:
			_rock(i, size, smoothstep(130.0, 45.0, spot.distance_to(Vector2(head.x, head.z))), 1.0 if jumped else 0.25)
		for key: String in ["fixed", "flag"]:
			(_parts[i][key] as Node3D).visible = far < 190.0
		var c: Critter = _crew.get(i)
		if c == null:
			continue
		c.process_mode = Node.PROCESS_MODE_INHERIT if far < 170.0 else Node.PROCESS_MODE_DISABLED
		if far < 170.0:
			# Whoever waves looks at her.
			var to := _boats[i].global_basis.orthonormalized().inverse() * (head - _boats[i].global_position)
			c.rotation.y = atan2(-to.x, -to.z)
		if far < least and c.visible:
			least = far
			_near.visible = gone < 12.0
			_near.omni_range = 5.0 * size
			_near.light_energy = 1.7
			_near.global_position = _lights.get_instance_transform((i + 1) * LAMPS - 1).origin
