class_name PetHands
extends RefCounted

var hands: Hands
var touch_at := -100.0
var touch_point := Vector3.ZERO
var finger_point := Vector3.INF
var _finger := Vector3i.ZERO
var _finger_until := 0.0
var _finger_after := 0.0
var _label: Label3D


func begin() -> void:
	finger_point = Vector3.INF
	if is_instance_valid(_label):
		_label.hide()


func aimed(piece: Base.Piece) -> bool:
	var who := hands.player
	if who.angler.state != Angler.State.IDLE or who.building() and not Controls.tapped("interact"):
		return false
	var world := who.world
	var eye := who.eye()
	var direction := who.look_basis() * Vector3.FORWARD
	var target := Vector3i.ZERO
	var distance := Hands.ARM + 0.01
	var surface := Vector3.ZERO
	var mount := false
	var home := world.base.animals.aimed(eye, direction)
	if home.x > 0:
		var p: Base.Piece = world.base.pieces[home.x]
		var pet: Dictionary = p.data.pets[home.y]
		target = Vector3i(PetTarget.HOME, p.id, pet.seed)
		var read := PetTarget.read(world, target)
		surface = PetTarget.origin(read)
		distance = surface.distance_to(eye)
	for guest: Player in world.players.values():
		var animal := guest.companion
		if animal == null or animal.mounted or animal.global_position.distance_squared_to(eye) > (Hands.ARM + animal.fin_reach() + 0.2) ** 2:
			continue
		if not animal.trip.is_empty() and not PetHunt.ready(animal.trip, Clock.now):
			continue
		var got := PetTarget.sea_contact(animal, eye, direction, animal.global_position)
		if not got.is_empty() and got.distance < distance and PetTarget.clear(world, eye, got.at):
			target = Vector3i(PetTarget.SEA, guest.id, 0)
			surface = got.at
			mount = got.mount and guest == who and who.swimming and animal.can_ride()
			distance = got.distance
	var small := world.little.aimed(eye, direction)
	if not small.is_empty() and float(small[2]) < distance and LittleOne._sees(world.little, eye, small[1]):
		return LittleHands.one(self, small[0], small[1], small[3])
	# The glass is the surface you can actually touch.
	var glass := piece
	if PetFish.is_display(glass):
		var pane: Vector3 = hands._piece_hit.position
		if pane.distance_to(eye) <= distance + 0.15:
			var fish := _display(glass, eye, direction, pane)
			if fish != Vector3i.ZERO:
				target = fish
				surface = pane
				mount = false
		if _finger.x == PetTarget.GLASS and _finger.y == glass.id and Clock.now < _finger_until:
			finger_point = pane
			if Clock.now >= _finger_after:
				_finger_after = Clock.now + 0.23
				world.pets.request(_finger, "finger", "", "", pane)
	if target == Vector3i.ZERO:
		return false
	var pet := PetTarget.read(world, target)
	if pet.is_empty() or not PetTarget.available(pet):
		return false
	var owned := PetTarget.owns(pet, who.id, Save.token.left(64).sha256_text())
	var hat: String = pet.record.get("hat", "")
	var can_choose := owned and who.held in ["hand", "rod"]
	var take: bool = owned and not pet.job.get("gift", {}).is_empty()
	var item := who.held_item
	var feed: bool = item == PetCatalogue.TREAT or item.begins_with("catch:") or pet.kind == "duck" and item in AnimalHome.FOOD
	var dress := owned and item in PetCatalogue.HATS and hat.is_empty()
	var unhat := owned and not hat.is_empty()
	var verb := "Ride" if mount else "Pet"
	if take:
		verb = "Take %s from" % PetHunt.prize_name(pet.job.gift)
	hands.prompt = "E  %s %s" % [verb, pet.name]
	if can_choose:
		hands.prompt += "    RMB  Choices"
		hands.keys = hands.keys.replace("    RMB  Rods", "")
	if unhat:
		hands.prompt += "    X  Take hat"
	if target.x == PetTarget.SEA and owned and who.swimming and pet.animal.can_ride() and not take and not feed and not dress:
		hands.prompt += "\nPet at its head or fins" if mount else "\nRide from its back"
	if feed:
		hands.keys = "LMB  Feed"
	elif dress:
		hands.keys = "LMB  Put on hat"
	_show_name(pet, target)
	if Controls.tapped("interact"):
		if take:
			if SeaFinds._fits(pet.job.gift):
				hands._say(world.pets.request(target, "take"))
			else:
				hands._say("Make room for what your pet found")
		elif mount:
			who.mount()
		else:
			stroke(surface)
			hands._say(world.pets.request(target, "pet", "", "", surface))
			if target.x == PetTarget.GLASS:
				_finger = target
				_finger_until = Clock.now + PetFish.FINGER_TIME
				_finger_after = Clock.now + 0.24
	elif Controls.tapped("pick_piece") and can_choose:
		world.pets.open(target)
	elif Controls.tapped("reel") and (feed or dress):
		stroke(surface)
		hands._say(world.pets.request(target, "feed" if feed else "dress", item, "", surface))
	elif Controls.tapped("take_down") and unhat:
		if Save.room_for({hat: 1}):
			hands._say(world.pets.request(target, "unhat"))
		else:
			hands._say("Your pack is full")
	elif target.x == PetTarget.GLASS and Controls.tapped("pick_piece") and not can_choose:
		return false
	return true


static func _display(p: Base.Piece, eye: Vector3, direction: Vector3, pane: Vector3) -> Vector3i:
	var found := Vector3i.ZERO
	var best := INF
	var fish := PetFish.records(p)
	for i in fish.size():
		var row: Dictionary = fish[i]
		var id: int = row.get("id", p.data.get("pet_fish_serial", 0))
		var key := Vector3i(PetTarget.GLASS, p.id, id)
		var at := PetTarget.origin(PetTarget.read(p.node.get_parent().world, key))
		var off := (at - eye).cross(direction).length()
		var radius := maxf(0.18, PetFish.size(p, row) * 0.47)
		var score := off + at.distance_to(pane) * 0.075
		if direction.dot(at - eye) > 0.0 and off <= radius and score < best:
			best = score
			found = key
	return found


func stroke(at: Vector3) -> void:
	touch_point = at
	touch_at = Clock.now


func _show_name(pet: Dictionary, target: Vector3i) -> void:
	if not Settings.now.names or Controls.clean or DisplayServer.get_name() == "headless":
		return
	var at := PetTarget.origin(pet)
	if at.distance_squared_to(hands.player.eye()) > 8.0 ** 2:
		return
	if not is_instance_valid(_label):
		_label = Label3D.new()
		_label.top_level = true
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.font_size = 44
		_label.outline_size = 12
		_label.pixel_size = 0.0038
		_label.modulate = Color("fff1d1")
		hands.add_child(_label)
	_label.text = pet.name
	_label.global_position = at + Vector3.UP * (maxf(0.7, pet.animal.fin_reach() * 0.28) if target.x == PetTarget.SEA else 0.46)
	_label.show()
