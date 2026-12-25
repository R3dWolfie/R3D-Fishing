class_name HookView
extends SubViewport
## The small second look at the world, down by the hook. It shares the world with the
## main picture but has its own water: haze, light and specks that only this camera sees.
## Draws one picture whenever `shoot` is called and nothing in between. Made when a line
## goes in and freed when it's out.

## Lights and meshes on this layer are drawn for us alone: other cameras have the
## twenty layers of the editor, and this is the one after those.
const OURS := 1 << 20
## The other way round: what stays out of this picture, like the sun with its shadows
## (we have one without) and the name tags.
const NOT_OURS := 1 << 18
const LENS := 58.0
const SIGHT := 24.0              # the haze has closed by then
const SKIN := 0.4                # this far from rock at least
const PLAN_EVERY := 0.12
const TURNS := [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]
const SPECKS := 300

var world: World
var cam := Camera3D.new()
var env := Environment.new()
var pitch := 0.0                 # how far the camera looks up, for the light in the glass
var brightness := 1.0            # how much daylight comes down here
var shots := 0                   # pictures drawn so far
var hush := 0.0                  # 1 when the only lamp down there is out
var _dodge := 0.0                # round whoever is so big that they fill the picture
var _dodge_to := 0.0
var _dodge_left := 0.0
var _flying := false             # the fish has left the water, and we with it
var _sun := DirectionalLight3D.new()
var _lantern := OmniLight3D.new()
var _shafts := MultiMeshInstance3D.new()
var _specks := MultiMeshInstance3D.new()
var _speck_look := ShaderMaterial.new()
var _turn := 0.0
var _turn_to := 0.0
var _far := 2.0
var _far_to := 2.0
var _lift := 0.0
var _lift_to := 0.0
var _room := 1.0
var _room_to := 1.0
var _plan_left := 0.0
var _hook := Vector3.INF
var _aim := Vector3.INF
var _tags: Array[VisualInstance3D] = []


static var _bead: ArrayMesh


## The little glass bead with a brass ring that sits on every line, over the hook.
static func bead() -> ArrayMesh:
	if _bead == null:
		var k := MeshKit.new()
		k.blob(Vector3.ZERO, Vector3.ONE * 0.075, MeshKit.glow(Color("a9ece2"), 0.12), 6, 10)
		k.rod(Vector3(0, -0.016, 0), Vector3(0, 0.016, 0), 0.084, 0.084, 12, Color("e0a848"))
		k.rod(Vector3(0, 0.06, 0), Vector3(0, 0.105, 0), 0.034, 0.024, 8, Color("c98f4e"))
		k.rod(Vector3(0, -0.105, 0), Vector3(0, -0.06, 0), 0.02, 0.03, 8, Color("c98f4e"))
		k.blob(Vector3(-0.03, 0.035, 0.05), Vector3(0.02, 0.016, 0.014), MeshKit.glow(Color.WHITE, 0.5), 4, 6)
		_bead = k.commit()
	return _bead


func _init() -> void:
	size = Vector2i(88, 88)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	positional_shadow_atlas_size = 0
	mesh_lod_threshold = 3.0
	gui_disable_input = true
	handle_input_locally = false
	audio_listener_enable_3d = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_depth_curve = 0.8
	env.glow_intensity = 0.4
	env.glow_bloom = 0.05
	cam.environment = env
	cam.fov = LENS
	cam.near = 0.12
	cam.cull_mask = 0xFFFFF & ~NOT_OURS & ~RodModel.HELD_LAYER | OURS
	add_child(cam)
	_sun.layers = OURS
	_sun.shadow_enabled = false
	_sun.rotation_degrees = Vector3(-68, 25, 0)
	add_child(_sun)
	_lantern.layers = OURS
	_lantern.omni_range = 7.5
	_lantern.omni_attenuation = 1.2
	_lantern.light_specular = 0.0
	_lantern.position = Vector3(0.5, 0.7, 0.3)
	cam.add_child(_lantern)
	_shafts.layers = OURS
	if world.reef._shafts != null:         # the light falling through the water, where the reef has it
		_shafts.multimesh = world.reef._shafts.multimesh
		_shafts.material_override = world.reef._shafts.material_override
	add_child(_shafts)
	_make_specks()
	world.mood.sun.layers = NOT_OURS
	world.mood.sun.tree_exiting.connect(queue_free)


