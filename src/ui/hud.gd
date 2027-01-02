class_name Hud
extends CanvasLayer
## Everything drawn over the game. The windows live in Panels.

var world: World
var _root := Control.new()
var _money: Label
var _corner: Control             # the money, the day and so on
var _bag: Label
var _feed := VBoxContainer.new()
var _prompt: Label
var _note: Label
const AIR_BAR_END := 312.0       # and room for the dark box behind words
var _side: Label                 # what a spark piece says about its grid, out of the way
var _note_left := 0.0
var _after_day := ""             # what the restaurant says waits for "Day 3" to be read
var _day_said := false
var _followed_day := -1
var _places := {}                # name of a place -> when it was on the screen
const PLACE_AGAIN := 500.0
var _cast_tip := false
var _gauges := Gauges.new()
var _fade := ColorRect.new()
var _reading := false            # the book is open
var _fade_text: Label
var _blood := 0.0
var _card: PanelContainer
var _card_left := 0.0
var panels := Panels.new()
var chat := ChatBox.new()
var _talk: Label
var _talkers: Array = []
var icons := Icons.new()
var _hotbar := HBoxContainer.new()
var _hotbar_state := ""
var _hot_name: Label
var _hot_left := 0.0
var _build_hint: Label
var _when: Label
var _season_line: Label
var _isle_line: Label
var _race_time: Label
var _pickups := {}              # item -> {n, label, left}
var _pickup_box := VBoxContainer.new()
var first_line := FirstLine.new()      # what somebody new reads first
var deeds := DeedCard.new()            # little achievements slide in at the top right
var moments := Moments.new()           # and are drawn for the book
var hook_glass := HookGlass.new()
var emotes := Emotes.new()
var _stock := {}                # what nearby chests hold, for the cost line, looked up now and then
var _stock_at := -1000


