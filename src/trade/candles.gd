class_name Candles
extends RefCounted
## Candles: strings on a stick, and the big pot full of wax. Down with it, up again, and wait until it has
## stopped dripping, then once more. A bit fatter every time. Whoever can't wait gets lumps.
##
##   work.lumps   how often somebody couldn't wait
##   dips         {whose paws: [1 down or 0 up, when]}   so that everybody sees it

const DRIPS := 1.15                 # seconds until it has stopped
const UNDER := 0.20                 # and as long it has to be in there
const LATE := 0.25                  # what the way to the host may cost
const LONG := 0.27
const APART := 0.145
const LOW := GoodsLooks.RIM + 0.035  # the stick rests on the lip
const HIGH := 1.235
const HONEY := Color("f6c95c")
const KEPT := 2.6                   # seconds it stays in paws between two dips


# ------------------------------------------------------------------ the rules (host)

static func dips(n: int) -> int:
	return 2 + n


## `down` or up again. True when it counts for something.
static func dip(p: Base.Piece, w: Dictionary, down: bool, mem: Dictionary, now: float) -> bool:
	if mem.get("dip_id") != p.id:
		mem.erase("down")
		mem.erase("up")
	mem["dip_id"] = p.id
	if down:
		mem["down"] = now
		return true
	if not mem.has("down"):
		return false
	var under := now - float(mem.down)
	var dried: bool = not mem.has("up") or float(mem.down) - float(mem.up) >= DRIPS - LATE
	mem.erase("down")
	if under < UNDER - 0.08:
		return true                      # it hardly got wet
	mem["up"] = now
	w.all = int(w.all) + 1
	if dried:
		w.good = int(w.good) + 1
	else:
		w["lumps"] = int(w.get("lumps", 0)) + 1
	w.done = minf(1.0, float(w.all) / dips(int(w.n)))
	return true


static func tidy(w: Dictionary) -> void:
	w["lumps"] = clampi(int(w.get("lumps", 0)), 0, 9)
	w["all"] = clampi(int(w.get("all", 0)), 0, dips(int(w.n)))
	w["done"] = float(w.all) / dips(int(w.n))


# ------------------------------------------------------------------ shapes

## One of them hanging from its string: `r` thick, its string's end at the middle.
static func _hanging(k: MeshKit, at: Vector3, r: float, lumps: int, i: int) -> void:
	var top := at - Vector3(0, 0.045, 0)
	k.rod(at, top - Vector3(0, LONG * 0.98, 0), 0.006, 0.006, 6, Color("f4ead2"))
	if r < 0.010:
		return
	ScoopLooks._turned(k, top, [[-LONG - 0.004, 0.0], [-LONG + 0.004, r * 0.72], [-LONG + 0.024, r], [-0.030, r * 0.92], [-0.008, r * 0.62], [0.004, 0.007]], HONEY, 16,
		func(row: int, _s: int) -> Color: return HONEY.darkened(0.08) if row <= 1 else (HONEY.lightened(0.14) if row >= 3 else HONEY))
	for j in lumps:
		var a := j * 2.1 + i * 1.7
		var y := -LONG * (0.22 + 0.24 * float((j * 2 + i) % 4) * 0.9)
		k.blob(top + Vector3(cos(a) * r * 0.80, y, sin(a) * r * 0.80), Vector3(0.024, 0.030, 0.024), HONEY.lightened(0.05), 6, 9)


## The stick and what hangs from it: `n` strings, dipped `far` (0 to 1).
static func rake(n: int, far: float, lumps: int) -> ArrayMesh:
	var step := roundi(far * 20.0)
	lumps = mini(lumps, 5)
	return GoodsLooks._cached("rake %d %d %d" % [n, step, lumps], func(k: MeshKit) -> void:
		var half := maxf(0.5 * APART * (n - 1) + 0.12, 0.24)
		k.rod(Vector3(-half, 0, 0), Vector3(half, 0, 0), 0.019, 0.019, 11, GoodsLooks.WOOD)
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(s * half, 0, 0), Vector3(0.020, 0.024, 0.024), GoodsLooks.CORAL, 6, 10)
		for i in n:
			var x := (i - (n - 1) * 0.5) * APART
			k.hoop(Vector3(x, 0, 0), 0.022, 0.007, Color("f4ead2"), Basis(Vector3.BACK, PI / 2), 12, 6)
			_hanging(k, Vector3(x, -0.012, 0), lerpf(0.014, 0.056, step / 20.0) if step > 0 else 0.0, lumps, i))


