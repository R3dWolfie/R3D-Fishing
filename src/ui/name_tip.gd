class_name NameTip
extends PanelContainer
## The name of what you point at in a window, beside the pointer.

var _label: Label
var _over: Control


## Makes `on` say `words` while the pointer is over it.
static func give(panels: Control, on: Control, words: String) -> void:
	on.mouse_entered.connect(func() -> void:
		var tip: NameTip = panels.get_node_or_null(^"NameTip")
		if tip == null:
			tip = NameTip.new()
			panels.add_child(tip)
		tip._show(on, words))


func _init() -> void:
	name = "NameTip"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20
	var box := UiKit.box(Color(UiKit.INK, 0.94), Color.TRANSPARENT, 0)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 2
	box.content_margin_bottom = 3
	box.set_corner_radius_all(7)
	add_theme_stylebox_override("panel", box)
	_label = UiKit.label("", 20, UiKit.FOAM, false)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func _show(on: Control, words: String) -> void:
	_over = on
	_label.text = words
	reset_size()
	visible = true
	_process(0.0)


func _process(_delta: float) -> void:
	if _over == null or not is_instance_valid(_over) or not _over.is_visible_in_tree() or not _over.get_global_rect().has_point(_over.get_global_mouse_position()):
		visible = false
		return
	var screen := get_viewport_rect().size
	var at := get_parent_control().get_local_mouse_position() + Vector2(18, -30)
	position = Vector2(clampf(at.x, 4.0, maxf(4.0, screen.x - size.x - 4.0)), clampf(at.y, 4.0, maxf(4.0, screen.y - size.y - 4.0)))