func _exit_tree() -> void:
	if is_instance_valid(world) and is_instance_valid(world.mood.sun):
		world.mood.sun.layers = 1
	for tag: VisualInstance3D in _tags:
		if is_instance_valid(tag):
			tag.layers = 1
	_tags.clear()


func _make_specks() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = quad
	many.instance_count = SPECKS
	for i in SPECKS:
		many.set_instance_transform(i, Transform3D.IDENTITY)
	_speck_look.shader = preload("res://shaders/hook_specks.gdshader")
	_specks.multimesh = many
	_specks.material_override = _speck_look
	_specks.layers = OURS
	_specks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader keeps them round the camera, wherever the mesh itself is.
	_specks.custom_aabb = AABB(Vector3.ONE * -9.0, Vector3.ONE * 18.0)
	add_child(_specks)


## Moves the camera. `top` is the water over the hook, `pal` whoever is worth looking at.
func follow(delta: float, hook: Vector3, top: float, pal: FishView, feel: HookSense.Feel) -> void:
	var fighting := feel == HookSense.Feel.FIGHT
	if not _hook.is_finite() or _hook.distance_squared_to(hook) > 64.0:
		_hook = hook
		_aim = hook
		_plan(hook, top, pal, feel)
		_turn = _turn_to
		_far = _far_to
		_lift = _lift_to
		_room = _room_to
	_plan_left -= delta
	if _plan_left <= 0.0:
		_plan_left = PLAN_EVERY
		_plan(hook, top, pal, feel)
	_hook = _hook.lerp(hook, 1.0 - exp(-(9.0 if fighting else 14.0) * delta))
	var brisk := fighting or feel in [HookSense.Feel.NIBBLE, HookSense.Feel.BITE]
	_turn = lerp_angle(_turn, _turn_to, 1.0 - exp(-(1.9 if brisk else 1.1) * delta))
	_far = lerpf(_far, _far_to, 1.0 - exp(-(5.0 if _far_to > _far and pal != null and pal.trick != null else 1.6) * delta))
	_lift = lerpf(_lift, _lift_to, 1.0 - exp(-1.4 * delta))
	# Quickly out of the way of a rock, slowly back again.
	_room = lerpf(_room, _room_to, 1.0 - exp(-(12.0 if _room_to < _room else 1.5) * delta))
	var bob := Vector3(sin(Clock.now * 0.43) * 0.05, sin(Clock.now * 0.61) * 0.05, cos(Clock.now * 0.37) * 0.05)
	var stand := _hook + _way(_turn, _lift) * _far * _room + bob * _room
	var airy := fighting and hook.y > top + 0.7 or pal != null and pal.trick != null and pal.trick.glass_air()
	stand = _clear(stand, INF if airy else top)
	if airy:
		stand.y = maxf(stand.y, top + 0.55)
	if pal != null:
		# Never inside whoever it is, however big they make themselves.
		var keep := pal.trick.glass_round() + pal.trick.glass_off() if pal.trick != null else pal._size.z * 0.55 + 0.35
		var off := stand - pal.position
		if airy and fighting or off.length_squared() < keep * keep:
			keep = maxf(keep, off.length())
			off = (off.normalized() if off.length_squared() > 0.01 else _way(_turn, 0.0)).rotated(Vector3.UP, _dodge)
			_dodge_left -= delta
			if _dodge_left <= 0.0:
				_dodge_left = 0.25
				_dodge_to = _dodge + _open_side(pal.position, off, keep)
			_dodge = lerpf(_dodge, _dodge_to, 1.0 - exp(-4.0 * delta))
			stand = pal.position + off * keep
			if airy and stand.y < top + 0.55:
				# Round it on this side of the water.
				var flat := Vector2(off.x, off.z + 0.0001).normalized() * sqrt(maxf(0.04, keep * keep - pow(top + 0.55 - pal.position.y, 2.0)))
				stand = Vector3(pal.position.x + flat.x, top + 0.55, pal.position.z + flat.y)
	var at := _hook
	if fighting:
		at = hook.lerp(pal.position, 0.7) + (pal.trick.glass_aside() if pal.trick != null else Vector3.ZERO) if pal != null else hook
	elif pal != null:
		at += (pal.position - _hook).limit_length(1.5) * 0.42
	_aim = _aim.lerp(at, 1.0 - exp(-(20.0 if fighting else 3.0) * delta))
	var to := _aim - stand
	if to.length_squared() < 0.01:
		to = Vector3.FORWARD
	cam.global_transform = Transform3D(Basis.looking_at(to.normalized() + Vector3(0.0001, 0, 0)), stand)
	pitch = asin(clampf(to.normalized().y, -1.0, 1.0))


