class_name ToyView
extends Node3D
## What the wind-up toys do in front of your eyes: the crab walks along the bed and shoots out its
## scissor arm, the snail turns and showers, the mole goes down in its tub and looks out of the bed.
## Only toys close by are moved, a few at a time. Breathing, blinking and sleeping is the shader's.

const SEEN := 40.0
const LOOKS_EVERY := 0.5
const HOME_AFTER := 3.5            # seconds without anything to do until it goes back to its place
const HANDS_FULL := 0.24           # how big a thing in the claw is
const DOWN := -0.66                # so far under the earth a mole is out of sight
const WET := 160                   # wet spots at a time
## The middle of each one's key.
const KEYS := {TidyData.CRAB: Vector3(0, 0.79, 0.05), TidyData.SNAIL: Vector3(0, 0.95, -0.35), TidyData.MOLE: Vector3(0, 0.4, -0.32)}


## One toy near us and how it stands right now.
class Doll:
	var p: Base.Piece
	var walker: Node3D
	var skin: MeshInstance3D
	var act := Vector4(0, 0.25, 0, 0)            # reach, how high the arm points, claw open, walking
	var pose := Vector4(0, 0, 0, -1000)          # key, asleep, head turned, ground it comes out of
	var gaze := Vector4.ZERO
	var held: MeshInstance3D
	var tween: Tween
	var nap: Tween
	var sleeps := false
	var idle := 0.0                              # since it did something
	var under := false                           # the mole is out of its tub
	var mound: MeshInstance3D
	var wet_at := Vector3.INF
	var shower: CPUParticles3D
	var stale := true

	func put(what: String, i: int, to: float) -> void:
		var v: Vector4 = get(what)
		v[i] = to
		set(what, v)
		stale = true

	## A number of it goes from here to there.
	func go(t: Tween, what: String, i: int, to: float, seconds: float) -> MethodTweener:
		var from := [NAN]                         # looked up when its turn comes
		return t.tween_method(func(u: float) -> void:
			if is_nan(from[0]):
				from[0] = get(what)[i]
			put(what, i, lerpf(from[0], to, u)), 0.0, 1.0, seconds)

	func fresh() -> Tween:
		if tween != null and tween.is_valid():
			tween.kill()
		tween = walker.create_tween()
		return tween

	func drop() -> void:
		if held != null and is_instance_valid(held):
			held.queue_free()
		held = null


var tidy: Tidy
var dolls := {}                    # toy -> Doll
var _look := 0.0
var _spots := MultiMeshInstance3D.new()
var _spot := 0
var _wet_feet := {}                # player -> [until when, where the last print is, which paw]
var _heard := 0.0
var _paws := {}                    # player -> [toy, since when, how long, whether it's the key]


func _ready() -> void:
	if Net.dedicated:
		set_process(false)
		return
	process_priority = 120                 # after everybody's bodies, so a paw can go to the key
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/toy_wet.gdshader")
	_spots.material_override = m
	_spots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spots)


func clear() -> void:
	dolls.clear()
	_wet_feet.clear()
	_spots.multimesh = null


func forget(id: int) -> void:
	dolls.erase(id)


static func _drops(n: int, lives: float) -> CPUParticles3D:
	var d := CPUParticles3D.new()
	d.emitting = false
	d.amount = n
	d.lifetime = lives
	d.local_coords = false
	d.spread = 7.0
	d.gravity = Vector3(0, -9.0, 0)
	d.scale_amount_min = 0.7
	d.scale_amount_max = 1.3
	d.mesh = TidyLooks.mesh("toy_drop", func(k: MeshKit) -> void:
		var s := Soft.new()
		s.ball(Vector3.ZERO, Vector3(0.026, 0.034, 0.026), MeshKit.glow(Color("8fd3ee"), 0.18), Basis.IDENTITY, 4)
		TidyLooks.join(k, s))
	d.material_override = Scenery.material()
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return d


# ------------------------------------------------------------------ the models

