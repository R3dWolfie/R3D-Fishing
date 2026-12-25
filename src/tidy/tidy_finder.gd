class_name TidyFinder
extends Node3D
## "Where are my planks?" Hold a thing, or point at it in a window, and the chests around
## that have it stand in a soft golden light for a while, with how many are inside. Only
## for whoever is looking.

const NEAR := 30.0
const STAYS := 9.0                 # seconds the light stays after a window closes
const EVERY := 0.4
const MOST := 12

var tidy: Tidy
var item := ""
var _left := 0.0
var _look := 0.0
var _beams := MultiMeshInstance3D.new()
var _counts: Array[Label3D] = []
var _shown := {}


func _ready() -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/tidy_find.gdshader")
	m.render_priority = 3
	_beams.material_override = m
	_beams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beams)
	visible = false


## Light up the chests with this. Asked again and again while you hold or point at it.
func seek(what: String, seconds := STAYS) -> void:
	if what.is_empty() or not Items.LIST.has(what):
		return
	if what != item:
		item = what
		_look = 0.0
	_left = maxf(_left, seconds)


func stop() -> void:
	_left = 0.0


## Chests with this around here, the nearest first: [[chest, how many], ...].
static func having(base: Base, at: Vector3, what: String, reach := NEAR) -> Array:
	var out: Array = []
	for p: Base.Piece in base.pieces.values():
		if Base.is_store(p.kind) and p.pos.distance_squared_to(at) < reach * reach:
			var n := int(p.data.get("items", {}).get(what, 0))
			if n > 0:
				out.append([p, n])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0].pos.distance_squared_to(at) < b[0].pos.distance_squared_to(at))
	return out


## For the line in a window: "34 more in 2 chests here", or "".
static func words(base: Base, at: Vector3, what: String) -> String:
	var rows := having(base, at, what)
	if rows.is_empty():
		return ""
	var n := 0
	for row: Array in rows:
		n += int(row[1])
	return "%d in %s" % [n, TidyWords.store_name(rows[0][0]).to_lower() + " here" if rows.size() == 1 else "%d chests here" % rows.size()]


func _process(delta: float) -> void:
	if Net.dedicated or tidy.base.world == null or tidy.base.world.me == null:
		return
	var me := tidy.base.world.me
	if me.held == "item" and not me.held_item.is_empty() and Items.LIST.has(me.held_item):
		seek(me.held_item, 0.6)
	_left -= delta
	visible = _left > 0.0 and not Controls.clean
	if not visible:
		if not _shown.is_empty():
			_show([])
		return
	_look -= delta
	if _look <= 0.0:
		_look = EVERY
		_show(having(tidy.base, me.global_position, item).slice(0, MOST))


func _show(rows: Array) -> void:
	var now := {}
	for row: Array in rows:
		now[row[0].id] = row[1]
	if now == _shown:
		return
	_shown = now
	for l in _counts:
		l.visible = false
	if rows.is_empty():
		_beams.multimesh = null
		return
	if _beams.multimesh == null or _beams.multimesh.instance_count != rows.size():
		var quad := QuadMesh.new()
		quad.size = Vector2(1.05, 2.3)
		quad.center_offset = Vector3(0, 1.15, 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		mm.instance_count = rows.size()
		_beams.multimesh = mm
	for i in rows.size():
		var p: Base.Piece = rows[i][0]
		_beams.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, p.pos + Vector3.UP * 0.1))
		if i >= _counts.size():
			var l := Label3D.new()
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			l.render_priority = 6            # over the light, not under it
			l.outline_render_priority = 5
			l.fixed_size = true
			l.pixel_size = 0.0013
			l.font = UiKit.FONT
			l.font_size = 34
			l.outline_size = 16
			l.outline_modulate = Color(UiKit.INK, 0.85)
			l.modulate = Color("ffe9b0")
			add_child(l)
			_counts.append(l)
		_counts[i].visible = true
		_counts[i].text = "%s more in here" % rows[i][1]
		_counts[i].global_position = p.pos + Vector3.UP * (float(Pieces.LIST[p.kind].get("size", Vector3.ONE).y) + 0.75)
