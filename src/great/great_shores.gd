class_name GreatShores
extends RefCounted
## How the rings of that night run over the bay. Not in circles: slower where it's shallow, round
## islands, lower the further they come, and what hits a shore is thrown back. For each place where
## the sea is hit that's worked out once, on a thread: when the wave comes by at every spot, and
## how much of it is left there.

const SIDE := SeaBed.SIDE
const CELL := SeaBed.CELL
const HALF := SeaBed.HALF
const NEVER := 900.0
const PIER := Vector2(0, -61.5)
const ON_PLANKS := 1.65              # a wave has to be this much higher than the act says to get up onto the planks
const HOME := Vector2(0, -5)         # the water is shallow round home: waves lose some of their height there

static var _made := {}               # GreatMotion -> GreatShores
static var _lock := Mutex.new()
static var _used: Texture2DArray

var fields: Array[PackedFloat32Array] = []         # for each hit four numbers a cell: when, how much, and the same for what comes back
var washes: Array[Vector2] = []      # when a wave comes to the end of the pier, and how high it is there
var gains := PackedFloat32Array()    # a hit's ring is so many times higher, to be as high as asked for at the pier
var paces := PackedFloat32Array()    # and runs so much slower than usual
var map: Texture2DArray              # the fields, for the shader
var ready := false
var _task := -1


## What there is for this act so far. The first call starts the work.
static func of(m: GreatMotion) -> GreatShores:
	var it: GreatShores = _made.get(m)
	if it == null:
		for other: GreatMotion in _made.keys():
			_made[other].stop()
			if other != m.before:
				_made.erase(other)
		SeaBed.read()
		it = GreatShores.new()
		var old: GreatShores = _made.get(m.before)
		_made[m] = it
		it._task = WorkerThreadPool.add_task(it._work.bind(m, old))
	elif not it.ready and (it._task < 0 or WorkerThreadPool.is_task_completed(it._task)):
		it.stop()
		it.ready = true
		if DisplayServer.get_name() != "headless":
			it._draw()
	return it


## For pictures and tests: waits until it's there.
static func at_once(m: GreatMotion) -> GreatShores:
	var it := of(m)
	it.stop()
	return of(m)


static func forget() -> void:
	for old: GreatShores in _made.values():
		old.stop()
	_made.clear()
	_used = null


func stop() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _work(m: GreatMotion, old: GreatShores) -> void:
	var list := m.all_hits()
	var asked := _asked(m)
	if m.before != null:
		# Those of the act before are the first in the list, and theirs is done already.
		if old == null:
			old = GreatShores.new()
			old._work(m.before, null)
		fields.append_array(old.fields)
		gains.append_array(old.gains)
		paces.append_array(old.paces)
		for w in old.washes:
			washes.append(Vector2(w.x - m.before_lasts, w.y))
	for i in range(fields.size(), list.size()):
		var h: Dictionary = list[i]
		if float(h.ring) <= 0.0:
			fields.append(PackedFloat32Array())
			gains.append(0.0)
			paces.append(1.0)
			continue
		var field := _run(h)
		var gain := 1.0
		var pace := 1.0
		var spot := SeaBed.at(PIER.x, PIER.y - 2.0) * 4
		var comes: float = h.when + field[spot]
		# The act may say when a wave has to be at the pier, and how high: then this one is that wave.
		for want: Vector2 in asked:
			if want.x > float(h.when) and want.x - float(h.when) < 5.0 and (i == list.size() - 1 or not _nearer(list, i, want.x)):
				var slower := (want.x - float(h.when)) / maxf(field[spot], 0.1)
				for k in SIDE * SIDE:
					field[k * 4] *= slower
					field[k * 4 + 2] *= slower
				pace = 1.0 / slower
				gain = want.y / maxf(field[spot + 1] * float(h.ring), 0.05)
				comes = want.x
		# Another one at the same moment would only pile up on it.
		for want: Vector2 in asked:
			if pace == 1.0 and absf(comes - want.x) < 2.2:
				gain = 0.35
		fields.append(field)
		gains.append(gain)
		paces.append(pace)
		var high := field[spot + 1] * float(h.ring) * gain
		if high > 0.8:
			washes.append(Vector2(comes, high))
	washes.sort()