## What one holds it by: from the stick's middle up to the paw, as long as the spoon.
static func handle() -> ArrayMesh:
	return GoodsLooks._cached("rake_handle", func(k: MeshKit) -> void:
		k.rod(Vector3.ZERO, Vector3(0, GoodsLooks.SPOON - 0.02, 0), 0.018, 0.024, 11, GoodsLooks.WOOD)
		k.rod(Vector3(0, GoodsLooks.SPOON - 0.16, 0), Vector3(0, GoodsLooks.SPOON - 0.03, 0), 0.027, 0.030, 11, GoodsLooks.CORAL)
		k.blob(Vector3(0, GoodsLooks.SPOON - 0.03, 0), Vector3(0.031, 0.033, 0.031), GoodsLooks.CORAL, 7, 11)
		k.blob(Vector3.ZERO, Vector3.ONE * 0.032, Color("f4ead2"), 7, 11))


## A finished one, one high like the jars: fat and round, rings where it was dipped, runs of wax down its side.
static func candle(k: MeshKit, stars: int) -> void:
	var rows: Array = [[-0.46, 0.0], [-0.46, 0.215], [-0.440, 0.258], [-0.37, 0.268], [-0.352, 0.260], [0.12, 0.250], [0.205, 0.232], [0.250, 0.190], [0.258, 0.12], [0.235, 0.05], [0.232, 0.0]]
	ScoopLooks._turned(k, Vector3.ZERO, rows, HONEY, 28, func(row: int, _s: int) -> Color:
		return HONEY.lightened(0.30) if row >= 6 else (HONEY.darkened(0.12) if row <= 1 else HONEY))
	for one: Array in [[0.20, 0.34], [2.75, 0.46], [3.6, 0.24], [4.5, 0.55], [5.5, 0.32]]:
		var out := Vector3(cos(one[0]), 0, sin(one[0]))
		var end: float = 0.17 - float(one[1])
		k.rod(out * 0.215 + Vector3.UP * 0.215, out * 0.244 + Vector3.UP * 0.15, 0.030, 0.030, 8, HONEY.lightened(0.26))
		k.rod(out * 0.244 + Vector3.UP * 0.15, out * 0.256 + Vector3.UP * end, 0.030, 0.024, 8, HONEY.lightened(0.26))
		k.blob(out * 0.256 + Vector3.UP * end, Vector3(0.038, 0.050, 0.038), HONEY.lightened(0.26), 7, 10)
	if stars < 2:
		for i in 9:
			var a := i * 2.4 + 0.4
			var y := -0.36 + 0.055 * i
			if sin(a) < 0.5:
				k.blob(Vector3(cos(a) * 0.235, y, sin(a) * 0.235), Vector3(0.085, 0.075, 0.085), HONEY.lightened(0.06), 7, 11)
	k.rod(Vector3(0, 0.21, 0), Vector3(0.012, 0.38, 0), 0.021, 0.019, 8, Color("f4ead2"))
	k.rod(Vector3(0.012, 0.38, 0), Vector3(0.040, 0.478, 0.006), 0.019, 0.015, 8, Color("5a4636"))
	k.blob(Vector3(0.040, 0.480, 0.006), Vector3.ONE * 0.017, Color("5a4636"), 5, 8)


# ------------------------------------------------------------------ on this computer

