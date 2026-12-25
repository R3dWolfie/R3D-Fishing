class_name HookGlass
extends Control
## The hook glass: a glass float beside you that shows the water around your hook while
## the line is out. The picture comes from a HookView, which only exists while it's open.
## What it says under the glass comes from HookSense.

const SIZES := [0.0, 132.0, 176.0, 236.0]      # off, small, normal, big: across the glass
const EDGE := 24.0               # from the right side of the window
const FOOT := 176.0              # from the bottom: hook depth, glow bait and who's talking sit there
const HEAD := 196.0              # the messages at the top right end here
const FEWEST := 84.0             # picture dots across the glass, whatever the window
const MOST := 132.0
const OPENS := 0.35              # the hook is this far under
const LIVELY := 1.0 / 24.0       # seconds between pictures when something happens
const CALM := 1.0 / 15.0
const TIP := "The glass shows the water around your hook. %s"

static var looking := false      # open right now: fish by our hook are looked at up close

var hud: Hud
var view: HookView
var sense := HookSense.new()
var _open := 0.0
var _speed := 0.0
var _skin := ShaderMaterial.new()
var _words := ""
var _words_seen := 0.0           # fades in when they change
var _next := ""
var _due := 0.0
var _call := 0.0
var _bite := 0.0
var _ripple := 9.0
var _swing := HandSway.Spring.new()
var _yaw_was := 0.0
var _tags_left := 0.0
var _line := Player.Line.NONE
var _dripped := -99.0            # when we last heard that somebody's coming
var _count := 0                  # dots across the glass
var _dot := 1.0                  # how big one is, in our units
var _plate := StyleBoxFlat.new()
var _font := preload("res://assets/fonts/Jersey15.ttf")
var _heard: Angler
var _glass := ColorRect.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skin.shader = preload("res://shaders/hook_glass.gdshader")
	_plate.set_corner_radius_all(10)
	_plate.corner_detail = 4
	_glass.material = _skin
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glass)
	visible = false


func _exit_tree() -> void:
	_shut()


## How big across, or 0 when it's switched off.
static func across() -> float:
	return SIZES[clampi(int(Settings.now.hook_glass), 0, SIZES.size() - 1)]


func wanted() -> bool:
	var me := hud.world.me
	if me == null or across() <= 0.0 or not Net.active or Controls.clean or Controls.menu_open or not hud.panels.kind.is_empty():
		return false
	var a := me.angler
	if a.state != Angler.State.WAIT and a.state != Angler.State.FIGHT:
		return false
	return view != null or a._surface(me.hook) - me.hook.y > OPENS


func _process(delta: float) -> void:
	var want := wanted()
	if want and view == null:
		_begin()
	if view == null:
		return
	# Comes up like a float let go under water, and goes a little quicker.
	var pull := ((1.0 if want else 0.0) - _open) * (190.0 if want else 260.0) - _speed * (19.0 if want else 30.0)
	_speed += pull * minf(delta, 0.033)
	_open = maxf(0.0, _open + _speed * minf(delta, 0.033))
	if not want:
		if _open < 0.03:
			_shut()
			return
	else:
		_live(delta)
	_words_seen = move_toward(_words_seen, 1.0 if want and _next == _words else 0.0, delta * 7.0)
	if _words_seen <= 0.0 or _next != _words and _letters(_next) == _letters(_words):
		_words = _next               # only a number that changed doesn't fade
	queue_redraw()


static func _letters(line: String) -> String:
	for digit in 10:
		line = line.replace(str(digit), "")
	return line


func _begin() -> void:
	var me := hud.world.me
	view = HookView.new()
	view.world = hud.world
	add_child(view)
	sense = HookSense.new()
	looking = true
	visible = true
	_open = 0.02
	_speed = 0.0
	_words = ""
	_next = ""
	_words_seen = 0.0
	_call = 0.0
	_bite = 0.0
	_ripple = 9.0
	_dripped = -99.0
	_due = 0.0
	_tags_left = 0.0
	_yaw_was = me.yaw
	_swing.clear()
	if _heard != me.angler:
		_heard = me.angler
		_heard.nibbled.connect(_on_nibble)