func _ready() -> void:
	layer = 10
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)
	_gauges.hud = self
	_gauges.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gauges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_gauges)
	hook_glass.hud = self
	_root.add_child(hook_glass)

	var left := VBoxContainer.new()
	_corner = left
	left.position = Vector2(24, 18)
	_root.add_child(left)
	_money = UiKit.label("$0", 38, UiKit.GOLD)
	left.add_child(_money)
	_bag = UiKit.label("", 22)
	left.add_child(_bag)

	_feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_feed.offset_left = -520
	_feed.offset_right = -24
	_feed.offset_top = 18
	_root.add_child(_feed)

	_prompt = _centered(UiKit.label("", 26), 0.62)
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# On the right over the prompt's line, growing upwards: below it ran into the air bar and the keys.
	_side = _centered(UiKit.label("", 17), 0.603)
	_side.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side.anchor_left = 1.0
	_side.offset_left = -290
	_side.offset_right = -26
	_side.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_note = _centered(UiKit.label("", 30, UiKit.GOLD), 0.3)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.offset_left = 110
	_note.offset_right = -110
	_race_time = _centered(UiKit.label("", 24, UiKit.GOLD), 0.045)

	_when = UiKit.label("", 20)
	left.add_child(_when)
	_season_line = UiKit.label("", 18, Color("e8f0dc"))
	left.add_child(_season_line)
	_isle_line = UiKit.label("", 19, Color("fff0bb"))
	left.add_child(_isle_line)
	_hotbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hotbar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hotbar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hotbar.offset_bottom = -14
	_hotbar.add_theme_constant_override("separation", 6)
	_root.add_child(_hotbar)
	_build_hint = _centered(UiKit.label("", 20), 0.872)
	_build_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN       # a second line goes up, not over the hotbar
	_hot_name = _centered(UiKit.label("", 22, UiKit.GOLD), 0.785)
	emotes.world = world
	world.together.gestures.wheel = emotes
	_root.add_child(emotes)
	_hot_name.modulate.a = 0.0
	_pickup_box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_pickup_box.offset_left = -260
	_pickup_box.offset_right = -24
	_pickup_box.alignment = BoxContainer.ALIGNMENT_END
	_root.add_child(_pickup_box)
	add_child(icons)
	first_line.hud = self
	_dress_like(first_line)
	_root.add_child(first_line)
	deeds.hud = self
	_root.add_child(deeds)
	world.deeds.came.connect(deeds.add)
	moments.hud = self
	add_child(moments)
	moments.drawn.connect(deeds.show_drawing)
	panels.world = world
	panels.icons = icons
	panels.hud = self
	_root.add_child(panels)
	chat.world = world
	_root.add_child(chat)
	var isle_dialog := IsleDialog.new()
	isle_dialog.name = "IslandTalk"
	isle_dialog.quests = world.isles.quests
	isle_dialog.neighbours = world.neighbours.talk
	isle_dialog.pets = world.pets
	_root.add_child(isle_dialog)
	world.isles.notice.connect(note)
	world.neighbours.notice.connect(note)
	Controls.pad_found.connect(func() -> void:
		if Controls.block():
			tip("On a trackpad: %s uses, %s hits, and the arrow keys move the hook" % [Controls.key("use"), Controls.key("hit")], 9.0))
	Voice.speaking.connect(func(id: int, on: bool) -> void:
		_talkers.erase(id)
		if on:
			_talkers.append(id)
		_talk.text = ", ".join(_talkers.map(func(t: int) -> String: return Net.name_of(t)))
		_talk.visible = not _talkers.is_empty())
	_talk = UiKit.label("", 21, Color("9dffcf"))
	_talk.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_talk.offset_left = -420
	_talk.offset_right = -24
	_talk.offset_top = -132
	_talk.offset_bottom = -104
	_talk.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_talk.visible = false
	_root.add_child(_talk)

	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(0.01, 0.02, 0.06, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)
	_fade_text = _centered(UiKit.label("", 40, UiKit.CORAL), 0.45)

	Save.changed.connect(_refresh)
	Save.rod_earned.connect(func(id: String) -> void:
		if Net.active:
			var how := Rods.how(id, true)
			feed("New rod: %s. You %s" % [Rods.LIST[id].name, how.left(1).to_lower() + how.substr(1)], UiKit.GOLD))
	Sfx.captioned.connect(func(t: String) -> void: feed("[%s]" % t))
	Controls.photo_taken.connect(func(_path: String) -> void: feed("Picture saved"))
	world.shoal.caught.connect(_on_caught)
	world.shoal.came_twice.connect(func(species: int, weight: float) -> void:
		Save.add_fish(species, weight)
		Sfx.play("jingle", -10.0, 1.3)
		note("Landed in two halves, so now you have two of them", 4.0))
	world.shoal.came_along.connect(func(species: int, many: int) -> void:
		note("%s friend%s came along" % ["One" if many == 1 else ["Two", "Three", "Four"][many - 2], "" if many == 1 else "s"], 3.0))
	world.shoal.stolen_from_me.connect(func() -> void: note(Lurker.name_first() + (" took it" if Rules.on("scary") else " took the fish and left you a present"), 4.5))
	world.shoal.followed.connect(func() -> void:
		if Rules.on("scary"):
			note(Lurker.name_first() + " is coming up after your fish", 3.5)
			return
		# Whoever fishes out there all day knows it by then: three times, and then once a day.
		Save.tally_up("followed")
		if float(Save.tally.get("followed", 0)) <= 3.0 or _followed_day != Clock.day():
			note(Lurker.name_first() + " wants the fish too", 3.5)
		_followed_day = Clock.day())
	world.shoal.someone_caught.connect(func(who: String, s: int, w: float) -> void:
		feed("%s caught a %s, %s" % [who, FishDB.get_species(s).name, kilos(w)]))
	world.shoal.someone_robbed.connect(func(who: String) -> void: feed("%s took %s's fish" % [Lurker.name_first(), who]))
	world.lurker.met.connect(func() -> void: note("%s keeps you company. Its bubbles are air" % Lurker.name_first(), 6.0))
	world.beds.taken_by_me.connect(func() -> void:
		world.me.haul += 1
		Sfx.play("coin", -8.0, 0.7))
	world.harvest.got.connect(_on_got)
	world.base.gave.connect(_on_got)
	world.base.gave_fish.connect(func(species: int, weight: float) -> void:
		Sfx.play("pickup", -6.0)
		feed("%s, %s" % [FishDB.get_species(species).name, kilos(weight)]))
	world.base.said.connect(func(t: String) -> void: note(Controls.sentence(t), _long_enough(t, 2.2)))
	world.base.tidy.said_away.connect(func(t: String) -> void: feed(t))
	world.cafe.told.connect(func(t: String) -> void:
		if _day_said and _note_left > 0.0:
			_after_day = t
		else:
			note(t, 6.5))
	world.cafe.earned_pieces.connect(panels.brings)
	world.cafe.stock.side.connect(func(t: String) -> void: feed(t))
	world.bay.told.connect(func(t: String) -> void: feed(t))
	world.contest.said.connect(func(t: String) -> void: feed(t, UiKit.GOLD))
	world.racing.said.connect(func(t: String) -> void: note(t, 3.4))
	world.festivals.said.connect(func(t: String) -> void: note(t, 3.0))
	world.surprises.said.connect(func(t: String) -> void: note(t, _long_enough(t, 2.6)))
	world.together.told.connect(func(t: String) -> void: feed(Controls.sentence(t)))
	world.together.noted.connect(func(t: String) -> void: note(Controls.sentence(t), _long_enough(t, 2.6)))
	world.base.nodded_off.connect(func(asleep: int, needed: int) -> void:
		if needed > 1 and asleep > 0:
			note(FriendView.asleep(world, asleep, needed), 4.0))
	world.base.woke_up.connect(func() -> void:
		note("Day %d%s" % [Clock.day(), "\n" + Cosy.morning if Cosy.morning else ""], 6.0 if Cosy.morning else 3.0)
		_day_said = true)
	world.zone_entered.connect(func(zone: String) -> void:
		# A tip that's up matters more to someone new than the name of the place.
		# And not again each time somebody walks back from the end of the pier.
		if zone != "Open sea" and Settings.now.places and not (_cast_tip and _note_left > 0.0) and Clock.now - float(_places.get(zone, -INF)) > PLACE_AGAIN:
			_places[zone] = Clock.now
			note(zone, 2.5))
	world.goal.found.connect(func(_i: int, who: String) -> void:
		Sfx.play("jingle", -2.0, 0.8)
		note("%s found a lens piece, %d of 4" % [who, world.goal.count()], 5.0))
	world.goal.shine.seen.connect(func(words: String) -> void: note(words, 7.0))
	world.goal.lit.connect(func(_who: String) -> void:
		Sfx.play("jingle", 0.0, 0.6)
		note("The light is burning again", 9.0))
	world.blacked_out.connect(func(reason: String) -> void:
		panels.close()
		_fade_text.text = reason
		var t := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		t.tween_property(_fade, "color:a", 1.0, 0.8))
	world.back_up.connect(func() -> void:
		_fade_text.text = ""
		var t := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		t.tween_property(_fade, "color:a", 0.0, 1.0))


