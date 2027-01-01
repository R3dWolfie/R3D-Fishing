class_name BrassWork
## The rules of making something by hand, kept by the host in the machine's own data beside its queue:
##
##   made  {model, colors, by, step, t, line, grips, dust, done, stars, ...}   what's on it, or nothing
##
## On the lathe:
##   turn    somebody holds the chisel. line has how each bit came out, -3 to 3, 0 is just right
## On the router:
##   clamp   two clamps, each held until the plank sits snug. grips has how well, 2, 1 or 0
##   carve   alone, by hand speed while somebody is near or on sparks. `done` from 0 to 1
##   dust    it's carved, under a heap of dust. dust has a bit for every patch that's still there
## And both:
##   done    ready to be taken off
## The machine's queue waits meanwhile and goes on afterwards.

const TURN := 9.0                   # seconds of the chisel
const BITS := 36
const RIGHT := 0.095                # this close to the curve is just right, as a part of the thickest
const LEASE := 1.0                  # the tool is somebody's until this long after they last used it
const GAP := 0.07
const SQUEEZE := 1.7                # seconds until a clamp is as tight as it gets
const SNUG := 0.66
const ACROSS := 8                   # patches of dust
const DEEP := 5
const PLANK := Vector2(0.60, 0.40)  # the board on the router
const SWEEP := 0.086                # how wide the brush is, half of it
const ALL := (1 << (ACROSS * DEEP)) - 1


static func job(p: Base.Piece) -> Dictionary:
	return p.data.get("made", {}) if p != null else {}


static func step(p: Base.Piece) -> String:
	return job(p).get("step", "")


## Does the machine run by itself right now?
static func carving(p: Base.Piece) -> bool:
	return step(p) == "carve"


static func item_of(p: Base.Piece) -> String:
	var j := job(p)
	return PrintData.id(j.model, j.stars, j.colors) if j.get("step", "") == "done" else ""


static func start(p: Base.Piece, model: String, colors: Array, by := "") -> void:
	p.data["made"] = {"model": model, "colors": colors.duplicate(), "by": by, "step": "turn" if p.kind == BrassData.LATHE else "clamp", "t": 0.0, "line": [], "grips": [], "dust": 0, "done": 0.0, "stars": 1, "rate": 0.0, "stamp": Clock.now}


## Who has the tool in their paws, 0 for nobody.
static func holds(p: Base.Piece) -> int:
	var k: Array = job(p).get("paw", [])
	return int(k[0]) if k.size() == 4 and absf(Clock.now - float(k[1])) < LEASE else 0


# ------------------------------------------------------------------ the lathe

## How thick it should be that far along, 0 to 1.
static func want(model: String, along: float) -> float:
	var curve: Array = BrassData.THINGS[model].curve
	for i in curve.size() - 1:
		if along <= float(curve[i + 1][0]):
			return lerpf(curve[i][1], curve[i + 1][1], smoothstep(float(curve[i][0]), float(curve[i + 1][0]), along))
	return curve[-1][1]


## 0 just right, up to 3 too thick, down to -3 too thin.
static func lies(off: float) -> int:
	var far := absf(off)
	return 0 if far <= RIGHT else int(signf(off)) * (1 if far < 0.17 else (2 if far < 0.28 else 3))


static func stars(line: Array) -> int:
	var good := line.filter(func(one: int) -> bool: return one == 0).size() / float(BITS)
	return 3 if good >= 0.68 else (2 if good >= 0.42 else 1)


## The chisel at that height (host). True when it counted.
static func turn(p: Base.Piece, peer: int, value: float, mem: Dictionary, now: float) -> bool:
	var j := job(p)
	if j.get("step", "") != "turn" or not is_finite(value) or absf(value) > 1.3 or not holds(p) in [0, peer]:
		return false
	var since := now - float(mem.get("turned", -9.0))
	if since >= 0.0 and since < GAP:
		return false
	mem["turned"] = now
	j["paw"] = [peer, Clock.now, clampf(value, 0.0, 1.1), 0.0]
	if since < 0.0 or since > LEASE or mem.get("on") != p.id:
		mem["on"] = p.id
		return true
	j.t = minf(TURN, float(j.t) + minf(since, 0.3))
	var how := lies(value - want(j.model, float(j.t) / TURN))
	var line: Array = j.line
	while line.size() < mini(BITS, ceili(float(j.t) / TURN * BITS)):
		line.append(how)
	if float(j.t) >= TURN:
		j.erase("paw")
		j["stars"] = stars(line)
		j["step"] = "done"
	return true


# ------------------------------------------------------------------ the router

## How good a grip is: 2 snug, 1 it holds, 0 loose or squashed.
static func grip(value: float) -> int:
	var far := absf(value - SNUG)
	return 2 if far <= 0.085 else (1 if far <= 0.19 else 0)


## Let go of a clamp (host).
static func clamp_down(p: Base.Piece, value: Variant) -> String:
	var j := job(p)
	if j.get("step", "") != "clamp" or value is not float or not is_finite(value) or value < 0.0 or value > 1.0:
		return "The clamps are tight"
	if value < 0.12:
		return "Hold it a little longer"           # only brushed it
	var grips: Array = j.grips
	grips.append([grip(value), value])
	if grips.size() >= 2:
		var sum := int(grips[0][0]) + int(grips[1][0])
		j["stars"] = 3 if sum == 4 else (2 if sum >= 2 else 1)
		j["step"] = "carve"
		j["stamp"] = Clock.now
	return ""


