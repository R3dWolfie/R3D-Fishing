class_name Paws
extends Node3D
## Your own arms, as you see them: the same fur, sleeves and gloves everybody else sees.
## They reach into the picture from below and hold whatever is in it.

const LONG := 0.62
const SMALL := 0.56              # the rod is drawn thinner up close, so the paws are too
const AWAY := [Vector3(-0.42, -0.78, -0.30), Vector3(0.46, -0.78, -0.30)]
const SHOULDERS := [Vector3(-0.30, -0.66, 0.12), Vector3(0.40, -0.62, 0.16)]
## Where the paw goes on each tool, in the tool's own space.
const GRIPS := {"hammer": Vector3(0, -0.30, 0), "axe": Vector3(0, -0.30, 0), "pick": Vector3(0, -0.30, 0), "hoe": Vector3(0, -0.30, 0), "can": Vector3(0, 0.37, 0), "brush": Vector3(0, -0.26, 0), "paper_roller": Vector3(0, -0.29, 0), "bucket": Vector3(-0.1, 0.03, 0.31)}

var _arms: Array[MeshInstance3D] = []
var _at: Array[Vector3] = [AWAY[0], AWAY[1]]
var _look := {}
var _stroke := 0.0
var _crank := 0.0


func _ready() -> void:
	for i in 2:
		var arm := MeshInstance3D.new()
		arm.material_override = Critter.felt()
		arm.layers = RodModel.HELD_LAYER
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(arm)
		_arms.append(arm)


func dress(look: Dictionary) -> void:
	if look == _look:
		return
	_look = look.duplicate(true)
	var made := Critter.arms_of(look, LONG)
	for i in 2:
		_arms[i].mesh = made[i]


## `rod` or `tool` is what's in the right paw, whichever can be seen.
func reach(delta: float, who: Player, rod: RodModel, tool: MeshInstance3D) -> void:
	var speed := who.velocity.length()
	var want: Array[Vector3] = [AWAY[0], AWAY[1]]
	var sure := [false, false]       # holding on to something that moves: no lagging behind
	if rod.visible:
		want[1] = rod.transform * Vector3(0.0, -0.012, 0.105)
		sure[1] = true
		if who.line != Player.Line.NONE:
			# One paw on the reel, turning it while a fish is on.
			if who.line == Player.Line.FIGHT:
				_crank += delta * 9.0 * (1.0 if Controls.held("reel") else 0.0)
			want[0] = rod.transform * (Vector3(-0.05, -0.085, 0.02) + Vector3(0, sin(_crank), cos(_crank)) * 0.035)
	elif tool.visible and who.held == "sea_scooter":
		for i in 2:
			want[i] = tool.transform * Vector3(-0.49 if i == 0 else 0.49, 0.01, 0.15)
			sure[i] = true
	elif tool.visible:
		want[1] = tool.transform * GRIPS.get(who.held, Vector3(0, -0.3, 0))
		if who.held == "item":
			var box := tool.mesh.get_aabb()
			want[1] = tool.transform * Vector3(box.get_center().x, box.position.y, box.get_center().z) + Vector3(0.02, -0.03, 0.06)
			if ScoopData.treat(who.held_item):
				want[1] = tool.transform * ScoopLooks.grip(who.held_item)       # round the cone, not under it
		sure[1] = true
	if who.dive.friend_ring != 0:
		for i in 2:
			want[i] = Vector3(-0.27 if i == 0 else 0.27, -0.30, -0.62)
	elif who.swimming and who.dive.ring == 0 and not who.dive.weighted:
		# Out, round and forward again, faster when you go somewhere.
		_stroke += delta * (1.5 + minf(speed, 5.0) * 0.75)
		var wide := 0.5 - 0.5 * cos(_stroke)
		var along := sin(_stroke)
		for i in 2:
			if not sure[i]:
				want[i] = Vector3((0.13 + 0.27 * wide) * (-1.0 if i == 0 else 1.0), -0.27 - 0.05 * along, -0.62 + 0.17 * wide)
	elif who.climbing:
		_stroke += delta * minf(absf(who.velocity.y), 3.0) * 2.6
		for i in 2:
			if not sure[i]:
				want[i] = Vector3(-0.20 if i == 0 else 0.20, -0.20 + 0.15 * sin(_stroke + PI * i), -0.48)
	elif who.riding != null or who.companion != null and who.companion.mounted:
		for i in 2:
			if not sure[i]:
				want[i] = Vector3(-0.19 if i == 0 else 0.19, -0.31, -0.50)
	if who.hands.finds.drawing or who.hands.finds.pulling:
		for i in 2:
			want[i] = who.hands.finds.grip(i)
			sure[i] = true
	if DiveView.looking_at_watch(who):
		want[0] = Vector3(-0.24, -0.25, -0.59)
		sure[0] = true
	var pet := who.hands.pets
	var since := Clock.now - pet.touch_at
	if pet.finger_point.is_finite() and since >= 1.05:
		var toward := (to_local(pet.finger_point) - SHOULDERS[0]).limit_length(0.96)
		want[0] = SHOULDERS[0] + toward
		sure[0] = true
	else:
		_stroke_toward(want, sure, pet.touch_point, since)
	who.world.play.paws(who, want, sure)
	who.world.outings.paws(who, want, sure)
	who.world.trade.paws(who, want, sure)
	who.world.printers.paws(who, want, sure)
	who.world.aloft.paws(who, want, sure)
	who.world.together.paws(self, who, want, sure)
	who.world.dawn.paws(self, who, want, sure)
	_place_arms(delta, want, sure)


func _stroke_toward(want: Array[Vector3], sure: Array, point: Vector3, since: float) -> void:
	if since < 0.0 or since >= 1.21:
		return
	var at := to_local(point)
	var out := (at - SHOULDERS[0]).limit_length(0.96)
	var ease := smoothstep(0.0, 0.22, since) * (1.0 - smoothstep(0.88, 1.21, since))
	var stroke := sin((since - 0.17) * TAU * 2.05) * 0.11
	var contact := SHOULDERS[0] + out + Vector3(stroke, 0.024 * cos(since * 19.0), -0.03)
	want[0] = want[0].lerp(contact, ease)
	sure[0] = true


func _place_arms(delta: float, want: Array[Vector3], sure: Array) -> void:
	for i in 2:
		_at[i] = want[i] if sure[i] and _at[i].distance_to(want[i]) < 0.12 else _at[i].lerp(want[i], 1.0 - exp(-13.0 * delta))
		_arms[i].visible = _at[i].distance_to(AWAY[i]) > 0.03
		var way: Vector3 = (_at[i] - SHOULDERS[i]).normalized()
		var long := 1.0 + maxf(0.0, _at[i].distance_to(SHOULDERS[i]) - 1.06) / (LONG * 1.06 * SMALL)       # a long reach stretches the arm, or its other end would show
		_arms[i].basis = Basis.looking_at(way, Vector3.UP) * Basis.from_scale(Vector3(SMALL, SMALL, SMALL * long))
		_arms[i].position = _at[i] - way * LONG * 1.06 * SMALL * long