func _centered(l: Label, at: float) -> Label:
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.anchor_top = at
	l.anchor_bottom = at
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	return l


## The letters of everything else that's written over the world.
static func _dress_like(l: Label) -> void:
	l.add_theme_font_size_override("font_size", 31)
	l.add_theme_color_override("font_color", UiKit.GOLD)
	l.add_theme_color_override("font_outline_color", UiKit.INK)
	l.add_theme_constant_override("outline_size", 8)


static func kilos(w: float) -> String:
	return "%.1f kg" % w if w >= 1.0 else "%d g" % roundi(w * 1000.0)


func begin() -> void:
	_root.visible = true
	_fade.color.a = 0.0
	_fade_text.text = ""
	UiKit.clear(_feed)
	world.me.angler.message.connect(func(t: String) -> void: note(t, _long_enough(t, 1.8)))
	world.me.surfaced.connect(_on_surfaced)
	world.me.hands.wants_panel.connect(panels.open)
	_hotbar_state = ""
	_refresh()
	deeds.clear()
	_places = {}
	_gear_back.call_deferred()


## Gear got cheaper: the first world says what came back.
func _gear_back() -> void:
	var back := int(Save.gear_deal.back)
	if back <= 0 or world.me == null:
		return
	Save.gear_deal.back = 0
	Save.touch()
	tip("Gear costs less now. You got $%d back" % back, 8.0)      # like a tip, the name of the place waits for it


func finish() -> void:
	panels.close()
	_root.visible = false


## Everything written over the world, for the dark boxes behind it.
func words() -> Array:
	return [first_line, _prompt, _side, _note, _build_hint, _hot_name, _money, _bag, _when, _season_line, _talk, _isle_line] + _feed.get_children().filter(func(c: Node) -> bool: return c is Label) + _pickup_box.get_children()


## A whole sentence stays up long enough to be read.
static func _long_enough(text: String, least: float) -> float:
	return clampf(text.length() * 0.06, least, 5.0)