func _shut() -> void:
	looking = false
	if is_instance_valid(sense.pal) and not sense.pal.pinned:
		sense.pal.bait = Vector3.INF
	sense.pal = null
	if view != null:
		view.queue_free()
		view = null
		_skin.set_shader_parameter("view", null)
	_open = 0.0
	visible = false
	if hud != null:
		_make_room(0.0)


func _on_nibble() -> void:
	sense.nibbled()
	_ripple = 0.0


## The first time, a word about what this is, once nothing else is being said.
func _tell() -> void:
	if not Settings.now.tips or float(Save.tally.get("hook_glass", 0)) > 0.0 or not hud.free_for_tip():
		return
	var wheel := Controls.key("line_up").begins_with("Wheel")
	hud.tip(TIP % ("The wheel moves it" if wheel else "%s and %s move it" % [Controls.key("line_up"), Controls.key("line_down")]), 7.0)
	Save.tally_up("hook_glass")


func _live(delta: float) -> void:
	var me := hud.world.me
	var was := sense.pal
	if sense.step(INF if me.line != _line else delta, me):      # a bite is told at once
		_next = sense.words
	_line = me.line
	if is_instance_valid(was) and was != sense.pal and not was.pinned:
		was.bait = Vector3.INF
	var pal := sense.pal
	if not is_instance_valid(pal):      # caught or gone since the last look
		pal = null
		sense.pal = null
	var close := sense.feel in [HookSense.Feel.CURIOUS, HookSense.Feel.NIBBLE, HookSense.Feel.BITE]
	if pal != null and not pal.pinned:
		pal.bait = me.hook if close else Vector3.INF
	if sense.feel == HookSense.Feel.CURIOUS and _call <= 0.0 and Clock.now > _dripped + 4.0:
		_dripped = Clock.now
		Sfx.play("drip", -9.0, 1.15)       # soft, for when you're looking at the clouds
	_ripple += delta
	_call = move_toward(_call, 1.0 if close else 0.0, delta * 2.2)
	_bite = move_toward(_bite, 1.0 if sense.feel == HookSense.Feel.BITE or me.line == Player.Line.BITE else 0.0, delta * 9.0)
	_tags_left -= delta
	if _tags_left <= 0.0:
		_tags_left = 1.0
		view.hide_tags()
		_tell()
	# It hangs beside us, so turning sets it swinging.
	var turned := angle_difference(_yaw_was, me.yaw)
	_yaw_was = me.yaw
	var sway: float = Settings.now.sway
	_swing.step(Vector3(clampf(-turned / maxf(delta, 0.001) * 0.05, -0.25, 0.25), 0.0, 0.0) * sway, delta, 6.5, 0.22)
	_due -= delta
	if _due > 0.0:
		return
	var busy: bool = close or sense.feel == HookSense.Feel.FIGHT
	var every := LIVELY if busy else CALM
	if float(Settings.now.distance) < 1.0:
		every *= 1.5                 # the light look, for computers that need it
	var since := every - _due
	_due = maxf(_due + every, delta * 1.5)       # never two frames in a row, however slow they are
	_measure()
	var top := me.angler._surface(me.hook)
	view.follow(minf(since, 0.25), me.hook, top, pal, sense.feel)
	view.hush = pal.trick.glass_dark() if pal != null and pal.trick != null else 0.0
	view.shoot(top)


## How many dots go across the glass and how big one is on the screen. As big as the ones
## the world is drawn with, as far as the glass allows. `stretch` is screen pixels for
## each of our units, `room` the height between the messages and the words below.
static func fit(wide: float, room: float, stretch: float, game: float) -> Vector2i:
	wide = minf(wide, room) * stretch
	var least := ceili(wide / MOST)
	var dot := clampi(roundi(game), least, maxi(least, roundi(wide / FEWEST)))
	return Vector2i(maxi(24, roundi(wide / dot)), dot)


