class_name GardenHands
extends Node3D
## One aiming ring per player, and one working hand while the host answers.

const HOLD_START := 0.32           # seconds a key stays down before it works the whole bed
const STEP_GAP := 0.2              # seconds between places, after the host answers
const SWEEPS := {"pick": "interact", "plant": "reel", "hoe": "reel"}

var hands: Hands
var slot := 0
var shell := false                # looking at a greenhouse's glass or door, not its beds
var _bed := 0
var _serial := 0
var _pending := {}
var _telling := []               # the bed that just said what may come up in it, and its places
var _told_at := []
var _ring := MeshInstance3D.new()
var _hold_ring := HoldRing.new()
## Holding E or LMB on a bed: which bed, for how long, what it does, and how far it got.
var _sweep := ""
var _sweep_bed := 0
var _sweep_item := ""
var _sweep_for := 0.0
var _sweep_done := 0
var _sweep_last := 0
var _sweep_skip := {}
var _gap := 0.0
var _stock_wait := 0.0
var _stock_receipt := 0


func _physics_process(delta: float) -> void:
	_gap -= delta
	_stock_wait -= delta
	if not _sweep.is_empty() and not Controls.held(SWEEPS[_sweep]):
		_sweep = ""
	if _sweep.is_empty() or _sweep_for < HOLD_START:
		_hold_ring.show_value(-1.0)


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_hold_ring.hide()
	layer.add_child(_hold_ring)
	var k := Soft.new()
	k.ring(Vector3.ZERO, Vector2(0.195, 0.177), 0.011, Color("ffdda1"), Basis.IDENTITY, 0.46)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.80, 0.49, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.mesh = k.commit()
	_ring.material_override = mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.hide()
	add_child(_ring)


func unpoint() -> void:
	_ring.hide()
	_hold_ring.show_value(-1.0)


func place_for(p: Base.Piece) -> int:
	return slot if _bed == p.id else 0


func aim(p: Base.Piece, hit: Dictionary) -> void:
	_bed = p.id
	shell = false
	var body: CollisionObject3D = hit.collider
	if body.has_meta("garden_pick"):
		var shape := body.shape_owner_get_owner(body.shape_find_owner(hit.shape))
		slot = shape.get_meta("plot")
		return
	if p.kind == Greenhouse.KIND and not body.has_meta("greenhouse_bed"):
		shell = true
		return
	aim_at(p, hit.position)


## The place nearest to a spot on the bed.
func aim_at(p: Base.Piece, at: Vector3) -> void:
	_bed = p.id
	shell = false
	var eye := hands.player.eye()
	var ray := at - eye
	if absf(ray.y) > 0.01 and p.kind != GrowShelf.KIND and p.kind != FieldData.ROW:
		at = eye + ray * clampf((p.pos.y + Garden.center(0, p.kind).y - eye.y) / ray.y, 0.8, 1.14)
	slot = Garden.nearest(p, at)


