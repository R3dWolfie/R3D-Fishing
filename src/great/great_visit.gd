class_name GreatVisit
extends GreatMotion
## Far out, once that night is over: how she moves when she comes up beside somebody's boat. The acts of
## the night are worked out beforehand, this can't be: she goes along with a boat that goes where it likes.
## Everybody works it out for themselves from what the host said (who, which way round, which kind, since when)
## and from where that boat is, and a spring pulls all of them to the same place. The rest of her lies round the
## islands, where the sea falls off into the deep, and follows from where the head is.

enum Kind { ALONG, ASLEEP, LITTLE, BUOY, LIGHTS, HOME }

const GLOWS := 5.0                   # seconds until her stripes are bright, deep below
const RISES := 6.0                   # she comes up
const UP := 12.5                     # and is there
const STAYS := 62.0                  # by then she leaves
const SINKS := 13.0                  # so long that takes
const DEEP := -80.0                  # where the rest of her swims
const ROUND := 538.0                 # and how far from home
const AHEAD := 33.0                  # so far before the middle of her head the boat is: by her eyes and her snout
const FAR := 15.0                    # between her cheek and the boat, while it's going
const NEAR := 6.0                    # and once it lies still
const CHIN := 3.5                    # so high the middle of her head is while she swims, with her chin in the water
const LOW := -3.0                    # and once she lies beside us: her eyes are just over the boat then
const UNDER := 15.0                  # so far below the waves her back is while she comes: her light still shows
const BUMP := 5.0                    # by then her nose is at the boat (HOME)
const PUSHES := 9.0                  # so long she pushes
const SHOVE := 8.0                   # metres a second

var kind := Kind.ALONG
var who := 0                         # the one she visits
var turn := 1.0                      # which way round the islands she swims
var number := 0                      # the how many-th time it is: no two are quite the same
var t := 0.0
var ends := STAYS                    # the second at which she leaves
var goal_at := Vector3.ZERO          # where that boat is
var goal_v := Vector3.ZERO
var still := 0.0                     # 1: it lies still, so she comes close
var speed := 0.0
var petted: Array = []               # seconds
var high := 0.0                      # how far up she looks: somebody hangs over her in the air
var lit := 0.0
var purr := 0.0
var shut := 0.0                      # her eyes
var _at := Vector3.ZERO              # the head
var _v := Vector3.ZERO
var _look := Vector2(0, -1)          # which way it points
var _nod := 0.0
var _roll_ := 0.0
var _place := Vector3.INF            # where she sleeps, or where her nose met the boat
var _phase := 0.0
var _going := false                  # it began here: nothing to catch up with any more
var _left := 0.0                     # what's left of a sixtieth
var _heads: Array[Transform3D] = [Transform3D(), Transform3D()]
var _folds := [PackedFloat32Array(), PackedFloat32Array()]
var _folds_v := PackedFloat32Array()
var _strand := [PackedVector3Array(), PackedVector3Array()]
var _strand_was := PackedVector3Array()
var _wet_at := -1.0


func _init(row: Array) -> void:
	live = true
	kind = row[0]
	who = row[1]
	turn = row[2]
	number = row[3]
	bones.resize(BONES)
	backs.resize(BONES)
	for i in BONES:
		thick.append(GreatMeshes.radius((i - 1.0) / (BONES - 4), GreatBody.BIG.thick) * 10.5)
	for k in 2:
		_folds[k].resize(32)
		_strand[k].resize(48)
	_folds_v.resize(32)
	_strand_was.resize(48)
	if kind == Kind.LIGHTS:
		ends = 34.0
	elif kind == Kind.HOME:
		ends = BUMP + PUSHES + 5.0


static func row_ok(row: Variant) -> bool:
	return row is Array and row.size() == 4 and row[0] is int and row[0] >= 0 and row[0] <= Kind.HOME and row[1] is int and (row[2] is float or row[2] is int) and absf(row[2]) == 1.0 and row[3] is int


func over() -> bool:
	return t > ends + SINKS


## Is she up, so that one can lay a paw on her?
func here() -> bool:
	return kind != Kind.LIGHTS and t > UP - (UP - BUMP if kind == Kind.HOME else 0.0) and t < ends + 1.0


