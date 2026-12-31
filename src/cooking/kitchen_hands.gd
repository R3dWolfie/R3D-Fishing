class_name KitchenHands
extends Node3D
## The pan, pot, fire door and card each have their own place to aim.

var hands: Hands
var lane := ""
var using_kitchen := false
var hit := Vector3.ZERO
var _stir_pot := 0
var _drop_pot := 0
var _pot_lane := ""               # which of a stove's pots we're at: another one starts afresh
var _drop_at := 0.0
var _drop_item := ""
var _place := MeshInstance3D.new()
var _spoon := Vector2(0.0, -31.0)
var _sent := -10.0
var _send_phase := false
var _guide := 0
var _ghost_check := 0.0
var _ghost_key := ""
var _ghosts := Node3D.new()
var _ghost_mat: StandardMaterial3D
var baking := BakeHands.new()


func _ready() -> void:
	baking.cooking = self
	add_child(baking)
	_ghosts.top_level = true
	add_child(_ghosts)
	var ring := MeshKit.new()
	Homely._hoop(ring, Vector3.ZERO, 0.214, 0.008, Color("ffe6a9"), Basis.IDENTITY, 24)
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.vertex_color_use_as_albedo = true
	_place.mesh = ring.commit()
	_place.material_override = light
	_place.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place.top_level = true
	_place.hide()
	add_child(_place)
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.vertex_color_use_as_albedo = true
	_ghost_mat.albedo_color = Color(0.88, 1.0, 0.92, 0.43)


func aim(result: Dictionary) -> void:
	lane = result.collider.get_meta("kitchen_lane", "")
	hit = result.position


func pause() -> void:
	baking.pause()
	_stir_pot = 0
	_drop_pot = 0
	_place.hide()
	using_kitchen = false


func mouse(motion: Vector2) -> bool:
	if baking.mouse(motion):
		return true
	if _stir_pot == 0 or not Controls.held("reel") or hands.player.frozen:
		return false
	var next := (_spoon + motion).limit_length(55.0)
	if next.length() > 9.0:
		_spoon = next
		_send_phase = true
	return true


func use(p: Base.Piece, delta: float) -> bool:
	using_kitchen = p != null and (p.kind == "chopping_board" or KitchenRules.is_stove(p.kind) or p.kind in Baking.PIECES)
	baking.look(p, delta)
	_place.hide()
	_ghosts.visible = not Controls.clean
	var who := hands.player
	if who.held in ["brush", "bucket"] and not Controls.tapped("interact"):
		pause()
		return false
	var kitchen := who.world.base.kitchen
	_ghost_check -= delta
	if _ghost_check <= 0.0:
		_ghost_check = 0.4
		_guide_ghosts(kitchen)
	if p == null or who.swimming or not KitchenRules.is_stove(p.kind) or not KitchenRules.is_pot(lane) or _pot_lane != lane:
		_pot_lane = lane
		_stir_pot = 0
		_drop_pot = 0
	if p == null or who.swimming or who.building():
		return false
	var item := who.held_item
	var raw := _raw(item)
	var left := Controls.tapped("reel")
	var take := Controls.tapped("interact")
	if p.kind in ElectricData.KINDS and baking.electric.use(p, lane, item, left, take, kitchen):
		if p.kind != ElectricData.STOVE or not Controls.tapped("pick_piece"):
			return true                 # its R turns the recipe card like any stove's
	if p.kind in Baking.PIECES:
		baking.use(p, lane, item, left, take, kitchen)
		return true
	if p.kind == "chopping_board":
		_board(p, item, left, take, kitchen)
		return true
	if KitchenRules.is_stove(p.kind):
		if Controls.tapped("pick_piece"):
			var known: Array = Cookbook.on_stove().filter(func(key: String) -> bool: return Save.kitchen_learned.has(key)) + OwnBook.from(["pan", "pot"])
			if known.is_empty():
				hands._say("Cook something to learn its recipe")
			else:
				var next: String = known[(known.find(p.data.get("card", "")) + 1) % known.size()]
				kitchen.work(p, "card", lane if not lane.is_empty() else "fire", 0.0, next)
				_guide = p.id
				_ghost_check = 0.0
			return true
		match lane:
			"fire", "":
				hands.prompt = "A warm fire" if KitchenRules.lit(p) else "The stove is cold"
				hands.keys = "LMB  Add fuel    RMB  Recipe card" if Cookbook.FUEL.has(item) else "Hold wood or charcoal    RMB  Recipe card"
				if left and Cookbook.FUEL.has(item):
					kitchen.exchange(p, "fuel", "fire", item)
				elif not Cookbook.FUEL.has(item):
					TidyHands.fetch(hands, Cookbook.FUEL.keys(), take)       # out of the pack or a chest close by
			"card":
				var card: String = p.data.get("card", "")
				var goes_in := OwnDish.made_of(card) if OwnDish.pages.has(card) else (CafeMenu.needs_text(card) if Cookbook.DISHES.has(card) else "")
				hands.prompt = "The recipe of what you cook hangs here"
				if goes_in or Cookbook.DISHES.has(card):
					hands.prompt = p.parts.card_text.text.get_slice("\n", 0) + ": " + (goes_in if goes_in else "whatever you have")
				hands.keys = "RMB  Next known recipe    E  Cookbook"
				_guide = p.id
				if take:
					kitchen.own.open_at(hands, p)
			"pan", "pot", "pan2", "pot2":
				_vessel(p, item, raw, left, take, kitchen)
		return true
	if p.kind in Cookbook.SURFACES:
		return _table(p, item, left, take, kitchen)
	return false