func use(p: Base.Piece, go: bool) -> void:
	var who := hands.player
	var item := who.held_item
	if p.kind == "compost_bin":
		Compost.use(self, p, go)
		return

	if p.kind == Greenhouse.KIND and shell and _bed == p.id:
		_door(p, go)
		return
	if _working(p):
		return
	var i := place_for(p)
	_ring.global_transform = Transform3D(Basis(Vector3.UP, p.yaw), Garden.at(p, i) + Vector3.UP * 0.044)
	_ring.visible = not Controls.clean
	var d := p.data
	var plot: Dictionary = d.plots[i]
	var crop := Garden.crop_of(item)
	var is_empty: bool = not plot.has("crop")
	var loose: bool = is_empty and not plot.get("firm", false) and not plot.get("weed", false)
	var tool := who.held if item.is_empty() else ""
	var base := who.world.base
	var wet := base.is_wet(p.pos + Garden.WET_OFFSET)
	var line := BedWords.line(base, p, i)
	var keys := PackedStringArray()
	if not OwnGarden.wants_name(plot.get("crop")) and _tells(p, i):
		line += ". By morning something new may stand beside it"
	var ripe := _left(p, "pick", "")
	var action := ""
	var paid := ""
	# What E does.
	var picks := _can(p, i, "pick", "")
	if plot.get("weed", false):
		keys.append("E  Pull weed")
		if go:
			collect(p, i, "weed", {"weed": 1})
	elif OwnGarden.ripe(plot) and OwnGarden.wants_name(plot.get("crop")):
		keys.append("E  Pick a name for it")
		if go:
			base.own_plants.open(hands, plot.crop)
			return
	elif picks:
		var cuts := int(Items.CROPS[plot.crop].get("cuts", 0)) - int(plot.get("picked", 0)) - 1
		keys.append("E  Pick" if cuts <= 0 else "E  Cut, it grows back")
		if go:
			collect(p, i, "pick", Garden.loot(plot))
	# What's in the hand.
	if tool == "axe" and plot.has("giant"):
		action = "chop"
		keys.append("HIT  Chop")
	elif plot.has("giant"):
		line += ". It takes an axe"
	elif tool == "can" and not wet:
		if who.can_salt and who.can_water > 0:
			line = "Plants need fresh water, from a rain barrel"
		elif who.can_water > 0 and d.moisture < 0.99:
			action = "water"
			if BedWords.drinks(p):
				keys.append("LMB  Water")
		elif who.can_water == 0:
			line = "Your can is empty. Fill it at a rain barrel"
	elif tool == "hoe" and is_empty and plot.get("firm", false):
		action = "hoe"
		line = "Firm earth"
		keys.append("LMB  Loosen")
	elif item == "compost" and (not wet or SeaCrops.tended(p)):
		if d.rich < Garden.RICH_HARVESTS:
			action = "feed"
			paid = item
			keys.append("LMB  Add compost")
		elif not picks:
			line = "The earth is rich already"
	elif loose and not crop.is_empty() and Save.count(item) > 0:
		var why := Garden.can_plant(base, p, Items.CROPS.get(crop, {}))
		if why.is_empty():
			action = "plant"
			paid = item
			keys.append("LMB  Plant %s" % Items.name_of(item).to_lower())
			var warning := (Greenhouse.note(base, p, crop) + SeaCrops.note(base, p, crop)).strip_edges()
			line = warning if warning else line
		else:
			line = why
	if loose and tool != "hammer" and Controls.tapped("pick_piece") and not item.is_empty():
		hands.wants_panel.emit("planter", p.id)
		return
	if loose and action != "plant":
		keys.append("E  Seeds")
		if go:
			hands.wants_panel.emit("planter", p.id)
	# A whole bed at once: hold the key after the first click.
	var sweep := "plant" if not crop.is_empty() and Save.count(item) > 0 else ("hoe" if tool == "hoe" else "")
	var more := _left(p, sweep, item) if not sweep.is_empty() else 0
	if more >= 2 or more >= 1 and action != sweep:
		keys.append("Hold LMB  %s" % ("All free places" if sweep == "plant" else "Whole bed"))
	if picks and ripe >= 2:
		keys.append("Hold E  Whole bed")
	if Controls.tapped("hit" if action == "chop" else "reel"):
		if not action.is_empty():
			order(p, i, action, paid)
		elif Items.LIST.get(item, {}).has("food"):
			who.eat_held()                 # the key line says so, also right beside a bed
		if more >= 1 and (action.is_empty() or action == sweep):
			_begin(p, sweep, item, i)
	if go and picks:
		_begin(p, "pick", "", i)
	hands.prompt = line + ("\n" + "    ".join(keys) if not keys.is_empty() else "")


## Two that go together say so the first three times one looks at such a bed, never again.
func _tells(p: Base.Piece, i: int) -> bool:
	var now := [p.id, Clock.day()]
	if _telling == now:
		return i in _told_at
	if not hands.player.world.base.own_plants.hint(p, i):
		return false
	_telling = now
	_told_at = [i]
	for way: Array in OwnGarden.couples(p.data.plots):
		_told_at.append_array([way[0], way[1]])
	Save.tally_up("told_cross")
	return true


## Starts counting how long the key stays down. Past HOLD_START it works the whole bed.
func _begin(p: Base.Piece, mode: String, item: String, at: int) -> void:
	_sweep = mode
	_sweep_bed = p.id
	_sweep_item = item
	_sweep_for = 0.0
	_sweep_done = 0
	_sweep_last = at
	_sweep_skip = {}


