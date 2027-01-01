class_name IsleResident
extends Node3D
## The host and every guest use the same walk and the same world time.

const NAMES := ["Waking up", "Working", "Fishing", "By the fire", "Asleep", "Under cover", "Visiting", "Out walking", "Out for a meal"]
const WALKING := 7                # walking with a player, from the host's plan
const OUT := 8                    # at a table of somebody's restaurant, not here
const TIMES := [0.0, 0.11, 0.34, 0.54, 0.73, 1.0]
## With lamps from the island cable they stay up, and some go out on the jetty with a rod.
const LATE := [0.0, 0.11, 0.34, 0.54, 0.86, 1.0]
const LATE_OUT := [0.0, 0.11, 0.34, 0.54, 0.70, 0.86, 1.0]
## How fast each one's marshmallow browns. Velvet Brim likes theirs burnt.
const TOAST_PACE := [0.36, 0.4, 0.33, 0.8, 0.38]
var site: IsleSite
var critter: Critter
var speech: Speech
var mark: Label3D
var display_name: Label3D
var rod: Node3D
var tool: MeshInstance3D
var stick: ToastStick
var job := 0
var visiting := Vector3.INF
var visit_peer := 0
var dining := false               # at a table of a restaurant, or on the way: see Isles.mind_diners
var _present := false
var _wave := -10.0
var _places: Array[Vector3] = []
var walk_plan := {}               # while walking with a player: the host's plan, played from the clock
var _shown := Vector3.INF         # where the body is drawn: it walks across any jump in the day
var _catching := Vector3.ZERO
var _returns := false              # on the way from the front door to wherever their day is


