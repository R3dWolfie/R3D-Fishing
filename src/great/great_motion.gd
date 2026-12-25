class_name GreatMotion
extends RefCounted
## How she moves in one act of the night. The head goes its way, and every piece of the body goes
## where it should be from there, with springs that let it lag behind and swing after. Worked out
## once, in steps of a sixtieth of a second from the start of the act, so it's the same picture
## on every computer and at every moment somebody comes in. What she does in each act is in
## GreatLeap, GreatFace, GreatFlight and GreatBye.

const T := preload("res://src/great/great_times.gd")
const STEP := 1.0 / 60.0
const KEEP := 2                      # every second step is kept
const BONES := GreatBody.BONES
const LONG := 1501.5                 # the body, without the head
const NECK := 28.2                   # it starts that far behind the middle of the head
const NOSE := 75.0                   # and the nose is that far in front of it
const PULL := 34.0                   # heavier than the world: something this big would seem to float otherwise
const GAP := LONG / (BONES - 4)
const TURN := [90.0, 66.0, 42.0, 18.0, -6.0, -31.0, -58.0, -86.0]        # the rays of the mane, from the crown down

static var _made := {}
static var _one := Mutex.new()

var begin := 0.0                     # seconds into the act
var finish := 10.0
var frames := 0
var bones := PackedVector3Array()    # BONES of them for each frame
var backs := PackedVector3Array()    # and which way her back is there
var heads: Array[Transform3D] = []
var folds := PackedFloat32Array()    # the mane: eight rays on the right, eight on the left, then the same for their tips
var strands := PackedVector3Array()  # six whiskers of eight points each
var travel := PackedFloat32Array()   # how far the head has come on its way
var pace := PackedFloat32Array()
var thick := PackedFloat32Array()    # metres, at each bone
var _far := PackedFloat32Array()     # travel at every step
var before: GreatMotion              # the act before this one: what that threw up is still in the air
var before_lasts := 0.0
var _hits: Array = []
var live := false                    # worked out as it happens (GreatVisit)


## Made once, on whatever thread asks first. `after` is for the last act: what came before it.
static func made(act: int, after := 0) -> GreatMotion:
	var key := act * 10 + after
	_one.lock()
	var it: GreatMotion = _made.get(key)
	_one.unlock()
	if it != null:
		return it
	# Nobody has to wait for this one who wants another.
	match act:
		T.Act.LEAP: it = GreatLeap.new()
		T.Act.FACE: it = GreatFace.new()
		T.Act.RIDE: it = GreatFlight.new()
		_: it = GreatBye.new(after)
	if act == T.Act.FACE:
		it.before = made(T.Act.LEAP)
		it.before_lasts = T.LEAP_LASTS
	elif act == T.Act.BYE and after == 1:
		it.before = made(T.Act.RIDE)
		it.before_lasts = T.RIDE_LASTS
	it._run()
	it.all_hits()
	_one.lock()
	if _made.has(key):
		it = _made[key]
	_made[key] = it
	_one.unlock()
	return it


## Something changed that these were worked out for: they'll be made anew.
static func forget(keys: Array) -> void:
	_one.lock()
	for key: int in keys:
		_made.erase(key)
	_one.unlock()


static func ready_for(act: int, after := 0) -> bool:
	_one.lock()
	var there := _made.has(act * 10 + after)
	_one.unlock()
	return there


## Everything that hits the sea, in the order it happens: {at, when, ring: how high the wave is that runs off,
## power: how fast the crown goes up, size: half its length and width, turn, patch: how wide the
## white water is, rest: for how long it goes on boiling, high: above the sea, when it's thrown off her}.
## Those of the act before come first, with seconds below 0: their foam and rings don't end with it.
func all_hits() -> Array:
	if _hits.is_empty():
		if before != null:
			for h: Dictionary in before.all_hits():
				h = h.duplicate()
				h.when -= before_lasts
				h.white_when -= before_lasts
				_hits.append(h)
		_hits.append_array(_own_hits())
	return _hits


func _own_hits() -> Array:
	return []


