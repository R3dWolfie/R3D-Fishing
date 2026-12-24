class_name LandedFish
extends Node3D
## The fish you just caught, held up in both paws for a moment: it wriggles, drips and looks
## at you. The first of its kind, a new best and the big ones get a few stars round them.
## Friends see it over your head, that's src/together/gestures.gd.

const STAYS := 3.0
const PLACE := Vector3(-0.235, -0.185, -0.74)      # low and to the left: the float and the sea stay in view
const BIG := 0.43                                  # from this long on it takes both paws
const DROPS := 16
const STARS := 9

static var _up: LandedFish

var fish := MeshInstance3D.new()
var special := false
var species := 0
var _bits := MultiMeshInstance3D.new()
var _look := ShaderMaterial.new()
var _size := 0.3
var _long := 0.4
var _tall := 0.15
var _real := 1.0
var _t := 0.0
var _phase := 0.0
var _from := Vector3.INF         # where it left the water, when it came flying
var _flying := 0.0               # seconds until it is in our paws


static func hold_up(p: Player, kind: int, weight: float, special_: bool) -> void:
	if p == null or not p.local or p.camera == null or DisplayServer.get_name() == "headless":
		return
	if is_instance_valid(_up):
		_up.queue_free()
	_up = LandedFish.new()
	_up.special = special_
	_up.species = kind
	_up._make(kind, weight)
	p.camera.add_child(_up)
	_up._come_from(FishFlight.start(p.id), weight)


static func shown() -> bool:
	return is_instance_valid(_up) and not _up.is_queued_for_deletion()


## Is this one worth more than the others? First, best so far, or one of the dear ones.
static func is_special(kind: int, first: bool, best: bool) -> bool:
	return first or best or FishDB.get_species(kind).value.x >= 100.0


## A small one lies in one paw. A big one takes both, one near each end, and then the rod waits.
static func both_paws() -> bool:
	return shown() and _up._long >= BIG and _up._t < STAYS - 0.25


static func paws(who: Player, want: Array[Vector3], sure: Array) -> void:
	if not shown() or not who.local:
		return
	var at := _up._place() if _up._flying > 0.0 else _up.position
	if not both_paws():
		want[0] = at + Vector3(0.0, -_up._tall * 0.34 - 0.025, 0.03)
		sure[0] = _up._t > 0.25
		return
	var wide := clampf(_up._long * 0.30, 0.07, 0.17)
	for i in 2:
		want[i] = at + Vector3(-wide if i == 0 else wide, -_up._tall * 0.34 - 0.02, 0.03)
		sure[i] = _up._t > 0.25


func _make(kind: int, weight: float) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var s := FishDB.get_species(kind)
	fish.mesh = FishMesh.get_mesh(kind)
	fish.material_override = FishLook.skin()
	fish.layers = RodModel.HELD_LAYER
	fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fish)
	FishMesh.animate(fish, kind)
	var box := fish.mesh.get_aabb()
	# As big as it is, up to what fits in front of you.
	_long = clampf(float(s.length) * FishDB.scale_of(kind, weight) * 0.40, 0.24, 0.66)
	_size = _long / maxf(maxf(box.size.z, box.size.y), 0.1)
	_tall = box.size.y * _size
	fish.scale = Vector3.ONE * _size
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	many.mesh = quad
	many.instance_count = DROPS + STARS
	for i in many.instance_count:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		var star := i >= DROPS
		many.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0) if not star else (i - DROPS) / float(STARS), fposmod(i * 0.377, 1.0), fposmod(i * 0.731, 1.0), float(star)))
	_look.shader = preload("res://shaders/landed_drips.gdshader")
	_look.set_shader_parameter("long_", _long)
	_look.set_shader_parameter("tall", _tall)
	_look.set_shader_parameter("stars", float(special))
	_bits.multimesh = many
	_bits.material_override = _look
	_bits.layers = RodModel.HELD_LAYER
	_bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bits.custom_aabb = AABB(Vector3(-1, -2, -1), Vector3(2, 3, 2))
	_bits.position.z = 0.06
	add_child(_bits)
	position = _place() + Vector3(0, -0.6, 0)
	if special:
		Sfx.play("jingle", -9.0, 1.42)


## A long one sits a little more to the middle, or its nose would be out of the picture.
func _place() -> Vector3:
	return PLACE + Vector3(0.10 * smoothstep(0.35, 0.66, _long), -0.02 * smoothstep(0.35, 0.66, _long), 0)


## Out of the water in an arc: src/fish/fish_flight.gd.
func _come_from(at: Vector3, weight: float) -> void:
	_from = at
	if not at.is_finite():
		return
	_flying = FishFlight.TIME
	_real = float(FishDB.get_species(species).length) * FishDB.scale_of(species, weight)
	_bits.hide()
	FishFlight.near(self, fish, _from, _place(), 0.0, _real, _size)


func _process(delta: float) -> void:
	if _flying > 0.0:
		_flying -= delta
		visible = not Controls.clean
		_phase += delta * 30.0
		fish.set_instance_shader_parameter("swim_phase", _phase)
		if _flying > 0.0:
			FishFlight.near(self, fish, _from, _place(), 1.0 - _flying / FishFlight.TIME, _real, _size)
			return
		_bits.show()
	_t += delta
	if _t > STAYS:
		queue_free()
		return
	# Up with a little too much swing, down again into the box.
	var up := 1.0 - pow(1.0 - clampf(_t / 0.38, 0.0, 1.0), 3.0) * cos(_t * 9.0)
	if _from.is_finite():
		up = 1.0 - 0.20 * exp(-_t * 7.0) * sin(_t * 16.0)          # caught out of the air: it gives a little
	var down := smoothstep(STAYS - 0.38, STAYS, _t)
	position = _place() + Vector3(0.0, -0.6 * (1.0 - up) - 0.55 * down + 0.006 * sin(_t * 2.3), 0.10 * down)
	visible = not Controls.clean
	# It wriggles in fits, strongest at first.
	var fit := smoothstep(0.15, 0.8, sin(_t * 5.6 + 0.6)) * (1.0 - 0.45 * smoothstep(0.6, 2.6, _t))
	_phase += delta * (5.0 + 26.0 * fit)
	fish.set_instance_shader_parameter("swim_phase", _phase)
	fish.set_instance_shader_parameter("swim_amount", 0.06 + 0.16 * fit)
	fish.set_instance_shader_parameter("bend", 0.95 * sin(_t * 11.0) * fit)
	fish.set_instance_shader_parameter("gaze", Vector3(0.15, 0.25, 0.0))
	FishMesh.show_off(fish, species, _t * 1.6 + 1.1)
	var turn := PI * 0.5 + 0.30 * sin(_t * 1.35 + 0.4) + 0.16 * fit * sin(_t * 17.0)
	fish.transform = Transform3D((Basis(Vector3.BACK, 0.10 * sin(_t * 1.9) + 0.13 * fit * sin(_t * 13.0)) * Basis(Vector3.UP, turn)).scaled(Vector3.ONE * _size), Vector3.ZERO)
	_look.set_shader_parameter("since", _t)