## The parts of a toy that move, under a node of their own: it walks away from where it stands.
func furnish(p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var base := tidy.base
	var walker := Node3D.new()
	root.add_child(walker)
	p.parts["walker"] = walker
	var skin: MeshInstance3D
	match p.kind:
		TidyData.CRAB:
			var tool := TidyLooks.tool_for(base, p)
			p.parts["tool"] = tool
			skin = base._mesh(walker, TidyLooks.mesh("toy_crab_" + tool, func(k: MeshKit) -> void:
				k.parts = true
				ToyLooks.crab(k, tool)), ToyLooks.material(p.kind))
			skin.custom_aabb = AABB(Vector3(-0.8, -0.2, -0.8), Vector3(1.6, 2.2, 2.9))
			base._block(body, Vector3(0, 0.3, 0), Vector3(0.8, 0.6, 0.86))
		TidyData.SNAIL:
			skin = base._mesh(walker, TidyLooks.mesh("toy_snail", func(k: MeshKit) -> void:
				k.parts = true
				ToyLooks.snail(k)), ToyLooks.material(p.kind))
			skin.extra_cull_margin = 0.4
			base._block(body, Vector3(0, 0.38, -0.02), Vector3(0.56, 0.76, 1.0))
		TidyData.MOLE:
			Settings.draw_until(base._mesh(root, TidyLooks.mesh("toy_tub", func(k: MeshKit) -> void: ToyLooks.tub(k))), 85.0)
			skin = base._mesh(walker, TidyLooks.mesh("toy_mole", func(k: MeshKit) -> void:
				k.parts = true
				ToyLooks.mole(k)), ToyLooks.material(p.kind))
			skin.extra_cull_margin = 0.6
			walker.position.y = ToyLooks.TUB_SOIL
			base._block(body, Vector3(0, 0.22, 0), Vector3(0.78, 0.44, 0.78))
			base._block(body, Vector3(0, 0.62, 0), Vector3(0.42, 0.5, 0.4))
	Settings.draw_until(skin, 85.0)
	p.parts["moves"] = [skin]
	p.parts["skin"] = skin
	dolls.erase(p.id)                      # a new body: whatever it did begins anew


func _doll(p: Base.Piece) -> Doll:
	var d: Doll = dolls.get(p.id)
	if d != null and is_instance_valid(d.walker) and d.p == p:
		return d
	if p.node == null or not p.parts.has("skin") or not p.node.is_inside_tree():
		return null
	d = Doll.new()
	d.p = p
	d.walker = p.parts.walker
	d.skin = p.parts.skin
	d.sleeps = Toys.asleep(p)
	d.pose.y = 1.0 if d.sleeps else 0.0
	if d.sleeps:
		d.pose.x = 0.3
	if p.kind == TidyData.MOLE:
		d.pose.w = p.pos.y + ToyLooks.TUB_SOIL
		_nod(d, d.pose.y)
	dolls[p.id] = d
	_apply(d)
	return d


func _apply(d: Doll) -> void:
	d.stale = false
	d.skin.set_instance_shader_parameter("act", d.act)
	d.skin.set_instance_shader_parameter("pose", d.pose)
	d.skin.set_instance_shader_parameter("gaze", d.gaze)
	if d.held != null and is_instance_valid(d.held) and d.held.has_meta("in_claw"):
		d.held.position = ToyLooks.tip(d.act.x, d.act.y)


## A sleeping mole's chin comes down on the earth.
func _nod(d: Doll, much: float) -> void:
	if d.p.kind == TidyData.MOLE and not d.under:
		d.walker.rotation.x = 0.26 * much
		d.walker.position.y = ToyLooks.TUB_SOIL - 0.05 * much


# ------------------------------------------------------------------ all the time

func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = LOOKS_EVERY
		_gather()
	for d: Doll in dolls.values():
		if not is_instance_valid(d.walker) or not d.walker.is_inside_tree():
			continue
		_live(d, delta)
		if d.stale:
			_apply(d)
	if not _wet_feet.is_empty():
		_prints()
	if not _paws.is_empty():
		_touch()


## Whoever winds a toy up or pats it has a paw on it, as the others see them.
func _touch() -> void:
	for id: int in _paws.keys():
		var row: Array = _paws[id]
		var who: Player = tidy.base.world.players.get(id)
		var d: Doll = dolls.get(row[0])
		var u := (Clock.now - float(row[1])) / float(row[2])
		if who == null or who.local or who._critter == null or d == null or u >= 1.0 or u < 0.0 or who.global_position.distance_to(d.p.pos) > 2.2:
			_paws.erase(id)
			if who != null and who._critter != null and row.size() > 4:
				(who._critter._arms[row[4]] as Node3D).scale = Vector3.ONE
			continue
		var on := smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.82, 1.0, u))
		var key: Vector3 = KEYS[d.p.kind]
		var at := key + Vector3(0, 0.1, 0) if row[3] else Vector3(0, 0.66, 0.04)
		if row[3]:
			at += Vector3(0.05 * cos(u * 13.0), 0, 0.05 * sin(u * 13.0))
		at = d.walker.to_global(at)
		if row.size() < 5:                   # the paw that's nearer, and it stays that one
			row.append(int(ClosePose.shoulder(who._critter, 0).distance_squared_to(at) > ClosePose.shoulder(who._critter, 1).distance_squared_to(at)))
		ClosePose.arm_to(who._critter, row[4], at, on)


## Who's near enough to be looked after.
func _gather() -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	for p: Base.Piece in tidy.gatherers.values():
		if Toys.is_one(p.kind) and tidy.base.pieces.get(p.id) == p:
			if p.pos.distance_squared_to(eye.global_position) < SEEN * SEEN:
				_doll(p)
			elif dolls.has(p.id) and not (dolls[p.id].tween != null and dolls[p.id].tween.is_running()):
				_settle(dolls[p.id])
				dolls.erase(p.id)