static func hit(at: Vector2, when: float, ring: float, power: float, size: Vector2, turn := 0.0, patch := 0.0, rest := 0.0, high := 0.0) -> Dictionary:
	return {"at": at, "when": when, "ring": ring, "power": power, "size": size, "turn": turn, "patch": patch, "rest": rest, "high": high, "drag": 0.0, "sheet": 0.0, "ring_at": at, "white_at": at, "white_when": when}


## A hill of water: [x, z, how high, which way it runs], and how far it reaches ahead, behind and to the side.
func swell(t: float) -> Array:
	var h := head_at(t)
	var way := Vector2(-h.basis.z.x, -h.basis.z.z).normalized()
	# Low over the water she pushes it away, and in it she has a wave before her chest.
	var low := smoothstep(52.0, 36.0, h.origin.y) * (1.0 - smoothstep(-10.0, -40.0, h.origin.y)) * clampf(fast(t) / 65.0, 0.0, 1.0)
	return [Vector4(h.origin.x + way.x * 30.0, h.origin.z + way.y * 30.0, 3.4 * low, way.angle()), Vector4(44, 130, 38, 0)]


## Where she goes through the surface, upwards and downwards seen from the head: [x, z, how thick
## she is there, how much it boils]. The last is 0 when she doesn't.
func cuts(t: float) -> Array[Vector4]:
	var out: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	var h := head_at(t)
	var quick := fast(t)
	var before := h * Vector3(0, 0, -NOSE)
	var wide := 5.0
	for k in BONES + 1:
		if k == 1 or k == 2:
			continue                       # those are in the head
		var at := h.origin if k == 0 else point(t, k - 1)
		var r := 29.0 if k == 0 else thick[k - 1]
		if (before.y > 0.0) != (at.y > 0.0):
			var part := before.y / (before.y - at.y)
			var spot := before.lerp(at, part)
			var which := 0 if before.y > 0.0 else 1
			if out[which].z <= 0.0:
				out[which] = Vector4(spot.x, spot.z, lerpf(wide, r, part), clampf(quick / 130.0, 0.07, 1.2))
		before = at
		wide = r
	return out


## Where the sea bulges over her all along: x, z and how high.
func bulge(_t: float) -> PackedVector3Array:
	return PackedVector3Array()


# ------------------------------------------------------------------ what each act says

## Lays the way out and says how far the head has come at every step.
func _plan() -> PackedFloat32Array:
	return PackedFloat32Array([0.0])


## Where the head wants to be, and how it's turned.
func _goal(_t: float, _d: float, _fast: float) -> Transform3D:
	return Transform3D.IDENTITY


## Where the piece `s` metres down the body wants to be.
func _piece(_i: int, _s: float, _t: float, _d: float) -> Vector3:
	return Vector3.ZERO


## How far she's turned over there.
func _roll(_i: int, _s: float, _t: float, _d: float, _p: Vector3) -> float:
	return 0.0


## How far one ray of the mane lies back: 0 wide open. `way` is where it points, in the world.
func _ray(_k: int, _way: Vector3, _t: float, _fast: float) -> float:
	return 1.0


## How tightly a piece is held where it wants to be, and how soon it stops swinging.
func _hold(share: float, high: float, _t: float) -> Vector2:
	var air := smoothstep(-4.0, 16.0, high)
	return Vector2(lerpf(8.0, lerpf(5.2, 3.1, share * share), air), lerpf(0.95, 0.52, air))


func _back(_i: int, _s: float, _t: float, usual: Vector3) -> Vector3:
	return usual


func _after_step(_t: float, _d: float, _at: PackedVector3Array) -> void:
	pass


# ------------------------------------------------------------------ all of it

