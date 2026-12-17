extends Control
## A little rating drawn over the same dish model in every inventory.

var stars := 1


func _draw() -> void:
	var radius := clampf(size.x * 0.085, 3.0, 6.0)
	for i in stars:
		var at := Vector2(size.x * 0.5 + (float(i) - (stars - 1) * 0.5) * radius * 2.02, size.y - radius * 1.38)
		draw_colored_polygon(_points(at, radius + 1.25), Color("573c3c"))
		draw_colored_polygon(_points(at, radius), Color("ffdb83"))


func _points(at: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var ray := Vector2.UP.rotated(i * TAU / 10.0)
		points.append(at + ray * radius * (1.0 if i % 2 == 0 else 0.47))
	return points
