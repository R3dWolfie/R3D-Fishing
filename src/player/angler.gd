class_name Angler
extends Node
## Casting, waiting, hooking and fighting a fish. Runs only for the owner;
## the fish themselves are real ones from the Shoal.

signal message(text: String)
signal nibbled

enum State { IDLE, CHARGE, FLY, WAIT, FIGHT }

const FLY_GRAVITY := 14.0
const BITE_WINDOW := 1.1
const PRISM_IDLE := Color("72ddd6")

var player: Player
var state := State.IDLE
var power := 0.0
var set_depth := 4.0         # how deep the hook should hang
var want_glow := false
var cast_rod := Rods.FIRST
var _rod: Dictionary = Rods.LIST[Rods.FIRST]
var _sense_left := 0.0
var _hummed := false

# Fight
var fish := -1
var species := 0
var weight := 0.0
var followed := false        # something big is after the fish
var line_out := 0.0
var _charge_time := 0.0
var _speed := Vector3.ZERO
var _bite_left := 0.0
var fight: FishFight
var cast_bait := 0
var drag := FishFight.START_DRAG
var _ground_left := 0.0
var _floor_y := 0.0
var _rock := 0.0
var _rock_normal := Vector3.ZERO
var _cast_dir := Vector3.FORWARD
var _net_sent := 0.0
var _last_scoop := 0.0
var _was_lifting := false
var _jumping := false
var _click := 0.0
var _hook_drop := 0.0
var _bottom := 0.0
var _bottom_for := Vector2.INF
var _tapped_on := false          # with tap to reel
var in_two := false              # our fish has come apart just now
var _caved := false
var _entry := Vector3.ZERO
var _wet := Vector3.INF                # the last place in this fight with water deep enough for it
var _counted: FishFight          # whose trick we have had a word about
var _told_before := false
var parked := 0               # the rod holder our rod stands in: src/deck/deck_hands.gd
var pool: Variant = null      # middle of the moon pool we're fishing through, if any
var well: Ship                # the Coconut whose pool that is


func _shoal() -> Shoal:
	return player.world.shoal


func cancel() -> void:
	if parked != 0 and state == State.WAIT:
		return                       # it stands in its holder, whatever we do
	if state == State.FIGHT and fish >= 0:
		_shoal().request_release.rpc_id(1, fish)
	_reset()


func _reset() -> void:
	state = State.IDLE
	fish = -1
	followed = false
	fight = null
	_bite_left = 0.0
	if parked != 0:
		player.world.base.ask(parked, "deck_unpark")
		parked = 0
	pool = null
	well = null
	player.line = Player.Line.NONE
	player.view_rod.prism_light(PRISM_IDLE)
	player.tension = 0.0
	power = 0.0


func max_depth() -> float:
	return Save.line_length()


func _physics_process(delta: float) -> void:
	if parked != 0:
		DeckHands.watch(self, delta)
		return
	if not player.can_fish_aboard():
		if state != State.IDLE:
			cancel()
		return
	if player.frozen or player.asleep or player.held != "rod" or not player.held_item.is_empty():
		return
	if Controls.tapped("bait") and state == State.IDLE and player.can_fish_in_water():
		if Save.glow_bait > 0 or want_glow:
			want_glow = not want_glow
			Sfx.play("click", -6.0)
		else:
			message.emit("No glow bait. It grows on the sea floor")
	if Save.glow_bait <= 0 and state == State.IDLE:
		want_glow = false
	player.glow_bait = want_glow
	if state == State.WAIT:
		if Controls.tapped("line_down"):
			if set_depth >= max_depth():
				message.emit("That's all your line" + (". The shop has longer ones under Gear" if Save.gear_level("line") + 1 < GearSteps.steps("line").size() else ""))
			set_depth += 1.0 if set_depth < 20.0 else 2.0
			Sfx.play("tick", -16.0)
		if Controls.tapped("line_up"):
			set_depth -= 1.0 if set_depth <= 20.0 else 2.0
			Sfx.play("tick", -16.0, 1.2)
	set_depth = clampf(set_depth, 1.0, max_depth())
	match state:
		State.IDLE:
			if player.can_fish_in_water() and not player.climbing and not player.hands.finds.pulling and not player.hands.cooking.using_kitchen and Controls.tapped("reel"):
				if Save.fish_room() == 0:
					message.emit("Your tackle box is full. Sell at the shop, or a bigger box is under Gear")
					return
				state = State.CHARGE
				_charge_time = 0.0
		State.CHARGE:
			_charge(delta)
		State.FLY:
			_fly(delta)
		State.WAIT:
			_wait(delta)
		State.FIGHT:
			_fight(delta)


