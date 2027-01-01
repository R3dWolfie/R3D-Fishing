class_name Gauges
extends Control
## Air, depth, hook depth, cast power and line tension, drawn as chunky bars.

var hud: Hud
var _font := preload("res://assets/fonts/Jersey15.ttf")
const QUEST := Color("9ce9da")   # the square of what an islander asked for
const SHIP := Color("f3c98d")    # and of our ship
const LEFT_WORDS := 300.0        # where the bars' words end, "Starving" included
var _sizes := {}                 # words -> how much room they take, measured once
var _soft := StyleBoxFlat.new()
var _tip := ""
var _tip_until := 0.0
var _tip_fight: FishFight
var _buffs := {}                 # which -> [seconds left, seconds it began with]
var _deep := ""                  # how deep the hook goes, and when that last changed
var _deep_at := 0


func _ready() -> void:
	_soft.set_corner_radius_all(10)
	_soft.corner_detail = 4


func _text(at: Vector2, text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	font_size = roundi(font_size * 1.15)
	draw_string_outline(_font, at, text, align, width, font_size, 8, UiKit.INK)
	draw_string(_font, at, text, align, width, font_size, color)


func _drop(at: Vector2) -> void:
	for ring: Array in [[3.0, UiKit.INK], [0.0, Color("8fd3ee")]]:
		var r: float = 5.5 + ring[0]
		draw_circle(at + Vector2(0, 2), r, ring[1], true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.9, 0), at + Vector2(0, -9.0 - ring[0] * 1.3), at + Vector2(r * 0.9, 0)]), ring[1])


