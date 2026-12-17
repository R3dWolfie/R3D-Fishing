class_name FindPaper
extends Node3D
## A chart is a piece of paper on the camera's hand rig.

const PAGE := Vector2(540, 370)
const INK := Color("574234")
const WATER := Color("81aaa5")
const BROWN := Color("a58a64")
const RED := Color("aa3329")
const SEA_LINE := Color("638f89")
const WINDOW := Rect2(32, 62, 476, 226)
const BEFORE := ["When the beacon", "casts its evening shadow,", "look beyond the pines", "where the sand stays warm."]

class Drawing:
	extends Node2D

	var sea: SeaFinds
	var index := -1
	var fragment := -1
	var chart_texture: ImageTexture
	var center := Vector2.ZERO
	var width := 115.0
	var cross := Vector2.ZERO
	var you := Vector2.INF
	var your_yaw := 0.0
	var title := ""
	var verse := ""
	var mark := ""
	var roof := false

	func draw_sheet() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1121 + fragment * 71
		var outline := PackedVector2Array([
			Vector2(17, 29), Vector2(96, 19), Vector2(150, 25), Vector2(221, 17), Vector2(280, 22),
			Vector2(353, 14), Vector2(430, 24), Vector2(519, 17), Vector2(527, 91), Vector2(518, 156),
			Vector2(526, 230), Vector2(519, 307), Vector2(526, 342), Vector2(471, 356), Vector2(401, 350),
			Vector2(331, 358), Vector2(268, 351), Vector2(201, 357), Vector2(162, 348),
			Vector2(100, 353), Vector2(48, 345), Vector2(16, 352), Vector2(23, 275), Vector2(15, 194),
			Vector2(24, 135), Vector2(15, 82)])
		var ink := PackedColorArray()
		for i in outline.size():
			ink.append(Color("a4774c").lerp(Color("d5ad77"), rng.randf()))
		draw_polygon(outline, ink)
		draw_set_transform(Vector2(10, 8), 0, Vector2(0.96, 0.95))
		draw_colored_polygon(outline, Color("edd3a0"))
		draw_set_transform(Vector2.ZERO)
		for i in 290:
			var at := Vector2(rng.randf_range(29, 511), rng.randf_range(26, 342))
			draw_line(at, at + Vector2(rng.randf_range(2, 11), rng.randf_range(-1, 2)), Color(0.42, 0.25, 0.15, rng.randf_range(0.025, 0.16)), 0.8, true)
		for i in 10:
			var at := Vector2(rng.randf_range(45, 491), rng.randf_range(65, 322))
			draw_arc(at, rng.randf_range(4, 19), 0.15 * i, 1.65 + 0.3 * i, 12, Color(0.43, 0.22, 0.13, 0.08), 1.0, true)

	func _draw() -> void:
		draw_sheet()
		if fragment >= 0:
			_draw_fragment()
			return
		var font := UiKit.FONT
		draw_string(font, Vector2(31, 51), title, HORIZONTAL_ALIGNMENT_LEFT, 470.0, 29, INK)
		if chart_texture != null:
			draw_texture_rect(chart_texture, WINDOW, false)
			draw_rect(WINDOW, BROWN, false, 1.6)
			_put_marks()
			_compass(Vector2(WINDOW.end.x - 31, WINDOW.position.y + 39))
			_inset()
		else:
			draw_string(font, Vector2(37, 174), "There is no clear spot for this chart today.", HORIZONTAL_ALIGNMENT_LEFT, 480, 25, INK)
		var wide := font.get_string_size(verse, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		var size := mini(23, floori(23.0 * 475.0 / maxf(1.0, wide)))
		draw_string(font, Vector2(33, 322), verse, HORIZONTAL_ALIGNMENT_LEFT, 480, size, INK)
		draw_string(font, Vector2(33, 345), mark, HORIZONTAL_ALIGNMENT_LEFT, 480, 17, Color("765b46"))

	func _draw_fragment() -> void:
		draw_string(UiKit.FONT, Vector2(38, 54), "Iona's chart   %d / 4" % (fragment + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, INK)
		var edge := Rect2(88, 78, 364, 197)
		if chart_texture != null:
			draw_texture_rect(chart_texture, edge, false)
		draw_rect(edge, BROWN, false, 1.7)
		var side := Vector2(-1 if fragment % 2 == 0 else 1, -1 if fragment < 2 else 1)
		var corner := edge.get_center() - side * edge.size * 0.46
		var inside := corner + side * Vector2(25, 26)
		draw_line(corner, inside, RED, 5.0, true)
		draw_arc(corner, 30, 0.0 if side.x > 0 else PI * 0.5, 1.38 if side.x > 0 else PI * 0.95, 21, Color("bc614e"), 1.6, true)
		for i in 5:
			var at := edge.position + Vector2(20.0 + 49.0 * i, 22.0 + 19.0 * sin(i * 2.8))
			if (at - corner).length() > 65.0:
				_waves(at, 0.55)

		draw_string(UiKit.FONT, Vector2(38, 312), BEFORE[fragment], HORIZONTAL_ALIGNMENT_CENTER, 460, 29, INK)
		draw_string(UiKit.FONT, Vector2(38, 342), "Fit all four scraps together.", HORIZONTAL_ALIGNMENT_CENTER, 460, 20, BROWN)

	func _put_marks() -> void:
		for i in FindSites.SURFACE.size():
			if i % 3 != 0:
				continue
			var at := _on_paper(FindSites.SURFACE[i])
			if WINDOW.grow(-14.0).has_point(at):
				draw_circle(at, 1.25, Color(0.52, 0.35, 0.24, 0.27))
		if WINDOW.grow(-12.0).has_point(you):
			var end := Vector2(-sin(your_yaw), -cos(your_yaw))
			var wing := end.orthogonal()
			draw_colored_polygon(PackedVector2Array([you + end * 8, you - end * 5 + wing * 5, you - end * 5 - wing * 5]), Color("2f5553"))
			draw_circle(you, 1.7, Color("f8e6ad"))
		draw_arc(cross, 13, 0.1, 5.96, 22, Color("be5941"), 1.7, true)
		draw_line(cross + Vector2(-8, -7), cross + Vector2(8, 8), RED, 3.5, true)
		draw_line(cross + Vector2(7, -8), cross + Vector2(-7, 8), RED, 3.5, true)
		_landmark(cross + Vector2(-33, -22))
		var lighthouse := _on_paper(SeaMap.LIGHT_ISLE)
		if WINDOW.grow(-18.0).has_point(lighthouse):
			draw_colored_polygon(PackedVector2Array([lighthouse + Vector2(-6, 8), lighthouse + Vector2(-3, -7), lighthouse + Vector2(3, -7), lighthouse + Vector2(6, 8)]), INK)
			draw_circle(lighthouse + Vector2(0, -7), 3, Color("f7c267"))
			for side: float in [-1, 1]:
				draw_line(lighthouse + Vector2(side * 5, -8), lighthouse + Vector2(side * 11, -11), INK, 1.2, true)


	func _landmark(at: Vector2) -> void:
		if roof:
			draw_arc(at, 11, PI, TAU, 13, INK, 3.0, true)
			draw_line(at + Vector2(-11, 0), at + Vector2(11, 0), INK, 2.2, true)
		elif index >= FindSites.COUNT - FindSites.WRECK.size() and index < FindSites.COUNT:
			draw_arc(at + Vector2(0, -5), 14, 0.2, PI - 0.2, 15, INK, 2.0, true)
			draw_line(at + Vector2(-13, -3), at + Vector2(13, -6), INK, 1.1, true)
			draw_line(at + Vector2(0, 6), at + Vector2(-7, -13), INK, 1.3, true)
		elif sea.sites.points[index].y < -0.6:
			_waves(at - Vector2(11, 2), 0.8)
			_waves(at - Vector2(7, -4), 0.6)
		else:
			var middle := at + Vector2(0, 4)
			for i in 5:
				var tip := at + Vector2((i - 2) * 4.0, -11.0 + absf(i - 2.0) * 2.5)
				draw_line(middle, tip, Color("777149"), 1.6, true)
			draw_arc(middle - Vector2(0, 4), 8, 0.22, 2.92, 12, BROWN, 1.3, true)

	func _inset() -> void:
		var inset := Rect2(40, 69, 97, 82)
		draw_style_box(UiKit.box(Color("e4d0a6"), BROWN, 2), inset)
		var box := inset.grow(-6.0)
		for isle: IsleSite in sea.world.isles.sites.values():
			var at := box.position + (isle.center + Vector2.ONE * 500.0) / 1000.0 * box.size
			draw_circle(at, 2.1, Color("a0986c"))
		for at: Vector2 in [SeaMap.HOME, SeaMap.LIGHT_ISLE]:
			var p := box.position + (at + Vector2.ONE * 500.0) / 1000.0 * box.size
			draw_circle(p, 4.0, Color("978c64"))
			draw_circle(p, 2.8, Color("c3b481"))
		var spot := box.position + (center + Vector2.ONE * 500.0) / 1000.0 * box.size
		draw_arc(spot, 4.0, 0.0, TAU, 14, RED, 1.3, true)
		draw_string(UiKit.FONT, inset.position + Vector2(4, 73), "In the bay", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)

	func _on_paper(at: Vector2) -> Vector2:
		return WINDOW.get_center() + (at - center) * WINDOW.size.x / width

	func _waves(at: Vector2, scale_: float) -> void:
		var line := PackedVector2Array()
		for i in 17:
			line.append(at + Vector2(i * 2.0, sin(i * 0.72) * 2.0) * scale_)
		draw_polyline(line, SEA_LINE, 1.9, true)

	func _compass(at: Vector2) -> void:
		draw_circle(at, 16, Color("d8c79f"))
		draw_arc(at, 15, 0.0, TAU, 26, BROWN, 1.2, true)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -13), at + Vector2(4, 5), at, at + Vector2(-4, 5)]), RED)
		draw_string(UiKit.FONT, at + Vector2(-4, -19), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)

	func set_chart(which: int, part: int) -> void:
		index = which
		fragment = part
		chart_texture = null
		title = "Iona's chart, joined"
		verse = "Follow the evening shadow past the pines."
		mark = ""
		if fragment >= 0:
			var from := Vector2(-1 if fragment % 2 == 0 else 1, -1 if fragment < 2 else 1)
			chart_texture = _paint_map(FindSites.LAST + from * Vector2(26.0, 14.0), 52.0, 0.54)
			queue_redraw()
			return
		if index < 0:
			queue_redraw()
			return
		var at := sea.sites.points[index]
		width = 108.0 if at.y > -7.0 else 148.0
		center = Vector2(at.x, at.z).snapped(Vector2.ONE * 26.0)
		cross = _on_paper(Vector2(at.x, at.z))
		title = sea.sites.name_at(index)
		verse = sea.sites.clue(index)
		roof = sea.world.caves.is_inside(at + Vector3.UP)
		mark = "North up   ·   %d m across   ·   Your arrow moves with you" % roundi(width)
		chart_texture = _paint_map(center, width, WINDOW.size.y / WINDOW.size.x)
		queue_redraw()

	func _paint_map(middle: Vector2, span: float, aspect: float) -> ImageTexture:
		var image := Image.create_empty(238, 113, false, Image.FORMAT_RGB8)
		var terrain := sea.world.terrain
		for y in image.get_height():
			for x in image.get_width():
				var world_at := middle + (Vector2((x + 0.5) / 238.0, (y + 0.5) / 113.0) - Vector2.ONE * 0.5) * span * Vector2(1.0, aspect)
				var h := terrain.height(world_at.x, world_at.y)
				var step := fposmod(h, 3.0 if h > 0.0 else 4.0)
				var color := WATER.lerp(Color("527977"), clampf(-h / 40.0, 0.0, 0.8)) if h < -0.5 else Color("d8bb83").lerp(Color("a6a071"), clampf(h / 7.0, 0.0, 0.8))
				if absf(h + 0.5) < 0.23:
					color = Color("a9865b")
				elif step < (0.30 if h < 0.0 else 0.17):
					color = color.darkened(0.12)
				var grain := sin(float(x) * 0.69 + float(y) * 2.93) * cos(float(x) * 1.19 - float(y) * 0.77)
				image.set_pixel(x, y, color.lerp(Color("f3d4a3"), 0.09 + grain * 0.07))
		return ImageTexture.create_from_image(image)

	func player_at(at: Vector3, yaw: float) -> void:
		you = _on_paper(Vector2(at.x, at.z))
		your_yaw = yaw
		queue_redraw()