static func patch(i: int) -> Vector2:
	return Vector2((float(i % ACROSS) + 0.5) / ACROSS - 0.5, (float(i / ACROSS) + 0.5) / DEEP - 0.5) * PLANK


## The brush went from one place to the other. What's left of the dust.
static func swept(dust: int, from: Vector2, to: Vector2) -> int:
	for i in ACROSS * DEEP:
		if dust & (1 << i) and Geometry2D.get_closest_point_to_segment(patch(i), from, to).distance_to(patch(i)) < SWEEP:
			dust &= ~(1 << i)
	return dust


static func patches(dust: int) -> int:
	var n := 0
	for i in ACROSS * DEEP:
		n += int(dust & (1 << i) != 0)
	return n


## A stroke of the brush (host). True when it counted.
static func sweep(p: Base.Piece, peer: int, at: Vector2, mem: Dictionary, now: float) -> bool:
	var j := job(p)
	if j.get("step", "") != "dust" or not at.is_finite() or absf(at.x) > PLANK.x or absf(at.y) > PLANK.y or not holds(p) in [0, peer]:
		return false
	var since := now - float(mem.get("turned", -9.0))
	if since >= 0.0 and since < GAP:
		return false
	mem["turned"] = now
	var was: Array = j.get("paw", [])
	var from := Vector2(was[2], was[3]) if was.size() == 4 and int(was[0]) == peer and since >= 0.0 and since < LEASE else at
	j["paw"] = [peer, Clock.now, at.x, at.y]
	j["dust"] = swept(int(j.dust), from, from + (at - from).limit_length(0.45))
	if patches(j.dust) <= 1:                    # the last one blows away
		j["dust"] = 0
		j["step"] = "done"
		j.erase("paw")
	return true


# ------------------------------------------------------------------ on the host

## Seconds it still carves at hand speed.
static func seconds(model: String) -> float:
	return float(BrassData.THINGS[model].get("seconds", 0.0))


## Twice a second, `speed` is how fast the router runs now, 0 when nobody is there and it has no sparks.
static func advance(p: Base.Piece, span: float, speed: float) -> bool:
	var j := job(p)
	if j.get("step", "") != "carve":
		return false
	var rate := speed / seconds(j.model)
	var changed := not is_equal_approx(rate, float(j.get("rate", 0.0)))
	j["rate"] = rate
	j["done"] = minf(1.0, float(j.done) + span * rate)
	j["stamp"] = Clock.now
	if float(j.done) >= 1.0:
		j["step"] = "dust"
		j["dust"] = ALL
		j["rate"] = 0.0
		return true
	if changed or absf(Clock.now - float(j.get("told", 0.0))) > 4.0:
		j["told"] = Clock.now
		return true
	return false


## How far the router is right now, on any computer.
static func done_now(j: Dictionary) -> float:
	return clampf(float(j.get("done", 0.0)) + clampf(Clock.now - float(j.get("stamp", Clock.now)), 0.0, 6.0) * float(j.get("rate", 0.0)), 0.0, 1.0)


static func left(j: Dictionary) -> int:
	return ceili((1.0 - done_now(j)) / maxf(float(j.get("rate", 0.0)), 1.0 / seconds(j.model)))


## Can it still be taken off again, for the plank or the copper it was?
static func early(p: Base.Piece) -> bool:
	return step(p) in ["turn", "clamp"]


static func add_refund(p: Base.Piece, out: Dictionary) -> void:
	var j := job(p)
	if j.is_empty():
		return
	var item := item_of(p)
	var back := {item: 1} if item else BrassData.cost(p.kind, j.model, j.colors)
	for one: String in back:
		out[one] = int(out.get(one, 0)) + int(back[one])


static func _number(n: Variant, low: float, high: float) -> float:
	return clampf(float(n), low, high) if (n is int or n is float) and is_finite(n) else low


## An old or a strange save: only what belongs there.
static func tidy(data: Dictionary, kind: String) -> void:
	if not data.has("made"):
		return
	var j: Variant = data.made
	var steps := ["turn", "done"] if kind == BrassData.LATHE else ["clamp", "carve", "dust", "done"]
	if j is not Dictionary or not j.get("step") in steps or BrassData.cost(kind, j.get("model"), j.get("colors")).is_empty():
		data.erase("made")
		return
	var line: Variant = j.get("line")
	j["line"] = line.filter(func(one: Variant) -> bool: return one is int or one is float).slice(0, BITS).map(func(one: Variant) -> int: return clampi(int(_number(one, -3, 3)), -3, 3)) if line is Array else []
	var grips: Variant = j.get("grips")
	j["grips"] = grips.filter(func(g: Variant) -> bool: return g is Array and g.size() == 2).slice(0, 2).map(func(g: Array) -> Array: return [clampi(int(_number(g[0], 0, 2)), 0, 2), _number(g[1], 0.0, 1.0)]) if grips is Array else []
	if j.step == "clamp":
		j.grips = j.grips.slice(0, 1)
	j["t"] = minf(_number(j.get("t"), 0.0, TURN), float((j.line as Array).size()) / BITS * TURN)
	j["done"] = _number(j.get("done"), 0.0, 1.0)
	j["dust"] = int(j.dust) & ALL if j.get("dust") is int else ALL
	if j.step == "dust" and int(j.dust) == 0:
		j.dust = ALL
	j["stars"] = clampi(int(_number(j.get("stars"), 1, 3)), 1, 3)
	j["by"] = str(j.by).left(64) if j.get("by") is String else ""
	j["rate"] = 0.0
	j["stamp"] = Clock.now
	j.erase("told")
	j.erase("paw")