func _run() -> void:
	_far = _plan()
	var steps := _far.size()
	finish = begin + (steps - 1) * STEP
	frames = (steps - 1) / KEEP + 1
	bones.resize(frames * BONES)
	backs.resize(frames * BONES)
	folds.resize(frames * 32)
	strands.resize(frames * 48)
	travel.resize(frames)
	pace.resize(frames)
	heads.resize(frames)
	var at := PackedVector3Array()
	var v := PackedVector3Array()
	var was := PackedVector3Array()
	var back := PackedVector3Array()
	for a: Variant in [at, v, was, back]:
		a.resize(BONES)
	var chords := PackedFloat32Array()
	for i in BONES:
		thick.append(GreatMeshes.radius((i - 1.0) / (BONES - 4), GreatBody.BIG.thick) * 10.5)
		var least := maxf(44.0, 1.45 * thick[i])
		chords.append(2.0 * least * sin(GAP / least))
	var head_at := Vector3.ZERO
	var head_v := Vector3.ZERO
	var head_was := Vector3.ZERO
	var turn := Quaternion.IDENTITY
	var spin := Vector3.ZERO
	var ray := PackedFloat32Array()
	var ray_v := PackedFloat32Array()
	ray.resize(32)
	ray_v.resize(32)
	var hair := PackedVector3Array()
	var hair_was := PackedVector3Array()
	hair.resize(48)
	hair_was.resize(48)
	for n in steps:
		var t := begin + n * STEP
		var d := _far[n]
		var fast := (_far[mini(n + 1, steps - 1)] - _far[maxi(n - 1, 0)]) / (STEP * (2.0 if n > 0 and n < steps - 1 else 1.0))
		# --- the head: a spring for where it is, and one for how it's turned
		var goal := _goal(t, d, fast)
		var to := goal.basis.get_rotation_quaternion()
		if n == 0:
			head_at = goal.origin
			head_was = head_at
			turn = to
		head_v += (81.0 * (goal.origin - head_at) + 13.0 * ((goal.origin - head_was) / STEP - head_v)) * STEP
		head_was = goal.origin
		head_at += head_v * STEP
		var off_by := to * turn.inverse()
		if off_by.w < 0.0:
			off_by = -off_by
		var angle := off_by.get_angle()
		spin += ((off_by.get_axis() * angle if angle > 0.0001 else Vector3.ZERO) * 52.0 - spin * 8.6) * STEP
		if spin.length() > 0.00001:
			turn = (Quaternion(spin.normalized(), spin.length() * STEP) * turn).normalized()
		var head := Transform3D(Basis(turn), head_at)
		# --- the body
		for i in BONES:
			var s := (i - 1) * GAP
			var p := _piece(i, s, t, d)
			if n == 0:
				at[i] = p
				was[i] = p
				v[i] = Vector3.ZERO
			var hold := _hold(clampf(s / LONG, 0.0, 1.0), at[i].y, t)
			v[i] += (hold.x * hold.x * (p - at[i]) + 2.0 * hold.y * hold.x * ((p - was[i]) / STEP - v[i])) * STEP
			was[i] = p
			at[i] += v[i] * STEP
		_keep_long(at, chords)
		for i in BONES:
			var way := (at[maxi(i - 1, 0)] - at[mini(i + 1, BONES - 1)]).normalized()
			var side := way.cross(Vector3.UP)
			var up := (side.normalized() if side.length_squared() > 0.0004 else Vector3.RIGHT).cross(way)
			var s := (i - 1) * GAP
			up = _back(i, s, t, up.rotated(way, _roll(i, s, t, d, at[i])))
			back[i] = up if n == 0 else (back[i] + (up - back[i]) * (1.0 - exp(-STEP * 6.0))).normalized()
		_after_step(t, d, at)
		_mane(ray, ray_v, head, fast, t, n == 0)
		_hair(hair, hair_was, head, n)
		if n == 0:
			# They hang as they'd hang if she had been there for a while.
			for again in 120:
				_hair(hair, hair_was, head, 1)
		if n % KEEP == 0:
			var k := n / KEEP
			travel[k] = d
			pace[k] = fast
			heads[k] = head
			for i in BONES:
				bones[k * BONES + i] = at[i]
				backs[k * BONES + i] = back[i]
			for i in 32:
				folds[k * 32 + i] = ray[i]
			for i in 48:
				strands[k * 48 + i] = hair[i]


