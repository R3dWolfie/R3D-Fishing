class_name PrintWork
extends RefCounted
## The rules of the shop's printer, kept by the host in the piece's own data:
##
##   level   1 to 3, see PrintData.LEVELS
##   bucket  [flower, ...]   the little squirt every print starts with, by its colour. Ten of them melt into one filament
##   job     {model, colors, by, step, t, seed, ...}   what's on the bed and whose it is, or nothing
##
## A job goes through these steps, `t` is the seconds spent in the one it's in:
##   squirt    a little filament into the bucket
##   first     somebody turns the knob: line has how each bit of the first layer came out, -3 to 3, 0 is just right
##   grow      alone, `done` from 0 to 1, `rate` is how much of it a second (0 without sparks), as of `stamp`
##   loose     it wobbles: a press puts it back
##   noodles   nobody did. What's left is a noodle blob
##   done      ready to be taken off

const SQUIRT := 1.8                 # seconds
const FIRST := 6.4                  # of turning the knob
const BITS := 32                    # the first layer is made of so many little lines
const RIGHT := 0.24                 # this close to the right height is just right
const LOOSE := 10.0                 # it wobbles so long before it goes
const PILE := 6.0                   # and noodles come out for so long
const LEASE := 1.0                  # the knob is somebody's until this long after they last turned it
const GAP := 0.07                   # seconds between two turns that count
const BUCKET := 10
const DRIFT := {1: 0.62, 2: 0.55, 3: 0.48}        # how far the bed wanders on each printer
const MESS := [1.4, 0.8, 0.3]       # times LEVELS.mess, by the stars of the first layer

const NOODLE := "noodles:"          # "noodles:2:poppy", as much of it as two filaments make, in red
const NOODLE_WORTH := [0, 3, 6, 9, 11, 14]
const PIECES := {
	PrintData.PRINTER: {"name": "Wobbly printer", "tab": "Work", "slot": "free", "cost": {"wood": 8, "rope": 3, "copper": 3, "gear": 2}, "size": Vector3(1.28, 1.55, 0.95), "dry": true,
		"about": "Prints little boats, ducks and more out of filament. You do the first layer yourself. Needs sparks"},
}


static func ours(kind: String) -> bool:
	return kind == PrintData.PRINTER


static func level(p: Base.Piece) -> int:
	return clampi(int(p.data.get("level", 1)), 1, PrintData.LEVELS.size())


static func spec(p: Base.Piece) -> Dictionary:
	return PrintData.LEVELS[level(p)]


static func job(p: Base.Piece) -> Dictionary:
	return p.data.get("job", {})


static func step(p: Base.Piece) -> String:
	return job(p).get("step", "")


static func bucket(p: Base.Piece) -> Array:
	return p.data.get("bucket", [])


## Does it draw its full load right now, or only sleep?
static func busy(p: Base.Piece) -> bool:
	var j := job(p)
	return j.get("step", "") in ["squirt", "first", "grow", "loose"] or j.get("step", "") == "noodles" and float(j.t) < PILE


## Sparks a second. Asleep it takes next to nothing, but enough to know whether there are any.
static func draw(p: Base.Piece) -> float:
	return float(spec(p).draw) if busy(p) else 0.01


## How much of what it wants it gets, 0 to 1. Everybody knows it.
static func sparks(base: Base, p: Base.Piece) -> float:
	var share := base.power._meters.get(p.id, Vector4i.ZERO).y * 0.01 as float
	return share if share >= 0.1 else 0.0


## Seconds the whole thing takes after its first layer.
static func seconds(model: String, lvl: int) -> float:
	return float(PrintData.MODELS[model].seconds) * float(PrintData.LEVELS[lvl].slow)


static func takes(model: String) -> int:
	return int(PrintData.MODELS[model].filament)


## What a print costs, or {} for one this printer can't do.
static func cost(lvl: int, model: Variant, colors: Variant) -> Dictionary:
	if model is not String or not PrintData.MODELS.has(model) or int(PrintData.MODELS[model].big) > int(PrintData.LEVELS[lvl].most):
		return {}
	if colors is not Array or colors.is_empty() or colors.size() > int(PrintData.LEVELS[lvl].colors):
		return {}
	var out := {"filament": takes(model)}
	for c: Variant in colors:
		if c is not String or not PrintData.COLORS.has(c):
			return {}
		if c != PrintData.PLAIN:
			out[c] = int(out.get(c, 0)) + 1
	return out


static func item_of(p: Base.Piece) -> String:
	var j := job(p)
	match j.get("step", ""):
		"done": return PrintData.id(j.model, j.stars, j.colors)
		"noodles": return noodles(takes(j.model), j.colors[0])
	return ""


# ------------------------------------------------------------------ noodles

static func noodles(filament: int, color: String) -> String:
	return "%s%d:%s" % [NOODLE, clampi(filament, 1, 5), color]