## The rakes: one for everybody who dips, or one that lies across the pot. They go into row.spoons, so paws
## find them like a spoon.
static func live(view: TradeView, p: Base.Piece, row: Dictionary, delta: float) -> void:
	var w := GoodsWork.work(p)
	var said: Dictionary = p.data.get("dips", {})
	var me := view.trade.world.me.id
	var busy := {}
	for peer: int in said:
		var since := Clock.now - float(said[peer][1])
		if since < KEPT and since >= -1.0:
			busy[peer] = [int(said[peer][0]) == 1, since]
	var mine: Array = view.trade.hands.dipping(p.id)
	if not mine.is_empty():
		busy[me] = mine
	else:
		busy.erase(me)
	if busy.is_empty():
		busy[0] = [true, 9.0]
	for peer: int in row.spoons.keys():
		if not busy.has(peer):
			row.spoons[peer].get_meta("hang").queue_free()
			row.spoons[peer].queue_free()
			row.spoons.erase(peer)
	var peers: Array = busy.keys()
	peers.sort()
	var each := ceili(float(int(w.get("n", Goods.MOST)) * Goods.EACH) / peers.size())
	var far := float(w.get("all", 0)) / dips(int(w.get("n", 1)))
	for i in peers.size():
		var peer: int = peers[i]
		var down: bool = busy[peer][0]
		var since: float = busy[peer][1]
		var m: MeshInstance3D = row.spoons.get(peer)
		if m == null:
			m = view._drawn(row.root, handle())
			var hang := view._drawn(row.root, null)
			m.set_meta("hang", hang)
			m.set_meta("lift", 0.0)
			m.set_meta("far", far)
			m.set_meta("lumps", int(w.get("lumps", 0)))
			for j in 6:
				view._drawn(hang, GoodsLooks.ball(), TradeView.wet(HONEY), false)
			row.spoons[peer] = m
		var hang: MeshInstance3D = m.get_meta("hang")
		var was: float = m.get_meta("lift")
		var lift := move_toward(was, 0.0 if down else 1.0, delta * (4.2 if down else 3.0))
		m.set_meta("lift", lift)
		var eased := smoothstep(0.0, 1.0, lift)
		# It gets fatter where nobody sees it, or a moment later when the host was slow.
		if lift < 0.45 or since > 0.5:
			m.set_meta("far", far)
			m.set_meta("lumps", int(w.get("lumps", 0)))
		hang.mesh = rake(each, m.get_meta("far"), m.get_meta("lumps"))
		# Across the way we look, side by side when there are two of us.
		var held := view._held_at(peer, Vector3.UP * (0.16 * eased - 0.08))
		var to := Vector3(0, 0, 1)
		if held.is_finite():
			to = row.root.global_transform.affine_inverse() * held - GoodsLooks.POT_AT
			to.y = 0.0
			to = to.normalized()
		if m.has_meta("to"):
			to = (m.get_meta("to") as Vector3).slerp(to, 1.0 - exp(-9.0 * delta)).normalized()
		m.set_meta("to", to)
		var side := Vector3.UP.cross(to).normalized()
		var at := GoodsLooks.POT_AT + Vector3(0, lerpf(LOW, HIGH, eased), 0) + side * ((i - (peers.size() - 1) * 0.5) * (each * APART + 0.05))
		var swing := 0.10 * sin(since * 7.0) * exp(-since * 2.2) * eased
		hang.transform = Transform3D(Basis(side, Vector3.UP, to) * Basis(Vector3.RIGHT, swing), at)
		var up := Vector3(to.x, 0.03, to.z).normalized()      # left alone it lies on the lip
		var long := 0.78
		m.set_meta("grip", 0.62)
		if held.is_finite():
			up = row.root.global_transform.affine_inverse() * held - at
			var grip := clampf(up.length(), 0.35, 1.25)
			long = grip + 0.075
			m.set_meta("grip", grip / long)
			up = up.normalized()
		var across := up.cross(side).normalized()
		m.transform = Transform3D(Basis(across.cross(up), up * long, across), at)
		_drips(hang, each, 0.0 if down else lift, since, float(row.level), at.y, float(m.get_meta("far")))
		if down and since < 0.8 and lift < 0.4:
			row.top.set_instance_shader_parameter("spoon_at", Vector4(0.0, 0.0, maxf(0.0, since - 0.12), row.turned))
		if peer != 0 and lift < 0.35 and was >= 0.35:
			Sfx.play_at("goods_dip", p.node.to_global(at), -5.0, randf_range(0.94, 1.08), 15.0)


## Drops that fall from each of them, fewer and fewer.
static func _drips(hang: MeshInstance3D, n: int, lift: float, since: float, level: float, y: float, far: float) -> void:
	var tip := -0.045 - 0.012 - LONG
	var deep := level - y                # the wax, seen from the stick
	for i in hang.get_child_count():
		var m := hang.get_child(i) as MeshInstance3D
		var t := since * 2.6 + float(i) * 0.37
		var beat := floorf(t)
		var part := t - beat
		var left := 1.0 - since / DRIPS
		m.visible = i < n and lift > 0.75 and since < DRIPS and far > 0.0 and fposmod(beat * 0.61 + i * 0.43, 1.0) < 0.35 + 0.65 * left
		if not m.visible:
			continue
		var x := (i - (n - 1) * 0.5) * APART
		var fall := maxf(0.0, part - 0.45) / 0.55
		m.position = Vector3(x, lerpf(tip - 0.008, deep, fall * fall), 0)
		var r := 0.015 * smoothstep(0.0, 0.45, part)
		m.scale = Vector3(r, r * (1.25 + 0.5 * fall), r)
