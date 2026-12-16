class_name Hud
extends CanvasLayer
## Everything drawn over the game, plus the shop and the fish log.

var world: World
var _root := Control.new()
var _money: Label
var _bag: Label
var _feed := VBoxContainer.new()
var _prompt: Label
var _note: Label
var _note_left := 0.0
var _gauges := Gauges.new()
var _fade := ColorRect.new()
var _fade_text: Label
var _blood := 0.0
var _card: PanelContainer
var _card_left := 0.0
var _panel := Control.new()
var _panel_kind := ""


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

	var left := VBoxContainer.new()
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
	_note = _centered(UiKit.label("", 30, UiKit.GOLD), 0.3)

	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	_root.add_child(_panel)

	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(0.01, 0.02, 0.06, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)
	_fade_text = _centered(UiKit.label("", 40, UiKit.CORAL), 0.45)

	Save.changed.connect(_refresh)
	world.shoal.caught.connect(_on_caught)
	world.shoal.stolen_from_me.connect(func() -> void: note("Something took it", 3.5))
	world.shoal.followed.connect(func() -> void: note("Something is coming up after your fish", 3.0))
	world.shoal.someone_caught.connect(func(who: String, s: int, w: float) -> void:
		feed("%s caught a %s, %s" % [who, FishDB.get_species(s).name, kilos(w)]))
	world.shoal.someone_robbed.connect(func(who: String) -> void: feed("Something ate %s's fish" % who, UiKit.CORAL))
	world.beds.taken_by_me.connect(func() -> void:
		world.me.haul += 1
		Sfx.play("coin", -8.0, 0.7))
	world.blacked_out.connect(func(reason: String) -> void:
		close_panel()
		_fade_text.text = reason
		create_tween().tween_property(_fade, "color:a", 1.0, 0.8))
	world.back_on_pier.connect(func() -> void:
		_fade_text.text = ""
		create_tween().tween_property(_fade, "color:a", 0.0, 1.0))


func _centered(l: Label, at: float) -> Label:
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.anchor_top = at
	l.anchor_bottom = at
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	return l


static func kilos(w: float) -> String:
	return "%.1f kg" % w if w >= 1.0 else "%d g" % roundi(w * 1000.0)


func begin() -> void:
	_root.visible = true
	_fade.color.a = 0.0
	_fade_text.text = ""
	UiKit.clear(_feed)
	world.me.angler.message.connect(func(t: String) -> void: note(t, 1.8))
	world.me.surfaced.connect(_on_surfaced)
	_refresh()
	if Save.log_book.is_empty():
		note("Hold left mouse to cast. Click when the float goes under", 7.0)


func finish() -> void:
	close_panel()
	_root.visible = false


func note(text: String, seconds := 2.0) -> void:
	_note.text = text
	_note_left = seconds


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
	_bag.text = "" if Save.bag.is_empty() else "%d fish, $%d" % [Save.bag.size(), Save.bag_value()]
	if _panel_kind == "shop":
		_shop()


func _on_surfaced(haul: int) -> void:
	if haul > 0:
		Save.change_bait(haul)
		note("%d glow bait brought up" % haul)
		Sfx.play("coin", -6.0)


func _on_caught(species: int, weight: float) -> void:
	var first := Save.add_fish(species, weight)
	Sfx.play("jingle", -4.0, 1.12 if first else 1.0)
	_show_card(species, weight, first)


func _show_card(species: int, weight: float, first: bool) -> void:
	if _card != null:
		_card.queue_free()
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UiKit.box(UiKit.PAPER, UiKit.INK, 16))
	var col := VBoxContainer.new()
	_card.add_child(col)
	col.add_child(portrait(species, Vector2(260, 130), true))
	var title := UiKit.label(FishDB.get_species(species).name, 32, UiKit.INK, false)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var line := "%s   $%d" % [kilos(weight), FishDB.value_of(species, weight)]
	if first:
		line += "   New!"
	var sub := UiKit.label(line, 22, UiKit.SEA.darkened(0.3), false)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_bottom = -90
	_root.add_child(_card)
	_card_left = 3.2


## A little 3D picture of a fish.
func portrait(species: int, size: Vector2, spin := false, known := true) -> Control:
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
	mi.material_override = mat
	mi.rotation.y = PI / 2 + 0.35
	vp.add_child(mi)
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


