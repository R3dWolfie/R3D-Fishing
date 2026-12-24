class_name ShipLooksPage
## The Looks page of the dock window: the ship turning slowly on the left, the choices on the right.

const PREVIEW := Vector2i(300, 262)
const SWATCH := Vector2(24, 26)


static func fill(panel: Panels) -> void:
	var yard: Shipyard = panel.world.shipyard
	var ship: Ship = yard.moored(panel.id)
	if ship == null or ship.berth != Ship.Berth.HELD:
		panel.kind = "dock"
		panel._ship_dock()
		return
	var col := panel._window("Looks", "", ["Ship", "Looks"])
	var both := UiKit.row(col, 16)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = PREVIEW.x
	left.add_theme_constant_override("separation", 6)
	both.add_child(left)
	left.add_child(preview(ship.kind, ship.looks, ship.title, ship.paint, PREVIEW))
	var title := UiKit.label(ship.title, 24, UiKit.INK, false)
	title.custom_minimum_size.x = PREVIEW.x
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(title)
	var note := UiKit.label("Colours are free, without any it's sewn from all sorts of cloth. Other patches take 6 fibre, bunting comes from the sewing table." if ship.kind == Ship.BALLOON else "Colours are free. Patterns take a pot of paint from the workbench, figureheads come from the lathe and the CNC router.", 18, UiKit.INK.lightened(0.15), false)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = PREVIEW.x
	left.add_child(note)
	var list := panel._list(both)
	list.add_theme_constant_override("separation", 4)
	var stock := panel.world.base.stock_near(panel.world.me.global_position)
	for spec: Array in ShipLooks.parts(ship.kind):
		_part(panel, list, ship, spec, stock)
	panel._tell("Changes show on %s straight away" % ship.title)


static func _part(panel: Panels, list: VBoxContainer, ship: Ship, spec: Array, stock: Dictionary) -> void:
	var part: String = spec[0]
	var now := ShipLooks.pick_of(ship.looks, part)
	var head := UiKit.row(list, 8)
	var name := UiKit.label(str(spec[1]), 20, UiKit.INK, false)
	head.add_child(name)
	var picked := UiKit.label(ShipLooks.choice_name(ship.kind, part, now), 18, UiKit.SEA.darkened(0.25), false)
	picked.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(picked)
	var cost := ShipLooks.price(ship.kind, part, 1)
	if part != "figure" and not cost.is_empty():
		panel._costs(head, cost, 18.0)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 3)
	flow.add_theme_constant_override("v_separation", 3)
	list.add_child(flow)
	var count := ShipLooks.choices(ship.kind, part)
	for pick in count:
		var b: Button
		if spec[2] is String:
			b = Button.new()
			b.custom_minimum_size = SWATCH
			var tone := ShipLooks.colour(pick, _built_colour(ship.kind, part))
			for state: String in ["normal", "hover", "pressed", "disabled"]:
				b.add_theme_stylebox_override(state, UiKit.box(tone, UiKit.GOLD if pick == now else UiKit.INK.lightened(0.3), 0))
			b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			if pick == now:
				b.add_theme_stylebox_override("normal", UiKit.box(tone, UiKit.GOLD, 0))
				b.get_theme_stylebox("normal").set_border_width_all(3)
			b.tooltip_text = ShipLooks.choice_name(ship.kind, part, pick)
		else:
			b = UiKit.button(ShipLooks.choice_name(ship.kind, part, pick), UiKit.SEA if pick == now else Color("a08a78"))
			b.add_theme_font_size_override("font_size", 18)
			b.custom_minimum_size.y = 30
			if part == "figure" and pick > 0:
				var item: String = ShipLooks.FIGURE_ITEMS[pick]
				b.icon = panel.icons.texture(item)
				b.expand_icon = false
				b.add_theme_constant_override("icon_max_width", 26)
				b.text = "%s %d" % [b.text, Save.count(item) + stock.get(item, 0)]
		b.accessibility_name = "%s, %s" % [spec[1], ShipLooks.choice_name(ship.kind, part, pick)]
		var price := ShipLooks.price(ship.kind, part, pick)
		b.disabled = pick != now and not _affords(price, stock)
		if pick != now:
			b.pressed.connect(func() -> void: _choose(panel, ship, part, pick))
		flow.add_child(b)


static func _affords(cost: Dictionary, stock: Dictionary) -> bool:
	for item: String in cost:
		if Save.count(item) + stock.get(item, 0) < cost[item]:
			return false
	return true


static func _choose(panel: Panels, ship: Ship, part: String, pick: int) -> void:
	var yard: Shipyard = panel.world.shipyard
	var cost := ShipLooks.price(ship.kind, part, pick)
	var change := {"part": part, "pick": pick}
	if cost.is_empty():
		yard.order(ship.id, "looks", change)
		Sfx.play("pickup", -8.0)
	else:
		panel._try(yard.buy(ship.id, "looks", cost, change))