func _charge(delta: float) -> void:
	_charge_time += delta
	power = 0.5 - 0.5 * cos(_charge_time * 2.6)
	if Controls.held("reel"):
		return
	if Controls.menu_open:
		_reset()
		return
	var ahead := Basis(Vector3.UP, player.yaw) * Vector3.FORWARD
	cast_rod = Save.rod
	cast_bait = Baits.code(Save.fishing_bait)
	_cast_dir = ahead
	_rod = Rods.LIST[cast_rod]
	_sense_left = 0.0
	_hummed = false
	# Looking down drops the line short, for pools and for fishing off a ledge.
	var short := clampf(remap(player.pitch, -0.45, -1.2, 1.0, 0.1), 0.1, 1.0)
	_speed = (ahead * 0.83 * float(_rod.cast) + Vector3.UP * 0.55) * lerpf(6.0, 19.5, power) * short
	_speed = Balloon.throw(player, _speed)
	player.bobber = player.rod_tip()
	well = CocoPool.for_cast(player)
	if well != null:
		_speed = CocoPool.throw(well, player.bobber, FLY_GRAVITY)
	player.hook = player.bobber
	player.line = Player.Line.OUT
	state = State.FLY
	Sfx.play("cast", -6.0)


func _fly(delta: float) -> void:
	_speed.y -= FLY_GRAVITY * delta
	var from := player.bobber
	player.bobber += _speed * delta
	if well == null and not CocoHull.afloat.is_empty():
		player.bobber = CocoHull.push(player.bobber)       # it rolls off the husk
	player.bobber = player.world.crumpet.beside(player.bobber)
	player.hook = player.bobber
	var b := player.bobber
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, b, player.collision_mask))
	if not hit.is_empty() and player.world.base.pool_at(hit.position) == null:
		_reset()
		message.emit("It hit something" if player.world.sheltered(player.eye()) else "That's land")
		return
	var ground := player.world.ground_at(b + Vector3(0, 0.4, 0))
	if b.y < ground:
		_reset()
		message.emit("That's land")
		return
	var level := player.world.base.water_level(b)
	if b.y <= level:
		pool = player.world.base.pool_at(b)
		if level - ground < 0.7:
			_reset()
			message.emit("Too shallow")
			return
		state = State.WAIT
		_hook_drop = 0.0
		Sfx.play_at("plop", b, 0.0)


func _wait(delta: float) -> void:
	if well != null:
		CocoPool.carry(self)
	var b := player.bobber
	b.y = _surface(b)
	if well == null and not CocoHull.afloat.is_empty():
		b = CocoHull.push(b)
		b.y = _surface(b)
	if well == null:
		b = player.world.crumpet.beside(b)
	player.bobber = b
	if _bottom_for != Vector2(b.x, b.z):
		_bottom_for = Vector2(b.x, b.z)
		_bottom = player.world.ground_at(b - Vector3(0, 0.5, 0))
	var room := maxf(0.5, b.y - _bottom - 0.5)
	_hook_drop = move_toward(_hook_drop, minf(set_depth if well == null else maxf(set_depth, CocoPool.LEAST), room), delta * (Save.gear_value("sinker") if set_depth > _hook_drop else 10.0))
	player.hook = Vector3(b.x, minf(b.y, 0.0) - _hook_drop, b.z)
	_sense(delta)
	if _bite_left > 0.0:
		_bite_left -= delta
		if _bite_left <= 0.0:
			player.line = Player.Line.OUT
			message.emit("It got away")
	if parked == 0 and Controls.tapped("reel"):
		if _bite_left > 0.0 and fish >= 0:
			_shoal().request_hook.rpc_id(1, fish)
			_begin_fight()
		else:
			Sfx.play("reel", -8.0)
			_reset()
	elif parked == 0 and player.global_position.distance_to(b) > Balloon.leash(player):
		_reset()


func _sense(delta: float) -> void:
	var special: String = _rod.get("special", "")
	if special != "prism" and (special != "hum" or _hummed):
		return
	_sense_left -= delta
	if _sense_left > 0.0 or _bite_left > 0.0:
		return
	_sense_left = 0.5
	var nearest := 49.0
	var color := PRISM_IDLE
	for view: FishView in _shoal().views.values():
		var d := player.hook.distance_squared_to(view.position)
		if special == "hum" and view.weight >= Rods.BIG_FISH and d < 144.0:
			_hummed = true
			Sfx.play("song", -19.0, 0.85)
			message.emit("Your rod hums. A big fish is near")
			return
		if special == "prism" and d < nearest:
			var s := FishDB.get_species(view.species)
			if s.has("shine"):
				color = s.shine
				nearest = d
	if special == "prism":
		player.view_rod.prism_light(color)


