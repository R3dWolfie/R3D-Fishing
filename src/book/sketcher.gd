class_name Sketcher
extends Node
## Turns a picture into a drawing: ink lines, strokes that follow the shapes, washes of colour that
## don't quite keep inside them, a loose edge on paper. Five small steps on the graphics card, one
## in each frame, once per picture and never again. Without a real graphics card the picture stays
## the photo it is.

const SIZE := Vector2i(900, 600)
const COARSE := 2.6              # how much is smoothed away before it's drawn, so pixels don't show

static var always := false       # for our own pictures of the game, which a processor draws

static var diary: Array = []     # and what was done when, while that's on: see tests/book_time.gd

var _busy := false


## The Light setting draws smaller and in the same steps.
static func light() -> bool:
	return int(Settings.now.pixels) in range(1, 221)


## How large a picture has to be before it's drawn. The pencil smooths it anyway.
static func shot() -> Vector2i:
	return SIZE * 3 / 5 if light() else SIZE


static func note(what: String) -> void:
	if always:
		diary.append(what)


## Work on a picture that would be felt, done beside the game.
func aside(work: Callable) -> Variant:
	var out: Array = [null]
	var task := WorkerThreadPool.add_task(func() -> void: out[0] = work.call())
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	return out[0]


## Whether this computer draws at all.
static func able() -> bool:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_rendering_device() == null:
		return false
	return always or RenderingServer.get_video_adapter_type() != RenderingDevice.DEVICE_TYPE_CPU


## Draws nothing once, while the title is still coming up. The very first time a graphics card uses
## the pencil it has to get it ready, and the first fish is no moment for that.
func warm_up() -> void:
	if not able():
		return
	var blank := Image.create(90, 60, false, Image.FORMAT_RGBA8)
	blank.fill(Color("efe6d0"))
	await draw(blank)


## The drawing, or the picture itself where nothing can draw. Takes a few frames.
func draw(picture: Image, seed_ := 1.0) -> Image:
	if picture == null or picture.is_empty() or not able():
		return picture
	while _busy:
		await get_tree().process_frame
	_busy = true
	var plain := picture
	picture = await aside(func() -> Image:
		var small := plain.duplicate() as Image
		if small.is_compressed():
			small.decompress()
		small.convert(Image.FORMAT_RGBA8)
		# Smaller and back up again: the pencil doesn't know pixels.
		small.resize(int(SIZE.x / COARSE), int(SIZE.y / COARSE), Image.INTERPOLATE_TRILINEAR if small.get_width() > SIZE.x else Image.INTERPOLATE_BILINEAR)
		return small)
	var from := ImageTexture.create_from_image(picture)
	var full := Vector2.ONE / Vector2(SIZE)
	var steps: Array[SubViewport] = []
	steps.append(await _step("calm", {"from": from, "px": full}, SIZE, true))
	steps.append(await _step("patch", {"from": from, "calm": steps[0].get_texture(), "px": full}, SIZE, false))
	steps.append(await _step("slope", {"from": steps[1].get_texture(), "px": full}, SIZE / 3, true))
	steps.append(await _step("lines", {"slope": steps[2].get_texture(), "from": steps[1].get_texture(), "px": full}, SIZE, false))
	steps.append(await _step("draw", {"from": steps[1].get_texture(), "lines": steps[3].get_texture(), "px": full, "seed": seed_}, SIZE, false))
	note("reading the drawing")
	var out := steps[4].get_texture().get_image()
	for view in steps:
		view.queue_free()
	_busy = false
	if out == null or out.is_empty():
		return picture
	return out


func _step(shader: String, with: Dictionary, size: Vector2i, fine: bool) -> SubViewport:
	note(shader)
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.use_hdr_2d = fine
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sheet := ColorRect.new()
	sheet.size = size
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/book/%s.gdshader" % shader)
	for key: String in with:
		mat.set_shader_parameter(key, with[key])
	sheet.material = mat
	view.add_child(sheet)
	add_child(view)
	await RenderingServer.frame_post_draw
	return view