static func _way(turn: float, lift: float) -> Vector3:
	return Vector3(sin(turn), lift, cos(turn)).normalized()


## Where to stand from now on: across the hook from the fish and a little to the side,
## or beside the fish while it fights. Rock and buildings make it look for another spot.
func _plan(hook: Vector3, top: float, pal: FishView, feel: HookSense.Feel) -> void:
	var fighting := feel == HookSense.Feel.FIGHT
	var wanted := _turn_to + 0.02
	var big := 0.5
	if pal != null:
		var to := pal.target - hook
		big = pal._size.z
		if pal.trick != null:
			big = maxf(big, pal.trick.glass_wide())
		if fighting or feel in [HookSense.Feel.NIBBLE, HookSense.Feel.BITE]:
			# Beside it and a little in front, on the side we're already on.
			var ahead := atan2(pal._facing.x, pal._facing.z)
			var aside := 1.2 if fighting else 0.95
			var left := ahead + aside
			var right := ahead - aside
			wanted = left if absf(angle_difference(_turn, left)) < absf(angle_difference(_turn, right)) else right
		elif Vector2(to.x, to.z).length() > 0.9 + big * 0.5:
			var from := atan2(-to.x, -to.z)
			wanted = from + (0.55 if angle_difference(from, _turn) >= 0.0 else -0.55)
			if feel != HookSense.Feel.CURIOUS:
				wanted = lerp_angle(_turn_to, wanted, 0.45)      # no hurry for a passer-by
	else:
		big = 0.4
	var near: bool = fighting or feel in [HookSense.Feel.CURIOUS, HookSense.Feel.NIBBLE, HookSense.Feel.BITE]
	if pal != null and pal.position.distance_to(hook) < big + 1.5:
		near = true                   # a big one passing close by: back off so we're not inside it
	_far_to = clampf(big * 1.15 + 0.85, 1.55, 5.2 if pal == null or pal.trick == null else 9.0) if near else 1.9
	var floor_gap := hook.y - _ground(hook)
	_lift_to = -0.22 if floor_gap > 3.0 else 0.32
	if fighting and top - hook.y < 2.5:
		_lift_to = -0.38
	var best := -INF
	for turn: float in TURNS:
		var way := _way(wanted + turn, _lift_to)
		var room := _free(hook, hook + way * _far_to, top)
		var worth := room * 2.4 - absf(turn) * 0.3
		if worth > best:
			best = worth
			_turn_to = wanted + turn
			_room_to = maxf(room, 0.3)
		if turn == 0.0 and room > 0.98:
			break


## Pushed out like that we may end up in a pier. How far to go round until there's nothing in the way.
func _open_side(middle: Vector3, off: Vector3, keep: float) -> float:
	var space := world.get_world_3d().direct_space_state
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.6]:
		var way := off.rotated(Vector3.UP, turn)
		var there := middle + way * keep
		if absf(there.x) < Scenery.PIER_HALF + 0.7 and there.z > Scenery.PIER_END - 0.7 and there.z < Scenery.PIER_START:
			continue                   # the planks would hang into the picture
		var ray := PhysicsRayQueryParameters3D.create(middle + Vector3.UP * 0.3, middle + way * (keep + 0.5) + Vector3.UP * 0.3, World.SOLID)
		if space.intersect_ray(ray).is_empty():
			return turn
	return 0.0


## How much of the way from the hook to there is open water, 0 to 1.
func _free(from: Vector3, to: Vector3, top: float) -> float:
	var steps := maxi(3, ceili(from.distance_to(to) / 0.45))
	var open := 1.0
	for i in range(1, steps + 1):
		var at := _clear(from.lerp(to, i / float(steps)), top)
		if _in_rock(at):
			open = (i - 1.0) / steps
			break
	if open <= 0.0:
		return 0.0
	var ray := PhysicsRayQueryParameters3D.create(from, from.lerp(to, open), World.SOLID)
	ray.hit_back_faces = false
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		open = minf(open, maxf(0.0, from.distance_to(hit.position) - SKIN * 0.6) / from.distance_to(to))
	return open


func _in_rock(at: Vector3) -> bool:
	return at.y < world.terrain.height(at.x, at.z) - 0.2 and world.caves.value(at) > -SKIN and not world.base.is_dug(Pieces.cell_of(at))


