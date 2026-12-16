class_name Gauges
extends Control
## Air, depth, hook depth, cast power and line tension, drawn as chunky bars.

var hud: Hud
var _font := preload("res://assets/fonts/Jersey15.ttf")


func _text(at: Vector2, text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	font_size = roundi(font_size * 1.15)
	draw_string_outline(_font, at, text, align, width, font_size, 8, UiKit.INK)
	draw_string(_font, at, text, align, width, font_size, color)


func _bar(r: Rect2, value: float, color: Color) -> void:
	draw_rect(r.grow(4), UiKit.INK)
	draw_rect(r, Color("244a63"))
	draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * clampf(value, 0, 1) / 4.0) * 4.0, r.size.y)), color)


func _draw() -> void:
	var me := hud.world.me
	if me == null:
		return
	var mid := size.x * 0.5
	var low := size.y
	var a := me.angler
	if not Controls.menu_open:
		draw_rect(Rect2(mid - 2, low * 0.5 - 2, 4, 4), Color(UiKit.FOAM, 0.8))

	if me.swimming or me.oxygen < Save.tank_seconds() - 0.5:
		var left := me.oxygen / Save.tank_seconds()
		var color := UiKit.FOAM if left > 0.3 else UiKit.CORAL
		if left <= 0.3 and fmod(Time.get_ticks_msec() * 0.001, 0.5) < 0.25:
			color = UiKit.GOLD
		_bar(Rect2(28, low - 52, 260, 22), left, color)
		_text(Vector2(28, low - 66), "Air %d" % ceili(me.oxygen), 24, UiKit.FOAM)
		_text(Vector2(170, low - 66), "%d m" % maxi(0, roundi(me.depth)), 24, UiKit.FOAM, HORIZONTAL_ALIGNMENT_RIGHT, 118)

	if not me.swimming:
		var deep := "Hook %d m" % roundi(a.set_depth)
		if a.state == Angler.State.WAIT:
			deep = "Hook %d / %d m" % [roundi(-me.hook.y), roundi(a.set_depth)]
		elif a.state == Angler.State.FIGHT:
			deep = "%d m out" % roundi(a.line_out)
		_text(Vector2(size.x - 328, low - 30), deep, 28, UiKit.FOAM, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	if Save.glow_bait > 0 or me.haul > 0:
		var bait := "%d glow bait" % Save.glow_bait
		if me.haul > 0:
			bait += " +%d" % me.haul
		if a.want_glow:
			bait = "Using glow bait (%d)" % Save.glow_bait
		_text(Vector2(size.x - 328, low - 66), bait, 22, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 300)

	if a.state == Angler.State.CHARGE:
		_bar(Rect2(mid - 110, low * 0.56, 220, 16), a.power, UiKit.GOLD)
	elif a.state == Angler.State.FIGHT:
		var t := me.tension
		var color := UiKit.SEA.lightened(0.2).lerp(UiKit.GOLD, clampf(t * 2.0, 0, 1)).lerp(UiKit.CORAL, clampf(t * 2.0 - 1.0, 0, 1))
		var wobble := Vector2(randf_range(-3, 3), randf_range(-3, 3)) * clampf(t * 2.0 - 1.0, 0, 1)
		_bar(Rect2(Vector2(mid - 180, low * 0.74) + wobble, Vector2(360, 24)), t, color)
		_text(Vector2(mid - 180, low * 0.74 - 14), "Let go!" if a.surging else ("Reel! Reel!" if a.followed else "Reel"), 28, UiKit.CORAL if a.surging or a.followed else UiKit.FOAM, HORIZONTAL_ALIGNMENT_CENTER, 360)
	elif a.state == Angler.State.WAIT and me.line == Player.Line.BITE:
		_text(Vector2(mid - 180, low * 0.44), "!", 72, UiKit.CORAL, HORIZONTAL_ALIGNMENT_CENTER, 360)