var draw := Drawing.new()
var _viewport := SubViewport.new()
var sheet := MeshInstance3D.new()
var _key := Vector2i(-9, -9)
var _near := 0.0
var _open := false
var _next_draw := 0.0
var stage_paws := false


func _ready() -> void:
	visible = false
	_viewport.size = Vector2i(PAGE)
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_viewport.add_child(draw)
	var card := QuadMesh.new()
	card.size = Vector2(1.18, 1.18 * PAGE.y / PAGE.x)
	sheet.mesh = card
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _viewport.get_texture()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.2
	mat.no_depth_test = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mat.render_priority = 9
	sheet.material_override = mat
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	if not stage_paws:
		return
	for side: float in [-1, 1]:
		var k := MeshKit.new()
		k.blob(Vector3.ZERO, Vector3(0.10, 0.106, 0.075), Color("b99274"), 7, 12, 0.0, null, Color("f3d6ad"))
		k.blob(Vector3(-side * 0.037, 0.057, 0.039), Vector3(0.047, 0.055, 0.048), Color("eed1ab"), 6, 10)
		var paw := FindLooks.mesh(k.commit(), self, Vector3(side * 0.53, -0.40, 0.015))
		var paw_mat := StandardMaterial3D.new()
		paw_mat.vertex_color_use_as_albedo = true
		paw_mat.vertex_color_is_srgb = true
		paw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paw_mat.no_depth_test = true
		paw_mat.render_priority = 10
		paw.material_override = paw_mat
		paw.rotation.z = -side * 0.24


func show_chart(sea: SeaFinds, index: int, part: int) -> void:
	_open = true
	if _key != Vector2i(index, part):
		_key = Vector2i(index, part)
		draw.sea = sea
		draw.set_chart(index, part)
		_next_draw = 0.0


func close_chart() -> void:
	_open = false


func _process(delta: float) -> void:
	_near = move_toward(_near, 1.0 if _open else 0.0, delta * 6.8)
	visible = _near > 0.001
	if not visible:
		return
	var t := smoothstep(0.0, 1.0, _near)
	var sway := Clock.now
	position = Vector3(0.30 * (1.0 - t) + sin(sway * 1.8) * 0.008, lerpf(-0.91, -0.035, t), -1.04)
	rotation = Vector3(-0.08 - (1.0 - t) * 0.40, sin(sway * 1.1) * 0.027, sin(sway * 1.41) * 0.018 - 0.026)
	_next_draw -= delta
	if _next_draw <= 0.0 and draw.sea != null and draw.sea.world.me != null:
		_next_draw = 0.24
		var player := draw.sea.world.me
		draw.player_at(player.global_position, player.yaw)
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