## Its length stays what it is, and thick as she is she can't bend like a string.
func _keep_long(at: PackedVector3Array, chords: PackedFloat32Array) -> void:
	for k in 4:
		for i in BONES - 2:
			var a := at[i]
			var b := at[i + 2]
			var off := b - a
			var long := off.length()
			var least := chords[i]
			if long < least:
				var fix := off * (0.5 * (least - long) / maxf(long, 0.01) * 0.7)
				at[i] = a - fix * 0.6
				at[i + 2] = b + fix * 0.6
				at[i + 1] -= (at[i + 1] - (a + b) * 0.5) * 0.14 * minf((least - long) / 4.0, 1.0)
		for i in BONES - 1:
			var a := at[i]
			var b := at[i + 1]
			var off := b - a
			var long := off.length()
			var fix := off * (0.5 * (long - GAP) / maxf(long, 0.01) * 0.6)
			at[i] = a + fix
			at[i + 1] = b - fix


## Ray by ray, the lower ones slower. The tips come after the rest, and swing further.
func _mane(ray: PackedFloat32Array, ray_v: PackedFloat32Array, head: Transform3D, fast: float, t: float, first: bool) -> void:
	for k in 16:
		var i := k % 8
		var a := deg_to_rad(TURN[i])
		var way := head.basis * Vector3(cos(a) * (1.0 if k < 8 else -1.0), sin(a), 0)
		var want := _ray(k, way, t, fast)
		var stiff := lerpf(9.0, 5.0, i / 7.0)
		if want > 1.02:
			stiff = 13.0
		if first:
			ray[k] = want
			ray[k + 16] = want
		ray_v[k] += (stiff * stiff * (want - ray[k]) - 0.66 * stiff * ray_v[k]) * STEP
		ray[k] = clampf(ray[k] + ray_v[k] * STEP, -0.12, 1.10)
		stiff *= 0.72
		ray_v[k + 16] += (stiff * stiff * (ray[k] - ray[k + 16]) - 0.50 * stiff * ray_v[k + 16]) * STEP
		ray[k + 16] = clampf(ray[k + 16] + ray_v[k + 16] * STEP, -0.22, 1.22)


const ROOTS := [Vector3(1.22, -0.45, -5.9), Vector3(1.15, -0.62, -5.5), Vector3(0.55, -1.45, -4.95)]
const HAIR := [13.5, 14.5, 13.0]     # metres from one point to the next

## Whiskers are chains: held at the lip, dragged by whatever they go through.
func _hair(hair: PackedVector3Array, before: PackedVector3Array, head: Transform3D, n: int) -> void:
	for w in 6:
		var side := 1.0 if w < 3 else -1.0
		var root: Vector3 = ROOTS[w % 3]
		root = head * (Vector3(root.x * side, root.y, root.z) * 10.5)
		var out := (head.basis * Vector3(side * (0.85 - 0.25 * (w % 3)), -0.30 - 0.22 * (w % 3), 0.75)).normalized()
		var step: float = HAIR[w % 3]
		if n == 0:
			for i in 8:
				hair[w * 8 + i] = root + (out + head.basis.z * i * 0.4).normalized() * step * i
				before[w * 8 + i] = hair[w * 8 + i]
		hair[w * 8] = root
		for i in range(1, 8):
			var k := w * 8 + i
			var p := hair[k]
			var slow := 0.88 if p.y < 0.5 else 0.95
			# In the water they float up, or lie on it.
			var next := p + (p - before[k]) * slow + Vector3.UP * (-PULL * 0.8 if p.y > 0.0 else minf(-p.y, 4.0) * 2.0) * STEP * STEP
			before[k] = p
			hair[k] = next
		# Stiff where it grows, free at the end.
		hair[w * 8 + 1] = hair[w * 8 + 1].lerp(root + out * step, 0.35)
		hair[w * 8 + 2] = hair[w * 8 + 2].lerp(root + (out + head.basis.z * 0.35).normalized() * step * 2.0, 0.10)
		for again in 4:
			for i in range(1, 8):
				var k := w * 8 + i
				var off := hair[k] - hair[k - 1]
				var fix := off * (1.0 - step / maxf(off.length(), 0.01))
				if i == 1:
					hair[k] -= fix
					continue
				hair[k] -= fix * 0.62
				hair[k - 1] += fix * 0.38
				# As thick as a tree they bend, but they don't fold up.
				var over := hair[k] - hair[k - 2]
				var short := 1.90 * step - over.length()
				if short > 0.0:
					hair[k] += over.normalized() * short * 0.6
					hair[k - 1] += ((hair[k] + hair[k - 2]) * 0.5 - hair[k - 1]) * minf(short / step * 1.6, 0.5)