## The same spot, but over the sea floor and under the waves.
func _clear(at: Vector3, top: float) -> Vector3:
	if not is_finite(top):
		return at
	var low := _ground(at) + SKIN
	var high := top - 0.3
	at.y = clampf(at.y, low, high) if low < high else (low + high) * 0.5
	return at


func _ground(at: Vector3) -> float:
	var top := world.terrain.height(at.x, at.z)
	return -INF if at.y < top - 0.2 and world.caves.is_open(at) or world.terrain.is_cut(at.x, at.z) else top


## Haze, light and specks for this spot, then one picture.
func shoot(top: float) -> void:
	var at := cam.global_position
	_flying = at.y > top + 0.05
	cam.environment = null if _flying else env          # up there it's the same air everybody sees
	if _flying:
		cam.far = 220.0
		brightness = 0.9
		_lantern.visible = false
		_shafts.visible = false
		_specks.visible = false
		_sun.light_energy = 0.0
		render_target_update_mode = SubViewport.UPDATE_ONCE
		shots += 1
		return
	_specks.visible = true
	var deep := maxf(0.0, top - at.y)
	var evening := Seasons.evening(SeasonSky.weights)
	var day := smoothstep(-0.12 - evening, 0.28, Clock.sun())
	var cover := world.cover_at(at)
	var light := exp(-deep * 0.06) * lerpf(0.2, 1.0, day) * (1.0 - cover)
	brightness = light
	var dark := 1.0 - smoothstep(0.08, 0.55, light)
	_sun.light_color = Color("e6fff4").lerp(Color("9db8ff"), 1.0 - day)
	_sun.light_energy = 1.05 * light
	env.ambient_light_color = Color("8fd0dc").lerp(Color("4a6cab"), smoothstep(0.0, 35.0, deep)).lerp(Color("b7a6c4"), cover)
	env.ambient_light_energy = 0.24 + 0.75 * light
	# A little lamp of its own in the dark: enough for the bait and who comes near it.
	_lantern.light_energy = 1.25 * dark
	_lantern.light_color = Color("fff0cf")
	_lantern.visible = dark > 0.01
	var fog := Undersea.colours(deep, day, 0.0)[1].lerp(Color("142338"), cover)
	fog = fog.lerp(Color("12406a"), 0.34 * dark)       # not quite black, so shapes stand out in front of it
	env.background_color = fog
	env.fog_light_color = fog
	env.fog_depth_begin = 1.2
	env.fog_depth_end = SIGHT * lerpf(1.0, 0.8, dark) * clampf(float(Settings.now.distance), 0.7, 1.25)
	cam.far = env.fog_depth_end + 1.0
	env.glow_enabled = Settings.now.glow and dark > 0.2
	env.tonemap_white = lerpf(1.0, 2.4, dark)          # glowing fish keep their colours this close
	env.tonemap_exposure = lerpf(1.0, 1.2, dark)
	env.adjustment_enabled = world.mood.env.adjustment_enabled
	env.adjustment_brightness = world.mood.env.adjustment_brightness
	env.adjustment_contrast = world.mood.env.adjustment_contrast
	env.adjustment_saturation = world.mood.env.adjustment_saturation
	_shafts.visible = _shafts.multimesh != null and deep < 13.0 and cover < 0.2 and Clock.sun() > 0.04 and not world.reef._shafts.visible
	if _shafts.visible:
		_shafts.position = Vector3(snappedf(at.x, Reef.SHAFT_SPACING), 0, snappedf(at.z, Reef.SHAFT_SPACING))
	_specks.global_position = at
	_speck_look.set_shader_parameter("tone", fog.lightened(0.5).lerp(Color("d8fff2"), light * 0.5))
	_speck_look.set_shader_parameter("much", lerpf(0.42, 0.6, light))
	if hush > 0.0:
		# Somebody has put the light out.
		env.background_color = Color("05070d")
		env.fog_light_color = Color("05070d")
		env.fog_depth_end = 3.0
		env.ambient_light_energy = 0.04
		_lantern.visible = false
		_sun.light_energy = 0.0
		_shafts.visible = false
	render_target_update_mode = SubViewport.UPDATE_ONCE
	shots += 1


## Name tags have nothing to do down here. Friends come and go, so this looks again now and then.
func hide_tags() -> void:
	for p: Player in world.players.values():
		if p._name_tag != null and p._name_tag.layers != NOT_OURS:
			p._name_tag.layers = NOT_OURS
			_tags.append(p._name_tag)
