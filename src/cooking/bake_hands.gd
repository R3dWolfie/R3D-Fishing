class_name BakeHands
extends Node3D
## The oven's door and hearth, the mill's stone, the bowl's spoon and a cake on a table, all by paw.

## A quick click adds what you hold. Keep holding and it turns into turning.
const TAP := 0.24
const SEND_EVERY := 0.165

var cooking: KitchenHands
var _turning := 0
var _phase := Vector2(0.0, -31.0)
var _sent := -10.0
var _send := false
var _press := 0
var _press_at := 0.0
var _press_item := ""
var _guide := 0
var _ghost_check := 0.0
var _ghost_key := ""
var _ghosts := Node3D.new()
var _ghost_mat := StandardMaterial3D.new()


func _ready() -> void:
	_ghosts.top_level = true
	add_child(_ghosts)
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.vertex_color_use_as_albedo = true
	_ghost_mat.albedo_color = Color(1.0, 0.95, 0.86, 0.42)


## The same clock the host measures hands by.
static func _now() -> float:
	return Clock.now


func pause() -> void:
	_turning = 0
	_press = 0


func mouse(motion: Vector2) -> bool:
	if _turning == 0 or not Controls.held("reel") or cooking.hands.player.frozen:
		return false
	var next := (_phase + motion).limit_length(55.0)
	if next.length() > 9.0:
		_phase = next
		_send = true
	return true


## Every frame something is aimed at, before use().
func look(p: Base.Piece, delta: float) -> void:
	if p == null or p.id != _turning:
		_turning = 0
	if p == null or p.id != _press:
		_press = 0
	if p != null and p.kind == "mixing_bowl":
		_guide = p.id
	_ghosts.visible = not Controls.clean
	_ghost_check -= delta
	if _ghost_check <= 0.0:
		_ghost_check = 0.4
		_guide_ghosts(cooking.hands.player.world.base)


func use(p: Base.Piece, lane: String, item: String, left: bool, take: bool, kitchen: Kitchen) -> void:
	match p.kind:
		"oven":
			_oven(p, lane, item, left, take, kitchen)
		"flour_mill":
			_mill(p, item, left, take, kitchen)
		"mixing_bowl":
			_bowl(p, item, left, take, kitchen)
		SparkMill.KIND:
			SparkMill.use(self, p, item, left, take, kitchen)


func _oven(p: Base.Piece, lane: String, item: String, left: bool, take: bool, kitchen: Kitchen) -> void:
	var hands := cooking.hands
	var lit := KitchenRules.lit(p)
	var tin: Dictionary = p.data.get("tin", {})
	# Looking at the dome: fuel goes to the fire, anything else means the door.
	if lane == "hearth" or (lane != "oven" and Cookbook.FUEL.has(item)):
		hands.prompt = "A warm fire" if lit else "The oven is cold"
		hands.keys = "LMB  Add fuel" if Cookbook.FUEL.has(item) else "Hold wood or charcoal"
		if left and Cookbook.FUEL.has(item):
			kitchen.exchange(p, "fuel", "hearth", item)
		elif not Cookbook.FUEL.has(item):
			TidyHands.fetch(hands, Cookbook.FUEL.keys(), take)
		return
	if tin.is_empty():
		var bake: String = Items.LIST.get(item, {}).get("tin", "")
		hands.prompt = "The oven is empty" if lit else "The oven is cold and empty"
		hands.keys = "LMB  Put in the %s" % Items.name_of(item).to_lower() if not bake.is_empty() else "Fill a tin at a mixing bowl"
		if not lit:
			hands.keys += "    Wood or charcoal for the fire"
		if left and not bake.is_empty():
			kitchen.exchange(p, "load", "oven", item)
		return
	var state := BakeRules.word(BakeRules.baked(p))
	if not lit:
		state += ", the fire is out"
	var out := BakeRules.output(p)
	var name: String = Baking.spec(tin.bake).name
	if out.is_empty():
		hands.prompt = "%s  ·  %s" % [name, state]
		hands.keys = "" if lit else "Feed the fire below the door"
		return
	hands.prompt = "E  Take out the %s" % name.to_lower()
	hands.keys = state
	if take:
		kitchen.exchange(p, "take", "oven", out)


func _mill(p: Base.Piece, item: String, left: bool, take: bool, kitchen: Kitchen) -> void:
	var hands := cooking.hands
	var m := BakeRules.mill(p)
	var wheat := int(m.get("wheat", 0))
	var flour := int(m.get("flour", 0))
	var can_pour := item == "wheat" and wheat < BakeRules.HOPPER
	var can_turn := wheat > 0 and flour < BakeRules.SACK
	if flour > 0:
		hands.prompt = "E  Take %d flour" % flour
	else:
		hands.prompt = "Hand mill" if wheat == 0 else "Wheat in the mill"
	var keys := PackedStringArray()
	if can_pour:
		keys.append("LMB  Pour in wheat")
	if can_turn:
		keys.append("Hold LMB and circle to grind")
	elif flour >= BakeRules.SACK:
		keys.append("The sack is full")
	elif not can_pour and wheat == 0:
		keys.append("Hold wheat to pour it in")
	hands.keys = "    ".join(keys)
	if wheat == 0 and flour == 0 and not can_pour:
		TidyHands.fetch(hands, ["wheat"], take, BakeRules.HOPPER)        # out of the pack or a chest close by
	if take and flour > 0:
		kitchen.exchange(p, "take", "mill", Baking.FLOUR)
		return
	_add_or_turn(p, "mill", "grind", item, can_pour, can_turn, left, kitchen)


