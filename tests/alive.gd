extends Bot
## How bodies move, without a picture: a neck is a neck, paws stay where they're put, springs come
## to rest and nothing flies off when the game stutters.

const WILD := {"wear": {"hat": ["straw_hat", 3], "neck": ["scarf", 1], "back": ["cape", 5]}}
var stage := Node3D.new()


func _ready() -> void:
	add_child(stage)
	Clock.now = 500.0
	seed(5)
	_necks()
	_no_gaps()
	_leads()
	_turns()
	await _paws()
	_rest()
	_stutters()
	_brakes()
	_lands()
	_own_rhythm()
	_hidden()
	_head_over_heels()
	_aboard()
	print("RESULT ok" if fails == 0 else "RESULT %d failed" % fails)
	get_tree().quit(1 if fails else 0)


## Somebody on a stand that is moved like the players of others: a root that turns, a body on it.
func somebody(animal: String, more := {}, who := 7) -> Critter:
	var root := Node3D.new()
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stage.add_child(root)
	var c := Critter.new()
	c.look = Wardrobe.of_animal(animal)
	c.look.merge((more as Dictionary).duplicate(true), true)
	c.look = Wardrobe.tidy(c.look)
	c.born = who
	c.steered = true
	root.add_child(c)
	c.set_process(false)
	return c


func off(c: Critter) -> void:
	c.get_parent().free()


func step(c: Critter, d := 1.0 / 60.0) -> void:
	Clock.now += d
	c._process(d)


## How far the head is turned on the body, and how far the body is from where its owner faces.
func neck_of(c: Critter) -> float:
	return wrapf(c.neck.rotation.y + c.head.rotation.y, -PI, PI)


func behind(c: Critter) -> float:
	return wrapf(c.sway.transform.basis.get_euler().y, -PI, PI)


func _necks() -> void:
	var worst := 0.0
	var far := 0.0
	var names := []
	for animal: String in Wardrobe.ANIMALS:
		var c := somebody(animal, {}, animal.hash())
		var most := 0.0
		for i in 900:
			if i % 25 == 0:
				c.get_parent().rotation.y = randf() * TAU
				c.head.rotation.x = randf_range(-0.9, 0.9)
				c.pace = [0.0, 0.0, 3.4, 5.6].pick_random()
			c.get_parent().position += Vector3.FORWARD.rotated(Vector3.UP, c.get_parent().rotation.y) * c.pace / 60.0
			step(c)
			most = maxf(most, absf(neck_of(c)))
			if i % 25 == 24 and c.pace == 0.0:
				far = maxf(far, absf(behind(c)))
		if most > 1.22:
			names.append(animal)
		worst = maxf(worst, most)
		off(c)
	check(names.is_empty(), "no head turns further than a neck goes: %.0f degrees at most %s" % [rad_to_deg(worst), names])


## All round the neck the body goes into the head, so nobody can look between them. Looking far down
## the nape opens a finger's breadth, as it does with everybody who has a chin.
func _no_gaps() -> void:
	var bad := []
	var widest := 0.0
	for animal: String in Wardrobe.ANIMALS:
		for size: String in Figure.SIZES:
			var c := somebody(animal, {"body": size})
			for look_up: float in [-0.9, -0.4, 0.0, 0.5, 0.9]:
				for turn: float in [-1.0, 0.0, 1.0]:
					for run: float in [0.0, 5.6]:
						c.get_parent().rotation.y = turn
						c.head.rotation.x = look_up
						c.pace = run
						for i in 14:
							step(c)
						widest = maxf(widest, open_neck(c))
						if not joined(c):
							bad.append("%s %s, up %.1f, round %.1f, at %.1f" % [animal, size, look_up, turn, run])
			# Swimming they lie down, and the head is up by as much.
			c.pace = 0.0
			c.swimming = true
			for look_up: float in [-0.9, 0.0, 0.9]:
				c.head.rotation.x = look_up + 1.15
				for i in 90:
					step(c)
				if not joined(c):
					bad.append("%s %s swims, up %.1f, " % [animal, size, look_up])
			off(c)
	print("NOTE  open by %.3f m at most, " % widest, bad.size(), " ", [-0.9, -0.4, 0.0, 0.5, 0.9].map(func(p: float) -> int: return bad.filter(func(b: String) -> bool: return b.contains("up %.1f," % p)).size()))
	check(bad.is_empty(), "head and body never come apart, for %d bodies %s" % [Wardrobe.ANIMALS.size() * Figure.SIZES.size(), bad.slice(0, 4)])