## [filament it was, colour], [] for anything else.
static func read_noodles(item: Variant) -> Array:
	if item is not String or not item.begins_with(NOODLE) or item.length() > 32:
		return []
	var parts: PackedStringArray = String(item).split(":")
	if parts.size() != 3 or not parts[1] in ["1", "2", "3", "4", "5"] or not PrintData.COLORS.has(parts[2]):
		return []
	return [parts[1].to_int(), parts[2]]


## Half of it comes back when it's melted: five squirts in the bucket for every filament it was.
static func melts(p: Base.Piece, item: String) -> int:
	var it := read_noodles(item)
	return 0 if it.is_empty() else (bucket(p).size() + int(it[0]) * BUCKET / 2) / BUCKET


static func melt_noodles(p: Base.Piece, item: String) -> int:
	var it := read_noodles(item)
	var b := bucket(p).duplicate()
	for i in int(it[0]) * BUCKET / 2:
		b.append(it[1])
	var back := b.size() / BUCKET
	p.data["bucket"] = b.slice(back * BUCKET)
	return back


# ------------------------------------------------------------------ the first layer

## The height of the knob that is just right after so many seconds, -1 to 1. The bed is never quite
## even, so it wanders. Everybody works out the same.
static func want(j: Dictionary, t: float, lvl: int) -> float:
	var a := float(int(j.get("seed", 0)) % 628) * 0.01
	return float(DRIFT[lvl]) * (0.8 * sin(TAU * t / 6.1 + a) + 0.2 * sin(TAU * t / 3.1 + a * 2.7))


## How a bit of line lies there with the knob this far off: 0 just right, up to 3 too high, down to -3 too low.
static func lies(off: float) -> int:
	var far := absf(off)
	return 0 if far <= RIGHT else int(signf(off)) * (1 if far < 0.45 else (2 if far < 0.75 else 3))


static func stars(line: Array) -> int:
	var good := line.filter(func(one: int) -> bool: return one == 0).size() / float(BITS)
	return 3 if good >= 0.6 else (2 if good >= 0.45 else 1)


## Who has the knob, 0 for nobody.
static func holds(p: Base.Piece) -> int:
	var k: Array = job(p).get("knob", [])
	return int(k[0]) if k.size() == 3 and absf(Clock.now - float(k[1])) < LEASE else 0


## One turn of the knob (host). `now` runs steadily even when a night is skipped. True when it counted.
static func turn(p: Base.Piece, peer: int, value: float, share: float, mem: Dictionary, now: float) -> bool:
	var j := job(p)
	if j.get("step", "") != "first" or share <= 0.0 or not is_finite(value) or absf(value) > 1.01:
		return false
	if not holds(p) in [0, peer]:
		return false
	var since := now - float(mem.get("turned", -9.0))
	if since >= 0.0 and since < GAP:
		return false
	mem["turned"] = now
	j["knob"] = [peer, Clock.now, clampf(value, -1.0, 1.0)]
	if since < 0.0 or since > LEASE or mem.get("on") != p.id:
		mem["on"] = p.id
		return true
	j.t = minf(FIRST, float(j.t) + minf(since, 0.3))
	var how := lies(value - want(j, j.t, level(p)))
	var line: Array = j.line
	while line.size() < mini(BITS, ceili(float(j.t) / FIRST * BITS)):
		line.append(how)
	if float(j.t) >= FIRST:
		_first_done(p, j)
	return true


static func _first_done(p: Base.Piece, j: Dictionary) -> void:
	j.erase("knob")
	j["stars"] = stars(j.line)
	j["step"] = "grow"
	j["t"] = 0.0
	j["done"] = 0.0
	j["rate"] = 0.0                      # until the host's next step, or it would jump ahead and back
	j["stamp"] = Clock.now
	j["loose_at"] = randf_range(0.2, 0.85) if randf() < float(spec(p).mess) * float(MESS[int(j.stars) - 1]) else -1.0


# ------------------------------------------------------------------ on the host

static func start(p: Base.Piece, model: String, colors: Array, by := "") -> void:
	p.data["job"] = {"model": model, "colors": colors.duplicate(), "by": by, "step": "squirt", "t": 0.0, "seed": randi() % 100000, "line": [], "rate": 0.0, "stamp": Clock.now}