## The water the float sits on: the sea, a cave pool or a moon pool.
func _surface(at: Vector3) -> float:
	if pool != null:
		return pool.y
	var line := player.world.caves.air_line(at)
	return Ocean.height(at.x, at.z) if is_nan(line) else line


func nibble() -> void:
	if state != State.WAIT:
		return
	player.bobber.y -= 0.12
	player.kick.x -= 0.012 if parked == 0 else 0.0
	Sfx.play_at("tick", player.bobber, 2.0, 0.8)
	nibbled.emit()


func bite(id: int, kind: int, kilos: float) -> void:
	if state != State.WAIT:
		return
	fish = id
	species = kind
	weight = kilos
	_bite_left = minf(4.1, BITE_WINDOW * float(_rod.get("hook", _rod.give)) * [2.0, 1.0, 0.8][Settings.now.fishing] * Save.gear_value("hook") * 0.01)
	if _rod.get("special", "") == "prism":
		player.view_rod.prism_light(FishDB.get_species(kind).get("shine", PRISM_IDLE))
	player.line = Player.Line.BITE
	if parked != 0:
		_bite_left = DeckData.HOLDER_BITE
		player.world.base.ask(parked, "deck_bite")
		return
	player.kick.x -= 0.05
	Sfx.play("bite", -2.0)


func _begin_fight() -> void:
	state = State.FIGHT
	_tapped_on = false
	_entry = player.bobber
	_caved = player.world.caves.is_inside(player.hook) and pool == null
	player.line = Player.Line.FIGHT
	player.tension = 0.3
	_bite_left = 0.0
	fight = FishFight.new()
	fight.begin(species, weight, fish, _rod, Settings.now.fishing)
	fight.drag = FishFight.START_DRAG if fight.easy() else drag
	if player.world.dawn.running():
		fight.trick = null              # the very first one is only a fish
	if fight.trick != null:
		fight.trick.angler = self
	fight.help = player.world.together.landing.strong(player.id)
	_wet = _entry
	_ground_left = 0.0
	_rock = 0.0
	_net_sent = 0.0
	_last_scoop = 0.0
	_was_lifting = false
	_jumping = false
	if want_glow:
		Save.change_bait(-1)
	var eaten := Baits.item(cast_bait)
	if not Baits.LIST.has(eaten) and Legends.treat_for(eaten) == Legends.id_of(species) and Save.take({eaten: 1}) and Save.count(eaten) == 0:
		Save.pick_bait("")
	Sfx.play_at("splash", _entry, -8.0)


func surfacing_point() -> Vector3:
	if pool != null:
		return pool - Vector3.UP * 0.24
	if _caved:
		return _entry - Vector3.UP * 0.25
	var p := player.global_position + _cast_dir * 2.75
	var ship := player.boat()
	if ship != null and ship.has_room():
		p = CocoHull.beside(ship, player.global_position, _cast_dir)       # off the sand: next to the husk
	elif ship is Crumpet:
		p = (ship as Crumpet).beside_way(player.global_position, _cast_dir)
	p.y = Ocean.height(p.x, p.z) - 0.28
	if player.world.terrain.height(p.x, p.z) > p.y - 0.35:
		var away := _entry - p
		away.y = 0
		p += away.limit_length(2.1)
		p.y = Ocean.height(p.x, p.z) - 0.28
	return p