func head() -> Transform3D:
	return _heads[0].interpolate_with(_heads[1], clampf(_left / STEP, 0.0, 1.0))


# ------------------------------------------------------------------ moment by moment

## On to that second. The boat is at `spot` now.
func go(second: float, spot: Vector3, delta: float) -> void:
	if delta > 0.0 and _going:
		var v := (spot - goal_at) / delta
		if v.length() < 60.0:
			goal_v = goal_v.lerp(v, 1.0 - exp(-delta * 2.5))
	goal_at = spot
	var gone := second - t
	t = second
	if not _going or gone > 1.5 or gone < -1.5:
		_begin_here()
	still = move_toward(still, 1.0 if Vector2(goal_v.x, goal_v.z).length() < 1.6 else 0.0, delta * 0.35)
	_left += minf(delta, 0.1)
	while _left >= STEP:
		_left -= STEP
		_heads[0] = _heads[1]
		_folds[0] = _folds[1].duplicate()
		_strand[0] = _strand[1].duplicate()
		_moment(t - _left)
	_lie(head())
	_shine()


## Somebody comes in the middle, or it begins: she's where she should be by now.
func _begin_here() -> void:
	_going = true
	_left = 0.0
	goal_v = Vector3.ZERO
	var want := _want(t)
	_at = want.at
	_look = want.look
	_nod = want.nod
	_roll_ = want.roll
	_v = Vector3.ZERO
	_heads[1] = _pose()
	_heads[0] = _heads[1]
	for again in 90:
		_mane(_folds[1], _folds_v, _heads[1], 0.0, t, again == 0)
		_hair(_strand[1], _strand_was, _heads[1], again)
	_folds[0] = _folds[1].duplicate()
	_strand[0] = _strand[1].duplicate()


func _moment(second: float) -> void:
	var want := _want(second)
	if second > ends and kind != Kind.ASLEEP:
		# Away from there: only how fast and how deep counts now.
		var v: Vector3 = want.v
		v.y = clampf(((want.at as Vector3).y - _at.y) * 0.9, -16.0, 8.0)
		_v = _v.lerp(v, 1.0 - exp(-STEP * 1.3))
	else:
		var hold := 4.5 if kind == Kind.HOME else 1.7
		_v += ((want.at - _at) * hold * hold + (want.v - _v) * 2.0 * hold) * STEP
	var ahead := Vector3(_look.x, 0, _look.y)
	var along := _v.dot(ahead)
	if along < -0.4 and kind != Kind.HOME:
		_v -= ahead * (along + 0.4)               # she doesn't swim backwards
	_v = _v.limit_length(46.0)
	_at += _v * STEP
	speed = lerpf(speed, maxf(_v.dot(ahead), 0.0), STEP * 4.0)
	_look = Vector2.from_angle(lerp_angle(_look.angle(), (want.look as Vector2).angle(), STEP * 0.9))
	_nod = lerpf(_nod, want.nod, STEP * 1.6)
	_roll_ = lerpf(_roll_, want.roll, STEP * 1.2)
	_phase += STEP * (0.30 + speed * 0.019)
	travel_now += speed * STEP
	_heads[1] = _pose()
	_mane(_folds[1], _folds_v, _heads[1], speed, second, false)
	_hair(_strand[1], _strand_was, _heads[1], 1)
	if _wet_at < 0.0 and _at.y > -14.0:
		_wet_at = second


var travel_now := 0.0


func _pose() -> Transform3D:
	var way := Vector3(_look.x, tan(_nod), _look.y).normalized()
	return Transform3D(_facing(way, _roll_), _at)