static func joined(c: Critter) -> bool:
	return open_neck(c) < 0.065


## The widest gap between the two, in metres.
static func open_neck(c: Critter) -> float:
	var into := (c.neck.transform * c.head.transform).affine_inverse()
	var widest := 0.0
	for j in 24:
		var gap := INF
		for y: float in [0.56, 0.60, 0.64, 0.68, 0.72]:
			var q := into * c.fig.body_at(TAU * j / 24.0, y) - Figure.HEAD
			var far := (q / c.fig.skull).length()
			gap = minf(gap, q.length() * (1.0 - 1.0 / maxf(far, 0.01)) if far > 1.0 else 0.0)
		widest = maxf(widest, gap)
	return widest * Critter.SCALE


## A turn starts with the eyes, then the head, then the body, and the feet take steps.
func _leads() -> void:
	var c := somebody("fox")
	for i in 60:
		step(c)
	c.get_parent().rotation.y = 1.4
	var when := {"eyes": -1, "head": -1, "body": -1, "feet": -1}
	var steps := 0
	var over := 0.0
	var foot := -1
	for i in 90:
		step(c)
		var body := 1.4 + behind(c)
		if when.eyes < 0 and absf(c.gaze.rotation.y) > 0.05:
			when.eyes = i
		if when.head < 0 and body + neck_of(c) > 0.35:
			when.head = i
		if when.body < 0 and body > 0.35:
			when.body = i
		if c._foot >= 0 and c._foot != foot:
			steps += 1
			if when.feet < 0:
				when.feet = i
		foot = c._foot
		over = maxf(over, body - 1.4)
	check(when.eyes <= when.head and when.head < when.body and when.eyes >= 0 and when.feet >= 0 and when.feet >= when.head, "eyes, head, body and feet, one after the other %s" % [when])
	check(steps >= 2 and steps <= 5, "the feet take a few small steps, %d" % steps)
	check(over > 0.02 and over < 0.3, "a little over the mark and back, %.0f degrees" % rad_to_deg(over))
	check(absf(behind(c)) < 0.05 and absf(neck_of(c)) < 0.05, "and then all of them face the same way")
	off(c)


## A small turn is only the head's. And a head that is steered looks exactly where its owner does.
func _turns() -> void:
	var c := somebody("cat")
	for i in 60:
		step(c)
	c.get_parent().rotation.y = 0.5
	for i in 30:
		step(c)
	check(absf(behind(c) + 0.5) < 0.06 and absf(neck_of(c) - 0.5) < 0.12, "a small turn is done with the head: body %.2f, head %.2f" % [0.5 + behind(c), 0.5 + behind(c) + neck_of(c)])
	for i in 200:
		step(c)
	check(absf(behind(c)) < 0.08, "after a while the body follows")
	c.aims = true
	c.get_parent().rotation.y = 0.9
	for i in 30:
		step(c)
	check(absf(behind(c)) < 0.12, "with a line out it follows at once, %.2f" % behind(c))
	c.aims = false
	var worst := 0.0
	for i in 400:
		if i % 80 == 0:
			c.get_parent().rotation.y += 0.6
			c.head.rotation.x = randf_range(-0.6, 0.6)
		step(c)
		if i % 80 > 45:
			var way := c.head.global_basis.orthonormalized() * Vector3.FORWARD
			var want: Vector3 = (c.get_parent().global_basis * Basis(Vector3.RIGHT, c.head.rotation.x)) * Vector3.FORWARD
			worst = maxf(worst, way.angle_to(want))
	check(worst < 0.16, "whoever steers a head sees it look where they look, %.0f degrees off at most" % rad_to_deg(worst))
	off(c)


