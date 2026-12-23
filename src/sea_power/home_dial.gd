class_name HomeDial
## The home's face. It's happy when there are sparks for the night, sleepy when the lamps
## will nod off before morning, and hungry when there's hardly anything left. Green on its
## rim shows how far into the night it goes, the glow behind the face how full the jars are.
## Keep looking, and it also tells what makes and uses the most.

const HUNGRY := 0
const SLEEPY := 1
const HAPPY := 2
const SAYS := ["Hungry. Feed a pot or put up something that makes sparks", "Sleepy. The lamps nod off before morning", "Happy. There are sparks for the whole night"]
const PATIENCE := 1600               # ms of looking before the sums come
const KIND := SeaPower.DIAL
const STEP := 12.0
const REFRESH := 900                 # ms a grid's outlook is kept

static var _seen := {}               # grid id -> [ticks, outlook]
static var _looked := [0, 0, 0]      # which dial, since when, last time


## How things will go until the next sunrise, from what every player's computer knows:
##   made, used  sparks a second now      fill    share of the jars, -1 without any
##   dry   0 to 1, how far into the night they last; 1 when they last to sunrise
##   left  sparks at sunrise, or what's missing when negative
##   night sparks a second the home uses in the dark
static func outlook(power: Power, grid: Power.Grid) -> Dictionary:
	var kept: Array = _seen.get(grid.id, [])
	if not kept.is_empty() and Time.get_ticks_msec() - int(kept[0]) < REFRESH and kept[1].members == grid.members.size():
		return kept[1]
	var now: Vector4i = power._totals.get(grid.id, Vector4i.ZERO)
	var sunny := 0.0
	var steady := 0.0
	var pot := 0.0
	for id: int in grid.sources:
		var p: Base.Piece = power.devices.get(id)
		if p == null:
			continue
		match p.kind:
			"sunflower_panel":
				sunny += float(Power.KINDS[p.kind].make) if power.base.under_sky(p.pos) else 0.0
			SeaPower.LEAF:
				sunny += float(Power.KINDS[p.kind].make) * SeaPower.leaf_share(power.base, p.pos)
			SeaPower.POT:
				pot += ScrapPot.rest(p).y
			"hand_crank":
				pass                     # somebody has to stand there
			_:
				steady += power._meters.get(id, Vector4i.ZERO).x * 0.1
	var dusk := PowerWords._dusk(power, grid)
	var day := 0.0
	var night := 0.0
	for id: int in grid.sinks:
		var p: Base.Piece = power.devices.get(id)
		if p == null:
			continue
		var spec: Dictionary = Power.KINDS[p.kind]
		var row: Vector4i = power._meters.get(id, Vector4i.ZERO)
		if spec.get("external", false):
			day += float(spec.draw) * row.y * 0.01
		elif spec.has("speed"):
			# Machines rest at night when it's tight, so they don't count against the lamps.
			day += float(spec.draw) if not p.data.get("queue", []).is_empty() else 0.0
		elif p.data.get("power_on", p.kind != "music_box"):
			if p.kind in ["garden_pump", SeaPower.FISH]:      # only now and then
				day += float(spec.draw) * row.y * 0.01
				continue
			night += float(spec.draw)
			if not (dusk and spec.get("light", false)):
				day += float(spec.draw)
	var cap := float(now.w)
	var charge := minf(float(now.z) + pot, maxf(cap, float(now.z)))
	var spare := maxf(0.0, float(now.z) + pot - charge)
	var at := Clock.now
	var start := floorf(at / Clock.DAY) * Clock.DAY
	var dawn := start + Clock.DAY
	var fall := maxf(at, start + Clock.NIGHT_AT * Clock.DAY)
	var dry := 1.0
	var missing := 0.0
	var t := at
	while t < dawn:
		var bit := minf(STEP, dawn - t)
		var sun := maxf(0.0, Clock.sun(t + bit * 0.5))
		var dark := t + bit * 0.5 >= fall or sun <= 0.02
		charge += (steady + sunny * sun - (night if dark else day)) * bit
		if charge < 0.0 and spare > 0.0:
			var more := minf(spare, -charge)
			spare -= more
			charge += more
		if charge < -0.5 and dark:
			missing -= charge
			if dry >= 1.0:
				dry = clampf((t - start - Clock.NIGHT_AT * Clock.DAY) / ((1.0 - Clock.NIGHT_AT) * Clock.DAY), 0.0, 0.99)
		charge = clampf(charge, 0.0, cap)
		t += bit
	var out := {"made": now.x * 0.1, "used": now.y * 0.1, "fill": now.z / cap if cap > 0.0 else -1.0, "charge": float(now.z), "cap": cap,
		"dry": dry, "left": charge + spare if dry >= 1.0 else -missing, "night": night, "steady": steady, "members": grid.members.size()}
	_seen[grid.id] = [Time.get_ticks_msec(), out]
	return out