## Where her head should be at that second, which way it should look and how fast it goes there.
func _want(s: float) -> Dictionary:
	var flat := Vector2(goal_at.x, goal_at.z)
	var out := flat.normalized() if flat.length() > 1.0 else Vector2(0, -1)
	var along := out.orthogonal() * -turn                 # the way she swims round
	var up := smoothstep(0.0, 1.0, (s - RISES) / (UP - RISES))
	var flat_v := Vector2(goal_v.x, goal_v.z)
	var breath := 0.45 * sin(s * 0.86) + 0.20 * sin(s * 0.41 + number)
	if s > ends and kind != Kind.ASLEEP:
		# She draws away from the boat and goes under, and only down there she swims on: her neck and her mane are
		# wider than her head.
		var k := smoothstep(0.0, 1.0, (s - ends) / (SINKS - 3.0))
		var here_ := Vector2(_at.x, _at.z)
		out = here_.normalized()
		if kind == Kind.HOME:
			# Straight down and back, with her eyes on us for as long as they're out of the water.
			return {"at": Vector3(_at.x, lerpf(CHIN, DEEP, k), _at.z), "v": Vector3(out.x, 0, out.y) * 7.0 * smoothstep(0.5, 4.0, s - ends), "look": -out, "nod": 0.0, "roll": 0.0}
		along = out.orthogonal() * -turn
		var way := (along + out * clampf((ROUND - here_.length()) / 70.0, -1.0, 1.0)).normalized()
		var on := smoothstep(4.5, 9.0, s - ends)
		return {"at": Vector3(_at.x, lerpf(CHIN, DEEP, k), _at.z), "v": Vector3(way.x, 0, way.y) * 13.0 * on + Vector3(out.x, 0, out.y) * 7.5 * (1.0 - on), "look": way, "nod": -0.30 * GreatTimes.between(s, ends, ends + 3.0, ends + 6.0, ends + 10.0), "roll": 0.0}
	if kind == Kind.HOME:
		# From outside, under water, and then her nose at the hull.
		if not _place.is_finite() or s < BUMP:
			_place = Vector3(flat.x, 0, flat.y)
		out = Vector2(_place.x, _place.z).normalized()
		var push := SHOVE * GreatTimes.ease(s, BUMP - 0.4, 1.6) * float(s > BUMP - 0.4)
		var come := smoothstep(0.0, 1.0, s / BUMP)
		var gone := maxf(s - BUMP, 0.0) * SHOVE
		var r := Vector2(_place.x, _place.z).length() + TIP + 3.0 + 70.0 * (1.0 - come) - gone
		var spot := out * r
		return {"at": Vector3(spot.x, lerpf(-62.0, 1.5 + breath, smoothstep(0.35, 1.0, come)), spot.y), "v": Vector3(-out.x * push, 0, -out.y * push), "look": -out, "nod": 0.30 * GreatTimes.between(s, 0.5, 2.0, BUMP - 0.6, BUMP + 0.6), "roll": 0.0}
	if kind == Kind.ASLEEP:
		# Beside where the boat was going to be, on her back, and there she stays.
		if not _place.is_finite() or s < RISES:
			var r := maxf(flat.length() + 52.0, 452.0)
			var spot := out * r + along * 78.0
			_place = Vector3(spot.x, 0, spot.y)
		out = Vector2(_place.x, _place.z).normalized()
		along = out.orthogonal() * -turn
		var down := smoothstep(ends, ends + SINKS - 1.0, s)
		var y := lerpf(lerpf(-64.0, -10.5, smoothstep(0.0, 1.0, (s - 2.0) / (UP + 2.0))), DEEP, down) + 0.8 * sin(s * 0.62)
		return {"at": Vector3(_place.x, y, _place.z), "v": Vector3.ZERO, "look": along, "nod": 0.05, "roll": PI * turn}
	# Beside it on the side away from the islands, a little behind, and closer once it lies still.
	var calm_ := smoothstep(0.0, 1.0, still) * float(high < 0.1)
	var look := (-out.orthogonal() * turn).rotated(turn * lerpf(0.05, 0.36, calm_) * up)
	# The boat's place is by her snout, so many metres from her cheek.
	var wide := cheek(-AHEAD) + lerpf(FAR, NEAR, calm_) + 26.0 * high
	var beside := flat + look * -AHEAD - look.rotated(PI / 2) * turn * wide
	# Until then: from below the boat, and a little behind it.
	var far := out.rotated(turn * lerpf(-120.0, -AHEAD, smoothstep(0.0, 1.0, s / UP)) / maxf(flat.length(), 200.0)) * (flat.length() + lerpf(6.0, wide, up))
	var spot := far.lerp(beside, up)
	var at := Vector3(spot.x, lerpf(lerpf(-96.0, -80.0, smoothstep(0.0, 4.0, s)), lerpf(CHIN, LOW, calm_) + breath, up), spot.y)
	# Half of the time she dips her chin once and blows, or lets herself fall back and comes again.
	if number % 2 == 0:
		at.y -= 7.0 * GreatTimes.between(s, 30.0, 32.0, 33.0, 35.5)
	if kind == Kind.LIGHTS:
		at = Vector3(spot.x, DEEP + 16.0 * up, spot.y)
	return {"at": at, "v": Vector3(flat_v.x, 0, flat_v.y), "look": look, "nod": 0.34 * GreatTimes.between(s, RISES, RISES + 2.0, UP - 2.0, UP + 1.0) + 0.42 * high * up, "roll": turn * 0.10 * calm_ * up + 0.03 * sin(s * 0.37 + number)}