## What a part looks like before anyone paints it, for the first swatch.
static func _built_colour(kind: String, part: String) -> Color:
	if kind == Ship.HAZELNUT and part in ["hull", "trim", "fins"]:
		return {"hull": HazelnutModel.NUT, "trim": HazelnutModel.CAP, "fins": HazelnutModel.LEAF}[part]
	if kind == Ship.COCONUT and part in ["hull", "trim", "fins", "porthole", "cushions"]:
		return {"hull": CocoModel.HUSK, "trim": CocoModel.PALE, "fins": CocoModel.LEAF, "porthole": CocoModel.COPPER, "cushions": CocoModel.CUSHION}[part]
	if kind == Ship.BALLOON:
		return {"hull": Color("f6ddb0"), "trim": Color("ed8a6d"), "third": Color("f6cb6f"), "basket": BalloonModel.STRAW}.get(part, BalloonModel.CUSHION)
	match part:
		"hull":
			return AcornModel.NUT if kind == Ship.ACORN else WalnutModel.WALNUT
		"trim":
			return AcornModel.CREAM if kind == Ship.ACORN else WalnutModel.RIM
		"flag_main":
			return AcornModel.DOTS
		"flag_trim":
			return AcornModel.CREAM
		"cushions":
			return AcornModel.DOTS
		"porthole":
			return WalnutModel.COPPER
		"fins":
			return WalnutModel.GREEN
	return Color("ddc19a")


## A small picture of a ship with these looks, turning slowly on a round of sea.
static func preview(kind: String, looks: Dictionary, title: String, paint: int, size: Vector2i) -> SubViewportContainer:
	var box := SubViewportContainer.new()
	box.custom_minimum_size = Vector2(size)
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	box.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("cfe9e4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff4e0")
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 32.0
	var acorn := kind == Ship.ACORN
	cam.position = Vector3(0, 3.4, 8.6) if acorn else Vector3(0, 2.3, 5.6)
	cam.look_at_from_position(cam.position, Vector3(0, 1.35 if acorn else 0.75, 0))
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	vp.add_child(sun)
	var water := MeshInstance3D.new()
	var k := MeshKit.new()
	k.rod(Vector3(0, -0.05, 0), Vector3(0, 0.0, 0), 2.9 if acorn else 2.1, 2.9 if acorn else 2.1, 28, Color("7cc4c0"))
	k.rod(Vector3(0, -0.04, 0), Vector3(0, 0.005, 0), 2.6 if acorn else 1.85, 2.6 if acorn else 1.85, 28, Color("8fd0c8"))
	water.mesh = k.commit()
	water.material_override = Scenery.material()
	vp.add_child(water)
	var turn := Node3D.new()
	# A Walnut stands on its lift, so the shell shows.
	turn.position.y = 0.0 if acorn else 0.55
	vp.add_child(turn)
	var model := {}
	if kind == Ship.COCONUT:
		model = CocoModel.dress(turn)
		CocoLooks.still(model)
		turn.scale = Vector3.ONE * 0.40              # it's four times as long as a Hazelnut
		turn.position.y = 0.42
	elif kind == Ship.BALLOON:
		model = BalloonModel.dress(turn)
		turn.scale = Vector3.ONE * 0.226             # the whole of it, up to the crown
		turn.position.y = -0.56
		(model.cloth as MeshInstance3D).set_instance_shader_parameter("heat", 0.0)
		(model.far as MeshInstance3D).hide()
		(model.fixed as MeshInstance3D).visibility_range_end = 0.0
		water.hide()
	else:
		model = AcornModel.dress(turn) if acorn else (HazelnutModel.dress(turn) if kind == Ship.HAZELNUT else WalnutModel.dress(turn))
	var dye := Color(1, 1, 1, 0)
	if paint >= 0 and paint < Items.FLOWERS.size():
		dye = Items.LIST[Items.FLOWERS[paint]].flower
		dye.a = 0.67
	for part: MeshInstance3D in model.paint if model.has("paint") else [model.shell] + model.fins:
		part.set_instance_shader_parameter("paint", dye)
	ShipLooks.wear(model, kind, looks, dye)
	model.label.text = title
	# Seen from the bow and the side first, then round it goes.
	var start := fmod(Time.get_ticks_msec() / 1000.0 * 0.35, TAU)
	turn.rotation.y = start
	box.ready.connect(func() -> void:
		var spin := turn.create_tween().set_loops()
		spin.tween_property(turn, "rotation:y", TAU, 18.0).as_relative())
	return box
