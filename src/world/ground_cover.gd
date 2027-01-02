class_name GroundCover
extends Node
## Grass, pebbles and driftwood make room for what stands on the ground. Worked out from the pieces
## themselves, so it holds for everything that was built before too. The grass looks at a picture of
## the ground round the player (shaders/plant.gdshader), the small things lying about are hidden one by one.

const MASK := 384                    # dots along the picture
const DOT := 0.3                     # metres each
const AGAIN := 16.0                  # the player went this far: draw it round them again
const ABOVE := 1.1                   # a piece this far off the ground stands on something else
const RIM := 0.1                     # a blade next to a wall leans into it
const LOOSE := {"tuft": 0.3, "driftwood": 0.45, "pebble": 0.45, "sandpile": 0.4}      # and how far each reaches

var world: World
var picture: Image                   # for the tests
var _texture: ImageTexture
var _layout := -1
var _middle := Vector2.INF
var _wait := 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or world == null or not Net.active:
		return
	_wait = 0.25
	var built := _layout != world.neighbours._layout
	if built:
		_layout = world.neighbours._layout
		clear_away()
	if Net.dedicated or world.me == null or world.scenery.plants == null:
		return
	var at := Vector2(world.me.global_position.x, world.me.global_position.z)
	if built or not _middle.is_finite() or at.distance_to(_middle) > AGAIN:
		_middle = at
		draw()


## Everything that stands or lies on the ground and isn't a plant.
func _standing() -> Array:
	return world.base.pieces.values().filter(func(p: Base.Piece) -> bool:
		var info: Dictionary = Pieces.LIST[p.kind]
		return info.slot == "free" and not info.get("wall_prop", false) and not Trees.SECONDS.has(p.kind) and absf(p.pos.y - world.terrain.height(p.pos.x, p.pos.z)) < ABOVE)


static func under(p: Base.Piece, half: Vector3, at: Vector3, more: float) -> bool:
	var here := (at - p.pos).rotated(Vector3.UP, -p.yaw)
	return absf(here.x) < half.x + more and absf(here.z) < half.z + more


func draw() -> void:
	var corner := _middle - Vector2.ONE * MASK * DOT * 0.5
	picture = Image.create_empty(MASK, MASK, false, Image.FORMAT_R8)
	for p: Base.Piece in _standing():
		var half := Base.size_of(p.kind, p.data) * 0.5
		var reach := ceili((Vector2(half.x, half.z).length() + RIM) / DOT)
		var middle := Vector2i(((Vector2(p.pos.x, p.pos.z) - corner) / DOT).floor())
		if middle.x < -reach or middle.y < -reach or middle.x >= MASK + reach or middle.y >= MASK + reach:
			continue
		for x in range(maxi(0, middle.x - reach), mini(MASK, middle.x + reach + 1)):
			for y in range(maxi(0, middle.y - reach), mini(MASK, middle.y + reach + 1)):
				if under(p, half, Vector3(corner.x + (x + 0.5) * DOT, 0.0, corner.y + (y + 0.5) * DOT), RIM):
					picture.set_pixel(x, y, Color.WHITE)
	if _texture == null:
		_texture = ImageTexture.create_from_image(picture)
		world.scenery.plants.set_shader_parameter("built", _texture)
	else:
		_texture.update(picture)
	world.scenery.plants.set_shader_parameter("built_from", Vector3(corner.x, corner.y, MASK * DOT))


## Is the grass hidden here, as far as the picture goes?
func hides(at: Vector3) -> bool:
	if picture == null:
		return false
	var dot := Vector2i(((Vector2(at.x, at.z) - _middle) / DOT + Vector2.ONE * MASK * 0.5).floor())
	return dot.x >= 0 and dot.y >= 0 and dot.x < MASK and dot.y < MASK and picture.get_pixelv(dot).r > 0.5


## On every computer, the host's too: what can't be seen can't be picked up.
func clear_away() -> void:
	var h := world.harvest
	var gone := {}
	for p: Base.Piece in _standing():
		var half := Base.size_of(p.kind, p.data) * 0.5
		var reach := Vector2(half.x, half.z).length() + 0.5
		for x in range(floori((p.pos.x - reach) / 8.0), floori((p.pos.x + reach) / 8.0) + 1):
			for z in range(floori((p.pos.z - reach) / 8.0), floori((p.pos.z + reach) / 8.0) + 1):
				for i: int in h._near.get(Vector2i(x, z), []):
					if (h.kinds[i] in LOOSE or h.kinds[i] in Items.FLOWERS) and absf(h.spots[i].y - p.pos.y) < ABOVE and under(p, half, h.spots[i], LOOSE.get(h.kinds[i], 0.15)):
						gone[i] = true
	h.cover_by_pieces(gone)