func _paws() -> void:
	var c := somebody("dog", WILD)
	var worst := 0.0
	var at := Vector3(0.15, 0.55, -0.45)
	for i in 240:
		c.pace = 3.4 if i > 60 and i < 120 else 0.0
		c.get_parent().rotation.y = 1.2 * sin(i * 0.03)
		step(c)
		for arm in 2:
			var to: Vector3 = c.get_parent().global_transform * (at * Vector3(1.0 if arm else -1.0, 1, 1))
			ClosePose.arm_to(c, arm, to, 1.0)
			worst = maxf(worst, (c._arms[arm].global_transform * (c.fig.hands[arm] * 1.06)).distance_to(to))
		await get_tree().process_frame
	check(worst < 0.012, "paws that hold something stay on it, %.1f mm off at most" % (worst * 1000.0))
	check(absf(behind(c)) < 0.02, "and the body doesn't turn away from it")
	c.wave = Vector2.ZERO
	# What's in the right paw goes where the paw goes.
	var thing := Node3D.new()
	c.hand.add_child(thing)
	for i in 40:
		step(c)
	var held := c._body.global_transform.affine_inverse() * c.hand.global_position
	check(held.z < -0.15, "a paw with something in it is held out, not left hanging")
	off(c)


func _rest() -> void:
	var c := somebody("rabbit", WILD)
	for i in 120:
		c.pace = 5.6
		c.get_parent().position.x += 5.6 / 60.0
		c.get_parent().rotation.y = -PI / 2
		step(c)
	c.pace = 0.0
	var swing := 0.0
	for i in 240:
		c._quiet = minf(c._quiet, 1.0)          # no yawns in between
		step(c)
		if i < 30:
			swing = maxf(swing, -c._lean.x)
	check(swing > 0.10, "a stop swings them forward, %.2f" % swing)
	check(c._lean_v.length() < 0.08 and absf(c._squash_v) < 0.08 and c._h_v.length() < 0.25 and c._gut_v.length() < 0.05 and c._hair_v.length() < 0.2 and c._cloth_v.length() < 0.2,
		"four seconds later it has all come to rest %s" % [[c._lean_v.length(), c._squash_v, c._h_v.length(), c._gut_v.length(), c._hair_v.length(), c._cloth_v.length()]])
	check(absf(c._lean.x) < 0.05 and absf(c._squash) < 0.06 and c.sway.position.length() < 0.07, "standing straight")
	off(c)


func _wild(c: Critter) -> bool:
	for v: float in [c._h.x, c._h.y, c._h.z, c._lean.x, c._lean.y, c._squash, c._gut.length(), c._hair.length(), c._cloth.length(), c._tip.length(), c._w.length(), c._e.length(), c._a.length() * 0.7, c._yaw_v / 10.0]:
		if not is_finite(v) or absf(v) > 3.3:
			print("NOTE  wild number %.2f" % v)
			return true
	var how := "h %v lean %v squash %.2f gut %.2f hair %.2f cloth %.2f tip %.2f tail %.2f ears %.2f arms %.2f sway %v body %.2f" % [c._h, c._lean, c._squash, c._gut.length(), c._hair.length(), c._cloth.length(), c._tip.length(), c._w.length(), c._e.length(), c._a.length(), c.sway.position, c._body.scale.y]
	var up := (c.sway.transform * c._body.transform).basis.orthonormalized().y.y
	var wild := not c.sway.transform.is_finite() or up < 0.75 or c.sway.position.length() > 0.45 or c._body.scale.y < 0.8 or c._body.scale.y > 1.55
	if wild:
		print("NOTE  wild: ", how, " up ", up)
	return wild