## Half as wide as her head is there at the water, in metres, measured on her: every 10 m from the tip of her nose.
const CHEEK := [0.5, 14.0, 15.0, 15.0, 16.5, 21.0, 27.0, 30.0, 32.0, 32.5, 32.5]
const TIP := 78.0                    # so far the tip of her nose is before the middle of her head

static func cheek(z: float) -> float:
	var x := clampf((z + TIP) / 10.0, 0.0, CHEEK.size() - 1.001)
	return lerpf(CHEEK[int(x)], CHEEK[int(x) + 1], sqrt(x) if x < 1.0 else x - int(x))


## The rest of her, from the head backwards: it bends no tighter than something that thick can, until it lies
## round the islands in the deep.
func _lie(h: Transform3D) -> void:
	var back := h.basis.z
	var p := h.origin + back * (NECK - GAP)
	bones[0] = p
	p += back * GAP
	bones[1] = p
	var way := Vector2(back.x, back.z).normalized()
	if way == Vector2.ZERO:
		way = Vector2(0, 1)
	var top := p.y
	var over_ := kind == Kind.ASLEEP
	for i in range(2, BONES):
		var s := (i - 1) * GAP
		var spot := Vector2(p.x, p.z)
		var out := spot.normalized()
		# Close behind the head it goes where the head has been, further on out to where it's deep.
		var want := (out.orthogonal() * turn + out * clampf((ROUND - spot.length()) / 85.0, -1.6, 1.6) * smoothstep(120.0, 420.0, s)).normalized()
		way = way.rotated(clampf(way.angle_to(want) * 0.30, -0.23, 0.23))
		var y := lerpf(top, minf(top, lerpf(-thick[i] - UNDER, DEEP, smoothstep(480.0, 900.0, s))), smoothstep(20.0, 190.0, s))
		if over_:
			# Belly up: so much of it lies out of the water as an island has.
			y = lerpf(top, -thick[i] + 10.0, smoothstep(20.0, 110.0, s))
			y = lerpf(y, DEEP, smoothstep(250.0, 420.0, s))
			y = minf(y, lerpf(top + 40.0, top, smoothstep(-20.0, -50.0, top)))
		elif here():
			# Somewhere behind her a coil rises and goes down again.
			var far := 420.0 + 60.0 * (number % 3)
			y += 92.0 * exp(-pow((s - far) / 92.0, 2.0)) * GreatTimes.between(t, UP + 3.0, UP + 10.0, ends - 9.0, ends) * (0.62 + 0.38 * sin(t * 0.23 + number))
		var drop := clampf(y - p.y, -GAP * 0.8, GAP * 0.8)
		var long := sqrt(GAP * GAP - drop * drop)
		p += Vector3(way.x * long, drop, way.y * long)
		var share := clampf(s / LONG, 0.0, 1.0)
		var wave := lerpf(1.0, 24.0, pow(share, 0.8)) * smoothstep(60.0, 260.0, s) * sin(0.0150 * s - _phase) * (0.25 if over_ else 1.0)
		bones[i] = p + Vector3(-way.y, 0, way.x) * wave
	for i in BONES:
		var dir := (bones[maxi(i - 1, 0)] - bones[mini(i + 1, BONES - 1)]).normalized()
		var side := dir.cross(Vector3.UP).normalized()
		var s := (i - 1) * GAP
		var roll := _roll_ * (1.0 - smoothstep(330.0, 800.0, s)) if over_ else 0.0
		backs[i] = side.cross(dir).rotated(dir, roll + 0.10 * sin(0.010 * s - t * 0.4) * smoothstep(80.0, 300.0, s))