func _fish(at: Vector2) -> void:
	for ring: Array in [[3.0, UiKit.INK], [0.0, Color("ffc27a")]]:
		var more: float = ring[0]
		draw_colored_polygon(PackedVector2Array([at + Vector2(2 - more * 0.4, 0), at + Vector2(11 + more, -6 - more), at + Vector2(11 + more, 6 + more)]), ring[1])
		draw_set_transform(at + Vector2(-2, 0), 0.0, Vector2(1.0, 0.68))
		draw_circle(Vector2.ZERO, 8.0 + more * 1.1, ring[1], true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
	draw_circle(at + Vector2(-6, -1), 1.4, UiKit.INK)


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
	if not Controls.menu_open and not hud.emotes.open and not hud.emotes.watching() and not (hud.world.dawn.bare and hud.world.dawn.step not in [Dawn.Step.ROW, Dawn.Step.FISH]):
		_aim(Vector2(mid, low * 0.5).round())
	_plates(Settings.now.plates)
	if hud.world.dawn.bare:
		_line_bars(mid, low, a)
		return
	if Settings.now.show_fps:
		_text(Vector2(24, 128 if hud.world.isles.quests.tracked_line.is_empty() else 154), "%d fps" % Engine.get_frames_per_second(), 18, UiKit.FOAM)
	if Settings.now.compass:
		_compass(Vector2(mid, 34), me)
	# On a narrow window the hotbar reaches under the bars and their words, so the
	# left-hand gauges sit just above it.
	# Shorter there too, so their words end before the line of hints in the middle.
	var foot := low
	var long := 180.0
	var bar := hud._hotbar.get_global_rect()
	bar.position -= get_global_rect().position
	if hud._hotbar.visible and bar.size.x > 0.0 and bar.position.x < LEFT_WORDS:
		foot = minf(low, bar.position.y - 4.0)
		long = 120.0
	var ship := me.boat()
	if ship != null and foot < low:
		foot -= 30.0              # the ship's keys are written right over the hotbar
	var food := Save.food / 100.0
	_bar(Rect2(28, foot - 30, long, 12), food, Color("f0a04a") if food > 0.2 else UiKit.alarm())
	if food > 0.2:
		_fish(Vector2(48 + long, foot - 24))
	else:
		_text(Vector2(36 + long, foot - 18), "Food" if food > 0.0 else "Hungry", 18, UiKit.alarm())
	var high := 0.0
	if Rules.much("thirst") > 0.0:
		# Water sits right above food, and the air bar moves up for it.
		high = 24.0
		var drink := Save.drink / 100.0
		_bar(Rect2(28, foot - 54, long, 12), drink, Color("62b7dd") if drink > 0.2 else UiKit.GOLD)
		if drink > 0.2:
			_drop(Vector2(48 + long, foot - 48))
		else:
			_text(Vector2(36 + long, foot - 42), "Water" if drink > 0.0 else "Thirsty", 18, UiKit.GOLD)
	var breathing := me.swimming or me.oxygen < Save.tank_seconds() - 0.5
	var under := ship != null and ship.dives() and ship.berth == Ship.Berth.FREE
	var up := foot - high - (142.0 if breathing else 48.0) - (58.0 if under else 0.0) - (58.0 if under and ship.has_fit("jar") else 0.0)
	if under:
		DepthWords.draw_ship(self, ship, foot - high - (120.0 if breathing else 36.0))
	for b: String in Save.buffs:
		# When it starts and when it's about to end. In between one feels it.
		var left_ := float(Save.buffs[b])
		if not _buffs.has(b) or left_ > float(_buffs[b][0]) + 1.0:
			_buffs[b] = [left_, left_]
		_buffs[b][0] = left_
		if left_ > 15.0 and left_ < float(_buffs[b][1]) - 6.0:
			continue
		_text(Vector2(28, up), "%s %d:%02d" % [Items.BUFFS[b], int(Save.buffs[b]) / 60, int(Save.buffs[b]) % 60], 18, UiKit.GOLD)
		up -= 24.0

	if breathing:
		DepthWords.draw_air(self, me, foot - high)

	if not me.swimming and me.held == "rod" and not hud.world.stars.looking() and not (under and ship.in_cabin(ship.rider(me.id))) and not (ship != null and (ship.has_room() or ship is Balloon or ship is Tractor) and not me.can_fish_aboard()):
		var deep := "Hook %d of %d m" % [roundi(a.set_depth), roundi(a.max_depth())]          # so many your line can do
		if a.state == Angler.State.WAIT:
			deep = "Hook %d of %d m" % [roundi((a.pool.y if a.pool != null else 0.0) - me.hook.y), roundi(a.max_depth())]
		elif a.state == Angler.State.FIGHT:
			deep = "%d m out" % roundi(a.line_out)
		if deep != _deep or a.state != Angler.State.IDLE:
			_deep = deep
			_deep_at = Time.get_ticks_msec()
		if Time.get_ticks_msec() - _deep_at < 4000:
			_text(Vector2(size.x - 328, low - 30), deep, 28, UiKit.FOAM, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	else:
		_deep = ""
	if Save.glow_bait > 0 or me.haul > 0:
		var bait := "%d glow bait" % Save.glow_bait
		if me.haul > 0:
			bait += " +%d" % me.haul
		if a.want_glow:
			bait = "Using glow bait (%d)" % Save.glow_bait
		_text(Vector2(size.x - 328, low - 66), bait, 22, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 300)

	_line_bars(mid, low, a)


func _line_bars(mid: float, low: float, a: Angler) -> void:
	if a.state == Angler.State.CHARGE:
		_bar(Rect2(mid - 110, low * 0.56, 220, 16), a.power, UiKit.GOLD)
	elif a.state == Angler.State.FIGHT:
		_draw_fight(Vector2(mid, low * 0.76), a)
	elif a.state == Angler.State.WAIT and a.player.line == Player.Line.BITE:
		_text(Vector2(mid - 160, low * 0.56), Controls.say(DeckHands.bite_words(a)), 25, UiKit.FOAM, HORIZONTAL_ALIGNMENT_CENTER, 320)


func _draw_fight(at: Vector2, a: Angler) -> void:
	var fight := a.fight
	if fight == null:
		return
	var width := minf(316.0, size.x * 0.58)
	var track := Rect2(at - Vector2(width * 0.5, 0), Vector2(width, 14))
	var edge := track.position
	var tension := clampf(a.player.tension, 0.0, 1.0)
	var calm := Color("668e87") if not Settings.now.clear_colours else Color("6995cb")
	draw_rect(track.grow(4), UiKit.INK)
	draw_rect(track, Color("435673"))
	draw_rect(Rect2(edge + Vector2(width * 0.26, 0), Vector2(width * 0.47, 14)), calm)
	draw_rect(Rect2(edge + Vector2(width * 0.84, 0), Vector2(width * 0.16, 14)), Color("9b5045"))
	draw_rect(Rect2(edge, Vector2(width * tension, 14)), Color("b9e9d6") if tension < 0.75 else UiKit.GOLD if tension < FishFight.CLEAN_MARK else UiKit.alarm())
	if not fight.easy():
		var drag_x := edge.x + width * (0.10 + 0.80 * fight.drag / float(FishFight.CLICKS - 1))
		draw_colored_polygon(PackedVector2Array([Vector2(drag_x - 8, edge.y - 12), Vector2(drag_x + 8, edge.y - 12), Vector2(drag_x, edge.y - 2)]), UiKit.INK)
		draw_colored_polygon(PackedVector2Array([Vector2(drag_x - 5, edge.y - 10), Vector2(drag_x + 5, edge.y - 10), Vector2(drag_x, edge.y - 4)]), UiKit.GOLD)
	var tail := Vector2(track.end.x + 20, track.position.y + 6)
	draw_circle(tail, 11, UiKit.INK, true, -1.0, true)
	draw_circle(tail, 7.0, Color("465b70"), true, -1.0, true)
	if fight.stamina > 0.0:
		draw_arc(tail, 6.8, -PI / 2.0, -PI / 2.0 + TAU * fight.stamina, 24, Color("c2e5d8"), 3.0, true)
	var keys := Controls.say("LMB  Reel    LIFT  Lift    Wheel  Drag") if not fight.easy() else Controls.say("LMB  Reel")
	if a.can_scoop():
		keys = Controls.say("LMB  Scoop" if Controls.block() else "E  Scoop    LMB  Scoop")
	_text(at + Vector2(-230, 43), keys, 19, UiKit.FOAM, HORIZONTAL_ALIGNMENT_CENTER, 460)
	var trick := a.trick_words()
	if trick:
		_text(at + Vector2(-230, -22), trick, 21, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 460)
	elif Settings.now.tips and (fight.trick == null or fight.trick.stage == FishTrick.Stage.OFF) and Save.tally.get("fought", 0) < 3 and Save.tally.get("caught", 0) < 60 and not fight.easy() and not a.can_scoop():
		var tip := "Lift, then reel as you lower the rod"
		if fight.tension > 0.70:
			tip = "Give it line when the rod bends hard"
		elif fight.move == FishFight.Move.JUMP:
			tip = "Let the line go slack on a jump"
		elif fight.move == FishFight.Move.SULK:
			tip = "A quick lift gets it moving"
		elif fight.elapsed > 6.0:
			tip = "Lean the rod away from the run"
		# One tip stays long enough to be read. Only a rod about to break may cut in.
		if tip != _tip and (Clock.now > _tip_until or fight.tension > 0.70 or _tip_fight != fight):
			_tip = tip
			_tip_fight = fight
			_tip_until = Clock.now + 3.0
		tip = _tip
		_text(at + Vector2(-230, -22), tip, 21, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 460)


## The little squares: [where, colour, name, whether the map has a picture of it]. The compass and the
## map show the same ones, so whoever wondered about a yellow one up there finds its name on the map.
static func marks(world: World, me: Player) -> Array:
	var out := [[world._spawn_point(me.id), UiKit.GOLD, "Home", false], [Scenery.LIGHTHOUSE, UiKit.alarm(), "Lighthouse", false]]
	var own := Tower.of(world.base)
	if own != null:
		out.append([own.pos, Color("ffe08a"), "Your light", false])
	var ship: Ship = world.shipyard.latest
	if not is_instance_valid(ship):
		ship = world.shipyard.left_out(me)
	if ship != null and ship.rider(me.id) < 0:
		out.append([ship.global_position, SHIP, ship.title, true])
	if world.deeds.is_done("fish") and not world.deeds.is_done("sell") and Settings.now.tips:
		out.append([Scenery.SHOP, UiKit.FOAM, "Shop", false])
	var door := world.base.reef.mark(me)
	if door.is_finite():
		out.append([door, Color("7fe0c8"), "Home below", false])          # home under the sea
	if Save.crumpet.met and world.shipyard.aboard(me.id) != world.crumpet:
		out.append([world.crumpet.global_position, Color("9fd06a"), "Crumpet", true])
	out.append_array(world.island_cable.marks(me))
	var quests := world.isles.quests
	if quests.tracked_at.is_finite():
		out.append([quests.tracked_at, QUEST, quests.tracked_line, false])
	return out


## Compass letters plus the places worth finding: home (or your bed), the light and your ship.
func _compass(at: Vector2, me: Player) -> void:
	var half := 230.0
	for i in 8:
		var off := wrapf(me.yaw + i * PI / 4, -PI, PI)
		if absf(off) < 1.1:
			_text(at + Vector2(off / 1.1 * half - 20, 0), ["N", "ne", "E", "se", "S", "sw", "W", "nw"][i], 24 if i % 2 == 0 else 16, Color(UiKit.FOAM, 1.0 - absf(off) / 1.3), HORIZONTAL_ALIGNMENT_CENTER, 40)
	var ahead := 0.13                          # the one we look at says what it is
	var word := ""
	for m: Array in marks(hud.world, me):
		var to: Vector3 = m[0] - me.global_position
		if Vector2(to.x, to.z).length() < (0.5 if m[1] == QUEST else 12.0):
			continue
		var off := wrapf(me.yaw - atan2(-to.x, -to.z), -PI, PI)
		var x := clampf(off / 1.1, -1.08, 1.08) * half
		draw_rect(Rect2(at + Vector2(x - 7, 10), Vector2(14, 14)), UiKit.INK)
		draw_rect(Rect2(at + Vector2(x - 4, 13), Vector2(8, 8)), m[1])
		if absf(off) < ahead:
			ahead = absf(off)
			word = m[2] if m[1] != QUEST else ""      # that one's line stands at the left all the time
	if word:
		_text(at + Vector2(-100, 46), word, 17, UiKit.FOAM, HORIZONTAL_ALIGNMENT_CENTER, 200)
	FriendView.compass(self, at, half, me)
	hud.world.aloft.compass(self, at, half, me)


func _aim(at: Vector2) -> void:
	var c := Color(UiKit.FOAM, 0.85)
	match int(Settings.now.crosshair):
		1:
			draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), c)
		2:
			draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Color(UiKit.INK, 0.8))
			draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), c)
		3:
			draw_arc(at, 9.0, 0.0, TAU, 24, Color(UiKit.INK, 0.8), 5.0)
			draw_arc(at, 9.0, 0.0, TAU, 24, c, 2.0)
		4:
			for half: Vector2 in [Vector2(9, 1.5), Vector2(1.5, 9)]:
				draw_rect(Rect2(at - half - Vector2.ONE, half * 2.0 + Vector2.ONE * 2.0), Color(UiKit.INK, 0.7))
			for half: Vector2 in [Vector2(9, 1.5), Vector2(1.5, 9)]:
				draw_rect(Rect2(at - half, half * 2.0), c)