# ------------------------------------------------------------------ helpers for the acts

## A piece that goes where the head has been, `f` metres along `way`, with the wave that drives her.
func _along(way: GreatPath, f: float, s: float, phase: float, wide_in_air := 0.45) -> Vector3:
	var share := clampf(s / LONG, 0.0, 1.0)
	var p := way.at(f)
	var dir := way.way(f)
	var up_there := smoothstep(-6.0, 34.0, p.y)
	var across := Vector3(-dir.z, 0, dir.x).normalized()
	# Her thin parts swim as near to the surface as the thick ones.
	var r := GreatMeshes.radius(share, GreatBody.BIG.thick) * 10.5
	p.y += (50.0 - r) * smoothstep(-105.0, -64.0, p.y) * (1.0 - smoothstep(-40.0, -10.0, p.y))
	var wide := lerpf(3.0, 30.0, pow(share, 0.8)) + 22.0 * smoothstep(0.75, 1.0, share)
	return p + across * wide * lerpf(1.0, wide_in_air, up_there) * sin(0.0150 * s - phase)


## Metres a second at that moment, from [second, metres a second].
static func _speed(row: Array, t: float) -> float:
	if t <= row[0][0]:
		return row[0][1]
	for i in row.size() - 1:
		if t < row[i + 1][0]:
			return lerpf(row[i][1], row[i + 1][1], smoothstep(0.0, 1.0, (t - row[i][0]) / (row[i + 1][0] - row[i][0])))
	return row[-1][1]


## A head that looks along `way`, turned over by `roll`.
static func _facing(way: Vector3, roll: float) -> Basis:
	return Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.985 else Vector3.BACK) * Basis(Vector3.FORWARD, roll)


# ------------------------------------------------------------------ a moment of it

## Which two frames, and how far between them.
func _spot(t: float) -> Vector2:
	var f := clampf((t - begin) / (STEP * KEEP), 0.0, frames - 1.001)
	return Vector2(floorf(f), f - floorf(f))


func head_at(t: float) -> Transform3D:
	var q := _spot(t)
	return heads[int(q.x)].interpolate_with(heads[int(q.x) + 1], q.y)


## One point of the body.
func point(t: float, i: int) -> Vector3:
	var q := _spot(t)
	var a := int(q.x) * BONES + i
	return bones[a].lerp(bones[a + BONES], q.y)


func come(t: float) -> float:
	var q := _spot(t)
	return lerpf(travel[int(q.x)], travel[int(q.x) + 1], q.y)


func fast(t: float) -> float:
	var q := _spot(t)
	return lerpf(pace[int(q.x)], pace[int(q.x) + 1], q.y)


## The points of the body and which way its back is, into these two.
func lay(t: float, at: PackedVector4Array, up: PackedVector4Array) -> void:
	var q := _spot(t)
	var a := int(q.x) * BONES
	var b := a + BONES
	for i in BONES:
		var p := bones[a + i].lerp(bones[b + i], q.y)
		at[i] = Vector4(p.x, p.y, p.z, 1.0)
		p = backs[a + i].lerp(backs[b + i], q.y)
		up[i] = Vector4(p.x, p.y, p.z, 0.0)


func fold(t: float, into: PackedFloat32Array) -> void:
	var q := _spot(t)
	for i in 32:
		into[i] = lerpf(folds[int(q.x) * 32 + i], folds[int(q.x) * 32 + 32 + i], q.y)


func whiskers(t: float, into: PackedVector3Array) -> void:
	var q := _spot(t)
	for i in 48:
		into[i] = strands[int(q.x) * 48 + i].lerp(strands[int(q.x) * 48 + 48 + i], q.y)