func _bowl(p: Base.Piece, item: String, left: bool, take: bool, kitchen: Kitchen) -> void:
	var hands := cooking.hands
	var b := BakeRules.bowl(p)
	var food: Array = b.get("food", [])
	if Controls.tapped("pick_piece"):
		var known: Array = Baking.BAKES.keys().filter(func(key: String) -> bool: return Baking.known(key)) + OwnBook.from(["oven"])
		if known.is_empty():
			hands._say("Bake something to learn its recipe")
		else:
			kitchen.work(p, "bcard", "bowl", 0.0, known[(known.find(p.data.get("card", "")) + 1) % known.size()])
			_ghost_check = 0.0
		return
	if BakeRules.mixed(b):
		var tin := BakeRules.bowl_output(p)
		hands.prompt = "E  Take the %s" % Items.name_of(tin).to_lower()
		hands.keys = "RMB  Recipe card"
		_turning = 0
		if take:
			kitchen.exchange(p, "take", "bowl", tin)
		return
	var can_add := Baking.bowl_food(item) and food.size() < BakeRules.MIX_LIMIT
	var can_turn := not food.is_empty()
	var card: String = p.data.get("card", "")
	if food.is_empty():
		hands.prompt = "Mixing bowl" if Baking.spec(card).is_empty() else "Mixing bowl  ·  %s card" % Baking.spec(card).name
		var found := Baking.BAKES.keys().filter(func(key: String) -> bool: return Baking.known(key)).size()
		if found > 0:
			hands.prompt += "\n%d of %d bakes found" % [found, Baking.BAKES.size()]
	else:
		var bake := Baking.pick(food)
		hands.prompt = "%s, in a %s" % [Baking.spec(bake).name, Baking.TIN_NAMES[Baking.spec(bake).tin]]
	var keys := PackedStringArray()
	if can_add:
		keys.append("LMB  Add %s" % Cookbook.name_of(item).to_lower())
	if can_turn:
		var more := BakeRules.MIX_TURNS - int(b.get("turns", 0))
		keys.append("Hold LMB and circle to mix" + ("" if more == BakeRules.MIX_TURNS else ", %d more" % more))
	elif not can_add:
		keys.append("Hold flour, an egg or other food")
	keys.append("RMB  Recipe card")
	hands.keys = "    ".join(keys)
	_add_or_turn(p, "bowl", "mix", item, can_add, can_turn, left, kitchen)


## A short click adds what's in the paw, holding the button turns the stone or the spoon.
func _add_or_turn(p: Base.Piece, lane: String, action: String, item: String, can_add: bool, can_turn: bool, left: bool, kitchen: Kitchen) -> void:
	if left and can_add:
		if not can_turn:
			kitchen.exchange(p, "load", lane, item)
			return
		_press = p.id
		_press_item = item
		_press_at = _now()
	if _press == p.id:
		if not Controls.held("reel"):
			_press = 0
			if can_add and item == _press_item:
				kitchen.exchange(p, "load", lane, item)
			return
		if _now() - _press_at < TAP:
			return
		_press = 0
	if can_turn and Controls.held("reel"):
		if _turning != p.id:
			_phase = Vector2(0.0, -31.0)
			_sent = _now() - 1.0
			_turning = p.id
			_send = true
		if _send and _now() - _sent > SEND_EVERY:
			_sent = _now()
			_send = false
			kitchen.work(p, action, lane, _phase.angle())
	else:
		_turning = 0


func cake(p: Base.Piece, spot: int, whole: String, take: bool, kitchen: Kitchen) -> bool:
	var hands := cooking.hands
	var left: int = p.data.get("slices", {}).get(spot, Baking.SLICES)
	hands.prompt = "E  Take a slice of %s" % Items.name_of(whole).to_lower()
	hands.keys = "%s    %d of %d slices left" % ["★".repeat(Items.LIST[whole].stars), left, Baking.SLICES]
	if take:
		kitchen.exchange(p, "slice", "table", whole, spot)
	return true


## Faint shapes over the bowl for the card's ingredients you have with you.
func _guide_ghosts(base: Base) -> void:
	var bowl: Base.Piece = base.pieces.get(_guide)
	var bake := ""
	var have: Array[String] = []
	if bowl != null and bowl.kind == "mixing_bowl" and bowl.pos.distance_to(cooking.hands.player.global_position) < 6.0:
		bake = bowl.data.get("card", "")
		if (Baking.known(bake) or OwnDish.pages.has(bake)) and not Baking.spec(bake).is_empty() and BakeRules.bowl(bowl).get("food", []).is_empty():
			for id: String in Baking.spec(bake).needs:
				var got := not Save.bag.is_empty() if id == Baking.ANY_FISH else Save.count(id) > 0
				if got:
					have.append(id)
	var key := "%s:%d:%s" % [bake, bowl.node.get_instance_id() if bowl != null else 0, str(have)]
	if _ghost_key == key:
		return
	_ghost_key = key
	for child: Node in _ghosts.get_children():
		child.queue_free()
	if bowl == null or have.is_empty():
		return
	_ghosts.global_transform = bowl.node.global_transform
	for i in have.size():
		var m := MeshInstance3D.new()
		var id := have[i]
		m.mesh = KitchenLooks.ingredient_mesh("catch:sprat" if id == Baking.ANY_FISH else id)
		var box := m.mesh.get_aabb()
		var size := 0.11 / maxf(box.size.length(), 0.001)
		m.scale = Vector3.ONE * size
		m.position = BakeRules.BOWL + Vector3((i - (have.size() - 1) * 0.5) * 0.15, 0.24, 0.0) - box.get_center() * size
		m.material_override = _ghost_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ghosts.add_child(m)