static func _nearer(list: Array, i: int, when: float) -> bool:
	for k in list.size():
		var h: Dictionary = list[k]
		if k != i and float(h.ring) > 0.0 and float(h.when) < when - 0.6 and float(h.when) > float(list[i].when):
			return true
	return false


## The hills of an act that are meant to run over the pier: when they get there, and how high.
static func _asked(m: GreatMotion) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var before := INF
	var t := m.begin
	while t < m.finish:
		var s := m.swell(t)
		var on: bool = (s[1] as Vector4).w > 0.5
		var at: float = (s[0] as Vector4).y if on else INF
		if on and before < PIER.y and at >= PIER.y:
			var top := 0.0
			for k in 30:
				top = maxf(top, (m.swell(t + k * 0.05)[0] as Vector4).z)
			out.append(Vector2(t, top * ON_PLANKS))
		before = at
		t += 1.0 / 30.0
	return out


## Where the water is hit: a point, or for something long that falls flat a line.
static func _from(h: Dictionary, at: Vector2) -> float:
	var size: Vector2 = h.size
	var off: Vector2 = at - h.ring_at
	var long := maxf(size.x - size.y, 0.0)
	if long > size.y * 0.6:
		var way := Vector2.from_angle(float(h.turn))
		off -= way * clampf(off.dot(way), -long, long)
	return maxf(off.length() - size.y * 0.55, 0.0)


static func _run(h: Dictionary) -> PackedFloat32Array:
	var when := PackedFloat32Array()
	var far := PackedFloat32Array()
	when.resize(SIDE * SIDE)
	far.resize(SIDE * SIDE)
	when.fill(NEVER)
	far.fill(NEVER * 30.0)
	for k in SIDE * SIDE:
		var at := Vector2((k % SIDE + 0.5) * CELL - HALF, (k / SIDE + 0.5) * CELL - HALF)
		var off := _from(h, at)
		if off < CELL * 3.0 and SeaBed.speed[k] > 0.0:
			when[k] = off / SeaBed.FAST
			far[k] = off
	_sweep(when, far)
	# The first water at every shore is where the way back begins.
	var back := PackedFloat32Array()
	var back_far := PackedFloat32Array()
	back.resize(SIDE * SIDE)
	back_far.resize(SIDE * SIDE)
	back.fill(NEVER)
	back_far.fill(NEVER * 30.0)
	for j in range(1, SIDE - 1):
		for i in range(1, SIDE - 1):
			var k := j * SIDE + i
			if SeaBed.speed[k] > 0.0 and (SeaBed.speed[k - 1] <= 0.0 or SeaBed.speed[k + 1] <= 0.0 or SeaBed.speed[k - SIDE] <= 0.0 or SeaBed.speed[k + SIDE] <= 0.0):
				back[k] = when[k]
				back_far[k] = far[k]
	_sweep(back, back_far)
	_ashore(when)
	_ashore(back)
	var out := PackedFloat32Array()
	out.resize(SIDE * SIDE * 4)
	for k in SIDE * SIDE:
		var at := Vector2((k % SIDE + 0.5) * CELL - HALF, (k / SIDE + 0.5) * CELL - HALF)
		var straight := _from(h, at)
		var depth := maxf(SeaBed.deep[k], 0.0)
		var holds := 1.0 - 0.45 * exp(-at.distance_squared_to(HOME) / 5600.0)
		# Steeper and higher over a shelf, then the ground takes it away.
		var shelf := (1.0 + 0.30 * exp(-pow((depth - 7.0) / 5.0, 2.0))) * lerpf(0.25, 1.0, smoothstep(0.0, 6.0, depth))
		out[k * 4] = when[k]
		out[k * 4 + 1] = 0.0
		if when[k] < NEVER * 0.5:
			var long := maxf(far[k], straight)
			# Behind an island only what found its way round it.
			out[k * 4 + 1] = sqrt(50.0 / (long + 50.0)) * exp(-3.5 * maxf(long / maxf(straight, 20.0) - 1.06, 0.0)) * holds * shelf
		out[k * 4 + 2] = back[k]
		out[k * 4 + 3] = 0.0
		if back[k] < NEVER * 0.5 and back[k] > when[k] + 0.4:
			out[k * 4 + 3] = 0.42 * sqrt(50.0 / (back_far[k] + 50.0)) * sqrt(40.0 / (maxf(back_far[k] - straight, 0.0) + 40.0)) * holds * lerpf(0.4, 1.0, smoothstep(0.0, 6.0, depth))
	return out


