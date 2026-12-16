class_name Hands
extends Node
## What you're looking at, and what your hands do with it. Owner only.

signal wants_panel(kind: String, id: int)

const ARM := 3.8

var player: Player
var prompt := ""
var builder := Builder.new()
var paint := "daisy"              # flower on the brush, "" washes paint off
var _cooldown := 0.0
var _pending := -1               # node waiting for the swing to land
var _pending_left := 0.0


func _ready() -> void:
	builder.player = player
	add_child(builder)


func _say(text: String) -> void:
	player.angler.message.emit(text)


func aimed_piece() -> Base.Piece:
	var eye := player.eye()
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + player.look_basis() * Vector3.FORWARD * ARM, player.collision_mask)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or not hit.collider.has_meta("piece"):
		return null
	return player.world.base.pieces.get(hit.collider.get_meta("piece"))


func _physics_process(delta: float) -> void:
	prompt = ""
	_cooldown -= delta
	if _pending >= 0:
		_pending_left -= delta
		if _pending_left <= 0.0:
			var tool: String = Harvest.KINDS[player.world.harvest.kinds[_pending]].tool
			player.world.harvest.request_hit.rpc_id(1, _pending, Items.TOOLS[Save.tool_for(tool)].hits)
			player.shake = maxf(player.shake, 0.35)
			_pending = -1
	if player.frozen or Controls.menu_open:
		return
	if player.sitting:
		prompt = "E  Stand up"
		if Controls.tapped("interact") or Controls.tapped("up") or Controls.move_vector() != Vector2.ZERO:
			player.stand_up()
		return
	if player.asleep:
		prompt = "E  Get up"
		if Controls.tapped("interact"):
			get_up()
		return
	var piece := aimed_piece()
	if player.held == "brush":
		_brush(piece)
		return
	if piece != null and _use_piece(piece):
		return
	if player.held == "hammer":
		builder.run(piece)
		if builder.kind:
			return
	if _harvest():
		return
	if piece == null:
		_place_things()
	if prompt.is_empty() and player.near_ladder() and not player.climbing:
		prompt = "Space  Climb"
	if player.held in ["axe", "pick"] and Controls.held("reel") and _cooldown <= 0.0 and not player.swimming:
		_cooldown = 0.5
		player.swing()
		Sfx.play("cast", -14.0, 1.3)


func _brush(piece: Base.Piece) -> void:
	if Controls.tapped("pick_piece"):
		wants_panel.emit("paint", 0)
		return
	prompt = "LMB  Paint with %s (%d)    RMB  Colours" % [Items.name_of(paint).to_lower(), Save.count(paint)] if paint else "LMB  Wash off    RMB  Colours"
	if piece == null or not Controls.held("reel") or _cooldown > 0.0:
		return
	var color := Items.FLOWERS.find(paint)
	if piece.data.get("paint", -1) == color:
		return
	_cooldown = 0.35
	if paint and not Save.take({paint: 1}):
		_say("Out of %s" % Items.name_of(paint).to_lower())
		return
	player.swing()
	Sfx.play("brush", -8.0, randf_range(0.9, 1.1))
	player.world.base.ask(piece.id, "paint", {"color": color})


func get_up() -> void:
	player.asleep = false
	player.world.base.ask(player.bed_id, "get_up")


func _harvest() -> bool:
	var h := player.world.harvest
	var look := player.look_basis() * Vector3.FORWARD
	var i := h.aimed(player.eye(), look)
	if i < 0:
		return false
	var kind: Dictionary = Harvest.KINDS[h.kinds[i]]
	if kind.tool == "":
		prompt = "E  %s" % kind.name
		if Controls.tapped("interact"):
			if Save.room_for(kind.gives):
				h.request_hit.rpc_id(1, i, 1)
			else:
				_say("Your pack is full")
		return true
	var mine := Save.tool_for(kind.tool)
	if mine.is_empty():
		prompt = "%s: needs %s" % [kind.name, "an axe" if kind.tool == "axe" else "a pickaxe"]
		return true
	if player.held != kind.tool:
		prompt = "E  %s" % Items.TOOLS[mine].name
		if Controls.tapped("interact"):
			player.hold(kind.tool)
		return true
	prompt = "LMB  %s" % ("Chop" if kind.tool == "axe" else "Dig")
	if Controls.held("reel") and _cooldown <= 0.0:
		if not Save.room_for(kind.gives):
			_say("Your pack is full")
			_cooldown = 1.0
			return true
		_cooldown = 0.55
		player.swing()
		_pending = i
		_pending_left = 0.17
	return true


