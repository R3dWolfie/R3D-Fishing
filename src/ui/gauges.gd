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

	_compass(Vector2(mid, 34), me)
	var food := Save.food / 100.0
	_bar(Rect2(28, low - 30, 180, 12), food, Color("f0a04a") if food > 0.2 else UiKit.CORAL)
	_text(Vector2(216, low - 18), "Food" if food > 0.0 else "Starving", 18, UiKit.FOAM if food > 0.2 else UiKit.CORAL)
	var up := low - 120.0 if me.swimming or me.oxygen < Save.tank_seconds() - 0.5 else low - 48.0
	for b: String in Save.buffs:
		_text(Vector2(28, up), "%s %d:%02d" % [Items.BUFFS[b], int(Save.buffs[b]) / 60, int(Save.buffs[b]) % 60], 18, UiKit.GOLD)
		up -= 24.0

	if me.swimming or me.oxygen < Save.tank_seconds() - 0.5:
		var left := me.oxygen / Save.tank_seconds()
		var color := UiKit.FOAM if left > 0.3 else UiKit.CORAL
		if left <= 0.3 and fmod(Time.get_ticks_msec() * 0.001, 0.5) < 0.25:
			color = UiKit.GOLD
		_bar(Rect2(28, low - 72, 260, 22), left, color)
		_text(Vector2(28, low - 86), "Air %d" % ceili(me.oxygen), 24, UiKit.FOAM)
		_text(Vector2(170, low - 86), "%d m" % maxi(0, roundi(me.depth)), 24, UiKit.FOAM, HORIZONTAL_ALIGNMENT_RIGHT, 118)

	if not me.swimming and me.held == "rod":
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


## Compass letters plus the two places worth finding: home (or your bed) and the light.
func _compass(at: Vector2, me: Player) -> void:
	var half := 230.0
	for i in 8:
		var off := wrapf(me.yaw + i * PI / 4, -PI, PI)
		if absf(off) < 1.1:
			_text(at + Vector2(off / 1.1 * half - 20, 0), ["N", "ne", "E", "se", "S", "sw", "W", "nw"][i], 24 if i % 2 == 0 else 16, Color(UiKit.FOAM, 1.0 - absf(off) / 1.3), HORIZONTAL_ALIGNMENT_CENTER, 40)
	var marks := [[hud.world._spawn_point(me.id), UiKit.GOLD], [Scenery.LIGHTHOUSE, UiKit.CORAL]]
	for m: Array in marks:
		var to: Vector3 = m[0] - me.global_position
		if Vector2(to.x, to.z).length() < 12.0:
			continue
		var off := wrapf(me.yaw - atan2(-to.x, -to.z), -PI, PI)
		var x := clampf(off / 1.1, -1.08, 1.08) * half
		draw_rect(Rect2(at + Vector2(x - 7, 10), Vector2(14, 14)), UiKit.INK)
		draw_rect(Rect2(at + Vector2(x - 4, 13), Vector2(8, 8)), m[1])