## Out of sight it stands in its place again.
func _settle(d: Doll) -> void:
	d.drop()
	if is_instance_valid(d.mound):
		d.mound.queue_free()
	if is_instance_valid(d.walker):
		d.walker.position = Vector3(0, ToyLooks.TUB_SOIL if d.p.kind == TidyData.MOLE else 0.0, 0)
		d.walker.rotation = Vector3.ZERO
		d.act = Vector4(0, 0.25, 0, 0)
		_apply(d)


func _live(d: Doll, delta: float) -> void:
	var sleeps := Toys.asleep(d.p)
	if sleeps != d.sleeps:
		if not sleeps:
			_wake(d)
		elif d.idle > 0.3 + (d.p.id % 5) * 0.7:           # not all at the same moment
			_doze(d)
	var busy := d.tween != null and d.tween.is_running()
	d.idle = 0.0 if busy else d.idle + delta
	if d.idle > 0.6 and d.p.parts.get("pile_waits", false):
		TidyLooks._pile(tidy.base, d.p)
	if d.p.kind == TidyData.SNAIL and not d.sleeps:
		_creep(d, delta, busy)
	elif d.idle > HOME_AFTER and (d.under or d.walker.position.length_squared() > 0.001 and d.p.kind == TidyData.CRAB):
		_go_home(d)


func _wake(d: Doll) -> void:
	d.sleeps = false
	d.pose.x -= Clock.now * 1.6         # the key goes on from where it stood
	_night(d, 0.0, 0.55)


func _doze(d: Doll) -> void:
	d.sleeps = true
	d.pose.x = fposmod(d.pose.x + Clock.now * 1.6, TAU)
	if d.under or d.walker.position.length_squared() > 0.001 and d.p.kind == TidyData.CRAB:
		_go_home(d)
	_night(d, 1.0, 1.8)
	_sound("toy_yawn", d, -13.0, {TidyData.CRAB: 1.0, TidyData.SNAIL: 1.25, TidyData.MOLE: 0.8}[d.p.kind])