func _process(delta: float) -> void:
	if not _root.visible or world.me == null:
		return
	_note_left -= delta
	_note.modulate.a = clampf(_note_left * 2.0, 0.0, 1.0)
	if _card != null:
		_card_left -= delta
		_card.modulate.a = clampf(_card_left * 3.0, 0.0, 1.0)
		if _card_left <= 0.0:
			_card.queue_free()
			_card = null
	_prompts()
	_gauges.queue_redraw()
	var me := world.me
	var near := 1.0 - clampf((world.lurker.net_head.distance_to(me.global_position) - 8.0) / 22.0, 0.0, 1.0) if me.under else 0.0
	var air := 1.0 - clampf(me.oxygen / (Save.tank_seconds() * 0.3), 0.0, 1.0) if me.under else 0.0
	var fear := maxf(near, air)
	if me.angler.followed:
		fear = 1.0
	Sfx.ambience(me.depth, fear, delta)


func _prompts() -> void:
	var me := world.me
	_prompt.text = ""
	if _panel_kind:
		if Controls.menu_open and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("log")):
			close_panel()
		return
	if Controls.menu_open or me.frozen:
		return
	if Controls.tapped("log"):
		_log()
		return
	var plant := world.beds.nearest_ready(me.eye())
	if plant >= 0:
		_prompt.text = "E  Take glow bait"
		if Controls.tapped("interact"):
			world.beds.request_take.rpc_id(1, plant)
	elif not me.swimming and me.global_position.distance_to(world.scenery.shop_spot) < 3.2:
		_prompt.text = "E  Shop"
		if Controls.tapped("interact"):
			_shop()
	elif me.near_ladder() and not me.climbing:
		_prompt.text = "W  Climb"


func _input(event: InputEvent) -> void:
	if _panel_kind and event.is_action_pressed("menu"):
		close_panel()
		get_viewport().set_input_as_handled()


func close_panel() -> void:
	if _panel_kind.is_empty():
		return
	_panel_kind = ""
	_panel.visible = false
	UiKit.clear(_panel)
	Controls.set_menu_open(false)


func _open_panel(kind: String, width: int) -> VBoxContainer:
	UiKit.clear(_panel)
	_panel_kind = kind
	_panel.visible = true
	Controls.set_menu_open(true)
	return UiKit.card(_panel, width)


func _shop() -> void:
	var col := _open_panel("shop", 540)
	var top := UiKit.row(col)
	var title := UiKit.label("Shop", 40, UiKit.INK, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UiKit.label("$%d" % Save.money, 36, UiKit.SEA.darkened(0.3), false))
	var sell := UiKit.button("Sell %d fish for $%d" % [Save.bag.size(), Save.bag_value()] if Save.bag.size() else "No fish to sell", UiKit.CORAL)
	sell.disabled = Save.bag.is_empty()
	sell.pressed.connect(func() -> void:
		Save.sell_all()
		Sfx.play("coin"))
	col.add_child(sell)
	_upgrade(col, "Line", "%d m", Save.LINES, Save.LINE_COSTS, Save.line_level, Save.buy_line)
	_upgrade(col, "Air tank", "%d s", Save.TANKS, Save.TANK_COSTS, Save.tank_level, Save.buy_tank)
	var done := UiKit.button("Close", Color("8a6a5c"))
	done.pressed.connect(close_panel)
	col.add_child(done)


func _upgrade(col: VBoxContainer, what: String, unit: String, sizes: Array, costs: Array, level: int, buy: Callable) -> void:
	var r := UiKit.row(col)
	var text := "%s  %s" % [what, unit % sizes[level]]
	var more := level + 1 < sizes.size()
	if more:
		text += " to %s" % (unit % sizes[level + 1])
	var l := UiKit.label(text, 24, UiKit.INK, false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(l)
	var b := UiKit.button("$%d" % costs[level + 1] if more else "Best one")
	b.custom_minimum_size.x = 130
	b.disabled = not more or Save.money < costs[level + 1]
	b.pressed.connect(func() -> void:
		if buy.call():
			Sfx.play("jingle", -8.0))
	r.add_child(b)


func _log() -> void:
	var col := _open_panel("log", 640)
	col.add_child(UiKit.label("Fish log", 40, UiKit.INK, false))
	for i in FishDB.LIST.size():
		var s := FishDB.get_species(i)
		var seen: Dictionary = Save.log_book.get(str(i), {})
		var r := UiKit.row(col)
		r.add_child(portrait(i, Vector2(110, 56), false, not seen.is_empty()))
		var l := UiKit.label(s.name if seen else "???", 26, UiKit.INK, false)
		l.custom_minimum_size.x = 180
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r.add_child(l)
		var where := "%d to %d m" % [s.depth.x, s.depth.y]
		if s.glow:
			where += ", glow bait"
		if seen:
			where += "\n%d caught, best %s" % [seen.count, kilos(seen.best)]
		r.add_child(UiKit.label(where, 18, UiKit.INK.lightened(0.15), false))
	var done := UiKit.button("Close", Color("8a6a5c"))
	done.pressed.connect(close_panel)
	col.add_child(done)