func _fight(delta: float) -> void:
	if not player.can_fish_in_water():
		cancel()
		return
	var click := Controls.tapped("reel")
	if not Settings.now.reel_tap:
		_tapped_on = false
	elif click and fight.move != FishFight.Move.NET:
		_tapped_on = not _tapped_on
	var reeling := (_tapped_on and not Controls.menu_open) if Settings.now.reel_tap else Controls.held("reel")
	var raising := Controls.held("lift")
	if not fight.easy():
		var notch := int(Controls.tapped("line_up")) - int(Controls.tapped("line_down"))
		if notch and clampi(drag + notch, 0, FishFight.CLICKS - 1) != drag:
			drag += notch
			fight.drag = drag
			Sfx.play("tick", -11.0, 0.82 + 0.08 * drag)
	if well != null:
		CocoPool.carry(self)
	var goal := surfacing_point()
	var at := player.hook
	var top := _surface(at) - 0.26
	_ground_left -= delta
	if _ground_left <= 0.0:
		_ground_left = 0.14
		_sample_bottom(at)
	var previous := fight.move
	var aim := Basis(Vector3.UP, player.yaw) * Vector3.FORWARD
	var can_jump := not _caved and pool == null and player.world.cover_at(at) <= 0.0
	player.world.together.heavy.pull(self, delta)
	var next := fight.step(delta, at, goal, aim, _floor_y, top, _rock, reeling, raising,
		raising and not _was_lifting, followed, max_depth() + 26.0, can_jump)
	_was_lifting = raising
	var flies := fight.trick != null and fight.trick.flies()
	_shoal().tricks.tell(self, delta)
	if fight.move >= FishFight.Move.LAST_RUN and pool != null:
		var flat := Vector3(next.x - pool.x, 0.0, next.z - pool.z).limit_length(0.46)
		next = Vector3(pool.x + flat.x, next.y, pool.z + flat.z)
	elif _rock_normal != Vector3.ZERO and not flies:
		var shift := next - at
		if shift.dot(_rock_normal) < 0.0:
			next -= _rock_normal * shift.dot(_rock_normal) * clampf(_rock * 2.0, 0.0, 1.0)
	var from := player.global_position
	var flat_reach := Vector2(next.x - from.x, next.z - from.z).limit_length(49.0)
	next.x = from.x + flat_reach.x
	next.z = from.z + flat_reach.y
	var high := top + (2.4 if can_jump and (fight.move == FishFight.Move.JUMP or at.y > top + 0.10) else 0.0)
	if flies:
		pass                         # up there nothing is in its way
	elif _caved:
		if player.world.caves.value(next) > -0.33:
			var toward_shaft := Vector3(_entry.x, next.y, _entry.z)
			var side := at.move_toward(toward_shaft, at.distance_to(next))
			next = side if player.world.caves.value(side) < -0.33 else at
		next.y = minf(next.y, top)
	else:
		# It may leap out of the water, but not up on the land. One that came down there is pulled back in.
		var land := player.world.terrain
		if land.height(next.x, next.z) + 0.39 <= top - 0.15:
			next.y = clampf(next.y, land.height(next.x, next.z) + 0.39, high)
			_wet = next
		elif land.height(at.x, at.z) + 0.39 <= top - 0.15 or not _wet.is_finite():
			next = Vector3(at.x, clampf(next.y, minf(at.y, top), high), at.z)
		else:
			next = at.move_toward(Vector3(_wet.x, at.y, _wet.z), delta * 7.0)
	if at.y > top + 0.10 and fight.move != FishFight.Move.JUMP and not flies:
		next.y = move_toward(at.y, top, delta * 5.2)
	if not CocoHull.afloat.is_empty() and not flies:
		next = CocoHull.push(next) if well == null else CocoPool.round_hull(well, next)
	if well == null and not flies:
		next = player.world.crumpet.beside(next)
	player.hook = next
	line_out = player.rod_tip().distance_to(next)
	player.tension = fight.tension
	_feedback(delta, previous, reeling, top)

	if fight.leaves:
		message.emit(fight.leaves)
		cancel()
		return
	if fight.snapped:
		Sfx.play("snap")
		player.kick.x += 0.10
		message.emit("The line snapped. Give it line when the bar runs hot" if Save.tally.get("caught", 0) < 30 else "The line snapped")
		cancel()
		return
	if fight.move != FishFight.Move.NET:
		return
	if previous != FishFight.Move.NET:
		_net_sent = 0.0
	_net_sent -= delta
	var offering: Array = _shoal().landings.get(player.id, [])
	if _net_sent <= 0.0 and (offering.is_empty() or Clock.now > float(offering[1])):
		_net_sent = 0.35
		_shoal().request_net.rpc_id(1, fish, fight.passes, Save.gear_level("net"))
	_last_scoop -= delta
	# A little one goes into the net by itself while you reel, only a big one wants a click of its own.
	# With a friend beside us it waits: theirs is the other net.
	if can_scoop() and _last_scoop <= 0.0 and (click or Controls.tapped("interact") or (fight.mode == 0 or fight.power < FishFight.LITTLE and not _friend_near()) and reeling):
		_last_scoop = 0.28
		_shoal().request_land.rpc_id(1, fish, Save.gear_level("net"))


