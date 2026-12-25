class_name FishFlight
## From the net into your paws: a landed fish leaves the water in a high arc, wriggling and
## dripping, and whoever caught it takes it out of the air. Holding it up comes after that and is
## somebody else's work: LandedFish for your own eyes, Gestures for everybody who looks on.
## Nothing extra is sent. The host tells everyone where a fish was scooped, a moment before it
## says who has caught what.

const TIME := 0.5
const FRESH := 2.0                  # older than this and it was another fish
const HIGH := 0.75                  # how far over the straight line it goes, more from far away

static var _left := {}              # angler -> [where it left the water, world time]


## Everybody hears this first.
static func out_of(world: World, angler: int, at: Vector3) -> void:
	_left[angler] = [at, Clock.now]
	world.together.plunge.splash(Vector3(at.x, world.base.water_level(at - Vector3.UP * 0.3), at.z), 0.45, false)


## Where this angler's new fish comes from, or INF when nobody saw it.
static func start(angler: int) -> Vector3:
	var row: Array = _left.get(angler, [])
	return row[0] if not row.is_empty() and absf(Clock.now - float(row[1])) < FRESH else Vector3.INF


## How much of the landing net is still in the paw: it's put away while the fish is in the air,
## because both paws go up to catch it.
static func net(who: int) -> float:
	var row: Array = _left.get(who, [])
	return 1.0 if row.is_empty() or float(row[1]) > Clock.now else maxf(1.0 - smoothstep(0.06, 0.22, Clock.now - float(row[1])), 0.001)


## Along the arc, 0 to 1. It hangs a little at the top.
static func way(from: Vector3, to: Vector3, part: float) -> Vector3:
	var high := HIGH + 0.16 * from.distance_to(to)
	return from.lerp(to, part) + Vector3.UP * high * 4.0 * part * (1.0 - part)


## How it lies in the air: nose first along the arc, once round itself, and into the paws the way
## it will be held.
static func turn(from: Vector3, to: Vector3, part: float, held: Basis) -> Basis:
	var ahead := way(from, to, minf(part + 0.03, 1.0)) - way(from, to, maxf(part - 0.03, 0.0))
	if ahead.length_squared() < 0.0001 or absf(ahead.normalized().y) > 0.98:
		return held
	var free := Basis.looking_at(ahead.normalized()) * Basis(Vector3.BACK, TAU * part) * Basis(Vector3.UP, 0.5 * sin(part * 26.0))
	return free.orthonormalized().slerp(held.orthonormalized(), smoothstep(0.68, 1.0, part))


## The fish over somebody's head. It's where it should be held already; this puts it on its way
## there for the first half second, and lets it land with a bounce.
static func fly(show: MeshInstance3D, critter: Critter, from: Vector3, t: float, left: float, size: float) -> void:
	show.scale = Vector3.ONE * maxf(size * smoothstep(0.0, 0.3, left), 0.001)
	if t >= TIME:
		var since := t - TIME
		show.position.y -= 0.16 * exp(-since * 7.0) * sin(since * 16.0)
		return
	var part := clampf(t / TIME, 0.0, 1.0)
	var to := critter.sway.to_global(show.position)           # they lean and turn while it's in the air
	var held := (critter.sway.global_basis * Basis.from_euler(show.rotation)).orthonormalized()
	if show.get_child_count() == 0:
		drip(show, 0.5, 1.0)
	show.global_transform = Transform3D(turn(from, to, part, held).scaled(Vector3.ONE * size), way(from, to, part))


## The same before our own eyes: from the sea to `place` in front of the camera. It really is
## bigger out there than what fits in front of us, so it shrinks on the way.
static func near(node: Node3D, fish: Node3D, from: Vector3, place: Vector3, part: float, real: float, held: float) -> void:
	var cam := node.get_parent() as Node3D
	var to := cam.global_transform * place
	if fish.get_child_count() == 0:
		drip(fish, 0.36, 0.7)
	node.position = cam.global_transform.affine_inverse() * way(from, to, part)
	var side := (cam.global_basis * Basis(Vector3.UP, PI * 0.5 + 0.12)).orthonormalized()
	var size := lerpf(real, held, smoothstep(0.15, 0.95, part))
	fish.transform = Transform3D((cam.global_basis.orthonormalized().inverse() * turn(from, to, part, side)).scaled(Vector3.ONE * size), Vector3.ZERO)


## Water runs off it while it flies and a little longer.
static func drip(from: Node3D, seconds: float, big: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var trail := Drips.new()
	trail.left = seconds + 0.5
	trail.emission_sphere_radius = 0.16 * big
	trail.scale_amount_min = 0.5 * big
	trail.scale_amount_max = 1.25 * big
	from.add_child(trail)
	trail.global_position = from.global_position


## Drops that stay behind in the world, whatever they fell off.
class Drips:
	extends CPUParticles3D
	var left := 1.0

	func _init() -> void:
		top_level = true                    # not as big as the fish, and not turned with it
		amount = 30
		lifetime = 0.55
		local_coords = false
		emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		direction = Vector3.DOWN
		spread = 60.0
		gravity = Vector3(0, -7.5, 0)
		initial_velocity_min = 0.1
		initial_velocity_max = 0.7
		mesh = WaterLooks._mesh("little_splash", func(k: MeshKit) -> void:
			k.blob(Vector3.ZERO, Vector3(0.027, 0.041, 0.027), MeshKit.glow(Color("bbebec"), 0.25), 4, 6))
		material_override = Scenery.material()
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func _process(delta: float) -> void:
		global_position = (get_parent() as Node3D).global_position
		left -= delta
		if left <= 0.0:
			emitting = false