func _use_piece(p: Base.Piece) -> bool:
	var base := player.world.base
	var d := p.data
	var go := Controls.tapped("interact")
	match p.kind:
		"door":
			prompt = "E  Close" if d.get("open", false) else "E  Open"
			if go:
				base.ask(p.id, "toggle")
		"lamp":
			prompt = "E  Put out" if d.get("on", true) else "E  Light"
			if go:
				base.ask(p.id, "toggle")
		"chest", "parts_shelf", "workbench":
			prompt = "E  %s" % Pieces.LIST[p.kind].name
			if go:
				wants_panel.emit("workbench" if p.kind == "workbench" else "chest", p.id)
		"moon_lamp", "candle", "work_light":
			prompt = "E  Put out" if d.get("on", true) else "E  Light"
			if go:
				base.ask(p.id, "toggle")
		"pot", "vase":
			prompt = "E  Flowers"
			if go:
				wants_panel.emit("vase", p.id)
		"sign":
			prompt = "E  Write"
			if go:
				wants_panel.emit("sign", p.id)
		"figurine":
			prompt = "E  %s" % FishDB.LIST[int(d.get("species", 0))].name
			if go:
				_next_fish(p)
		"plush":
			prompt = "E  Hug"
			if go:
				Sfx.play("squeak", -4.0, randf_range(0.95, 1.1))
				_say("Soft")
		"chair", "rocking_chair", "bench", "stool":
			prompt = "E  Sit"
			if go:
				player.sit(p)
		"campfire", "kiln", "sawbench", "solder_bench", "winder", "printer", "cnc", "lathe", "sewing":
			var ready := 0
			for n: int in d.get("out", {}).values():
				ready += n
			prompt = "E  %s" % Pieces.LIST[p.kind].name + (", %d ready" % ready if ready else (", no power" if base.unpowered.has(p.id) else ""))
			if go:
				wants_panel.emit("station", p.id)
		"planter":
			_use_planter(p, go)
		"barrel":
			var water: int = d.get("water", 0)
			if Save.tool_for("can").is_empty():
				prompt = "Rain barrel: needs a watering can"
			elif player.can_water >= Player.CAN_HOLDS:
				prompt = "Your can is full"
			else:
				prompt = "E  Fill can (%d)" % water
				if go:
					base.ask(p.id, "draw", {"n": Player.CAN_HOLDS - player.can_water})
		"trap":
			var n: int = d.get("fish", []).size()
			prompt = "E  Take %d fish" % n if n else "Nothing in the trap yet"
			if go and n:
				base.ask(p.id, "empty")
		"bed":
			prompt = "E  Sleep" if Clock.is_night() else "E  Wake up here from now on"
			if go:
				var nap := Clock.is_night()
				if nap:
					player.asleep = true
					player.bed_id = p.id
					player.teleport(p.pos + Vector3(0, 0.5, 0))
				base.ask(p.id, "sleep", {"nap": nap})
		"tank":
			var kind: int = d.get("species", -1)
			if kind >= 0:
				prompt = "E  Take %s, %s" % [FishDB.LIST[kind].name, Hud.kilos(d.weight)]
				if go:
					base.ask(p.id, "show", {"species": -1, "weight": 0.0})
			elif Save.bag.is_empty():
				prompt = "Fish tank"
			else:
				prompt = "E  Show your best fish"
				if go:
					var best := 0
					for i in Save.bag.size():
						if Save.bag[i].value > Save.bag[best].value:
							best = i
					var f: Dictionary = Save.bag[best]
					Save.bag.remove_at(best)
					Save.touch()
					base.ask(p.id, "show", {"species": int(f.species), "weight": float(f.weight)})
		_:
			return false
	return player.held != "hammer" or go


## Figurines can be of any fish you've caught.
func _next_fish(p: Base.Piece) -> void:
	var now := int(p.data.get("species", 0))
	for step in range(1, FishDB.LIST.size() + 1):
		var kind := (now + step) % FishDB.LIST.size()
		if Save.log_book.has(str(kind)):
			player.world.base.ask(p.id, "fish", {"species": kind})
			return
	_say("Catch a fish first")


func _use_planter(p: Base.Piece, go: bool) -> void:
	var base := player.world.base
	var d := p.data
	if not d.has("crop"):
		prompt = "E  Plant"
		if go:
			wants_panel.emit("planter", p.id)
		return
	var crop: Dictionary = Items.CROPS[d.crop]
	if d.grown >= 1.0:
		prompt = "E  Pick %s" % crop.name.to_lower()
		if go:
			if Save.room_for(crop.gives):
				base.ask(p.id, "harvest")
			else:
				_say("Your pack is full")
		return
	var dry: bool = d.get("water", 0.0) <= 0.0 and not crop.get("wet", false)
	prompt = "%s, %d%%" % [crop.name, int(d.grown * 100.0)]
	if dry:
		prompt += ", dry"
		if player.held == "can" and player.can_water > 0:
			prompt = "LMB  Water"
			if Controls.held("reel") and _cooldown <= 0.0:
				_cooldown = 0.6
				player.can_water -= 1
				player.swing()
				Sfx.play("pour", -4.0)
				base.ask(p.id, "water")
			return
		if player.held == "can":
			prompt += ". Fill your can at a rain barrel"
	elif not d.get("fed", false) and Save.count("fish:0") > 0:
		prompt += "    E  Feed it a sprat"
		if go and Save.take({"fish:0": 1}):
			Sfx.play("plop", -6.0)
			base.ask(p.id, "feed", {"paid": {}})


func _place_things() -> void:
	var w := player.world
	var plant := w.beds.nearest_ready(player.eye())
	if plant >= 0:
		prompt = "E  Glow bait"
		if Controls.tapped("interact"):
			w.beds.request_take.rpc_id(1, plant)
		return
	var lens := w.goal.lens_near(player.eye())
	if lens >= 0:
		prompt = "E  Lens piece"
		if Controls.tapped("interact"):
			w.goal.request_lens.rpc_id(1, lens)
		return
	if player.swimming:
		return
	if player.global_position.distance_to(w.scenery.shop_spot) < 3.2:
		prompt = "E  Shop"
		if Controls.tapped("interact"):
			wants_panel.emit("shop", 0)
	elif player.global_position.distance_to(w.scenery.light_door) < 3.6:
		prompt = "E  Lighthouse"
		if Controls.tapped("interact"):
			wants_panel.emit("goal", 0)