## Twice a second. `seconds` are real ones, `fast` is how much faster the world makes things. True when the
## others should hear of it.
static func advance(base: Base, p: Base.Piece, seconds: float, fast := 1.0) -> bool:
	var j := job(p)
	if j.is_empty() or j.step == "done":
		return false
	var share := sparks(base, p)
	var was: String = j.step
	var rate := share * fast / PrintWork.seconds(j.model, level(p)) if j.step == "grow" else signf(share)
	var changed := not is_equal_approx(rate, float(j.get("rate", 0.0)))
	j["rate"] = rate
	if share > 0.0:
		match j.step:
			"squirt":
				j.t = float(j.t) + seconds
				if j.t >= SQUIRT:
					j.step = "first"
					j.t = 0.0
					var b := bucket(p)
					if b.size() < BUCKET:
						b.append(j.colors[0])
					p.data["bucket"] = b
			"grow":
				j.done = minf(1.0, float(j.done) + seconds * rate)
				if float(j.loose_at) >= 0.0 and seconds > 2.0:
					j.loose_at = -1.0                  # a night went by, and nobody could have helped it
				if float(j.loose_at) >= 0.0 and j.done >= j.loose_at:
					j.done = j.loose_at
					j.step = "loose"
					j.t = 0.0
				elif j.done >= 1.0:
					j.step = "done"
			"loose":
				j.t = float(j.t) + minf(seconds, 1.0)
				if j.t >= LOOSE:
					j.step = "noodles"
					j.t = 0.0
			"noodles":
				j.t = minf(PILE, float(j.t) + seconds)
	if j.step != was:
		j["rate"] = 1.0 if j.step in ["first", "loose", "noodles"] else 0.0
	j["stamp"] = Clock.now
	if j.step != was or changed or share > 0.0 and busy(p) and absf(Clock.now - float(j.get("told", 0.0))) > 4.0:
		j["told"] = Clock.now
		return true
	return false


## A friendly press on a print that came loose.
static func settle(p: Base.Piece) -> bool:
	var j := job(p)
	if j.get("step", "") != "loose":
		return false
	j.step = "grow"
	j.t = 0.0
	j.loose_at = -1.0
	j["rate"] = 0.0
	return true


## Where it is right now, on any computer: `t` or `done`, carried on from what the host last said.
static func now(j: Dictionary, key: String) -> float:
	var at := float(j.get(key, 0.0))
	if key == "t" and j.step == "first":
		return at
	return at + clampf(Clock.now - float(j.get("stamp", Clock.now)), 0.0, 6.0) * float(j.get("rate", 0.0))


static func left(p: Base.Piece) -> int:
	var j := job(p)
	return ceili((1.0 - minf(1.0, now(j, "done"))) * seconds(j.model, level(p))) if j.has("model") else 0


## What the better one costs from here, 0 when there is none.
static func next_price(p: Base.Piece) -> int:
	return int(PrintData.LEVELS.get(level(p) + 1, {}).get("price", 0))


## Coins that went into it, for whoever takes it down.
static func paid(p: Base.Piece) -> int:
	var sum := 0
	for l in range(2, level(p) + 1):
		sum += int(PrintData.LEVELS[l].price)
	return sum


## What comes back with the piece when it's taken down.
static func add_refund(p: Base.Piece, out: Dictionary) -> void:
	var j := job(p)
	if j.is_empty():
		return
	var item := item_of(p)
	var back := {item: 1} if item else cost(3, j.model, j.colors)
	for one: String in back:
		out[one] = int(out.get(one, 0)) + int(back[one])


## An old or a strange save: only what belongs there.
static func tidy(data: Dictionary) -> void:
	var l: Variant = data.get("level", 1)
	data["level"] = clampi(int(l), 1, PrintData.LEVELS.size()) if l is int or l is float else 1
	var b: Variant = data.get("bucket", [])
	data["bucket"] = b.filter(func(c: Variant) -> bool: return c is String and PrintData.COLORS.has(c)).slice(0, BUCKET) if b is Array else []
	if not data.has("job"):
		return
	var j: Variant = data.job
	if j is not Dictionary or not j.get("step") in ["squirt", "first", "grow", "loose", "noodles", "done"] or cost(3, j.get("model"), j.get("colors")).is_empty():
		data.erase("job")
		return
	var line: Variant = j.get("line")
	j["line"] = line.filter(func(one: Variant) -> bool: return one is int or one is float).slice(0, BITS).map(func(one: Variant) -> int: return clampi(int(one), -3, 3)) if line is Array else []
	for key: String in ["t", "done", "rate", "loose_at"]:
		var n: Variant = j.get(key, 0.0)
		j[key] = float(n) if (n is int or n is float) and is_finite(n) else 0.0
	j.done = clampf(j.done, 0.0, 1.0)
	j.t = clampf(j.t, 0.0, LOOSE)
	j["seed"] = absi(int(j.seed)) if j.get("seed") is int or j.get("seed") is float else 0
	j["stars"] = clampi(int(j.get("stars", 1)), 1, 3) if j.get("stars", 1) is int or j.get("stars", 1) is float else 1
	j["by"] = str(j.by).left(64) if j.get("by") is String else ""
	j["rate"] = 0.0
	j["stamp"] = Clock.now
	j.erase("knob")                      # whoever that was, they've let go
	if j.step == "first":
		j.t = minf(j.t, float((j.line as Array).size()) / BITS * FIRST)