func note(text: String, seconds := 2.0) -> void:
	_cast_tip = false
	_day_said = false
	_note.text = text
	_note_left = seconds
	panels.foot(text)            # behind a window nobody could read it


## A first-steps tip: it waits for a quiet moment and gives way to a fish on the line.
func tip(text: String, seconds: float) -> void:
	note(text, seconds)
	_cast_tip = true


## A tip for a step that's just been done goes away instead of staying on.
func drop_tip(text: String) -> void:
	if _cast_tip and _note.text == text:
		_note_left = minf(_note_left, 0.4)


func free_for_tip() -> bool:
	var me := world.me
	return _note_left <= 0.0 and not world.dawn.bare and panels.kind.is_empty() and not Controls.menu_open and me != null and not me.frozen and me.angler.state != Angler.State.FIGHT and me.line != Player.Line.BITE


func feed(text: String, color := UiKit.FOAM) -> void:
	var l := UiKit.label(text, 20, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_feed.add_child(l)
	while _feed.get_child_count() > 6:
		var old := _feed.get_child(0)
		_feed.remove_child(old)
		old.queue_free()
	var t := l.create_tween()
	t.tween_interval(7.0)
	t.tween_property(l, "modulate:a", 0.0, 1.0)
	t.tween_callback(l.queue_free)


func _refresh() -> void:
	_money.text = "$%d" % Save.money
	_bag.visible = not Save.bag.is_empty()
	_bag.text = "" if Save.bag.is_empty() else "Fish bag %d/%d, $%d" % [Save.bag.size(), Save.gear_value("box"), Save.bag_value() + ShopDay.extra(world, Save.bag)]


func _on_surfaced(haul: int) -> void:
	if haul > 0:
		Save.change_bait(haul)
		note("%d glow bait brought up" % haul)
		Sfx.play("coin", -6.0)


func _on_caught(species: int, weight: float) -> void:
	var best := weight > float(Save.log_book.get(str(species), {}).get("best", 0.0))
	var first := Save.add_fish(species, weight, world.shoal.clean_catch)
	Sfx.play("jingle", -4.0, 1.12 if first else 1.0)
	LandedFish.hold_up(world.me, species, weight, LandedFish.is_special(species, first, best) and not world.dawn.bare)
	if world.dawn.bare:
		return
	_show_card(species, weight, first, int(Save.bag.back().value))


func _show_card(species: int, weight: float, first: bool, value := -1) -> void:
	if _card != null:
		_card.queue_free()
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UiKit.box(UiKit.PAPER, UiKit.INK, 16))
	var col := VBoxContainer.new()
	_card.add_child(col)
	if not LandedFish.shown():
		col.add_child(portrait(species, Vector2(260, 130), true))
	var title := UiKit.label(FishDB.get_species(species).name, 32, UiKit.INK, false)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var line := "%s   $%d" % [kilos(weight), value if value >= 0 else FishDB.value_of(species, weight)]
	if first:
		line += "   New"
	var sub := UiKit.label(line, 22, UiKit.SEA.darkened(0.3), false)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	if species == ShopDay.wanted(world):
		var worth := value if value >= 0 else FishDB.value_of(species, weight)
		var wish := UiKit.label("Today's fish, +$%d at the shop" % ShopDay.extra_for(world, species, worth), 19, UiKit.CORAL.darkened(0.25), false)
		wish.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(wish)
	# An islander's open fish wish this catch would answer.
	var asked := IsleWishes.asked_by(world.isles.quests.local_book(), species, weight)
	if asked:
		var ask := UiKit.label("%s asked for one like this" % asked, 19, Color("8f5063"), false)
		ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(ask)
	_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_bottom = -90
	_root.add_child(_card)
	_card_left = 3.2


## A little 3D picture of a fish.
static func portrait(species: int, size: Vector2, spin := false, known := true) -> Control:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.stretch_shrink = 2
	holder.custom_minimum_size = size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if spin else SubViewport.UPDATE_ONCE
	holder.add_child(vp)
	var mi := MeshInstance3D.new()
	mi.mesh = FishMesh.get_mesh(species)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/lowpoly.gdshader")
	if not known:
		mat.set_shader_parameter("tint", Color(0.02, 0.05, 0.1))
		mat.set_shader_parameter("glow_strength", 0.0)
	mi.material_override = mat if not known else FishLook.skin(3.0, true)
	mi.rotation.y = PI / 2 + 0.35
	# Flat fish lean toward you, or all you would see is their edge.
	var stand := Node3D.new()
	var box := mi.mesh.get_aabb()
	if box.size.x > box.size.y * 2.5:
		stand.rotation.x = 0.75
	vp.add_child(stand)
	stand.add_child(mi)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.6 if known else 0.1
	var cam := Camera3D.new()
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.95 * minf(1.0, 2.0 * size.y / size.x) if species not in [3, 5] else 0.6
	cam.position = Vector3(0, 0.0, 3)
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.0 if known else 0.0
	vp.add_child(sun)
	if spin:
		mi.ready.connect(func() -> void:
			mi.create_tween().set_loops().tween_property(mi, "rotation:y", TAU, 4.0).as_relative())
	return holder