func _ready() -> void:
	_places = [site.bed, site.work, site.fish, site.fire, site.bed]
	if Net.dedicated:
		set_process(false)
		return
	critter = Critter.new()
	var person: Dictionary = IsleStories.PEOPLE[site.index]
	var outfit := Wardrobe.of_animal(person.animal)
	outfit.wear = person.wear.duplicate(true)
	outfit.fur = person.fur
	outfit.voice = person.voice
	critter.look = outfit
	critter.born = 101 + site.index * 17
	add_child(critter)
	speech = Speech.new()
	speech.compact = true
	speech.head = critter.head
	speech.critter = critter
	add_child(speech)
	mark = _label("!", 2.0, 62, UiKit.GOLD)               # beside the name: they've something to tell you
	display_name = _label(person.name, 2.0, 50, Color("fff8df"))
	mark.offset.x = UiKit.FONT.get_string_size(person.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x * 0.5 + 24.0
	mark.hide()
	display_name.hide()
	rod = Node3D.new()
	var k := MeshKit.new()
	var from := Vector3(0, 0.0, 0)
	var mid := Vector3(0, 0.52, 0.84)
	var tip := Vector3(0, 0.63, 1.48)
	k.rod(from, mid, 0.046, 0.025, 7, Color("846348"))
	k.rod(mid, tip, 0.025, 0.013, 6, Color("b79262"))
	k.rod(tip, Vector3(0, -0.65, 2.72), 0.011, 0.010, 4, Color("edddbf"))
	k.blob(Vector3(0, -0.65, 2.72), Vector3(0.045, 0.06, 0.045), Color("e69378"), 4, 7)
	var mesh := MeshInstance3D.new()
	mesh.mesh = k.commit()
	mesh.material_override = Scenery.material()
	rod.add_child(mesh)
	critter.hand.add_child(rod)
	rod.rotation.y = PI
	rod.hide()
	tool = MeshInstance3D.new()
	tool.mesh = IsleModels.hand_prop(site.index)
	tool.material_override = Scenery.material()
	critter.hand.add_child(tool)
	tool.hide()
	stick = ToastStick.new()
	add_child(stick)


func _label(text: String, y: float, height: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position.y = y
	label.font = UiKit.FONT
	label.font_size = height
	label.pixel_size = 0.006
	label.modulate = color
	label.outline_size = 16
	label.outline_modulate = Color("403346")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)
	return label


func schedule(at: float) -> Dictionary:
	if dining:
		return {"at": Vector3.INF, "move": Vector3.ZERO, "job": OUT}
	if not walk_plan.is_empty():
		var pose := NeighbourPose.read(walk_plan)
		var face: Vector3 = pose.face
		return {"at": pose.at, "move": face if pose.moving else Vector3.ZERO, "job": WALKING, "face": face}
	return site.world.play.listeners.come_closer(site, day_pose(at))      # over to whoever plays


## How high up they can be looked at: not over their heads when they sit or lie down.
func tall(at_job: int) -> float:
	return 0.7 if at_job == 4 else (1.1 if at_job in [2, 3] else 1.45)


## Where their own day has them, walking with nobody.
func day_pose(at: float) -> Dictionary:
	if visiting.is_finite():
		return {"at": visiting, "move": Vector3.ZERO, "job": 6}
	var stops := _places
	var times := TIMES
	var part := fposmod(at / Clock.DAY, 1.0)
	var late := part > 0.68 and site.world.island_cable.late(site.index, at)      # there's light to stay up for
	if late:
		times = LATE
		if IsleLights.seat(site).is_finite():
			times = LATE_OUT
			stops = [site.bed, site.work, site.fish, site.fire, IsleLights.seat(site), site.bed]
	var block := 0
	for i in range(1, times.size() - 1):
		if part >= times[i]:
			block = i
	var stage := block
	if times == LATE_OUT and block >= 4:
		stage = 2 if block == 4 else 4
	if site.world.isles.raining() and stage != 4:
		stage = 5
		return {"at": site.cover, "move": Vector3.ZERO, "job": stage}
	var to := stops[block]
	var movement := Vector3.ZERO
	if block > 0:
		var from := stops[block - 1]
		var length := maxf(0.013, from.distance_to(to) / (1.45 * Clock.DAY))
		var weight := clampf((part - times[block]) / length, 0.0, 1.0)
		if weight < 1.0:
			movement = to - from
			to = from.lerp(to, weight)
			to.y = site.world.terrain.height(to.x, to.z)
			if times == LATE_OUT and block >= 4:
				to.y = maxf(to.y, IsleLights.planks(site, to))
			if stage == 4:
				stage = 0
	return {"at": to, "move": movement, "job": stage}


## Home again: out of their own front door, and on with the day.
func back_home() -> void:
	_shown = site.home + Vector3(0, 0, (2.08 if site.index == 0 else 2.33) + 1.1)
	_shown.y = site.world.terrain.height(_shown.x, _shown.z)
	_returns = true


func _process(delta: float) -> void:
	var player := site.world.me
	var where := visiting if visiting.is_finite() else site.home
	var near := player != null and not dining and player.global_position.distance_squared_to(where) < 73.0 * 73.0
	if critter.visible != near:
		critter.visible = near
		critter.set_process(near)
	if not near:
		mark.hide()
		display_name.hide()
		stick.hide()
		_present = false
		return
	var pose := schedule(Clock.now)
	position = _catch_up(pose.at, delta)
	job = pose.job
	var walking: Vector3 = pose.move
	if not _catching.is_zero_approx():
		walking = _catching
	var to := player.global_position - position
	var close := to.length_squared() < 8.0 * 8.0 and not player.swimming
	if close and not _present and job != 4:
		_wave = Clock.now
	_present = close
	var face := Vector3.BACK if walking.is_zero_approx() else walking
	if job == WALKING and walking.is_zero_approx():
		face = pose.face
	if job == 1:
		face = Vector3(1.15, 0, 0.2) if walking.is_zero_approx() else walking
	if job == 3:
		face = Vector3(0.8, 0, 0.15) if walking.is_zero_approx() else walking
	if job == 2 and site.index == 2 and walking.is_zero_approx():
		face = Vector3.FORWARD
	if job in [0, 4] and walking.is_zero_approx():
		face = site.bed_face
		if job == 4:
			position.y += 0.07
	# Sitting together by the fire, they keep looking into the flames.
	var fireside := job == 3 and walking.is_zero_approx() and player.sitting
	# Standing, they turn to you. Walking, only the head does: nobody walks sideways.
	if close and job != 4 and not fireside and walking.is_zero_approx():
		face = to
	if Vector2(face.x, face.z).length_squared() > 0.002:
		rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), 1.0 - exp(-18.0 * delta))
	critter.head.rotation.y = lerp_angle(critter.head.rotation.y, 0.0, 1.0 - exp(-5.0 * delta))
	critter.eye_on = Vector3.INF
	if close and job != 4 and (walking.is_zero_approx() or to.length_squared() < 4.5 * 4.5):
		critter.eye_on = player.global_position + Vector3.UP * (Player.EYE - 0.1)
	var brisk := job == WALKING and float(walk_plan.get("pace", 0.0)) > NeighbourLead.BRISK - 0.1
	var pace := 4.6 if brisk else (3.6 if not _catching.is_zero_approx() else 2.0)
	critter.pace = pace if not walking.is_zero_approx() else 0.0
	critter.asleep = job == 4
	var fun := site.world.play.pastimes.of_islander(site.index) if walking.is_zero_approx() else ""      # a kite, stones or a flute today
	critter.sitting = job in [2, 3] and walking.is_zero_approx() and fun not in [Pastimes.KITES, Pastimes.STONES]
	rod.visible = job == 2 and walking.is_zero_approx() and not close and fun.is_empty()
	tool.visible = job == 1 and walking.is_zero_approx() and not close
	critter.working = 0.0
	if tool.visible:
		critter.working = 0.76 + sin(Clock.now * 2.6 + site.index) * 0.22
	if rod.visible:
		critter.working = 0.46 + sin(Clock.now * 1.38) * 0.12
		rod.rotation.z = sin(Clock.now * 1.38) * 0.13
	if job == 3 and walking.is_zero_approx() and (not close or fireside) and fun.is_empty():
		Toasting.fireside(stick, critter, Toasting.isle_spot(site), Clock.now + site.index * 7.3, TOAST_PACE[site.index], delta)
	elif stick.visible:
		stick.hide()
		critter.talking = 0.0
	var quests := site.world.isles.quests
	var free: bool = close and not Controls.clean and int(quests.panel.get("isle", -1)) != site.index      # in the talk box it says who it is
	display_name.visible = free
	mark.visible = free and job != 4 and quests.has_news(site.index)
	if free:
		_name_them(player.eye(), to.length(), delta)
	var seconds := Clock.now - _wave
	critter.wave = Vector2.ZERO
	if close and seconds >= 0.0 and seconds < 0.2 and not critter.asleep:
		critter.greet()