func _raw(item: String) -> String:
	return Items.LIST.get(item, {}).get("ingredient", item)


func _board(p: Base.Piece, item: String, left: bool, take: bool, kitchen: Kitchen) -> void:
	var b: Dictionary = p.data.get("board", {})
	if b.is_empty():
		hands.prompt = "Chopping board"
		var can_chop := Cookbook.fresh(item) and Items.LIST.has(Cookbook.chopped(item))
		hands.keys = "LMB  Put down %s" % Cookbook.name_of(item).to_lower() if can_chop else "Hold an ingredient"
		if left and can_chop:
			kitchen.exchange(p, "load", "board", item)
	else:
		var ready := int(b.cuts) == KitchenRules.CUTS
		var out := KitchenRules.board_output(p)
		var scoop := ready and item == Cookbook.PREP_PAN
		hands.prompt = "E  Slide into prep pan" if scoop else "E  Take %s" % Cookbook.name_of(out).to_lower()
		hands.keys = "" if ready else "HIT  Chop"
		if take:
			kitchen.exchange(p, "scoop" if scoop else "take", "board", out)
		elif Controls.tapped("hit") and not ready:
			kitchen.work(p, "chop", "board")


func _table(p: Base.Piece, item: String, left: bool, take: bool, kitchen: Kitchen) -> bool:
	var at := hit
	var spots := KitchenRules.spots(p)
	var eye := hands.player.eye()
	var ray := hit - eye
	if not spots.is_empty() and absf(ray.y) > 0.02:
		var y := p.pos.y + spots[0].y
		at = eye + ray * clampf((y - eye.y) / ray.y, 0.76, 1.65)
	var spot := KitchenRules.spot_near(p, at)
	var plates: Dictionary = p.data.get("plates", {})
	if spot >= 0 and plates.has(spot):
		var food: String = plates[spot]
		if Baking.whole(food):
			return baking.cake(p, spot, food, take, kitchen)
		hands.prompt = "E  Eat %s" % Cookbook.name_of(food).to_lower()
		if Drinks.is_cup(food):
			hands.prompt = "E  Drink the %s" % Items.name_of(food).to_lower()
		hands.keys = "★".repeat(Items.LIST[food].stars)
		if take:
			kitchen.exchange(p, "eat", "table", food, spot)
		return true
	if not Cookbook.serving(item):
		return false
	spot = KitchenRules.spot_near(p, at, true)
	if spot < 0:
		hands.prompt = "Clear a place at the table"
		return true
	if not Controls.clean:
		_place.global_position = p.node.to_global(spots[spot] + Vector3.UP * 0.007)
		_place.show()
	hands.keys = "LMB  Set down %s" % Cookbook.name_of(item).to_lower()
	if left:
		kitchen.exchange(p, "serve", "table", item, spot)
	return true


