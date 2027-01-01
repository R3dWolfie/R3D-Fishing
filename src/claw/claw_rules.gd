class_name ClawRules
## One go at the claw machine. The host throws the dice the moment the claw comes down and writes the whole go into
## the piece's data, so everybody sees the same and nothing is sent while it moves:
##
##   who     a player's number, or 0 and `visit`, a visitor of the print shop
##   phase   move: a player steers, x and z is where it was last. drop: the rest goes by itself
##   at      when this phase began, on the shared clock
##   go      drop: seconds it takes to get there first, for a visitor
##   x, z    drop: where it comes down
##   hit     the place it touches, -1 for none
##   out     win, slip (it falls back in) or miss
##   slip    how far of the way up and over it holds
##   to      the place it falls into


## {hit, grip}: what's under the claw there, and how squarely, 0 to 1.
static func under(p: Base.Piece, at: Vector2) -> Dictionary:
	var best := ClawData.REACH
	var hit := -1
	for i: int in ClawData.filled(p):
		var far := at.distance_to(ClawData.spot(i))
		if far < best:
			best = far
			hit = i
	return {"hit": hit, "grip": 1.0 - best / ClawData.REACH if hit >= 0 else 0.0}


## How likely it holds all the way.
static func chance(grip: float, misses: int) -> float:
	if misses >= ClawData.SURE:
		return 1.0
	return clampf(0.10 + 0.55 * pow(grip, 1.1) + ClawData.KINDER * misses, 0.0, 1.0)


static func decide(p: Base.Piece, at: Vector2, misses: int, rng: RandomNumberGenerator, skill := 1.0) -> Dictionary:
	at = at.clamp(-ClawData.HALF, ClawData.HALF)
	var it := under(p, at)
	var out := {"x": at.x, "z": at.y, "hit": it.hit, "out": "miss", "slip": 1.0, "to": it.hit}
	if int(it.hit) < 0:
		return out
	if rng.randf() < chance(it.grip, misses) * skill:
		out.out = "win"
		return out
	out.out = "slip"
	out.slip = rng.randf_range(0.12, 0.96)
	if out.slip > 0.93:                              # right over the hole. That counts
		out.out = "win"
		out.slip = 1.0
		return out
	# It falls into the nearest free place under it, or back into its own.
	var from := carried(at, out.slip)
	var best := from.distance_to(ClawData.spot(it.hit))
	var list := ClawData.slots(p)
	for i in ClawData.MOST:
		if list[i].is_empty() and from.distance_to(ClawData.spot(i)) < best:
			best = from.distance_to(ClawData.spot(i))
			out.to = i
	return out


## Where the claw is when it's so far of the way up and over to the hole.
static func carried(at: Vector2, far: float) -> Vector2:
	var t := clampf((far * (ClawData.UP + ClawData.CARRY) - ClawData.UP) / ClawData.CARRY, 0.0, 1.0)
	return at.lerp(ClawData.HOME, smoothstep(0.0, 1.0, t))


static func lasts(play: Dictionary) -> float:
	return float(play.get("go", 0.0)) + ClawData.ALL


static func over(play: Dictionary) -> bool:
	return play.get("phase", "") == "drop" and (Clock.now >= float(play.at) + lasts(play) or Clock.now < float(play.at) - 3.0)


## Everything about a go at a moment of it, for the picture: {at, low 0 to 1, open 0 to 1, holds, falls, t}
## falls: seconds since the thing left the claw, below 0 while it hasn't.
static func pose(play: Dictionary, now: float) -> Dictionary:
	var to := Vector2(play.x, play.z)
	var t := now - float(play.at)
	var go := float(play.get("go", 0.0))
	if t < go:
		# Somebody who isn't sure: a bit too far, and back.
		var k := smoothstep(0.0, 0.8, t / go)
		var wrong := Vector2(0.05 * sin(float(play.at) * 7.0), 0.04 * cos(float(play.at) * 5.0)) * sin(PI * clampf(t / go * 1.3 - 0.3, 0.0, 1.0))
		return {"at": ClawData.HOME.lerp(to, k) + wrong, "low": 0.0, "open": 1.0, "holds": false, "falls": -1.0}
	t -= go
	var out := {"at": to, "low": 1.0, "open": 1.0, "holds": false, "falls": -1.0}
	if t < ClawData.DOWN:
		out.low = smoothstep(0.0, 1.0, t / ClawData.DOWN)
		return out
	t -= ClawData.DOWN
	if t < ClawData.SHUT:
		out.open = 1.0 - smoothstep(0.0, 0.7, t / ClawData.SHUT)
		return out
	t -= ClawData.SHUT
	var way := ClawData.UP + ClawData.CARRY
	var far := clampf(t / way, 0.0, 1.0)
	out.at = carried(to, far)
	out.low = 1.0 - smoothstep(0.0, 1.0, t / ClawData.UP)
	out.open = 0.0
	out.holds = int(play.hit) >= 0
	if play.out == "slip" and far >= float(play.slip):
		out.holds = false
		out.open = 0.25
		out.falls = t - float(play.slip) * way
	elif t > way:
		out.open = smoothstep(0.0, ClawData.OPEN * 0.6, t - way)
		out.holds = false
		if play.out == "win":
			out.falls = t - way
	return out