## The name clear of ears and hat, and as easy to read from close as from a few steps away.
func _name_them(eye: Vector3, far: float, delta: float) -> void:
	var size := clampf(far / 4.5, 0.36, 1.4)
	var spot := critter.name_spot(eye, 0.04 + 0.14 * size).rotated(Vector3.UP, -rotation.y)
	spot.y = lerpf(display_name.position.y, spot.y, 1.0 - exp(-7.0 * delta))
	display_name.position = spot
	display_name.scale = Vector3.ONE * size
	mark.position = spot
	mark.scale = Vector3.ONE * size
	if speech.bubble != null:
		speech.bubble.lift = maxf(2.25, spot.y + 0.17 * size)      # what they say goes over that


## `boxed`: the words are in our talk box already, so only the voice and the mouth.
func say(line: String, boxed := false) -> void:
	if speech != null:
		speech.wordless = boxed
		speech.say(line, critter.look, -13.0)


## The day can jump (rain, a visit ending, a walk handed back). Walk the gap if it's short.
func _catch_up(at: Vector3, delta: float) -> Vector3:
	if not _shown.is_finite() or _shown.distance_squared_to(at) > (30.0 if _returns else 12.0) ** 2:
		_shown = at
		_catching = Vector3.ZERO
		return at
	var gap := _shown.distance_to(at)
	_shown = _shown.move_toward(at, minf((5.0 if job == WALKING else 2.6) * delta, maxf(gap * (1.0 - exp(-13.0 * delta)), 0.002)))
	_shown.y = maxf(_shown.y, site.world.terrain.height(_shown.x, _shown.z)) if _shown.distance_squared_to(at) > 0.01 else at.y
	_catching = (at - _shown).slide(Vector3.UP)
	if _catching.length_squared() < 0.04:
		_catching = Vector3.ZERO
		_returns = false
	return _shown
