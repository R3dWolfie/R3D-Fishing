class_name DeedCard
extends Control
## The little card that slides in at the top right when something is done for the first time:
## a picture and two or three words. One at a time, and never while something is being read.

const STAYS := 4.0
const WIDE := 262.0
const TALL := 74.0

var hud: Hud
var height := 0.0                # how much room it takes right now, the lines on the right go under it
var _next: Array = []            # [id, who]
var _card: PanelContainer
var _id := ""
var _left := 0.0
var _in := 0.0                   # 0 outside, 1 all there


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func add(id: String, who: String) -> void:
	_next.append([id, who])


func clear() -> void:
	_next.clear()
	_left = 0.0
	_in = 0.0
	height = 0.0
	if _card != null:
		_card.queue_free()
		_card = null


func _process(delta: float) -> void:
	var top := 60.0 if Settings.now.compass else 18.0
	if _card == null:
		height = 0.0
		if not _next.is_empty() and _free():
			_show(_next.pop_front())
		return
	if hud.panels.kind or hud._menu_up():
		_card.visible = false                    # a window is up: it waits with the time it has left
		height = 0.0
		return
	_card.visible = true
	_left -= delta
	_in = move_toward(_in, 1.0 if _left > 0.0 else 0.0, delta * 3.4)
	var out := 1.0 - pow(1.0 - _in, 3.0)
	_card.position = Vector2(-24.0 - WIDE + (1.0 - out) * (WIDE + 40.0), top)
	height = (TALL + 8.0) * out
	if _left <= 0.0 and _in <= 0.0:
		_card.queue_free()
		_card = null


## What it says right now, for the tests.
func words() -> String:
	if _card == null or not is_instance_valid(_card):
		return ""
	return " / ".join(_card.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))


## Nothing on the screen that somebody might be reading.
func _free() -> bool:
	var me := hud.world.me
	return hud._note_left <= 0.0 and hud.panels.kind.is_empty() and not Controls.menu_open and not Controls.clean and hud._card == null and me != null and not me.frozen and not me.asleep and me.angler.state != Angler.State.FIGHT and me.line != Player.Line.BITE and not hud.world.nights.quiet()


func _show(row: Array) -> void:
	var one := DeedList.row(row[0])
	_id = row[0]
	_card = PanelContainer.new()
	var box := UiKit.box(UiKit.PAPER, UiKit.INK, 8)
	box.set_corner_radius_all(16)
	_card.add_theme_stylebox_override("panel", box)
	_card.custom_minimum_size = Vector2(WIDE, TALL)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	var line := UiKit.row(_card, 10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(DeedCard.picture(hud.icons, one, 52.0))
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", -3)
	line.add_child(words)
	var title := UiKit.label(DeedList.title(one), 24, UiKit.INK, false)
	title.clip_text = true
	title.add_theme_font_size_override("font_size", 24 if title.text.length() < 19 else 20)
	words.add_child(title)
	var under := _under(one, row[1])
	if under:
		var small := UiKit.label(under, 17, UiKit.SEA.darkened(0.35), false)
		small.clip_text = true
		words.add_child(small)
	_card.position = Vector2(20, 0)
	_left = STAYS
	_in = 0.0
	Sfx.play("deed", -9.0)


## The moment has been drawn: the card shows that instead of the thing.
func show_drawing(id: String, drawing: int) -> void:
	if _card == null or _id != id or _left < 0.4:
		return
	var texture := Album.texture(drawing)
	var line := _card.get_child(0)
	if texture == null or line.get_child_count() == 0:
		return
	line.get_child(0).queue_free()
	var pic := TextureRect.new()
	pic.texture = texture
	pic.custom_minimum_size = Vector2(78, 54)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(pic)
	line.move_child(pic, 0)
	_left = maxf(_left, 1.8)


## The second line: what it brings to wear, who it was, or where to look for the next thing.
func _under(one: Dictionary, who: String) -> String:
	if one.has("trophy"):
		var wear := Wardrobe.rewards(one.trophy)
		if not wear.is_empty():
			return "You can wear the %s" % Wardrobe.CLOTHES[wear[0]].name.to_lower()
	if who:
		return who
	if float(Save.tally.get("deeds_seen", 0)) < 3.0:
		Save.tally_up("deeds_seen")
		return "%s  What's next" % Controls.key("friends") if Controls.block() else "What's next is in your pack"
	return ""


## The picture of one: a thing from the game, or a coin where it's about money.
static func picture(icons: Icons, one: Dictionary, size_px: float) -> Control:
	var pic: String = one.pic
	if pic == "$":
		var coin := Coin.new()
		coin.custom_minimum_size = Vector2(size_px, size_px)
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return coin
	if pic.begins_with("@"):
		pic = "fish:%d" % maxi(0, FishDB.ids().find(pic.trim_prefix("@")))
	return icons.rect(pic, size_px)


class Coin extends Control:
	func _draw() -> void:
		var at := size * 0.5
		var r := minf(size.x, size.y) * 0.42
		draw_circle(at, r, Color("8a5a1e"), true, -1.0, true)
		draw_circle(at, r - 2.5, Color("f2b53c"), true, -1.0, true)
		draw_circle(at, r - 6.0, Color("ffd97a"), true, -1.0, true)
		var px := int(r * 1.5)
		var wide := UiKit.FONT.get_string_size("$", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(UiKit.FONT, at + Vector2(-wide * 0.5, px * 0.34), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("8a5a1e"))