## While a hold works through the bed, one place after another with a little pop each.
func _working(p: Base.Piece) -> bool:
	if _sweep.is_empty() or _sweep_bed != p.id:
		_sweep = ""
		return false
	_sweep_for += get_physics_process_delta_time()
	if _sweep_for < HOLD_START:
		return false
	var left := _left(p, _sweep, _sweep_item)
	var total := _sweep_done + left
	_hold_ring.show_value(float(_sweep_done) / maxf(1.0, total) if total > 0 else 1.0)
	hands.prompt = {"pick": "Picking the bed", "plant": "Planting the bed", "hoe": "Loosening the bed"}[_sweep]
	if left > 0:
		hands.prompt += ", %d to go" % left
	if left == 0 or not _pending.is_empty() or _gap > 0.0:
		return true
	var next := _next(p)
	if next < 0:
		return true
	var plot: Dictionary = p.data.plots[next]
	_sweep_last = next
	match _sweep:
		"pick":
			var weed: bool = plot.get("weed", false)
			if not collect(p, next, "weed" if weed else "pick", {"weed": 1} if weed else Garden.loot(plot)):
				_sweep = ""              # the pack is full
		"plant":
			order(p, next, "plant", _sweep_item)
		"hoe":
			order(p, next, "hoe")
	return true


## How many places in this bed the hold could still do.
func _left(p: Base.Piece, mode: String, item: String) -> int:
	var n := 0
	for i in Garden.PLACES:
		if not _sweep_skip.has(i) and _can(p, i, mode, item) and _reaches(p, i):
			n += 1
	return n


func _can(p: Base.Piece, i: int, mode: String, item: String) -> bool:
	var plot: Dictionary = p.data.plots[i]
	match mode:
		"pick":
			return plot.get("weed", false) or Items.CROPS.has(plot.get("crop", "")) and float(plot.get("grown", 0.0)) >= 1.0 and not plot.has("giant") and not OwnGarden.wants_name(plot.crop)
		"plant":
			if plot.has("crop") or plot.get("firm", false) or plot.get("weed", false) or Save.count(item) <= 0:
				return false
			return _plantable(p, item)
		"hoe":
			return not plot.has("crop") and plot.get("firm", false)
	return false


## The same answer for every place in a bed, so it is worked out once a frame.
var _plant_check := []


func _plantable(p: Base.Piece, item: String) -> bool:
	var key := [p.id, item, Engine.get_physics_frames()]
	if _plant_check.size() != 2 or _plant_check[0] != key:
		_plant_check = [key, Garden.can_plant(hands.player.world.base, p, Items.CROPS.get(Garden.crop_of(item), {})).is_empty()]
	return _plant_check[1]


func _reaches(p: Base.Piece, i: int) -> bool:
	return hands.player.eye().distance_to(Garden.at(p, i)) < Hands.ARM - 0.05


## The nearest place still to do, from the last one, so it walks along the bed.
func _next(p: Base.Piece) -> int:
	var best := -1
	var near := INF
	var from := Garden.at(p, _sweep_last)
	for i in Garden.PLACES:
		if _sweep_skip.has(i) or not _can(p, i, _sweep, _sweep_item) or not _reaches(p, i):
			continue
		var d := Garden.at(p, i).distance_squared_to(from)
		if d < near:
			near = d
			best = i
	return best


# ------------------------------------------------------------------ the farm stand

func stand_free() -> bool:
	return _stock_receipt == 0 or not hands.player.world.base._use_pending.has(_stock_receipt)


func stand_ready(_who: Player) -> bool:
	return _stock_wait <= 0.0


## One thing into a basket. It stays held for us until the host says yes.
func stock(p: Base.Piece, item: String) -> void:
	if Save.count(item) <= 0:
		return
	var base := hands.player.world.base
	_stock_receipt = base._hold_payment({item: 1}, [])
	Save.take({item: 1})
	base._send_paid_use(p.id, "stand_stock", {"item": item}, _stock_receipt)
	_stock_wait = FarmHands.STOCK_EVERY
	hands.player.swing()
	Sfx.play("plop", -8.0, randf_range(1.0, 1.25))


## The glass and the door of a greenhouse: E opens or closes the door.
func _door(p: Base.Piece, go: bool) -> void:
	var piece_hit: Dictionary = hands._piece_hit
	var at: Vector3 = piece_hit.get("position", p.pos)
	if not Greenhouse.is_door(p, at):
		hands.prompt = Pieces.LIST[p.kind].name
		return
	hands.prompt = "E  Close" if p.data.get("open", false) else "E  Open"
	if go:
		order(p, 0, "door")


func _small_fish() -> String:
	for fish: Dictionary in Save.bag:
		if Garden.fish_scrap(int(fish.species)):
			return "fish:%d" % int(fish.species)
	return ""