func _stutters() -> void:
	var bad := []
	for how: Array in [["ten a second", [0.1]], ["five a second", [0.2]], ["a pause now and then", [0.016, 0.016, 0.016, 1.9]], ["fast and slow", [0.004, 0.12, 0.007, 0.05]], ["very fast", [0.0035]]]:
		var c := somebody("dragon", WILD, 99)
		var dizzy := false
		for i in 900:
			var d: float = how[1][i % how[1].size()]
			if i % 11 == 0:
				c.get_parent().rotation.y = randf() * TAU
				c.pace = [0.0, 3.4, 5.6].pick_random()
				c.sitting = randf() < 0.1
				c.wave = Vector2(randf(), randf_range(-2.4, 0.5)) if randf() < 0.3 else Vector2.ZERO
			c.get_parent().position += Vector3.FORWARD.rotated(Vector3.UP, c.get_parent().rotation.y) * c.pace * minf(d, 0.3)
			c.get_parent().position.y = maxf(0.0, sin(i * 0.4)) * 0.8 if i % 200 > 150 else 0.0
			step(c, d)
			dizzy = dizzy or _wild(c)
		if dizzy:
			bad.append(how[0])
		off(c)
	check(bad.is_empty(), "nothing flies off at any speed the game runs at %s" % [bad])
	# After a pause nobody shakes.
	var c := somebody("sheep")
	for i in 60:
		c.pace = 5.6
		c.get_parent().position.x += 0.09
		step(c)
	c.pace = 0.0
	c.get_parent().position += Vector3(8, 0, 3)
	step(c, 4.0)
	step(c)
	check(c._lean_v.length() < 0.05 and absf(c._squash_v) < 0.05 and absf(neck_of(c)) < 0.05 and absf(behind(c)) < 0.05, "after a pause they stand as if nothing had been")
	off(c)


func _brakes() -> void:
	var c := somebody("otter")
	var root: Node3D = c.get_parent()
	var v := Vector3.ZERO
	var back := 0.0
	var braked := false
	var late := 0.0
	for i in 150:
		var way := 1.0 if i < 75 else -1.0
		root.rotation.y = -PI / 2 * way
		v = v.lerp(Vector3(5.0 * way, 0, 0), 1.0 - exp(-12.0 / 60.0))
		root.position += v / 60.0
		c.pace = v.length()
		step(c)
		braked = braked or c._brake > 0.0
		if i >= 75 and i < 95:
			back = maxf(back, c._lean.x)
		if i == 149:
			late = behind(c)
	check(braked and back > 0.06, "who turns about while running leans back first, %.2f" % back)
	check(absf(late) < 0.15 and c._slip.length() < 0.01, "and is off the other way soon after")
	off(c)


func _lands() -> void:
	var c := somebody("human")
	var root: Node3D = c.get_parent()
	for i in 30:
		step(c)
	var tall := 0.0
	var flat := 9.0
	var feet := 0.0
	for i in 90:
		var s := i / 60.0
		root.position.y = maxf(0.0, 6.2 * s - 8.0 * s * s)
		step(c)
		if root.position.y > 0.2:
			tall = maxf(tall, c._body.scale.y)
			feet = maxf(feet, c.hips[0].position.y)
		elif s > 0.6:
			flat = minf(flat, c._body.scale.y)
	check(tall > Critter.SCALE * 1.05 and flat < Critter.SCALE * 0.93 and feet > 0.03, "a jump stretches them, tucks the feet in and squashes them when they land (%.2f, %.2f)" % [tall / Critter.SCALE, flat / Critter.SCALE])
	off(c)


## Two who stand side by side for a minute never do the same at the same moment.
func _own_rhythm() -> void:
	var pair := [somebody("fox", {}, 3), somebody("fox", {}, 4)]
	pair[1].get_parent().position.x = 1.4
	var both := 0
	var acts := [{}, {}]
	var shut := 0
	var once := 0
	for i in 60 * 120:
		Clock.now += 1.0 / 60.0
		for c: Critter in pair:
			c._process(1.0 / 60.0)
		for k in 2:
			if pair[k]._act != CritterLife.Act.NOTHING:
				acts[k][pair[k]._act] = true
		if pair[0]._act != CritterLife.Act.NOTHING and pair[0]._act == pair[1]._act and absf(pair[0]._act_t - pair[1]._act_t) < 0.2:
			both += 1
		if pair[0]._blink <= 0.0 or pair[1]._blink <= 0.0:
			once += 1
			shut += int(pair[0]._blink <= 0.0 and pair[1]._blink <= 0.0)
	check(both == 0 and acts[0].size() >= 3 and acts[1].size() >= 3, "in two minutes they find %d and %d things to do, never the same at once" % [acts[0].size(), acts[1].size()])
	check(shut < once / 5, "and don't blink together")
	check(absf(pair[0]._breath - pair[1]._breath) > 0.01, "each breathes at their own pace")
	for c in pair:
		off(c)