## A front that goes on from every spot at the speed the water allows there.
static func _sweep(when: PackedFloat32Array, far: PackedFloat32Array) -> void:
	var speed := SeaBed.speed
	var last := SIDE - 1
	for pass_ in 8:
		var changed := false
		var down := pass_ % 4 < 2
		var right := pass_ % 2 == 0
		for jj in SIDE:
			var j := jj if down else last - jj
			for ii in SIDE:
				var i := ii if right else last - ii
				var k := j * SIDE + i
				var fast := speed[k]
				if fast <= 0.0:
					continue
				var a := when[k - 1] if i > 0 else NEVER
				var af := far[k - 1] if i > 0 else NEVER
				if i < last and when[k + 1] < a:
					a = when[k + 1]
					af = far[k + 1]
				var b := when[k - SIDE] if j > 0 else NEVER
				var bf := far[k - SIDE] if j > 0 else NEVER
				if j < last and when[k + SIDE] < b:
					b = when[k + SIDE]
					bf = far[k + SIDE]
				var step := CELL / fast
				if minf(a, b) + step * 0.7 >= when[k]:
					continue
				var d := a - b
				var next := 0.0
				var long := 0.0
				if absf(d) >= step:
					next = minf(a, b) + step
					long = (af if a < b else bf) + CELL
				else:
					next = (a + b + sqrt(2.0 * step * step - d * d)) * 0.5
					var e := clampf(af - bf, -CELL, CELL)
					long = (af + bf + sqrt(2.0 * CELL * CELL - e * e)) * 0.5
				if next < when[k] - 0.0001:
					when[k] = next
					far[k] = long
					changed = true
		if not changed and pass_ > 3:
			break


## A little way up the beach: it runs on there, slower and slower.
static func _ashore(when: PackedFloat32Array) -> void:
	for again in 3:
		var was := when.duplicate()
		for j in range(1, SIDE - 1):
			for i in range(1, SIDE - 1):
				var k := j * SIDE + i
				if SeaBed.speed[k] <= 0.0 and was[k] >= NEVER * 0.5:
					var least := minf(minf(was[k - 1], was[k + 1]), minf(was[k - SIDE], was[k + SIDE]))
					if least < NEVER * 0.5:
						when[k] = least + CELL / 6.0


func _draw() -> void:
	var pictures: Array[Image] = []
	for f in fields:
		var img := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBAF) if f.is_empty() else Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBAF, f.to_byte_array())
		img.convert(Image.FORMAT_RGBAH)
		pictures.append(img)
	if pictures.is_empty():
		return
	map = Texture2DArray.new()
	map.create_from_images(pictures)


## This is the act that's on: the shader reads these from now on.
func use() -> void:
	if map == null or _used == map:
		return
	_used = map
	RenderingServer.global_shader_parameter_set("sea_shores", map)
	RenderingServer.global_shader_parameter_set("sea_pace", SeaBed.pace_map)


## When the wave of hit `i` comes by at a spot, how much of it is left, and the same for what's thrown back.
func look(i: int, x: float, z: float) -> Vector4:
	var f := fields[i]
	var u := clampf((x + HALF) / CELL - 0.5, 0.0, SIDE - 1.001)
	var v := clampf((z + HALF) / CELL - 0.5, 0.0, SIDE - 1.001)
	var a := int(u)
	var b := int(v)
	u -= a
	v -= b
	var k := (b * SIDE + a) * 4
	var w0 := (1.0 - u) * (1.0 - v)
	var w1 := u * (1.0 - v)
	var w2 := (1.0 - u) * v
	var w3 := u * v
	var l := k + SIDE * 4
	return Vector4(f[k] * w0 + f[k + 4] * w1 + f[l] * w2 + f[l + 4] * w3,
		f[k + 1] * w0 + f[k + 5] * w1 + f[l + 1] * w2 + f[l + 5] * w3,
		f[k + 2] * w0 + f[k + 6] * w1 + f[l + 2] * w2 + f[l + 6] * w3,
		f[k + 3] * w0 + f[k + 7] * w1 + f[l + 3] * w2 + f[l + 7] * w3)