func collect(p: Base.Piece, i: int, action: String, loot: Dictionary) -> bool:
	if Save.room_for(loot):
		order(p, i, action)
		if action == "pick" and Items.CROPS.get(p.data.plots[i].get("crop", ""), {}).has("cuts"):
			Sfx.play("kelp_cut", -7.0, randf_range(0.92, 1.1))
		return true
	hands._say("Your pack is full")
	return false


func order(p: Base.Piece, i: int, action: String, item := "") -> void:
	if not _pending.is_empty():
		return
	if action == "chop" and not Save.room_for({"pumpkin": 14, "seed_pumpkin": 3}):
		hands._say("Your pack is full")
		return
	if action == "compost" and not Save.room_for({"compost": p.data.get("compost_ready", 0)}):
		hands._say("Your pack is full")
		return
	var fish := {}
	if item.begins_with("fish:"):
		var species := item.trim_prefix("fish:").to_int()
		var pick := -1
		for j in Save.bag.size():
			if Save.bag[j].species == species and (pick < 0 or Save.bag[j].value < Save.bag[pick].value):
				pick = j
		if pick < 0:
			return
		fish = Save.bag[pick]
		Save.bag.remove_at(pick)
		Save.touch()
	elif not item.is_empty() and not Save.take({item: 1}):
		return
	_serial += 1
	_pending = {"item": item, "fish": fish, "action": action, "slot": i}
	var rev: int = p.data.plots[i].rev if Garden.bed(p.kind) else 0
	var order_data := {"serial": _serial, "action": action, "item": item, "slot": i, "rev": rev}
	if hands.player.world.base.rpc_id(1, &"_request_use", p.id, "garden", order_data) != OK:
		reply(_serial, "Could not reach the host")


func reply(ticket: int, why: String) -> void:
	if ticket != _serial or _pending.is_empty():
		return
	var item: String = _pending.item
	var action: String = _pending.action
	var fish: Dictionary = _pending.fish
	var place: int = _pending.get("slot", 0)
	_pending.clear()
	var who := hands.player
	_gap = STEP_GAP
	if why.is_empty() and action == "pick":
		Save.tally_up("harvested")
	if not why.is_empty():
		if not fish.is_empty():
			Save.bag.append(fish)
			Save.touch()
		elif not item.is_empty():
			Save.give({item: 1})
		if not _sweep.is_empty() and why != "One thing at a time":
			_sweep_skip[place] = true        # leave it and carry on with the rest
		if why != "One thing at a time" or _sweep.is_empty():
			hands._say(why)
		return
	if not _sweep.is_empty():
		_sweep_done += 1
	if action == "water":
		Sfx.play("pour", -4.0)
	elif action in ["plant", "hoe", "feed", "scrap", "chop"]:
		Sfx.play("plop" if action == "scrap" else "step", -7.0, 0.83 + 0.04 * mini(_sweep_done, 6) if not _sweep.is_empty() else 0.83)
		var bed: Base.Piece = who.world.base.piece_of(_sweep_bed if not _sweep.is_empty() else _bed)
		if action in ["plant", "hoe"] and bed != null and Garden.bed(bed.kind):
			who.world.harvest.chips(Garden.at(bed, place) + Vector3.UP * 0.05, Color("8a6446") if bed.kind != SeaCrops.BED else SeaFarmLooks.SAND, 4)
	if action in ["plant", "hoe", "feed", "scrap", "water", "chop"]:
		who.swing()


static func pop(base: Base, p: Base.Piece, i: int, count: int) -> void:
	var point := Garden.at(p, i) + Vector3.UP * 0.24
	if base.world.me == null or base.world.me.eye().distance_squared_to(point) > 30.0 * 30.0:
		return
	Sfx.play_at("plop" if count == 0 else "jingle", point, -8.0, 1.1, 18.0)
	OwnPlantDress.picked(p, i, point)
	if count == 0:
		base.world.harvest.chips(point, Color("a9b35d"), 5)
		return
	var stars := GardenLooks.harvest_stars(count)
	base.add_child(stars)
	stars.global_position = point + Vector3.UP * 0.30
	stars.scale = Vector3.ONE * 0.55
	var t := stars.create_tween().set_parallel(true)
	t.tween_property(stars, "position:y", stars.position.y + 0.60, 1.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(stars, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(stars, "transparency", 1.0, 0.46).set_delay(0.65)
	t.chain().tween_callback(stars.queue_free)