## Where the glass ends. In a tall window the line of keys over the hotbar sits higher, and
## the words under the glass stay above it.
static func foot(tall: float) -> float:
	return maxf(FOOT, tall * 0.175 + 38.0)


func _measure() -> void:
	var stretch := maxf(0.05, get_viewport().get_screen_transform().get_scale().x)
	var fitted := fit(across(), size.y - foot(size.y) - HEAD, stretch, 1.0 / maxf(0.05, get_viewport().scaling_3d_scale))
	_count = fitted.x
	_dot = fitted.y / stretch
	if view.size.x != _count:
		view.size = Vector2i(_count, _count)


func _draw() -> void:
	if view == null or _count == 0:
		return
	var rim := maxf(5.0, roundf(_count * 0.075))
	var side := _count + rim * 2.0 + 4.0
	var grid := Vector2(side, side + 18.0)
	var mid := Vector2(side * 0.5, side * 0.5 + 18.0)
	var whole := grid * _dot
	var center := Vector2(size.x - EDGE - side * _dot * 0.5, size.y - foot(size.y) - side * _dot * 0.5)
	_make_room((side * _dot + 18.0) * clampf(_open, 0.0, 1.0))
	center.y += (1.0 - _open) * 46.0 + sin(Clock.now * 1.3) * 1.6 * float(Settings.now.sway)
	var shake: float = float(Settings.now.shake)
	if _ripple < 0.3:
		center += Vector2(sin(_ripple * 70.0) * 3.0, 4.0 * sin(_ripple / 0.3 * PI)) * shake
	elif _bite > 0.0:
		center += Vector2(sin(Clock.now * 41.0), cos(Clock.now * 33.0)) * 1.4 * _bite * shake
	var much := _open
	var looks := {"view": view.get_texture(), "grid": grid, "mid": mid, "radius": _count * 0.5, "rim": rim, "pitch": view.pitch,
		"light": view.brightness, "call": _call, "bite": _bite, "ripple": _ripple, "way": float(sense.way), "aside": sense.aside, "turn": _swing.value.x,
		"beat": Clock.now if Settings.now.flashes else 0.0}
	for key: String in looks:
		_skin.set_shader_parameter(key, looks[key])
	_glass.position = center - mid * _dot * much
	_glass.size = whole * much
	_say(Vector2(size.x - EDGE, size.y - foot(size.y) + 26.0))


## The words end at the right edge, like everything on that side.
func _say(end: Vector2) -> void:
	if _words.is_empty() or _words_seen <= 0.0:
		return
	var tall := 23
	var wide := _font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tall).x
	var at := Vector2(end.x - wide, end.y)
	var fade := _words_seen * clampf(_open, 0.0, 1.0)
	var dark: bool = Settings.now.plates
	_plate.bg_color = Color(UiKit.INK, (0.78 if dark else 0.3) * fade)
	draw_style_box(_plate, Rect2(at.x - 10, at.y - 20, wide + 20, 27))
	var warm := sense.feel in [HookSense.Feel.CURIOUS, HookSense.Feel.NIBBLE, HookSense.Feel.BITE]
	draw_string_outline(_font, at, _words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tall, 8, Color(UiKit.INK, fade))
	draw_string(_font, at, _words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tall, Color(UiKit.GOLD if warm else UiKit.FOAM, fade))


## What else lives on this side moves over: what we just picked up, and long prompts.
func _make_room(wide: float) -> void:
	hud._pickup_box.offset_right = -24.0 - wide
	hud._pickup_box.offset_left = -260.0 - wide
	hud._prompt.offset_left = wide
	hud._prompt.offset_right = -wide