func _vessel(p: Base.Piece, item: String, raw: String, left: bool, take: bool, kitchen: Kitchen) -> void:
	var v := KitchenRules.get_vessel(p, lane)
	var age := KitchenRules.age(p, v)
	var pan := KitchenRules.is_pan(lane)
	var label := "Pan" if pan else "Pot"
	var meal := KitchenRules.output(p, lane)
	var lit := KitchenRules.lit(p)
	var can_add := Cookbook.fresh(raw) and KitchenRules.can_add(p, lane)
	hands.keys = "RMB  Recipe card"
	if not meal.is_empty():
		hands.prompt = "E  Take %s" % Cookbook.name_of(meal).to_lower()
		if KitchenRules.dark(lane, v, age):
			hands.keys = "A bit dark    " + hands.keys
		if take:
			kitchen.exchange(p, "take", lane, meal)
		_stir_pot = 0
		_drop_pot = 0
		return
	var stir := not pan and lit and not v.is_empty()
	if v.is_empty():
		hands.prompt = "Empty %s" % label.to_lower()
	elif not lit:
		hands.prompt = "%s is cold" % label if p.kind != ElectricData.STOVE else ("The stove is switched off" if p.data.get("off", false) else ElectricHands.cold(kitchen, p, label))
	elif pan:
		if v.has("flip_heat"):
			hands.prompt = "Sizzling on the other side"
		elif age >= KitchenRules.GOLD:
			hands.prompt = "A bit dark" if age > KitchenRules.PAN_DARK else "Golden at the edges"
		else:
			hands.prompt = "Sizzling"
	else:
		hands.prompt = "Starting to catch" if KitchenRules.dark(lane, v, age) else "Simmering"
	if can_add:
		hands.keys = "LMB  Add %s    " % Cookbook.name_of(item).to_lower() + hands.keys
		if left:
			if pan:
				kitchen.exchange(p, "load", lane, item)
				return
			_drop_pot = p.id
			_drop_item = item
			_drop_at = Clock.now
	elif pan and lit and not v.is_empty() and not v.has("flip_heat"):
		hands.keys = "LMB  Flip    " + hands.keys
		if left:
			kitchen.work(p, "flip", lane)
	elif stir:
		hands.keys = "LMB  Hold and circle to stir    " + hands.keys
	if _drop_pot == p.id:
		if not Controls.held("reel"):
			_drop_pot = 0
			if can_add and item == _drop_item:
				kitchen.exchange(p, "load", lane, item)
		elif not stir or Clock.now - _drop_at < 0.24:
			return
		else:
			_drop_pot = 0
	if stir and Controls.held("reel"):
		_stir(p, kitchen)
	else:
		_stir_pot = 0


func _stir(p: Base.Piece, kitchen: Kitchen) -> void:
	if _stir_pot != p.id:
		_spoon = Vector2(0.0, -31.0)
		_sent = Clock.now - 1.0
		_stir_pot = p.id
		_send_phase = true
	if _send_phase and Clock.now - _sent > 0.165:
		_sent = Clock.now
		_send_phase = false
		kitchen.work(p, "stir", lane, _spoon.angle())


func _guide_ghosts(kitchen: Kitchen) -> void:
	var stove: Base.Piece = kitchen.stoves.get(_guide)
	var board: Base.Piece
	var dish := ""
	var have: Array[String] = []
	if stove != null and stove.pos.distance_to(hands.player.global_position) < 6.0:
		dish = stove.data.get("card", "")
		if Save.kitchen_learned.has(dish) or OwnDish.pages.has(dish):
			var best := 4.5
			for p: Base.Piece in kitchen.boards.values():
				var d := stove.pos.distance_to(p.pos)
				if d < best:
					best = d
					board = p
			if board != null:
				for id: String in Cookbook.row(dish)[2]:
					if Save.count(Cookbook.pack_id(id)) > 0 or Save.count(Cookbook.chopped(id)) > 0:
						have.append(id)
	var key := "%s:%d:%s" % [dish, board.node.get_instance_id() if board != null else 0, str(have)]
	if _ghost_key == key:
		return
	_ghost_key = key
	for child: Node in _ghosts.get_children():
		child.queue_free()
	if board == null:
		return
	_ghosts.global_transform = board.node.global_transform
	for i in have.size():
		var m := MeshInstance3D.new()
		m.mesh = KitchenLooks.ingredient_mesh(have[i])
		var box := m.mesh.get_aabb()
		var size := 0.12 / maxf(box.size.length(), 0.001)
		m.scale = Vector3.ONE * size
		m.position = Vector3((i - (have.size() - 1) * 0.5) * 0.19, 0.22, -0.126) - box.get_center() * size
		m.material_override = _ghost_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ghosts.add_child(m)
