extends Gauges
## The game's own gauges without the line that says which key does what: keys change, a film doesn't.

func _text(at: Vector2, text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	for key: String in ["LMB", "RMB", "Scoop"]:
		if key in text:
			return
	super(at, text, font_size, color, align, width)
