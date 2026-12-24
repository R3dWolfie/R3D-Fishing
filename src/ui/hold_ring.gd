class_name HoldRing
extends Control
## A small ring round the crosshair that fills while a held key works through a bed.

var value := 0.0                 # 0 to 1, how much is done


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)        # or it stays without a size and sits in the corner
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_value(amount: float) -> void:
	var on := amount >= 0.0 and not Controls.clean
	if on != visible or not is_equal_approx(amount, value):
		value = clampf(amount, 0.0, 1.0)
		visible = on
		queue_redraw()


func _draw() -> void:
	var at := (size * 0.5).round()
	draw_arc(at, 17.0, 0.0, TAU, 32, Color(UiKit.INK, 0.55), 6.0, true)
	if value > 0.0:
		draw_arc(at, 17.0, -PI * 0.5, -PI * 0.5 + TAU * value, 32, UiKit.GOLD, 3.5, true)