func _sample_bottom(at: Vector3) -> void:
	_rock_normal = Vector3.ZERO
	_floor_y = player.world.terrain.height(at.x, at.z) + 0.39
	_rock = 1.0 - smoothstep(0.6, 4.4, at.y - _floor_y) if not _caved else 0.0
	if fight.direction.length_squared() > 0.1:
		var ray := PhysicsRayQueryParameters3D.create(at, at + fight.direction.normalized() * 2.3, World.ROCK)
		var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			_rock = maxf(_rock, 1.0 - at.distance_to(hit.position) / 2.65)
			_rock_normal = hit.normal


func _feedback(delta: float, previous: FishFight.Move, reeling: bool, top: float) -> void:
	if fight.move != previous:
		player.kick += Vector2(-0.012 * fight.power, 0.018 * signf(fight.direction.x))
		if fight.move in [FishFight.Move.RUN, FishFight.Move.DIVE, FishFight.Move.SHAKE] and player.tension > 0.50:
			Sfx.play("creak", -11.0, 1.1 - minf(0.25, fight.power * 0.08))
	if fight.trick != null and fight.trick.jolt > 0.0:
		player.kick.x -= 0.035 * fight.trick.jolt
		player.shake = maxf(player.shake, 0.55 * fight.trick.jolt)
		Sfx.play("tick", -5.0, 0.55)
		fight.trick.jolt = 0.0
	var jumping := player.hook.y > top + 0.26
	if jumping != _jumping:
		Sfx.play_at("splash", Vector3(player.hook.x, top, player.hook.z), -7.0 if jumping else -3.0)
		_jumping = jumping
	var winding := reeling and fight.move < FishFight.Move.LAST_RUN
	_click -= delta
	if _click <= 0.0 and (winding or fight.paying):
		_click = 0.12 if fight.pumping else lerpf(0.29, 0.14, clampf(player.tension, 0.0, 1.0))
		Sfx.play("reel", -20.0 if winding and not fight.pumping else -15.0, 0.82 + player.tension * 0.34 if winding else 1.38)
	player.view_rod.wind(delta, -11.0 if fight.paying else (13.0 if fight.pumping else (6.0 if winding else 0.0)))
	player.shake = maxf(player.shake, maxf(0.0, player.tension - 0.65) * 0.6)
	if followed:
		player.shake = maxf(player.shake, 0.28 + 0.12 * sin(Clock.now * 9.0))


func _friend_near() -> bool:
	return player.world.players.values().any(func(p: Player) -> bool: return p != player and p.global_position.distance_to(player.global_position) < 9.0)


func can_scoop() -> bool:
	return fight != null and fight.move == FishFight.Move.NET and Ocean.reach(CocoHull.reach_from(player, player.hook), player.hook) <= Save.gear_value("net") + 1.2


func landed() -> void:
	if fight != null and not fight.easy():
		Save.tally_up("fought")
	Sfx.play("splash", -4.0)
	_reset()


func stolen() -> void:
	player.shake = 1.4
	player.kick = Vector2(-0.35, 0.12)
	Sfx.play("snap", 2.0, 0.7)
	_reset()


func lost() -> void:
	## The host says this fish is no longer ours.
	if state == State.FIGHT:
		message.emit("It slipped the hook")
		_reset()
	elif state == State.WAIT:
		_bite_left = 0.0
		fish = -1
		player.line = Player.Line.OUT


## The fish is behind us now, and that's where it comes in from here on, if there's water at our feet.
func turn_round(there: Vector3) -> void:
	var was := _cast_dir
	var to := there - player.global_position
	var world := player.world
	for turn: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05]:
		_cast_dir = Vector3(to.x, 0, to.z).normalized().rotated(Vector3.UP, turn)
		var feet := surfacing_point()
		if world.terrain.height(feet.x, feet.z) < feet.y - 0.6 and world.base.water_level(feet - Vector3.UP * 0.2) > feet.y - 0.6 and not _under_floor(feet):
			return
	_cast_dir = was


## Planks over that spot: nothing could be scooped out through them.
func _under_floor(at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.6, at + Vector3.UP * 0.1, World.SOLID, [player.get_rid()])
	return not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## What to do about what it's up to. Said the first three times with each kind.
func trick_words() -> String:
	var t := fight.trick if fight != null else null
	if t == null or t.stage not in [FishTrick.Stage.TELL, FishTrick.Stage.ON] or not Settings.now.tips:
		return player.world.together.heavy.words(self)
	if _counted != fight:
		_counted = fight
		_told_before = int(Save.tally.get("trick_" + t.kind, 0)) >= 3
		if not _told_before:
			Save.tally_up("trick_" + t.kind)
	return "" if _told_before else t.words