const HINT_LONG := 6.0
const HINT_SHORT := 2.5
const HINT_KNOWN := 15.0             # seconds of looking at the same line until it's known
var _hint_was := ""
var _hint_for := 0.0
var _hints_read := {}
var _season_day := -1
var _season_left := 0.0


func _process(delta: float) -> void:
	visible = not Controls.clean or Controls.menu_open
	_beside_book()
	chat.visible = Settings.now.chat or chat.writing
	if not _root.visible or world.me == null:
		return
	_root.modulate.a = 1.0 if panels.kind else Great.words
	if _cast_tip and world.me.angler.state == Angler.State.FIGHT:
		_note_left = 0.0
		_cast_tip = false
	# A window lies over the note, so it waits until that's closed.
	_note.visible = panels.kind.is_empty() and not _menu_up()
	if _note.visible:
		_note_left -= delta
	_note.modulate.a = clampf(_note_left * 2.0, 0.0, 1.0)
	if _day_said and _note_left <= 0.0:
		_day_said = false
		if _after_day:
			note(_after_day, 6.5)
			_after_day = ""
	if _card != null:
		_card_left -= delta
		_card.modulate.a = clampf(_card_left * 3.0, 0.0, 1.0)
		if _card_left <= 0.0:
			_card.queue_free()
			_card = null
	_build_hint.modulate.a = _hint_shows(delta) if _card == null else 0.0      # the catch lies where the keys are
	_feed.offset_top = (60.0 if Settings.now.compass else 18.0) + deeds.height      # a long line ran over the marks of the compass
	SpeechBubble.taken = _corners() if visible else ([] as Array[Rect2])
	_prompts()
	_tools(delta)
	_fade_pickups(delta)
	_gauges.queue_redraw()
	var part := Clock.part()
	var names := ["Morning", "Noon", "Afternoon", "Evening", "Night"]
	_when.text = "Day %d, %s" % [Clock.day(), names[4 if part > Clock.NIGHT_AT else mini(3, int(part / Clock.NIGHT_AT * 4.0))].to_lower()]
	_season_line.text = Seasons.corner_text(Clock.day())
	if _season_day != Clock.day():
		_season_day = Clock.day()
		_season_left = 9.0
	_season_left -= delta
	_season_line.visible = _season_left > 0.0 or Seasons.festival(Clock.day()) >= 0 or Seasons.days_to_festival(Clock.day()) in [1, 2, 3]
	_isle_line.text = world.isles.quests.tracked_line
	_race_time.text = world.racing.timer()
	var me := world.me
	var near := 1.0 - clampf((world.lurker.net_head.distance_to(me.global_position) - 8.0) / 22.0, 0.0, 1.0) if me.under and Rules.on("scary") else 0.0
	var air := 1.0 - clampf(me.oxygen / (Save.tank_seconds() * 0.3), 0.0, 1.0) if me.under else 0.0
	var fear := maxf(near, air)
	if me.angler.followed and Rules.on("scary"):
		fear = 1.0
	if not Rules.on("scary"):
		fear *= 0.4
	Sfx.ambience(me.depth, fear, delta)
	world.dawn.tidy_screen(self)


## The line of keys is there to be read, not to stay: a few seconds, and less once it's been read often.
## What a piece in the paw costs does stay.
func _hint_shows(delta: float) -> float:
	var words := _build_hint.text
	if words != _hint_was:
		_hint_was = words
		_hint_for = 0.0
	_hint_for += delta
	_hints_read[words] = float(_hints_read.get(words, 0.0)) + delta
	if world.me.building() and world.me.hands.builder.kind:
		return 1.0
	return clampf((HINT_LONG if _hints_read[words] < HINT_KNOWN + _hint_for else HINT_SHORT) - _hint_for, 0.0, 1.0)