func _night(d: Doll, to: float, seconds: float) -> void:
	if d.nap != null and d.nap.is_valid():
		d.nap.kill()
	var from := d.pose.y
	d.nap = d.walker.create_tween()
	d.nap.tween_method(func(u: float) -> void:
		d.put("pose", 1, lerpf(from, to, u))
		_nod(d, d.pose.y), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## The snail rolls a little way along its bed and back, as slow as it likes, and leaves a wet line.
## Everybody sees it in the same place.
func _creep(d: Doll, delta: float, busy: bool) -> void:
	if not busy:
		var beat := Clock.now / 11.0 + d.p.id * 0.37
		var a := _place(d.p.id, floori(beat))
		var b := _place(d.p.id, floori(beat) + 1)
		var to := lerpf(a, b, smoothstep(0.1, 0.75, fposmod(beat, 1.0)))
		d.walker.position.z = move_toward(d.walker.position.z, to, delta * 0.16)
		d.walker.rotation.y = lerp_angle(d.walker.rotation.y, 0.0, 1.0 - exp(-delta * 3.0))
	var at := d.walker.global_position
	if d.wet_at.distance_squared_to(at) > 0.0121:
		d.wet_at = at
		_spill(at - d.walker.global_basis.z * 0.42, 0.34, 26.0, d.walker.global_rotation.y)


static func _place(id: int, beat: int) -> float:
	return (float(hash(Vector2i(id, beat)) % 1000) / 1000.0 - 0.5) * 0.56


func _go_home(d: Doll) -> void:
	d.idle = 0.0
	match d.p.kind:
		TidyData.CRAB:
			_rest_arm(d, d.fresh())
			_walk(d, d.p.node.global_position, d.p.node.global_rotation.y)
		TidyData.MOLE:
			var t := d.fresh()
			_sink(d, t)
			t.tween_callback(func() -> void:
				d.under = false
				d.walker.position = Vector3(0, ToyLooks.TUB_SOIL + DOWN, 0)
				d.walker.rotation = Vector3.ZERO
				d.put("pose", 3, d.p.pos.y + ToyLooks.TUB_SOIL)
				d.put("pose", 2, 0.0))
			t.tween_interval(0.35)
			t.tween_property(d.walker, "position:y", ToyLooks.TUB_SOIL, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			t.tween_callback(func() -> void:
				_crumbs(d.p.pos + Vector3.UP * ToyLooks.TUB_SOIL, 7)
				_nod(d, d.pose.y))


# ------------------------------------------------------------------ what the host says

func act(id: int, what: int, job: Dictionary) -> void:
	if Net.dedicated:
		return
	var p: Base.Piece = tidy.base.pieces.get(id)
	var bed: Base.Piece = tidy.base.pieces.get(job.get("bed", 0))
	var eye := get_viewport().get_camera_3d()
	if p == null or bed == null or eye == null or p.pos.distance_squared_to(eye.global_position) > SEEN * SEEN or not Garden.bed(bed.kind):
		return
	var d := _doll(p)
	if d == null or int(job.get("slot", 0)) >= bed.data.get("plots", []).size():
		return
	d.idle = 0.0
	match p.kind:
		TidyData.CRAB:
			if bed.kind == Greenhouse.KIND:
				if what == ToyWork.Act.DID:
					tidy.view.hop_in(p, job.item)
			elif what == ToyWork.Act.GO:
				_crab_goes(d, bed, job)
			else:
				_crab_did(d, bed, job)
		TidyData.MOLE:
			if what == ToyWork.Act.GO:
				_mole_goes(d, bed, job)
			else:
				_mole_did(d, bed, job)
		TidyData.SNAIL:
			if what == ToyWork.Act.GO:
				_snail_goes(d, bed, job)
			elif what == ToyWork.Act.DID:
				_shower_on(d, bed.pos + Vector3.UP * 0.5, 1.5)


# ------------------------------------------------------------------ crab

## Walks sideways, turned the way its scissors have to go.
func _walk(d: Doll, to: Vector3, yaw: float) -> float:
	var from := d.walker.global_position
	to.y = tidy.base._surface_under(to + Vector3.UP * 0.2)
	if absf(to.y - from.y) > 0.6:
		to.y = from.y
	var seconds := maxf(0.25, from.distance_to(to) / ToyWays.CRAB_SPEED)
	var walks := d.walker.create_tween().set_parallel(true)
	var was := d.walker.global_rotation.y
	walks.tween_method(func(u: float) -> void:
		d.walker.global_position = from.lerp(to, u)
		d.walker.global_rotation = Vector3(0, lerp_angle(was, yaw, smoothstep(0.0, 1.0, u)), 0)
		d.put("act", 3, minf(1.0, minf(u, 1.0 - u) * seconds * 8.0)), 0.0, 1.0, seconds)
	return seconds


func _rest_arm(d: Doll, t: Tween) -> void:
	t.set_parallel(true)
	d.go(t, "act", 0, 0.0, 0.25)
	d.go(t, "act", 1, 0.25, 0.3)
	d.go(t, "act", 2, 0.0, 0.2)
	d.go(t, "gaze", 3, 0.0, 0.3)
	t.set_parallel(false)


## Where the claw has to be for what stands in this place.
static func _fruit(bed: Base.Piece, slot: int) -> Vector3:
	var plot: Dictionary = bed.data.plots[slot]
	var ripe: bool = Items.CROPS.has(plot.get("crop", "")) and float(plot.grown) >= 1.0 and not plot.get("weed", false)
	return Garden.at(bed, slot) + Vector3.UP * (0.3 if ripe else 0.12)


func _crab_goes(d: Doll, bed: Base.Piece, job: Dictionary) -> void:
	var at := _fruit(bed, int(job.slot))
	var stand := ToyWays.stand(d.p, bed, int(job.slot))
	stand.y = d.p.pos.y
	var flat := Vector2(at.x - stand.x, at.z - stand.z).length()
	var ahead := sqrt(maxf(0.04, flat * flat - ToyLooks.SHOULDER.x * ToyLooks.SHOULDER.x))
	var yaw := ToyWays.facing(stand, at) - atan2(ToyLooks.SHOULDER.x, ahead)
	var walk := _walk(d, stand, yaw)
	var up := at.y - d.p.pos.y - ToyLooks.SHOULDER.y
	var out := ahead - ToyLooks.SHOULDER.z
	var reach := clampf(sqrt(out * out + up * up) - ToyLooks.FOLDED - 0.22, 0.0, ToyLooks.REACH)
	d.drop()
	d.gaze = Vector4(at.x, at.y, at.z, d.gaze.w)
	var wait := maxf(walk, float(job.due) - Clock.now - 0.35)
	var t := d.fresh()
	t.set_parallel(true)
	d.go(t, "gaze", 3, 1.0, 0.3)
	d.go(t, "act", 0, 0.0, 0.2)
	d.go(t, "act", 1, atan2(up, out), 0.4).set_delay(maxf(0.0, wait - 0.5)).set_trans(Tween.TRANS_SINE)
	d.go(t, "act", 2, 1.0, 0.3).set_delay(maxf(0.0, wait - 0.4))
	d.go(t, "act", 0, reach, 0.38).set_delay(wait).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(_sound.bind("toy_reach", d, -15.0, 1.0)).set_delay(wait)
	t.set_parallel(false)
	t.tween_interval(2.5)


func _crab_did(d: Doll, _bed: Base.Piece, job: Dictionary) -> void:
	var item: String = job.get("item", "")
	d.put("act", 2, 0.0)
	_sound("toy_snip", d, -9.0, randf_range(0.95, 1.1))
	var t := d.fresh()
	if item.is_empty():
		# Somebody was quicker. It looks at its empty claw.
		t.tween_interval(0.35)
		d.go(t, "act", 0, 0.0, 0.3)
		t.tween_callback(func() -> void:
			var claw := d.walker.to_global(ToyLooks.tip(0.0, 0.25))
			d.gaze = Vector4(claw.x, claw.y, claw.z, 1.0))
		d.go(t, "act", 2, 0.8, 0.3)
		d.go(t, "act", 2, 0.0, 0.2)
		t.tween_interval(0.6)
		_rest_arm(d, t)
		return
	d.drop()
	d.held = _thing(item)
	d.held.set_meta("in_claw", true)
	d.walker.add_child(d.held)
	d.stale = true
	t.tween_interval(0.16)
	t.set_parallel(true)
	d.go(t, "act", 0, 0.0, 0.32).set_trans(Tween.TRANS_SINE)
	d.go(t, "act", 1, 2.3, 0.5).set_delay(0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.set_parallel(false)
	if int(job.get("oops", 0)) != 0:
		_on_its_head(d, t)
	else:
		t.tween_callback(func() -> void:
			d.put("act", 2, 1.0)
			_into_basket(d))
	t.tween_interval(0.3)
	_rest_arm(d, t)


func _thing(item: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Items.mesh_of(item)
	mi.material_override = tidy.base._wood
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := mi.mesh.get_aabb()
	mi.scale = Vector3.ONE * HANDS_FULL / maxf(0.05, box.size[box.size.max_axis_index()])
	return mi


## Over its shoulder into the basket on its back.
func _into_basket(d: Doll) -> void:
	if d.held == null or not is_instance_valid(d.held):
		return
	var it := d.held
	d.held = null
	it.remove_meta("in_claw")
	_hop(it, it.position, Vector3(0, 0.5, -0.28), 0.18, 0.3, func() -> void:
		it.queue_free()
		TidyLooks._pile(tidy.base, d.p)
		_sound("nut_knock", d, -15.0, randf_range(1.2, 1.5)))


func _hop(it: Node3D, from: Vector3, to: Vector3, high: float, seconds: float, done: Callable) -> void:
	var t := it.create_tween()
	t.tween_method(func(u: float) -> void: it.position = from.lerp(to, u) + Vector3.UP * high * 4.0 * u * (1.0 - u), 0.0, 1.0, seconds)
	t.tween_callback(done)


## Not in the basket but on its two eyes. It looks up, wonders, and shakes it off.
func _on_its_head(d: Doll, t: Tween) -> void:
	var top := Vector3(0, 0.79, 0.35)
	t.tween_callback(func() -> void:
		d.put("act", 2, 1.0)
		if d.held == null:
			return
		d.held.remove_meta("in_claw")
		_hop(d.held, d.held.position, top, 0.16, 0.28, func() -> void:
			_sound("plop", d, -14.0, 1.5)
			var up := d.walker.to_global(top + Vector3(0, 0.5, 0.3))
			d.gaze = Vector4(up.x, up.y, up.z, 1.0)))
	t.tween_interval(1.25)
	for i in 4:
		t.tween_property(d.walker, "rotation:z", 0.13 if i % 2 else -0.13, 0.08)
	t.tween_property(d.walker, "rotation:z", 0.0, 0.08)
	t.tween_callback(_into_basket.bind(d))


# ------------------------------------------------------------------ mole

func _sink(d: Doll, t: Tween) -> void:
	var y := d.walker.position.y
	t.tween_property(d.walker, "position:y", y + 0.05, 0.12).set_trans(Tween.TRANS_SINE)
	t.tween_property(d.walker, "position:y", y + DOWN, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(_heap.bind(d, Vector3.INF))


## Loose earth where it's about to come up. INF: nobody's there any more.
func _heap(d: Doll, at: Vector3) -> void:
	if is_instance_valid(d.mound):
		var old := d.mound
		var away := old.create_tween()
		away.tween_property(old, "scale", Vector3(1, 0.02, 1), 0.35)
		away.tween_callback(old.queue_free)
	d.mound = null
	if not at.is_finite():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = ToyLooks.mound()
	mi.material_override = tidy.base._wood
	add_child(mi)
	mi.global_position = at
	mi.scale = Vector3(0.7, 0.02, 0.7)
	mi.create_tween().tween_property(mi, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	d.mound = mi


## A little earth hops up and falls back.
func _crumbs(at: Vector3, n: int) -> void:
	var c := CPUParticles3D.new()
	c.one_shot = true
	c.amount = n
	c.lifetime = 0.55
	c.explosiveness = 0.9
	c.direction = Vector3.UP
	c.spread = 38.0
	c.gravity = Vector3(0, -9.0, 0)
	c.initial_velocity_min = 1.0
	c.initial_velocity_max = 2.2
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.2
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = 0.12
	c.mesh = TidyLooks.mesh("toy_crumb", func(k: MeshKit) -> void:
		var s := Soft.new()
		s.ball(Vector3.ZERO, Vector3(0.032, 0.026, 0.03), ToyLooks.EARTH, Basis.IDENTITY, 5)
		TidyLooks.join(k, s))
	c.material_override = tidy.base._wood
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(c)
	c.global_position = at + Vector3.UP * 0.03
	c.emitting = true
	c.finished.connect(c.queue_free)


## Out of the earth at a place in a bed, looking at whoever stands there.
func _rise(d: Doll, t: Tween, at: Vector3, towards: Vector3) -> void:
	t.tween_callback(func() -> void:
		d.under = true
		d.walker.global_position = at + Vector3.UP * DOWN
		d.walker.global_rotation = Vector3(0, ToyWays.facing(at, towards), 0)
		d.put("pose", 3, at.y)
		d.put("pose", 2, 0.0)
		_heap(d, at))
	t.tween_interval(0.16)
	t.tween_callback(func() -> void:
		_crumbs(at, 10)
		_sound("toy_dig", d, -10.0, randf_range(0.95, 1.08)))
	t.tween_method(func(u: float) -> void: d.walker.global_position = at + Vector3.UP * lerpf(DOWN, 0.0, u), 0.0, 1.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _mole_goes(d: Doll, bed: Base.Piece, job: Dictionary) -> void:
	var at := Garden.at(bed, int(job.slot))
	var left := float(job.due) - Clock.now
	var towards: Vector3 = job.get("to", d.p.pos)
	var t := d.fresh()
	d.drop()
	d.walker.rotation.z = 0.0
	if not d.under or d.walker.global_position.y > d.pose.w + DOWN * 0.9:
		_sink(d, t)
		left -= 0.38
	if int(job.get("oops", 0)) != 0 and left > 3.2:
		var wrong := ToyWays.wrong_hole(bed, int(job.slot), int(job.get("turn", 0)))
		t.tween_interval(0.45)
		_rise(d, t, wrong, towards)
		# Here? Left, right, no.
		t.tween_interval(0.25)
		d.go(t, "pose", 2, 0.75, 0.22).set_trans(Tween.TRANS_SINE)
		t.tween_interval(0.35)
		d.go(t, "pose", 2, -0.75, 0.32).set_trans(Tween.TRANS_SINE)
		t.tween_interval(0.35)
		t.tween_callback(_sound.bind("toy_oh", d, -10.0, 1.0))
		d.go(t, "pose", 2, 0.0, 0.18)
		t.tween_method(func(u: float) -> void: d.walker.global_position = wrong + Vector3.UP * (0.04 * sin(minf(u * 6.0, PI)) + DOWN * smoothstep(0.35, 1.0, u)), 0.0, 1.0, 0.5)
		t.tween_callback(_heap.bind(d, Vector3.INF))
		left -= 3.6
	t.tween_interval(maxf(0.15, left - 1.35))
	_rise(d, t, at, towards)
	t.tween_callback(func() -> void:
		var it := _thing(str(job.get("seed", "")))
		it.scale *= 0.62
		d.held = it
		d.walker.add_child(it)
		it.position = Vector3(0, 0.13, 0.24))
	t.tween_interval(2.0)


func _mole_did(d: Doll, bed: Base.Piece, job: Dictionary) -> void:
	var at := Garden.at(bed, int(job.slot))
	var t := d.fresh()
	if str(job.get("item", "")).is_empty():
		d.drop()
		for x: float in [0.4, -0.4, 0.3, 0.0]:
			d.go(t, "pose", 2, x, 0.13)
		return
	# The seed goes into the earth, the mole after it, and there it stands.
	if d.held != null:
		var it := d.held
		d.held = null
		_hop(it, it.position, Vector3(0, -0.02, 0.2), 0.03, 0.16, it.queue_free)
	t.tween_interval(0.12)
	t.tween_method(func(u: float) -> void:
		if d.walker.global_position.distance_squared_to(at) < 0.6:
			d.walker.global_position = at + Vector3.UP * DOWN * u, 0.0, 1.0, 0.24).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		d.drop()
		_crumbs(at, 7)
		_heap(d, Vector3.INF))
	t.tween_interval(0.3)
	# Out again in its tub, if there's no more to do.
	t.tween_callback(func() -> void: d.idle = HOME_AFTER - 0.9)


# ------------------------------------------------------------------ snail

func _snail_goes(d: Doll, bed: Base.Piece, job: Dictionary) -> void:
	var left := float(job.due) - Clock.now
	var who: Player = tidy.base.world.players.get(int(job.get("oops", 0)))
	var t := d.fresh()
	if who != null and left > 2.4:
		# Those aren't tomatoes.
		_turn(d, t, who.global_position, 0.5)
		t.tween_callback(func() -> void:
			_shower_on(d, who.global_position + Vector3.UP * 0.05, 0.9)
			_wet_feet[who.id] = [Clock.now + 7.0, who.global_position, 0])
		t.tween_interval(1.1)
		t.tween_callback(func() -> void:
			d.gaze = Vector4(who.global_position.x, who.global_position.y + 0.9, who.global_position.z, 1.0)
			_sound("toy_oh", d, -10.0, 1.5))
		d.go(t, "pose", 1, 0.55, 0.12)
		t.tween_interval(0.5)
		d.go(t, "pose", 1, 0.0, 0.3)
		d.go(t, "gaze", 3, 0.0, 0.1)
	_turn(d, t, bed.pos, 0.6, 0.7)           # not so far that its chin is in the bed
	t.tween_interval(3.4)


func _turn(d: Doll, t: Tween, to: Vector3, seconds: float, most := PI) -> void:
	var from := [NAN]
	var home := d.p.node.global_rotation.y
	t.tween_method(func(u: float) -> void:
		if is_nan(from[0]):
			from[0] = d.walker.global_rotation.y
		# Its spout, not its nose, points there.
		var want := home + clampf(wrapf(ToyWays.facing(d.walker.global_position, to) + 0.12 - home, -PI, PI), -most, most)
		d.walker.global_rotation.y = lerp_angle(from[0], want, smoothstep(0.0, 1.0, u)), 0.0, 1.0, seconds)


## Water out of the spout, in a bow, onto that spot.
func _shower_on(d: Doll, to: Vector3, seconds: float) -> void:
	var from := d.walker.to_global(ToyLooks.SNAIL_ROSE)
	var flies := clampf(0.36 + 0.16 * from.distance_to(to), 0.4, 0.75)
	var v := (to - from) / flies + Vector3.UP * 4.5 * flies
	if not is_instance_valid(d.shower):
		d.shower = _drops(56, 0.6)
		d.walker.add_child(d.shower)
		d.shower.position = ToyLooks.SNAIL_ROSE
	var drops := d.shower
	drops.lifetime = flies
	drops.direction = drops.global_basis.inverse() * v.normalized()
	drops.initial_velocity_min = v.length() * 0.92
	drops.initial_velocity_max = v.length() * 1.05
	drops.emitting = true
	_sound("toy_shower", d, -13.0, 1.0)
	var t := d.walker.create_tween()
	t.tween_property(d.walker, "rotation:x", -0.1, 0.25).set_trans(Tween.TRANS_SINE)
	t.tween_interval(maxf(0.1, seconds - 0.5))
	t.tween_callback(func() -> void: drops.emitting = false)
	t.tween_property(d.walker, "rotation:x", 0.0, 0.3)
	if to.y < d.p.pos.y + 0.2:
		t.tween_callback(_spill.bind(to, 0.7, 14.0, 0.0))


# ------------------------------------------------------------------ wet spots

func _spill(at: Vector3, wide: float, dries: float, yaw: float) -> void:
	if _spots.multimesh == null:
		var quad := PlaneMesh.new()
		quad.size = Vector2.ONE
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = quad
		mm.instance_count = WET
		for i in WET:
			mm.set_instance_custom_data(i, Color(-1000, 1, 0, 0))
		_spots.multimesh = mm
		_spots.extra_cull_margin = 500.0
	at.y = tidy.base._surface_under(at + Vector3.UP * 0.2) + 0.012 + 0.0004 * (_spot % 12)
	_spots.multimesh.set_instance_transform(_spot, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(wide, 1, wide * 0.85)), at))
	_spots.multimesh.set_instance_custom_data(_spot, Color(Clock.now, dries, 0, 0))
	_spot = (_spot + 1) % WET


## Whoever was watered leaves wet prints for a few steps.
func _prints() -> void:
	for id: int in _wet_feet.keys():
		var row: Array = _wet_feet[id]
		var who: Player = tidy.base.world.players.get(id)
		if who == null or Clock.now > float(row[0]) or who.swimming:
			_wet_feet.erase(id)
			continue
		var at := who.global_position
		var step := at - (row[1] as Vector3)
		if step.length() > 0.34 and absf(at.y - tidy.base._surface_under(at + Vector3.UP * 0.2)) < 0.15:
			var side := step.cross(Vector3.UP).normalized() * (0.11 if int(row[2]) else -0.11)
			_spill(at + side, 0.17, 9.0, atan2(step.x, step.z))
			row[1] = at
			row[2] = 1 - int(row[2])


# ------------------------------------------------------------------ people

## Somebody turned the key: it's awake, and it likes that.
func wound(id: int, by: int) -> void:
	var p: Base.Piece = tidy.base.pieces.get(id)
	if p == null or Net.dedicated:
		return
	var d := _doll(p)
	if d == null:
		return
	_sound("wind_key", d, -4.0, 1.0)
	_paws[by] = [id, Clock.now, 1.25, true]
	var from := d.pose.x
	var t := d.walker.create_tween()
	t.tween_interval(0.16)
	t.tween_method(func(u: float) -> void: d.put("pose", 0, from - TAU * 2.0 * u), 0.0, 1.0, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(d.walker, "scale", Vector3(1.09, 0.9, 1.09), 0.1)
	t.tween_property(d.walker, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hearts(d, 3)
	_look_at_friend(d, by)


## A pat. Each likes it in its own way.
func petted(id: int, by: int) -> void:
	var p: Base.Piece = tidy.base.pieces.get(id)
	if p == null or Net.dedicated:
		return
	var d := _doll(p)
	if d == null:
		return
	_hearts(d, 1)
	_paws[by] = [id, Clock.now, 0.9, false]
	if d.sleeps:
		_sound("toy_yawn", d, -14.0, 1.4)
		var s := d.walker.create_tween()
		s.tween_property(d.walker, "scale", Vector3(1.05, 0.95, 1.05), 0.4).set_trans(Tween.TRANS_SINE)
		s.tween_property(d.walker, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_SINE)
		return
	_look_at_friend(d, by)
	_sound("toy_peep", d, -9.0, {TidyData.CRAB: 0.85, TidyData.SNAIL: 1.3, TidyData.MOLE: 1.0}[p.kind] * randf_range(0.96, 1.05))
	if d.tween != null and d.tween.is_running() and p.kind != TidyData.SNAIL:
		return
	var t := d.walker.create_tween()
	match p.kind:
		TidyData.CRAB:
			# Both claws up, clack, clack.
			for i in 2:
				d.go(t, "act", 1, 0.9, 0.12)
				d.go(t, "act", 2, 1.0, 0.09)
				t.tween_callback(_sound.bind("toy_snip", d, -15.0, 1.3))
				d.go(t, "act", 2, 0.0, 0.06)
			d.go(t, "act", 1, 0.25, 0.25)
		TidyData.SNAIL:
			# In with the eyes, and out again.
			d.go(t, "pose", 1, 0.62, 0.12)
			t.tween_interval(0.28)
			d.go(t, "pose", 1, 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		TidyData.MOLE:
			# It wriggles.
			for i in 5:
				t.tween_property(d.walker, "rotation:z", 0.1 if i % 2 else -0.1, 0.08)
			t.tween_property(d.walker, "rotation:z", 0.0, 0.1)


func _look_at_friend(d: Doll, by: int) -> void:
	var who: Player = tidy.base.world.players.get(by)
	if who == null or d.tween != null and d.tween.is_running():
		return
	var eye := who.global_position + Vector3.UP * 1.0
	d.gaze = Vector4(eye.x, eye.y, eye.z, 1.0)
	d.stale = true
	var t := d.walker.create_tween()
	t.tween_interval(1.6)
	d.go(t, "gaze", 3, 0.0, 0.3)


func _hearts(d: Doll, n: int) -> void:
	for i in n:
		var mi := MeshInstance3D.new()
		mi.mesh = TidyLooks.heart()
		mi.material_override = tidy.base._wood
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var from := d.p.pos + Vector3(0, 1.12, 0) + Vector3(0.17 * (i - (n - 1) * 0.5), 0, 0.1).rotated(Vector3.UP, d.p.yaw)
		mi.position = from
		mi.rotation.y = d.p.yaw
		mi.scale = Vector3.ONE * 0.01
		add_child(mi)
		var t := mi.create_tween()
		t.tween_interval(0.14 * i + (0.5 if n > 1 else 0.0))
		t.tween_property(mi, "scale", Vector3.ONE * (0.8 + 0.2 * (i % 2)), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(mi, "position", from + Vector3(0.08 * (i - (n - 1) * 0.5), 0.55, 0), 0.95).set_ease(Tween.EASE_OUT)
		t.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.2)
		t.tween_callback(mi.queue_free)


# ------------------------------------------------------------------ sounds

## Few and soft, and softer the more toys there are around.
func _sound(name_: String, d: Doll, db: float, pitch: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	if name_ != "wind_key" and now - _heard < 0.12:
		return
	_heard = now
	Sfx.play_at(name_, d.walker.global_position + Vector3.UP * 0.4, db - 1.2 * maxi(0, dolls.size() - 3), pitch, 14.0)