func _hidden() -> void:
	var c := somebody("wolf")
	step(c)
	var was := c._clock
	c.visible = false
	for i in 10:
		step(c)
	check(c._clock == was, "whom nobody can see does nothing at all")
	c.visible = true
	step(c)
	check(c._clock > was and not _wild(c), "and comes back as if nothing had been")
	off(c)


## A somersault, a fall over the nose, a roll in the water: they go round, but they face where they
## did, every single frame, and come out of it the way they went in.
func _head_over_heels() -> void:
	var worst := 0.0
	var step_ := 0.0
	var neck := 0.0
	var where := ""
	for how: String in ["forward", "back", "roll"]:
		for facing: float in [0.0, 1.0, PI * 0.5, -2.4, PI]:
			for frames: int in [24, 36, 47]:
				var c := somebody("sheep")
				c.get_parent().rotation.y = facing
				c.swimming = how == "roll"
				for i in 50:
					step(c)
				var before := c._yaw
				for i in frames + 30:
					var by := TAU * minf(1.0, float(i) / frames)
					c.rotation = Vector3(-by if how == "forward" else (by if how == "back" else 0.0), 0.0, by if how == "roll" else 0.0)
					step(c)
					var off_ := absf(wrapf(c._yaw - facing, -PI, PI))
					if off_ > worst:
						worst = off_
						where = "%s at %.1f, frame %d of %d" % [how, facing, i, frames]
					step_ = maxf(step_, absf(wrapf(c._yaw - before, -PI, PI)))
					neck = maxf(neck, absf(neck_of(c)))
					before = c._yaw
				off(c)
	check(worst < 0.02 and step_ < 0.02 and neck < 0.1, "head over heels they face the same way all along: %.3f off at most, %.3f in a frame, the neck %.2f (%s)" % [worst, step_, neck, where])


## A boat that races along and rocks: whoever stands on it stands still, and whoever sits in it
## leans with it, with a head that keeps more level.
func _aboard() -> void:
	var boat := Node3D.new()
	stage.add_child(boat)
	var c := somebody("fox", WILD)
	var root: Node3D = c.get_parent()
	c.ground = boat
	var moved := 0.0
	for i in 240:
		boat.position += Vector3(9.0, 3.0 * cos(i * 0.1), 0) / 60.0
		boat.rotation.y = 0.8 * sin(i * 0.02)
		root.global_transform = boat.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.4, 0.5, -1.0))
		step(c)
		if i > 10:
			moved = maxf(moved, maxf(c._v.length(), absf(behind(c))))
	check(moved < 0.02 and c._air == 0, "standing on a boat that races along is standing still, %.3f" % moved)
	c.sitting = true
	c.tilt = Basis(Vector3.RIGHT, 0.5)
	for i in 90:
		step(c)
	var trunk := (c.sway.global_basis * Vector3.UP).angle_to(Vector3.UP)
	var crown := (c.head.global_basis.orthonormalized() * Vector3.UP).angle_to(Vector3.UP)
	check(absf(trunk - 0.5) < 0.1 and crown < 0.35, "sitting in it they tip with the hull, and hold their heads more level (%.2f, %.2f)" % [trunk, crown])
	off(c)
	boat.free()
	# Up a ladder and off at the top: they're on their feet again.
	var d := somebody("otter")
	for i in 60:
		d.get_parent().position.y += 3.6 / 60.0
		step(d)
	for i in 30:
		step(d)
	check(d._air == 0, "at the top of a ladder they stand on their feet")
	off(d)