## Hints start under the crosshair and grow down. Under water the air gauge is in the way
## there, and four lines or more would run into the keys, so those end above them instead.
func _make_room(diving: bool) -> void:
	var over_gauge := 0.645 if Rules.much("thirst") > 0.0 else 0.685        # the water bar lifts it
	_grow_up(_prompt, over_gauge if diving else (0.8 if _prompt.text.count("\n") > 2 else 0.0), 0.62)


## Ends at `up`, or starts at `down` when there's no `up`.
static func _grow_up(l: Label, up: float, down: float) -> void:
	l.grow_vertical = Control.GROW_DIRECTION_BEGIN if up > 0.0 else Control.GROW_DIRECTION_END
	l.anchor_top = up if up > 0.0 else down
	l.anchor_bottom = l.anchor_top


func _prompts() -> void:
	var me := world.me
	_prompt.text = ""
	_side.text = ""
	_build_hint.text = ""
	if panels.kind or Controls.menu_open or me.frozen:
		return
	if world.dawn.bare:                  # no windows there, only what our paws can do
		_prompt.text = Controls.say(me.hands.prompt)
		_make_room(false)
		return
	if Controls.tapped("log"):
		panels.open("pack")
		return
	if Controls.tapped("map"):
		panels.open("map")
		return
	if Controls.block() and Controls.tapped("friends"):
		panels.open("tree")
		return
	if world.nights.quiet():
		return
	_prompt.text = Controls.say_now(me.hands.shown())
	_side.text = me.hands.power_hint if _pickup_box.get_child_count() == 0 else ""      # what you just got goes there
	_make_room(me.swimming)
	var lines := PackedStringArray()
	var b := me.hands.builder
	var boat := world.shipyard.aboard(me.id)
	if (me.held == "hammer" or PieceItems.is_one(me.held_item)) and b.kind and (boat == null or boat.cabin != null and me.deck.up) and not (me.companion != null and me.companion.mounted):
		var level: int = b._cell.y if Pieces.LIST[b.kind].slot != "free" else 0
		# Looking through every piece for chests is too much for each frame in a big base.
		var now_ms := Time.get_ticks_msec()
		if now_ms - _stock_at > 300:
			_stock_at = now_ms
			_stock = world.base.stock_near(me.global_position)
		var stock := _stock
		var parts := PackedStringArray()
		var cost := Pieces.cost_of(b.kind, level)
		for item: String in cost:
			parts.append("%d/%d %s" % [Save.count(item) + stock.get(item, 0), cost[item], Items.name_of(item).to_lower()])
		var one := "%s    %s" % [Pieces.LIST[b.kind].name, ", ".join(parts)] if me.held == "hammer" else PieceItems.left_words(world, b.kind, stock)
		if one:
			lines.append(one)
	# Not twice when the same words just came up as a note.
	if me.building() and b.kind and b.why and _prompt.text.is_empty() and world.shipyard.aboard(me.id) == null and not (_note.text == b.why and _note_left > 0.0):
		_prompt.text = b.why
	var keys := me.hands.shown_keys()
	if me.hands.prompt.begins_with("LMB") or me.hands.prompt.contains("\nLMB") or Controls.block() and me.hands.prompt.contains("LMB  "):
		# The click is spoken for, so not "Eat" as well.
		keys = "    ".join(Array(keys.split("    ", false)).filter(func(k: String) -> bool: return not k.strip_edges().begins_with("LMB")))
	if Settings.now.build_help and keys:
		lines.append(Controls.say_now(keys))
	_build_hint.text = "\n".join(lines)
	# A second line ran over the hotbar: both go up by one instead.
	var up := -27.0 * maxi(0, lines.size() - 1)
	# The name of what you took in hand goes over them, not across them.
	for row: Array in [[_build_hint, up], [_hot_name, up * 2.0]]:
		row[0].offset_top = row[1]
		row[0].offset_bottom = row[1]
	# In a narrow window the upper line would then lie on the air bar, so it moves aside.
	var free := (_root.size.x - _build_hint.get_minimum_size().x) * 0.5
	_build_hint.offset_left = 2.0 * maxf(0.0, AIR_BAR_END - free) if up < 0.0 and (me.swimming or me.oxygen < Save.tank_seconds() - 0.5) else 0.0