static func forget() -> void:
	_seen.clear()


static func mood(o: Dictionary) -> int:
	if o.dry >= 1.0:
		return HAPPY
	return HUNGRY if o.dry < 0.12 or o.charge + o.made < 1.0 else SLEEPY


static func title(power: Power, p: Base.Piece) -> String:
	var grid: Power.Grid = power._grid_of.get(p.id)
	if grid == null or not PowerWords.supplied(grid):
		return "Asleep. Nothing makes sparks near it yet"
	return SAYS[mood(outlook(power, grid))]


## What makes and uses the most, for whoever keeps looking.
static func table(power: Power, p: Base.Piece, grid: Power.Grid) -> String:
	var now := Time.get_ticks_msec()
	if _looked[0] != p.id or now - int(_looked[2]) > 400:
		_looked = [p.id, now, now]
	_looked[2] = now
	if now - int(_looked[1]) < PATIENCE or not PowerWords.supplied(grid):
		return ""
	var o := outlook(power, grid)
	return _list(power, grid, true, o.made) + "\n" + _list(power, grid, false, o.used)


## "Makes 14: 2 sun leaves 9, spring cap 5"
static func _list(power: Power, grid: Power.Grid, making: bool, sum: float) -> String:
	var counts := {}
	var rates := {}
	for id: int in (grid.sources if making else grid.sinks):
		var p: Base.Piece = power.devices.get(id)
		var row: Vector4i = power._meters.get(id, Vector4i.ZERO)
		if p == null:
			continue
		var rate := row.x * 0.1 if making else float(Power.KINDS[p.kind].draw) * row.y * 0.01
		if rate < 0.05:
			continue
		counts[p.kind] = int(counts.get(p.kind, 0)) + 1
		rates[p.kind] = float(rates.get(p.kind, 0.0)) + rate
	var head := "Makes %s" if making else "Uses %s"
	head = head % Power._number(roundi(sum * 10.0))
	if rates.is_empty():
		return head + " sparks a second"
	var kinds := rates.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return rates[a] > rates[b] or rates[a] == rates[b] and a < b)
	var bits := PackedStringArray()
	for kind: String in kinds.slice(0, 3):
		var thing := PowerWords._lower(str(Pieces.LIST[kind].name))
		bits.append("%s %s" % [PowerWords._some(counts[kind], thing) if counts[kind] > 1 else thing, Power._number(roundi(rates[kind] * 10.0))])
	if kinds.size() > 3:
		bits.append("and more")
	return "%s: %s" % [head, ", ".join(bits)]


## Brings the face up to date. Called now and then for dials somebody can see.
static func show(power: Power, p: Base.Piece) -> void:
	var face: MeshInstance3D = p.parts.get("dial")
	var grid: Power.Grid = power._grid_of.get(p.id)
	if face == null:
		return
	if grid == null or not PowerWords.supplied(grid):
		face.set_instance_shader_parameter("dial_flow", Vector4(0, 0, 0, 0))
		face.set_instance_shader_parameter("dial_day", Vector4(Clock.part(), 0, 0, Clock.NIGHT_AT))
		return
	var o := outlook(power, grid)
	face.set_instance_shader_parameter("dial_flow", Vector4(0, 0, maxf(o.fill, 0.0), 1.0))
	face.set_instance_shader_parameter("dial_day", Vector4(Clock.part(), o.dry if o.night > 0.0 else 1.0, float(mood(o)) * 0.5, Clock.NIGHT_AT))