## Laid back while she swims, half open when she lies beside you.
func _ray(_k: int, way: Vector3, s: float, _fast: float) -> float:
	var want := lerpf(0.62, 0.95, smoothstep(2.0, 14.0, speed)) - 0.45 * clampf(maxf(still * 0.8, _petted()), 0.0, 1.0)
	if kind == Kind.ASLEEP:
		want = 1.03 + 0.03 * sin(s * 0.62)
	want += 0.45 * clampf(-way.y * 1.3 - 0.1, 0.0, 1.0) * (1.0 - want)
	# Until she's up all of it lies flat, or its points would stick out of the sea before her.
	return lerpf(want, 1.06, maxf(smoothstep(-16.0, -34.0, _at.y), smoothstep(ends - 2.0, ends + 0.6, s)))


func _petted() -> float:
	var much := 0.0
	for at: float in petted:
		much = maxf(much, GreatTimes.between(t, at, at + 0.7, at + 3.4, at + 6.0))
	return much


func _shine() -> void:
	lit = smoothstep(0.0, GLOWS if kind != Kind.HOME else 2.6, t) * (1.0 - smoothstep(ends + 3.0, ends + SINKS - 1.5, t))
	lit *= lerpf(1.45, 0.92, smoothstep(RISES + 2.0, UP + 2.0, t)) if kind != Kind.LIGHTS else 1.35
	if kind == Kind.ASLEEP:
		lit *= lerpf(0.62, 1.0, _petted()) * (1.0 + 0.18 * sin(t * 0.62))
	purr = 0.0 if not here() else maxf(0.22 * smoothstep(UP, UP + 4.0, t), _petted())
	if kind == Kind.ASLEEP:
		purr = maxf(purr, (0.20 + 0.14 * sin(t * 0.62)) * float(here()))
	elif kind == Kind.LIGHTS:
		purr = 0.16 * GreatTimes.between(t, 8.0, 14.0, ends - 6.0, ends)
	lit *= 1.0 + 0.28 * purr * sin(t * 3.4)


# ------------------------------------------------------------------ what the sea and the pictures ask

func head_at(_t: float) -> Transform3D:
	return head()


func point(_t: float, i: int) -> Vector3:
	return bones[i]


func come(_t: float) -> float:
	return travel_now


func fast(_t: float) -> float:
	return speed


func lay(_t: float, at: PackedVector4Array, up: PackedVector4Array) -> void:
	for i in BONES:
		at[i] = Vector4(bones[i].x, bones[i].y, bones[i].z, 1.0)
		up[i] = Vector4(backs[i].x, backs[i].y, backs[i].z, 0.0)


func fold(_t: float, into: PackedFloat32Array) -> void:
	var k := clampf(_left / STEP, 0.0, 1.0)
	for i in 32:
		into[i] = lerpf(_folds[0][i], _folds[1][i], k)


func whiskers(_t: float, into: PackedVector3Array) -> void:
	var k := clampf(_left / STEP, 0.0, 1.0)
	for i in 48:
		into[i] = _strand[0][i].lerp(_strand[1][i], k)


## A wave before her chest, and one before her nose when she pushes.
func swell(_t: float) -> Array:
	var h := head()
	var way := Vector2(-h.basis.z.x, -h.basis.z.z).normalized()
	var low := smoothstep(-34.0, -8.0, h.origin.y) * (0.25 + 0.9 * clampf(speed / 14.0, 0.0, 1.0)) * float(kind != Kind.ASLEEP)
	return [Vector4(h.origin.x + way.x * 48.0, h.origin.z + way.y * 48.0, 1.15 * low, way.angle()), Vector4(30, 90, 30, 0)]