## Something behind the words so they read over bright sky and shallow water: a soft
## rounded shade for everyone, and dark boxes for people who asked for them.
func _plates(dark: bool) -> void:
	if _sizes.size() > 96:
		_sizes.clear()
	for l: Label in hud.words():
		if not l.is_visible_in_tree() or l.text.is_empty() or l.modulate.a < 0.05:
			continue
		var font_size := l.get_theme_font_size("font_size")
		var r := l.get_global_rect()
		var wrap := r.size.x if l.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0
		var known: Variant = _sizes.get(l.text)
		if known == null or known.z != font_size or known.w != wrap:
			var measured := l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, wrap, font_size)
			known = Vector4(measured.x, measured.y, font_size, wrap)
			_sizes[l.text] = known
		var want := Vector2(known.x, known.y)
		var x := r.position.x
		if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			x += (r.size.x - want.x) * 0.5
		elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			x += r.size.x - want.x
		if dark:
			draw_rect(Rect2(x - 12, r.position.y - 3, want.x + 24, want.y + 8), Color(UiKit.INK, 0.78 * l.modulate.a))
		else:
			_soft.bg_color = Color(UiKit.INK, 0.3 * l.modulate.a)
			draw_style_box(_soft, Rect2(x - 10, r.position.y, want.x + 20, want.y + 4))