## Where words stand that speech bubbles keep off: the money and the day, and the lines on the right.
func _corners() -> Array[Rect2]:
	var out: Array[Rect2] = [_corner.get_global_rect().grow(8.0)]
	for l: Node in _feed.get_children():
		if l is Label and not l.is_queued_for_deletion():
			var at: Rect2 = l.get_global_rect()
			var long: float = l.get_minimum_size().x
			out.append(Rect2(at.end.x - long, at.position.y, long, at.size.y).grow(6.0))
	return out


## Pause and settings lie over the lower half of the hotbar in a big window.
func _menu_up() -> bool:
	var menu: Menu = get_parent().get("menu")
	return menu != null and menu._root.visible


## Money, gauges and the rest don't stick out at the sides of the book. Only what friends say stays.
func _beside_book() -> void:
	var reading := panels.kind in BookPage.PAGES
	if reading == _reading:
		return
	_reading = reading
	for n: Node in _root.get_children():
		if n is CanvasItem and n not in [panels, chat, _talk, _fade]:
			(n as CanvasItem).visibility_layer = 0 if reading else 1


## The hotbar: nine places, the one you hold stands out, its name shows for a moment.
func _tools(delta: float) -> void:
	# A window with the hotbar in it covers half of this one.
	_hotbar.visible = panels.kind.is_empty() and not _menu_up()
	_hot_left -= delta
	_hot_name.modulate.a = clampf(_hot_left * 2.5, 0.0, 1.0)
	var now := "%d %s %d %s" % [Save.hot, world.me.held, world.me.can_water, Save.hotbar]
	for entry: String in Save.hotbar:
		if entry:
			now += " %s%d" % [Hotbar.icon(entry), Save.count(Cookbook.pack_id(entry)) if not entry in Items.HOTBAR else 1]
	if now == _hotbar_state:
		return
	_hotbar_state = now
	var name_now := HotbarRefill.title(Hotbar.title(Hotbar.now()), _hot_name.text, _hot_left)     # or what ran out
	if name_now != _hot_name.text:
		_hot_name.text = name_now
		_hot_left = 3.2 if HotbarRefill.said(name_now) else 1.8
	UiKit.clear(_hotbar)
	for i in Hotbar.SIZE:
		_hotbar.add_child(hot_slot(i, 56.0))
	HotbarRefill.hop(_hotbar)


## One place of the hotbar, for the screen and for the windows you arrange it in.
func hot_slot(i: int, side: float) -> PanelContainer:
	var entry: String = Save.hotbar[i]
	var on := i == Save.hot
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(side, side)
	box.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.INK, 0.78 if on else 0.45), UiKit.GOLD if on else Color(UiKit.INK, 0.8), 4))
	if entry:
		var pic := icons.rect(Hotbar.icon(entry), side - 12.0)
		pic.modulate.a = 1.0 if Hotbar.have(entry) and (Save.count(entry) > 0 or not entry.begins_with("piece:") or not Controls.block()) else 0.4
		box.add_child(pic)
	var place := UiKit.label(str(i + 1), 15, UiKit.GOLD if on else UiKit.FOAM)
	place.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(place)
	var many := str(world.me.can_water) if entry == "can" else ("" if entry.is_empty() or entry in Items.HOTBAR or Save.count(Cookbook.pack_id(entry)) < 2 else str(Save.count(Cookbook.pack_id(entry))))
	if many:
		var n := UiKit.label(many, 17)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		n.size_flags_vertical = Control.SIZE_SHRINK_END
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(n)
	return box


func _on_got(items: Dictionary) -> void:
	items = PieceItems.came(items)
	Save.give(items)
	Sfx.play("pickup", -8.0, randf_range(0.95, 1.1))
	for item: String in items:
		var p: Dictionary = _pickups.get(item, {})
		if p.is_empty() or not is_instance_valid(p.label):
			var l := UiKit.label("", 24)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_pickup_box.add_child(l)
			p = {"n": 0, "label": l, "left": 0.0}
			_pickups[item] = p
		p.n += int(items[item])
		p.left = 2.6
		p.label.text = "+%d %s" % [p.n, Items.name_of(item)]


func _fade_pickups(delta: float) -> void:
	for item: String in _pickups.keys():
		var p: Dictionary = _pickups[item]
		p.left -= delta
		p.label.modulate.a = clampf(p.left * 2.0, 0.0, 1.0)
		if p.left <= 0.0:
			p.label.queue_free()
			_pickups.erase(item)