## Light that wells up from her while she's still below: where, and how much.
func well() -> Vector3:
	var h := head()
	var much := GreatTimes.between(t, 2.0, 5.0, UP - 2.4, UP)
	if kind == Kind.HOME:
		much = GreatTimes.between(t, 0.2, 2.2, BUMP - 1.2, BUMP)
	elif kind == Kind.LIGHTS:
		much = GreatTimes.between(t, 2.0, 6.0, ends - 3.0, ends + 5.0)
	elif kind == Kind.ASLEEP:
		much *= 0.6
	if much <= 0.0:
		return Vector3.ZERO
	var way := -h.basis.z
	var up := smoothstep(-60.0, -16.0, h.origin.y)
	var far := lerpf(70.0, 26.0, up)               # first below the boat, then where she comes up
	return Vector3(h.origin.x + way.x * far, h.origin.z + way.z * far, much * (0.17 + 0.03 * sin(t * TAU / 1.9)))


## The sea opens over her as she comes up, softly.
func all_hits() -> Array:
	if _hits.is_empty() and _wet_at >= 0.0 and kind != Kind.LIGHTS:
		var h := head()
		_hits.append(hit(Vector2(h.origin.x - h.basis.z.x * 20.0, h.origin.z - h.basis.z.z * 20.0), _wet_at, 0.0, 9.0 if kind == Kind.ASLEEP else 15.0, Vector2(46, 24), atan2(-h.basis.z.z, -h.basis.z.x), 34.0, 3.0))
	return _hits


# ------------------------------------------------------------------ who's near her

## How far that is from her skin, about.
func gap(at: Vector3) -> float:
	var p := head().affine_inverse() * at
	var z := clampf(p.z, -TIP, 26.0)
	return Vector3(maxf(absf(p.x) - cheek(z), 0.0), maxf(absf(p.y) - 15.0, 0.0), p.z - z).length() - maxf(cheek(z) - absf(p.x), 0.0) * float(absf(p.y) < 15.0 and p.z == z)


## Nobody ends up inside her: which way and how fast somebody afloat there is carried, `room` metres wide.
func shove(at: Vector3, room := 2.4) -> Vector3:
	var h := head()
	var most := 0.0
	var way := Vector2.ZERO
	var spot := Vector2(at.x, at.z)
	var ahead := Vector2(-h.basis.z.x, -h.basis.z.z).normalized()
	var off := spot - Vector2(h.origin.x, h.origin.z)
	if kind == Kind.HOME and t > BUMP - 1.0 and t < ends:
		# On the tip of her nose: it goes where she goes, and she minds that it doesn't slip off.
		var before := off.dot(ahead) - TIP - room - 0.6
		var beside := off.dot(ahead.orthogonal())
		if absf(beside) < 11.0 and before < 0.6 and before > -14.0:
			var go_ := ahead * (speed + clampf(-before * 2.5, -1.0, 10.0)) - ahead.orthogonal() * clampf(beside * 1.6, -6.0, 6.0)
			return Vector3(go_.x, 0, go_.y)
	# While she's still coming up the water over her is already moving.
	if h.origin.y > -46.0 and at.y > h.origin.y - 34.0:
		var along := off.dot(ahead)
		var part := clampf(along, -26.0, TIP - 2.0)
		var wide := cheek(-part)
		var from := off - ahead * part
		var need := wide + room - from.length()
		if need > 0.0:
			most = need * 2.2
			way = from.normalized() if from.length() > 0.5 else ahead.orthogonal() * turn
	for i in range(2, BONES - 3):
		var p := bones[i]
		var r: float = thick[i]
		if absf(p.y - minf(at.y, 0.0)) > r + 3.0:
			continue
		var from := spot - Vector2(p.x, p.z)
		var y := p.y - minf(at.y, 0.0)
		var need := sqrt((r + 3.0) * (r + 3.0) - y * y) + room - from.length()
		if need > 0.0 and need * 2.0 > most:
			most = need * 2.0
			way = from.normalized() if from.length() > 0.5 else Vector2.RIGHT
	most = minf(most, 16.0)
	return Vector3(way.x * most, 0, way.y * most)
